// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

internal sealed partial class MediaWindow
{
    /// <summary>
    ///  Gets the titles being copied to another library while that is asked about, for the tour.
    /// </summary>
    internal CopyTitlesView? CopyingTitles { get; private set; }

    /// <summary>
    ///  Copies the active pane's selected titles to the library that the other pane shows, or to one asked for.
    /// </summary>
    /// <param name="move">Whether to move them.</param>
    /// <returns>When it is done or was canceled.</returns>
    internal Task CopyTitles(bool move = false) => InTurn(async () =>
    {
        if (_overlay.Children.Count != 0 || Movable(_active) is not { } entries || IsWorking()) { return; }
        if (entries[0].Keys != LibraryTitles.TitleKeys)
        {
            Notify("Whole titles are copied between libraries. Go up to the title and copy that.", "info");
            return;
        }

        string from = entries[0].Library.Root;
        string? root = OtherLibrary(from);
        if (root is null)
        {
            List<QuickPickItem<string>> places = LibrariesBut(from);
            if (places.Count == 0)
            {
                Notify("There is no other library that can be changed. Add Library... on the left makes one of a folder.", "info");
                return;
            }

            root = (await QuickPick.Show(_overlay, places, $"Copy {Named(entries)} To", "Select the library"))?.Value;
        }

        if (root is not null) { await CopyTitles(entries, root, move); }
    });

    // The library that the other pane shows, when it is another one than the titles'.
    private string? OtherLibrary(string from) =>
        TwoPanes && LibraryOf(Other) is { } root && !string.Equals(root, from, LaunchMedia.PathComparison) ? root : null;

    // The libraries that titles of one can go to, the one that the other pane shows first.
    private List<QuickPickItem<string>> LibrariesBut(string from) =>
    [
        .. _libraries
            .Where(library => !string.Equals(library.Path, from, LaunchMedia.PathComparison) && !LibraryFolders.IsReadOnly(library.Path))
            .OrderBy(library => library.Path == OtherLibrary(from) ? 0 : 1)
            .Select(library => new QuickPickItem<string>
            {
                Label = library.Label, Description = library.Path, Icon = library.Icon, Value = library.Path
            })
    ];

    private static string Named(List<LibraryEntry> titles) => titles.Count == 1 ? titles[0].Name : $"{titles.Count:N0} Titles";

    private async Task CopyTitles(List<LibraryEntry> entries, string root, bool move)
    {
        MediaLibrary from = entries[0].Library;
        LibraryCopier copier;
        IReadOnlyList<TitleCopy> titles;
        try
        {
            if (entries.Any(entry => entry.Library.Root != from.Root))
            {
                throw new IOException("Select titles of one library to copy them.");
            }

            if (move) { LibraryFolders.RefuseReadOnly(from.Root); }
            LibraryFolders.RefuseReadOnly(root);
            string[] ids = [.. entries.Select(entry => LibraryTitles.Text(entry.Entry, "id")).OfType<string>()];
            (copier, titles) = await Task.Run(() =>
            {
                LibraryCopier made = new(from, TitlesLocation.Libraries(root, [])[0], RetrocorePlaces.Current.LocalData);
                return (made, made.Plan(ids));
            });
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception) || exception is InvalidOperationException)
        {
            Notify(exception.Message);
            return;
        }

