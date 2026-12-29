// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Avalonia.Controls;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

// How a release starts.
internal sealed partial class MediaWindow
{
    // Whether the window was to close when the changes there kept it open.
    private bool _closeAfterStartup;

    /// <summary>
    ///  Gets the editor of how a release starts, while it is open.
    /// </summary>
    internal StartupView? EditingStartup { get; private set; }

    /// <summary>
    ///  Edits how a release starts.
    /// </summary>
    /// <param name="entry">The release.</param>
    /// <returns>When it is saved or canceled.</returns>
    internal async Task EditStartup(TitleEntry entry)
    {
        if (_overlay.Children.Count != 0 || IsWorking() || entry.Startable is not { } id) { return; }
        MediaLibrary library = entry.Library;
        if (await ReadStartup(entry) is not { } release) { return; }
        StartupView view = new(release, entry.Label);
        TaskCompletionSource done = new();
        using CancellationTokenSource closed = CancellationTokenSource.CreateLinkedTokenSource(_closed.Token);
        CancellationTokenSource? test = null;
        bool isAsking = false;
        bool isSaving = false;
        view.CancelAsked += (_, _) => _ = Leave();
        view.SaveAsked += (_, starts) => _ = Save(starts);
        view.TestAsked += (_, start) => _ = Test(start);
        view.StopAsked += (_, _) => test?.Cancel();
        view.PictureAsked += (_, png) => _ = KeepPicture(entry, png);
        _overlay.Children.Add(view);
        EditingStartup = view;
        view.TakeFocus();
        try
        {
            await done.Task.WaitAsync(_closed.Token);
        }
        catch (OperationCanceledException)
        {
            // The window closed.
        }
        finally
        {
            await closed.CancelAsync();
            _overlay.Children.Remove(view);
            EditingStartup = null;
        }

        if (_closeAfterStartup)
        {
            _closeAfterStartup = false;
            Close();
            return;
        }

        _active.FocusList();

        async Task Leave()
        {
            if (isAsking || isSaving) { return; }
            isAsking = true;
            bool leaves = !view.IsChanged
                || await Dialog.Ask(_overlay, "Close without saving how it starts?\n\nWhat you changed is lost.", ["Don't Save"]) is not null;

            isAsking = false;
            if (leaves) { done.TrySetResult(); }
            else
            {
                _closeAfterStartup = false;
                view.TakeFocus();
            }
        }

        async Task Save(IReadOnlyList<JsonObject> starts)
        {
            if (isSaving) { return; }
            if (!view.IsChanged)
            {
                done.TrySetResult();
                return;
            }

            // Nothing is changed meanwhile, as that would not be saved.
            isSaving = true;
            view.IsEnabled = false;
            bool isKept;
            try
            {
                isKept = await KeepStarts(entry, release, starts, $"Changed how {entry.Label} starts.");
            }
            finally
            {
                isSaving = false;
                view.IsEnabled = true;
            }

            if (isKept)
            {
                done.TrySetResult();
                return;
            }

            _closeAfterStartup = false;
            view.TakeFocus();
        }

        async Task Test(JsonObject start)
        {
            if (test is not null) { return; }
            using CancellationTokenSource stop = test = CancellationTokenSource.CreateLinkedTokenSource(closed.Token);
            JsonObject tried = (JsonObject)start.DeepClone();
            IReadOnlyList<string> roms = [.. _session.RomFolders];
            view.ShowTest(running: true);
            try
            {
                (HeadlessRun run, byte[]? png) = await Task.Run(() =>
                {
                    (LibraryStart started, HeadlessRun ran) = LibraryTest.Run(
                        use => new LibraryEditor(library).Starting(id, tried, RetrocorePlaces.Current.LocalData, use),
                        roms,
                        cancellation: stop.Token);

                    string machine = MachineCatalog.Kind(started.Configuration["machine"]?.ToString() ?? "");
                    HeadlessFrame? frame = ran.Frame;
                    return (ran, frame is null ? null : ScreenView.Screenshot(machine, frame));
                });

                view.ShowTest(running: false, run, png);
            }
            catch (OperationCanceledException)
            {
                view.ShowTest(running: false, problem: "The test was stopped.");
            }
            catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
            {
                view.ShowTest(running: false, problem: exception.Message);
            }
            finally
            {
                test = null;
            }
        }
    }

