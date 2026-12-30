// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

// What each pane of the image explorer says of its image, under its files.
internal sealed partial class MediaWindow
{
    // The image and volume that each pane's info is of, to read it once.
    private readonly Dictionary<MediaPane, (byte[] Bytes, string? Key, int? Volume)> _informed = [];

    private void UseInfo(MediaPane pane)
    {
        ImageInfo info = pane.UseInfo();
        info.IsOpen = _settings.ExplorerInfo;
        info.Failed += message => Notify(message);
        info.Folded += () =>
        {
            _settings.ExplorerInfo = info.IsOpen;
            _settings.Save();
            RefreshInfo(pane);
        };

        info.Edit.Click += async (_, _) =>
        {
            Activate(pane);
            if (InfoOf(pane) is not { } image) { return; }
            ImageFacts facts = await Task.Run(() => FactsOf(image));
            if (facts.Entry is { } entry)
            {
                await EditDetails(entry);
                _informed.Clear();
                PaintTools();
            }
            else if (facts.File is { } path)
            {
                AddAsked?.Invoke(this, (facts.Library?.Root, [path]));
            }
        };
    }

    // Shows what is known of the image in a pane, when that is open and is of another image or volume than before.
    private async void RefreshInfo(MediaPane pane)
    {
        if (pane.Info is not { } info) { return; }
        MediaImage? image = InfoOf(pane);
        info.IsVisible = image is not null;
        if (image is null || !info.IsOpen)
        {
            _informed.Remove(pane);
            return;
        }

        int? number = ((pane.Location as SearchLocation)?.Within ?? pane.Location as ImageLocation)?.Number;
        (byte[] Bytes, string? Key, int? Volume) now = (image.Bytes, image.Key, number);
        if (_informed.TryGetValue(pane, out (byte[] Bytes, string? Key, int? Volume) shown)
            && ReferenceEquals(shown.Bytes, now.Bytes)
            && shown.Key == now.Key
            && shown.Volume == now.Volume)
        {
            return;
        }

        _informed[pane] = now;
        IReadOnlyList<InfoRow> disk = [];
        ImageFacts facts = ImageFacts.None;
        try
        {
            disk = await Task.Run(() => ImageFacts.DiskRows(image, number, path => Go(pane, image, path), () => _ = RenameVolume(pane)));
            facts = await Task.Run(() => FactsOf(image));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Notify(exception.Message);
        }

        // Another image can be there by now.
        if (!_informed.TryGetValue(pane, out shown) || !ReferenceEquals(shown.Bytes, now.Bytes)) { return; }
        info.Show(disk, facts.Rows(FileOf(image), holds: null, isNamed: true), facts);
    }

    private ImageFacts FactsOf(MediaImage image) =>
        FileOf(image) is { } file ? ImageFacts.Of(file, _session.Host.OriginalOf) : ImageFacts.None;

    // The file that an image is in, a drive's disk's too, or null.
    private static string? FileOf(MediaImage image) =>
        (image.Path ?? image.Drive?.Label) is { } file && Path.IsPathFullyQualified(file) ? file : null;

    private void Go(MediaPane pane, MediaImage image, string path)
    {
        Activate(pane);
        if (InfoOf(pane)?.Key != image.Key) { return; }
        if (pane.Rows.Any(item => item.File?.Path == path)) { pane.SelectFile(path); }
        else if (pane.Location is SearchLocation { Within: { } within }) { pane.Go(within, path); }
    }

    // Asks for the name or the number of the volume in a pane, and gives it that.
    private async Task RenameVolume(MediaPane pane)
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        ImageLocation? on = (pane.Location as SearchLocation)?.Within ?? pane.Location as ImageLocation;
        if (on?.Volume is not IRenamableVolume volume) { return; }
        Activate(pane);
        string? name = await InputBox.Show(
            _overlay,
            "Change the Volume",
            volume.VolumeNames,
            volume.Name,
            text => volume.TakesVolumeName(text) ? null : volume.VolumeNames);

        if (name is null || name == volume.Name) { return; }
        await Change(on, $"Change the Volume to {name}", Rename);

        void Rename(VolumeEditor editor) => editor.Change(Renamed);

        byte[] Renamed(IEditableVolume now) => now is IRenamableVolume named
            ? named.RenameVolume(name)
            : throw new NotSupportedException($"A {now.FileSystem} volume's name can't be changed.");
    }

    // Has the disk's system run the selected program first.
    private async Task SetStartup()
    {
        if (OnImage("A program is run at startup only") is not { } on || _active.Selected is not [{ File: { } file }])
        {
            return;
        }

        await Change(on, $"Run {file.Name} at Startup", Start);

        void Start(VolumeEditor editor) => editor.Change(Started);

        byte[] Started(IEditableVolume volume) => volume is IStartupVolume disk
            ? disk.SetStartup(file.Path)
            : throw new NotSupportedException($"A {volume.FileSystem} disk names no program to run at startup.");
    }

    // Whether the selected file is a program that its disk could run at startup and doesn't.
    private static bool CanSetStartup(ImageLocation on, MediaFile file) =>
        on.Volume is IStartupVolume disk && disk.CanStart(file.Path) && disk.Startup().File != file.Path;
}