        if (_overlay.Children.Count != 0) { return; }
        CopyTitlesView view = new(_overlay, copier.To.Name, titles, move);
        _overlay.Children.Add(view);
        CopyingTitles = view;
        view.TakeFocus();
        try
        {
            while (await Asked(view))
            {
                if (await CopyTitles(view, copier, view.Titles, move) is { } copy)
                {
                    if (SaysNothing(copy, copier, move)) { return; }
                    _detailsDone.Push(new([])
                    {
                        Copy = new(copier, view.Titles, move, copy)
                    });

                    _detailsUndone.Clear();
                    await ShowLibraries();
                    Notify(Said(copy, copier.To.Name, move), copy.Left.Count == 0 ? "info" : "warning");
                    return;
                }

                view.ShowChoices();
            }
        }
        catch (OperationCanceledException)
        {
            // The window closed.
        }
        finally
        {
            _overlay.Children.Remove(view);
            CopyingTitles = null;
            _active.FocusList();
        }
    }

    // Waits for the titles to be copied: false to close the view.
    private async Task<bool> Asked(CopyTitlesView view)
    {
        TaskCompletionSource<bool> asked = new();
        view.CopyAsked += Copy;
        view.CancelAsked += Cancel;
        try
        {
            return await asked.Task.WaitAsync(_closed.Token);
        }
        finally
        {
            view.CopyAsked -= Copy;
            view.CancelAsked -= Cancel;
        }

        void Copy(object? sender, EventArgs e) => asked.TrySetResult(result: true);

        void Cancel(object? sender, EventArgs e) => asked.TrySetResult(result: false);
    }

    // Copies or moves titles. Gives null when it was stopped or could not be done, with nothing changed.
    private async Task<LibraryCopy?> CopyTitles(CopyTitlesView? view, LibraryCopier copier, IReadOnlyList<TitleCopy> titles, bool move)
    {
        LibraryCopy? copy = null;
        using CancellationTokenSource stop = CancellationTokenSource.CreateLinkedTokenSource(_closed.Token);
        view?.CancelAsked += Stop;
        view?.ShowProgress(0, 0);
        bool isCopying = true;
        Progress<(int Done, int Of)> progress = new(at =>
        {
            // One can come once the last image is copied.
            if (isCopying) { view?.ShowProgress(at.Done, at.Of); }
        });

        try
        {
            await Work(async () =>
            {
                Func<string, string?> keep = Staying();
                try
                {
                    copy = await Task.Run(() => move
                        ? copier.Move(titles, keep, stop.Token, Report)
                        : copier.Copy(titles, stop.Token, Report));
                }
                catch (InvalidOperationException exception)
                {
                    Notify(exception.Message);
                }
            });
        }
        finally
        {
            isCopying = false;
            view?.CancelAsked -= Stop;
        }

        return copy;

        void Stop(object? sender, EventArgs e) => stop.Cancel();

        void Report(int done, int of) => ((IProgress<(int, int)>)progress).Report((done, of));
    }

    // Takes back what was copied or moved between libraries, or does it again. Gives the step to put on the other stack; or
    // the same step when it can be tried again.
    private async Task<(LibraryStep? Done, bool Again)> UndoCopy(LibraryStep step, CopiedTitles made, bool redo)
    {
        string what = $"{(made.Move ? "moving" : "copying")} {(made.Copy.Titles == 1 ? "a title" : $"{made.Copy.Titles:N0} titles")} to {made.Copier.To.Name}";
        if (redo)
        {
            if (await CopyTitles(view: null, made.Copier, made.Titles, made.Move) is not { } copy)
            {
                return (null, CanUndo(made));
            }

            if (SaysNothing(copy, made.Copier, made.Move)) { return (null, false); }
            await ShowLibraries();
            Notify(Said(copy, made.Copier.To.Name, made.Move), copy.Left.Count == 0 ? "info" : "warning");
            return (step with { Copy = made with { Copy = copy } }, false);
        }

        // One whose library is gone would keep those before it from being taken back.
        if (!CanUndo(made))
        {
            Notify($"A library is gone or read-only now, so {what} is not taken back.", "info");
            return (null, false);
        }

        bool? done = null;
        await Work(async () =>
        {
            Func<string, string?> keep = Staying();
            try
            {
                done = await Task.Run(() => made.Copier.TakeBack(made.Copy, keep));
            }
            catch (InvalidOperationException exception)
            {
                Notify(exception.Message);
            }
        });

        if (done is null)
        {
            return (null, CanUndo(made));
        }

        if (done == false)
        {
            Notify($"The titles or their images changed since, so {what} is not taken back.", "info");
            return (null, false);
        }

        await ShowLibraries();
        Notify($"Took back {what}.", "info");
        return (step, false);
    }

    // Says so when nothing was copied or moved, which is no step to take back.
    private bool SaysNothing(LibraryCopy copy, LibraryCopier copier, bool move)
    {
        if (copy.Copied.Count != 0 || HasChanged(copy.Into) || HasChanged(copy.From)) { return false; }
        string why = copy.Left.Count == 0
            ? $"{copier.To.Name} has all of it already."
            : string.Join("\n", copy.Left.Take(3).Select(left => $"{left.What}: {left.Why}"));

        Notify($"Nothing was {(move ? "moved" : "copied")}. {why}", copy.Left.Count == 0 ? "info" : "warning");
        return true;

        static bool HasChanged(TitlesChange? change) => change is not null && change.Was.Count + change.Now.Count + change.Items.Count != 0;
    }

    // Whether the libraries that a step changed are there and can be written.
    private static bool CanUndo(CopiedTitles made)
    {
        return CanWrite(made.Copier.To) && (!made.Move || CanWrite(made.Copier.From));

        static bool CanWrite(MediaLibrary library) => Directory.Exists(library.Root) && !LibraryFolders.IsReadOnly(library.Root);
    }

    // Shows the libraries again as they are now, their titles and their folders.
    private async Task ShowLibraries()
    {
        foreach (MediaPane pane in (MediaPane[])[_left, _right])
        {
            await pane.TitlesChanged();
            if (pane.Location is LocalLocation { Folder: { } folder }) { await pane.FolderChanged(folder); }
        }

        FindPlaces();
    }

    // Says why a file of a library can't be deleted: a machine has it in a drive, or a machine's file names it. It is asked
    // off the UI thread, as the files are about to go.
    private Func<string, string?> Staying()
    {
        (HashSet<string> Files, HashSet<string> Hashes)? machines = null;
        return path =>
        {
            HashSet<string> kept = Avalonia.Threading.Dispatcher.UIThread.Invoke(InUse);
            kept.UnionWith([.. kept.Select(MediaLibraries.RealPath).OfType<string>()]);
            if (kept.Contains(path) || (MediaLibraries.RealPath(path) is { } real && kept.Contains(real)))
            {
                return "It is in a drive, or has changes that are not saved.";
            }

            (HashSet<string> files, HashSet<string> hashes) = machines ??= ImagesOfMachines();
            return files.Contains(path) || (hashes.Count != 0 && ImageHashes.Of(path) is { } sha256 && hashes.Contains(sha256))
                ? "A saved machine uses it."
                : null;
        };
    }

    // The files that the user's machines name, and the hashes of those that they name in a library where they no longer are.
    private static (HashSet<string> Files, HashSet<string> Hashes) ImagesOfMachines()
    {
        HashSet<string> files = [with(LibraryFile.PathComparer)];
        HashSet<string> hashes = [with(StringComparer.OrdinalIgnoreCase)];
        PlaceFolders folders = RetrocorePlaces.Current.Folders;
        List<MediaLibrary> libraries = MediaLibrary.Find(RetrocorePlaces.Current, []);
        JsonObject list = new MachineLibrary(RetrocorePlaces.Current).List([]);
        foreach (string file in Entries(list["recent"])
            .Concat(Entries(list["dataFolders"]).SelectMany(folder => Entries(folder["machines"])))
            .Select(machine => machine.String("path"))
            .OfType<string>())
        {
            try
            {
                if (JsonNode.Parse(File.ReadAllText(file)) is { } machine)
                {
                    Find(MachineFile.WithVariables(machine, folders, workspaceFolder: null), new MediaReferences(file, libraries));
                }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or JsonException or ArgumentException)
            {
                // The Machines view says why it cannot be read.
            }
        }

        return (files, hashes);

        // Any text can be an image's path, by itself or from the machine's folder.
        void Find(JsonNode node, MediaReferences references)
        {
            switch (node)
            {
                case JsonObject entry when MediaReferences.InLibrary(entry):
                    if (references.Resolve(entry, search: false).Path is { } full) { files.Add(full); }
                    else if (entry.String("sha256") is { } sha256) { hashes.Add(sha256); }
                    break;
                case JsonObject entry:
                    foreach (JsonNode each in entry.Select(pair => pair.Value).OfType<JsonNode>())
                    {
                        Find(each, references);
                    }

                    break;
                case JsonArray several:
                    foreach (JsonNode each in several.OfType<JsonNode>()) { Find(each, references); }
                    break;
                case JsonValue value when value.TryGetValue(out string? text) && text.Length != 0 && !text.Contains('\n'):
                    try
                    {
                        string at = Path.GetFullPath(MediaReferences.Separated(text), references.MachineFolder);
                        if (File.Exists(at))
                        {
                            files.Add(at);
                            if (MediaLibraries.RealPath(at) is { } real) { files.Add(real); }
                        }
                    }
                    catch (Exception exception) when (exception is ArgumentException or NotSupportedException or IOException)
                    {
                        // It is no path.
                    }

                    break;
            }
        }

        static IEnumerable<JsonObject> Entries(JsonNode? node) => (node as JsonArray ?? []).OfType<JsonObject>();
    }

    private static string Said(LibraryCopy copy, string library, bool move)
    {
        List<string> said = [$"{(move ? "Moved" : "Copied")} {copy.Titles:N0} {(copy.Titles == 1 ? "title" : "titles")} to {library}."];
        if (copy.Missing != 0)
        {
            said.Add($"{copy.Missing:N0} of the images {(copy.Missing == 1 ? "was" : "were")} missing, so only {(copy.Missing == 1 ? "its" : "their")} details were copied.");
        }

        foreach ((string what, string why) in copy.Left.Take(3))
        {
            said.Add($"{what} {(Path.IsPathFullyQualified(what) ? "is still there" : "was left")}. {why}");
        }

        if (copy.Left.Count > 3)
        {
            said.Add($"So {(copy.Left.Count == 4 ? "is" : "are")} {copy.Left.Count - 3:N0} more.");
        }

        return string.Join("\n", said);
    }
}
