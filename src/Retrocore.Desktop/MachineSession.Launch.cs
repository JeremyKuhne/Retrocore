// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

// The machine of a game started from a launcher, which goes back to it each time with what was saved on its disks.
internal sealed partial class MachineSession
{
    // The place in its list of the game's disk last in the drive.
    private int _disk;

    /// <summary>
    ///  Gets the machines of games started from a launcher.
    /// </summary>
    internal LaunchedMachines Launched { get; }

    /// <summary>
    ///  Gets whether a launcher's game was to start here and no machine is shown yet, only the one that stands in.
    /// </summary>
    internal bool AwaitsGame => _machines?.IsForLauncher == true && MachineFile is null;

    /// <summary>
    ///  Gets the image that the shown machine's file starts it with, a launched game's own copy, or null when it has none
    ///  or that is gone.
    /// </summary>
    internal string? LaunchedImage => MachineFile is { } path
        && Path.GetDirectoryName(path) is { } folder
        && Hosting.MachineFile.Read(path).Run?.Path is { } run
        && Path.GetFullPath(MediaReferences.Separated(run), folder) is var image
        && File.Exists(image) ? image : null;

    /// <summary>
    ///  Shows a launched game's machine, off and ready to start. It has its own copies of the game's images, so nothing
    ///  it saves reaches the originals, what a crash left is recovered, and the game's first disks are back in the drives.
    /// </summary>
    /// <param name="machineFile">The machine file.</param>
    /// <returns>What there is to say of it.</returns>
    /// <exception cref="ArgumentException">The file cannot be opened.</exception>
    /// <exception cref="InvalidOperationException">
    ///  Another window has the machine, or its file cannot be written.
    /// </exception>
    /// <exception cref="IOException">An image cannot be copied.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal IReadOnlyList<string> ShowLaunched(string machineFile)
    {
        if (RecoveryJournal.InUse(Hosting.MachineFile.Read(machineFile).Id))
        {
            throw new InvalidOperationException(OpenElsewhere(Hosting.MachineFile.Read(machineFile).Name));
        }

        Show(machineFile);
        _disk = 0;
        try
        {
            return Ready();
        }
        catch (Exception exception) when (Expected(exception))
        {
            StandIn();
            throw;
        }
    }

    private static string OpenElsewhere(string? name) => $"{name ?? "It"} is already open in another Retrocore window.";

    private List<string> Ready()
    {
        if (!Host.HasJournal) { throw new InvalidOperationException(OpenElsewhere(Name)); }
        List<string> notes = [];
        if (Crashed is not null)
        {
            ResolveCrash(recover: true);
            notes.Add($"{Name} did not stop cleanly last time. The changes to its disks were recovered.");
        }

        if (MachineFile is not { } path || Path.GetDirectoryName(path) is not { } folder) { return notes; }
        if (Hosting.MachineFile.Read(path).Launched?.Media is not { } first)
        {
            // The first time: the machine still has the game's own images, but for one gone since it was made.
            if (Missing() is [{ } gone, ..])
            {
                throw new IOException($"{Path.GetFileName(gone.Path)} is no longer where it was.");
            }

            if (OutsideMedia().Count != 0 && BringMedia() is { Count: > 0 } left)
            {
                throw new IOException($"{Path.GetFileName(left[0])} could not be copied.");
            }

            Dictionary<string, string> media = [];
            foreach (DeviceState device in Host.DeviceStates())
            {
                if (device.Media is { } medium && Own(folder, medium.Label) is { } inside)
                {
                    media[device.Id] = inside;
                }
            }

            IReadOnlyList<string>? disks = CopyDisks(folder, media, Hosting.MachineFile.Read(path).Launched?.Disks);
            LaunchedMachines.Change(path, game => game with { Media = media, Disks = disks });
            return notes;
        }

        // What a crash or a failed save left is on the copies before they are read again.
        IReadOnlyList<string> written = SaveLaunched();
        foreach ((string id, string inside) in first)
        {
            string image = Path.Join(folder, MediaReferences.Separated(inside));
            if (Host.DeviceStates().FirstOrDefault(device => device.Id == id) is not { } drive
                || (SameFile(drive.Media?.Label, image) && !written.Any(path => SameFile(path, image))))
            {
                continue;
            }

            // Another disk, from the last time, or this one as it was before what it had when ejected was saved. One with changes that are only in the journal stays.
            if (Device(id, "insert", new JsonObject { ["path"] = image })?["outcome"]?.GetValue<string>() == "changed")
            {
                notes.Add($"{Path.GetFileName(drive.Media?.Label)} has changes that aren't saved, so it stays in {drive.Info.Name}.");
            }
        }

        NoteDisk();
        return notes;
    }

    // Copies a game's disks but the first, which its drive has a copy of already, beside that copy. The paths of all in
    // the machine's folder; null when it has no more, or starts with something that isn't in a drive.
    private List<string>? CopyDisks(string folder, Dictionary<string, string> media, IReadOnlyList<string>? disks)
    {
        if (disks is not { Count: > 1 }
            || LaunchedImage is not { } image
            || Own(folder, image) is not { } first
            || !media.ContainsValue(first))
        {
            return null;
        }

        List<ImageCopy> copies = [];
        try
        {
            foreach (string disk in disks.Skip(1))
            {
                copies.Add(ImageCopy.To(Path.GetDirectoryName(image) ?? folder, disk));
            }
        }
        catch (Exception exception) when (Expected(exception))
        {
            // The next start copies them again.
            foreach (ImageCopy copy in copies) { copy.Delete(); }
            throw;
        }

        return [first, .. copies.Select(copy => Own(folder, copy.Path) ?? copy.Path)];
    }