    // Offers the machines that a release can start on, under a control, and makes the one picked what Start uses.
    private async Task PickMachine(TitleEntry entry, Control at)
    {
        if (_overlay.Children.Count != 0 || IsWorking() || await ReadStartup(entry) is not { } release) { return; }

        // Another title can be selected by now.
        if (TopLevel.GetTopLevel(at) is null || _details?.IsStartOf(entry) != true) { return; }
        JsonObject first = LibraryTitles.Starts(release.Release).FirstOrDefault() ?? StartupView.Another(StartupRelease.PlainName);
        string? named = LibraryTitles.Text(first, "machine");
        List<CatalogMachine> machines = release.MachinesFor(first);
        string likely = release.FirstOf(first)?.Likely is { } chosen ? $"Automatic: {chosen.Label}" : "Automatic";
        List<TreeAction> choices = [new(Icon: null, likely, () => _ = Use(machine: null))];
        choices.AddRange(machines.Select(each => new TreeAction(Icon: null, each.Label, () => _ = Use(each))));
        TreeAction more = new(Icon: null, "More Settings…", () => _ = EditStartup(entry));
        ContextMenu menu = ViewTree.Menu([choices, [more]]);

        int now = named is null ? 0 : machines.FindIndex(each => string.Equals(each.Id, named, StringComparison.OrdinalIgnoreCase)) + 1;
        if (menu.ItemsSource?.OfType<MenuItem>().ElementAtOrDefault(now) is { } marked)
        {
            marked.Icon = Codicon.Create("check");
        }

        menu.Placement = PlacementMode.BottomEdgeAlignedLeft;
        menu.Open(at);

        Task Use(CatalogMachine? machine)
        {
            string says = machine is null ? "the machine Retrocore chooses" : machine.Label;
            return ChangeStart(entry, release, start => release.SetMachine(start, machine?.Id), $"{entry.Label} starts on {says}.");
        }
    }

    // Has a release start with one of its images in the first drive.
    private async Task StartWith(TitleEntry entry, string image)
    {
        if (_overlay.Children.Count != 0 || IsWorking() || await ReadStartup(entry) is not { } release) { return; }
        await ChangeStart(
            entry,
            release,
            start =>
            {
                IEnumerable<string> others = LibraryTitles.Texts(start["images"]).Skip(1).Where(id => id != image);
                LibraryEditor.Give(start, "images", new JsonArray([.. others.Prepend(image).Select(id => (JsonNode)id)]), source: null);

                // One that does not take the image is no longer right.
                if (LibraryTitles.Text(start, "machine") is { } named
                    && release.ImageOf(image)?.Machines is { Count: > 0 } takes
                    && takes.All(each => each.Id != named))
                {
                    release.SetMachine(start, machine: null);
                }
                else
                {
                    release.DropOthers(start);
                }
            },
            $"{entry.Label} starts with {release.ImageOf(image)?.Name}.");
    }

    // Changes the first of a release's starts, which is the one that Start uses.
    private async Task ChangeStart(TitleEntry entry, StartupRelease release, Action<JsonObject> change, string says)
    {
        List<JsonObject> starts = [.. LibraryTitles.Starts(release.Release).Select(start => (JsonObject)start.DeepClone())];
        if (starts.Count == 0) { starts.Add(StartupView.Another(StartupRelease.PlainName)); }
        string were = starts[0].ToJsonString();
        change(starts[0]);
        if (starts[0].ToJsonString() != were)
        {
            await KeepStarts(entry, release, StartupRelease.ToKeep(starts), says);
        }
    }

    // A release as it is now, as another program can have changed it since it was listed, or null with why it can't change.
    private async Task<StartupRelease?> ReadStartup(TitleEntry entry)
    {
        MediaLibrary library = entry.Library;
        if (entry.Startable is not { } id) { return null; }
        if (LibraryFolders.IsReadOnly(library.Root))
        {
            Notify($"{library.Name} is read-only, so how it starts can't be changed.", "info");
            return null;
        }

        try
        {
            StartupRelease release = await Task.Run(() => StartupRelease.Read(library, id));
            return _overlay.Children.Count == 0 ? release : null;
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Notify(exception.Message);
            return null;
        }
    }

    // Writes how a release starts, unless that was changed elsewhere since the release was read, and gives whether it did.
    private async Task<bool> KeepStarts(TitleEntry entry, StartupRelease release, IReadOnlyList<JsonObject> starts, string says)
    {
        MediaLibrary library = entry.Library;
        TitlesChange? change = await Arrange(library, () =>
        {
            LibraryIndex index = LibraryIndex.Refresh(library, RetrocorePlaces.Current.LocalData);
            return new LibraryArranger(library).Change(file => new LibraryEditor(library).PutStarts(file, release.Id, starts, index, release.Release));
        });

        if (change is null) { return false; }
        Did(new([], library, change), says);
        return true;
    }

    // Keeps a picture of the screen with a title.
    private async Task KeepPicture(TitleEntry entry, byte[] png)
    {
        await Work(async () =>
        {
            try
            {
                await Task.Run(() => PlayedTitle.AddScreenshot(entry.Library, LibraryTitles.Text(entry.Title, "id") ?? "", png));
                Notify($"Added the screen to {entry.Name}.", "info");
            }
            catch (InvalidOperationException exception)
            {
                Notify(exception.Message);
            }

            await Task.WhenAll(_left.TitlesChanged(), _right.TitlesChanged());
        });
    }
}
