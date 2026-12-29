// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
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
        if (LibraryFolders.IsReadOnly(library.Root))
        {
            Notify($"{library.Name} is read-only, so how it starts can't be changed.", "info");
            return;
        }

        StartupRelease release;
        try
        {
            // As it is now, as another program can have changed it since it was listed.
            release = await Task.Run(() => StartupRelease.Read(library, id));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Notify(exception.Message);
            return;
        }

        if (_overlay.Children.Count != 0) { return; }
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
            if (!view.IsChanged)
            {
                done.TrySetResult();
                return;
            }

            if (isSaving) { return; }

            // Nothing is changed meanwhile, as that would not be saved.
            isSaving = true;
            view.IsEnabled = false;
            TitlesChange? change;
            try
            {
                change = await Arrange(library, () =>
                {
                    LibraryIndex index = LibraryIndex.Refresh(library, RetrocorePlaces.Current.LocalData);
                    return new LibraryArranger(library).Change(file => new LibraryEditor(library).PutStarts(file, id, starts, index, release.Release));
                });
            }
            finally
            {
                isSaving = false;
                view.IsEnabled = true;
            }

            if (change is null)
            {
                _closeAfterStartup = false;
                view.TakeFocus();
                return;
            }

            Did(new([], library, change), $"Changed how {entry.Label} starts.");
            done.TrySetResult();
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
