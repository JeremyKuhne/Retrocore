// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Platform.Storage;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;

namespace Retrocore.Desktop;

// What the media library's titles do with their images: check copies of them out, and insert them in the machine shown.
internal sealed partial class MachinePane
{
    /// <summary>
    ///  Asks where copies of a release's images go, and makes them: in a new machine, in a drive of the machine shown,
    ///  or in a folder.
    /// </summary>
    /// <param name="entry">The release, or a title with one.</param>
    /// <param name="media">The media library, which asks.</param>
    /// <returns>A task that completes once they are made or refused.</returns>
    internal async Task CheckOut(TitleEntry entry, MediaWindow media)
    {
        if (await ImagesOf(entry, media) is not { } found) { return; }
        (IReadOnlyList<string> files, IReadOnlyList<string> problems) = found;
        LibraryStart? start = null;
        try
        {
            start = await Task.Run(() => entry.Starting(start: null));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            // One that cannot start can still be checked out.
        }

        MachineHost host = _session.Host;
        string machine = _session.Name;
        List<QuickPickItem<Func<Task>>> places = [];
        if (start is not null && _session.KeepsMachines)
        {
            places.Add(new()
            {
                Label = "New Machine",
                Description = start.Machine.Label,
                Detail = $"Starts a new machine with {(files.Count == 1 ? "a copy of the image" : "copies of the images")} in its folder.",
                Value = async () =>
                {
                    _window.ComeForward();
                    if (await StartTitle(start, entry.Name, files))
                    {
                        SayProblems(text => _window.Notify(text, "warning"));
                    }
                }
            });
        }

        if (_session.CanCheckOut)
        {
            foreach ((DeviceState drive, string file) in DrivesFor(files))
            {
                places.Add(new()
                {
                    Label = $"{drive.Info.Name} of {machine}",
                    Description = Path.GetFileName(file),
                    Detail = host.OwnCopyOf(file) is null
                        ? "Copies the image into the machine's folder, and inserts the copy."
                        : "Inserts the copy the machine already has, with what you saved on it.",
                    Value = () => CheckOutInto(host, drive, file)
                });
            }
        }

        places.Add(new()
        {
            Label = "Folder…",
            Detail = $"Copies {(files.Count == 1 ? "the image" : "the images")} into a folder you choose.",
            Value = ToFolder
        });

        if (await Pick(places, $"Check Out {entry.Label}", "Select where the copies go", media) is { } go)
        {
            await go();
        }

        async Task ToFolder()
        {
            // A copy is of the file, without what the image explorer has not saved to it.
            if (files.FirstOrDefault(file => ImageEdits.Find(file) is { IsChanged: true }) is { } changed)
            {
                media.Notify($"{Path.GetFileName(changed)} has changes in the image explorer that are not saved. Save it there first.", "info");
                return;
            }

            IReadOnlyList<IStorageFolder> folders = await media.StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
            {
                Title = $"Check Out {entry.Label}",
                AllowMultiple = false
            });

            if (folders.Count == 0 || folders[0].TryGetLocalPath() is not { } folder) { return; }
            try
            {
                await Task.Run(() => CopyTo(folder, files));
                media.Notify($"Checked out {Names(files)} to {folder}.", "info");
                SayProblems(text => media.Notify(text, "warning"));
            }
            catch (Exception exception) when (exception is ArgumentException or IOException or UnauthorizedAccessException)
            {
                media.Notify($"Not all of {entry.Label} was checked out. {exception.Message}");
            }
        }