    /// <summary>
    ///  Puts the next disk of a launched game on several in the drive that the game started from, after the last the
    ///  first. The one in the drive is saved to the machine's own copy before, when it changed.
    /// </summary>
    /// <returns>What there is to say of it, or null for a game that has no more disks.</returns>
    /// <exception cref="ArgumentException">The drive does not take the disk.</exception>
    /// <exception cref="InvalidDataException">The disk cannot be read.</exception>
    /// <exception cref="InvalidOperationException">
    ///  A disk's changes could not be saved, so the one in the drive stays.
    /// </exception>
    /// <exception cref="IOException">The disk cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal string? NextDisk()
    {
        if (GameDisks() is not (var id, var images)) { return null; }
        SaveLaunched();
        if (Host.DeviceStates().FirstOrDefault(device => device.Id == id) is not { } drive)
        {
            throw new InvalidOperationException("The drive that the game started from isn't there.");
        }

        // An empty drive, or one with a disk that isn't the game's, goes on from the last one put in.
        int now = Array.FindIndex(images, image => SameFile(drive.Media?.Label, image));
        int next = ((now < 0 ? _disk : now) + 1) % images.Length;
        string name = Path.GetFileName(images[next]);
        if (Host.UnsavedEjected().Any(ejected => SameFile(ejected.Label, images[next])))
        {
            throw new InvalidOperationException($"{name} has changes that could not be saved.");
        }

        JsonObject insert = [];
        insert["path"] = images[next];
        if (Device(id, "insert", insert)?["outcome"]?.GetValue<string>() == "changed")
        {
            string inside = Path.GetFileName(drive.Media?.Label) ?? "The disk";
            throw new InvalidOperationException($"{inside} has changes that aren't saved, so it stays in {drive.Info.Name}.");
        }

        return $"Disk {next + 1} of {images.Length}: {name}";
    }

    // The drive that a launched game on several disks starts from, and its disks' paths in order, or null for another game.
    private (string Drive, string[] Images)? GameDisks()
    {
        if (_machines?.IsForLauncher != true
            || MachineFile is not { } path
            || Path.GetDirectoryName(path) is not { } folder
            || Hosting.MachineFile.Read(path).Launched is not { Disks: { Count: > 1 } disks, Media: { } media }
            || media.FirstOrDefault(each => each.Value == disks[0]).Key is not { } drive)
        {
            return null;
        }

        return (drive, [.. disks.Select(disk => Path.Join(folder, MediaReferences.Separated(disk)))]);
    }

    // Remembers which of a game's disks is in its drive, for the one after it once the machine has ejected it.
    private void NoteDisk()
    {
        try
        {
            if (GameDisks() is not (var id, var images)) { return; }
            string? label = Host.DeviceStates().FirstOrDefault(device => device.Id == id)?.Media?.Label;
            int now = Array.FindIndex(images, image => SameFile(label, image));
            if (now >= 0) { _disk = now; }
        }
        catch (Exception exception) when (Expected(exception))
        {
            // The key reads the file itself, and says what is wrong with it.
        }
    }

    // Shows the machine that stands in again, kept nowhere, in place of one that is not ready to start.
    private void StandIn()
    {
        _start = null;
        Replace(file: null, MachineCatalog.Configuration(MachineCatalog.Machines[0]), saved: null, another: true);
        _recoveryId = null;
        Crashed = null;
    }

    /// <summary>
    ///  Saves a launched game's changed disks and tapes to the machine's own copies, as its window closes, those it ejected
    ///  too. What a copy cannot hold, or cannot be written now, stays in the recovery journal, which puts it back the next
    ///  time.
    /// </summary>
    /// <returns>The copies written from disks that were ejected, which a drive may have as they were before.</returns>
    internal IReadOnlyList<string> SaveLaunched()
    {
        if (MachineFile is not { } path || !Launched.Has(path) || Path.GetDirectoryName(path) is not { } folder)
        {
            return [];
        }

        foreach (DeviceState device in Host.DeviceStates())
        {
            if (device.Kind == DeviceKind.Cartridge
                || device.Media is not { Changed: true } medium
                || device.Generation is not { } generation
                || Own(folder, medium.Label) is null)
            {
                continue;
            }

            try
            {
                Device(device.Id, "save", new JsonObject { ["generation"] = generation });
            }
            catch (Exception exception) when (Expected(exception))
            {
                // The journal has it.
            }
        }

        // The disks the machine ejected, which the host keeps while they have changes.
        List<string> written = [];
        foreach ((DeviceState drive, string ejected, string label) in Host.UnsavedEjected())
        {
            if (Own(folder, label) is null) { continue; }
            try
            {
                Device(drive.Id, "save", new JsonObject { ["ejected"] = ejected });
                written.Add(label);
            }
            catch (Exception exception) when (Expected(exception))
            {
                // Likewise.
            }
        }

        return written;
    }

    // An image's path in a machine's folder, or null for one elsewhere.
    private static string? Own(string folder, string? image) =>
        image is not null && Path.IsPathFullyQualified(image) ? MediaLibrary.Inside(folder, image) : null;
}