        void SayProblems(Action<string> say)
        {
            if (problems.Count != 0) { say($"Not all of {entry.Label} was checked out. {string.Join(" ", problems)}"); }
        }
    }

    /// <summary>
    ///  Inserts a release's image in a drive of the machine shown, asking which when there is a choice.
    /// </summary>
    /// <param name="entry">The release, or a title with one.</param>
    /// <param name="media">The media library, which asks.</param>
    /// <returns>A task that completes once it is in or refused.</returns>
    internal async Task InsertTitle(TitleEntry entry, MediaWindow media)
    {
        // The machine named as it was asked for, which can change while the library is read.
        MachineHost host = _session.Host;
        if (await ImagesOf(entry, media) is not { } found) { return; }
        if (!ReferenceEquals(host, _session.Host))
        {
            media.Notify("The machine changed while the library was read, so nothing was inserted.", "warning");
            return;
        }

        List<QuickPickItem<Func<Task>>> drives =
        [
            .. DrivesFor(found.Files).Select(place => new QuickPickItem<Func<Task>>
            {
                Label = place.Drive.Info.Name,
                Description = Path.GetFileName(place.File),
                Value = async () =>
                {
                    _window.ComeForward();
                    await InsertFile(host, place.Drive, place.File);
                }
            })
        ];

        if (drives.Count == 0)
        {
            media.Notify($"{_session.Name} has no drive for {Names(found.Files)}.", "info");
            return;
        }

        // Another image than the first, or with others that cannot be used, is not put in unasked.
        bool sure = found.Files.Count == 1 && found.Problems.Count == 0;
        if (found.Problems.Count != 0) { media.Notify(string.Join(" ", found.Problems), "warning"); }
        Func<Task>? go = sure && drives is [{ } only]
            ? only.Value
            : await Pick(drives, $"Insert {entry.Label} in {_session.Name}", "Select a drive", media);

        if (go is not null) { await go(); }
    }

    /// <summary>
    ///  Inserts a title's image in the drive that the media library lists titles for, asking which when several fit it.
    /// </summary>
    /// <param name="fit">The drive.</param>
    /// <param name="entry">The title.</param>
    /// <param name="media">The media library, which asks.</param>
    /// <returns>A task that completes once it is in or refused.</returns>
    internal async Task InsertFor(DriveFit fit, TitleEntry entry, MediaWindow media)
    {
        if (!IsThere(fit, media)) { return; }
        List<QuickPickItem<string>> images =
        [
            .. fit.ImagesOf(entry).DistinctBy(found => found.File, DesktopMachines.PathComparer).Select(found => new QuickPickItem<string>
            {
                Label = LibraryTitles.Place(found.Image) ?? Path.GetFileName(found.File),
                Description = LibraryTitles.Edition(found.Release),
                Detail = Path.GetFileName(found.File),
                Value = found.File
            })
        ];

        if (images.Count == 0) { return; }
        if (images.Count > 1 && media.Overlay.Children.Count != 0) { return; }
        string? file = images is [{ } only]
            ? only.Value
            : (await QuickPick.Show(media.Overlay, images, $"Insert {entry.Name} in {fit.Name}", "Select an image"))?.Value;

        if (file is not null) { await InsertFor(fit, file, media); }
    }

    /// <summary>
    ///  Inserts an image in a drive that the media library offers.
    /// </summary>
    /// <param name="fit">The drive.</param>
    /// <param name="file">The image.</param>
    /// <param name="media">The media library.</param>
    /// <returns>When it is in, or was refused.</returns>
    internal async Task InsertFor(DriveFit fit, string file, MediaWindow media)
    {
        if (!IsThere(fit, media)) { return; }
        _window.ComeForward();
        await DropOnDrive(_session.Host, fit.Id, file);
    }

    /// <summary>
    ///  Gets the drives of the machine shown that a disk or tape can be put in.
    /// </summary>
    /// <returns>The drives.</returns>
    internal IReadOnlyList<DriveFit> DrivesToFill() =>
        [.. _session.Host.DeviceStates().Where(drive => drive.Can(MediaOperations.Insert)).Select(FitOf)];

    // The machine is another object each time it stops, so its drive is asked of the session.
    private bool IsThere(DriveFit fit, MediaWindow media)
    {
        if (_session.MediaKey == fit.Owner && Drive(_session.Host, fit.Id) is not null) { return true; }
        media.Notify($"The machine that had {fit.Name} is not shown now, or no longer has it, so nothing was inserted.", "warning");
        return false;
    }

    /// <summary>
    ///  Copies images into a folder.
    /// </summary>
    /// <param name="folder">The folder.</param>
    /// <param name="files">The images.</param>
    /// <exception cref="ArgumentException">The folder is in an archive or a read-only library.</exception>
    /// <exception cref="IOException">One cannot be copied; those before it stay.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static void CopyTo(string folder, IReadOnlyList<string> files)
    {
        MediaLibraries.RefuseNewIn(folder, "choose another folder");
        foreach (string file in files) { ImageCopy.To(folder, file); }
    }

    private async Task CheckOutInto(MachineHost host, DeviceState drive, string file)
    {
        _window.ComeForward();
        if (!await SavedForMachine(file)) { return; }
        if (!ReferenceEquals(host, _session.Host))
        {
            _window.Notify("The machine changed while you were asked, so nothing was checked out.", "warning");
            return;
        }

        // Before the copy is made, which would only be left over.
        if (WhyNotNow(drive) is { } problem)
        {
            _window.Notify($"Retrocore: {problem}.", "warning");
            return;
        }

        string? copy = null;
        Try(() => copy = _session.CheckOut([file], drive)[0]);
        if (copy is not null) { await InsertFile(host, drive, copy); }
    }

    // A release's images that are there, and why others cannot be used; or null, having said why, for none.
    private static async Task<(IReadOnlyList<string> Files, IReadOnlyList<string> Problems)?> ImagesOf(TitleEntry entry, MediaWindow media)
    {
        try
        {
            string release = entry.Startable ?? throw new ArgumentException($"{entry.Name} has several releases.");
            (IReadOnlyList<string> Files, IReadOnlyList<string> Problems) found =
                await Task.Run(() => new LibraryEditor(entry.Library).ImagesOf(release, RetrocorePlaces.Current.LocalData));

            if (found.Files.Count != 0) { return found; }
            media.Notify($"{entry.Library.Name} has none of the images of {entry.Label}. {string.Join(" ", found.Problems)}".Trim(), "info");
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            media.Notify($"The images of {entry.Name} cannot be read. {exception.Message}");
        }

        return null;
    }

    // The drives of the machine shown that take each image.
    private IEnumerable<(DeviceState Drive, string File)> DrivesFor(IReadOnlyList<string> files)
    {
        IReadOnlyList<DeviceState> drives = _session.Host.DeviceStates();
        return files.SelectMany(file => drives
            .Where(drive => drive.Can(MediaOperations.Insert)
                && InsertFormats(drive).Contains(PackedImage.KindOf(file).TrimStart('.'), StringComparer.OrdinalIgnoreCase))
            .Select(drive => (drive, file)));
    }

    // Asks over the media library, which shows one question at a time.
    private static async Task<Func<Task>?> Pick(
        IReadOnlyList<QuickPickItem<Func<Task>>> items,
        string title,
        string placeholder,
        MediaWindow media) =>
            media.Overlay.Children.Count != 0 ? null : (await QuickPick.Show(media.Overlay, items, title, placeholder))?.Value;

    private static string Names(IReadOnlyList<string> files) => files.Count <= 3
        ? string.Join(", ", files.Select(Path.GetFileName))
        : $"{files.Count:N0} images";
}
