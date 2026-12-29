// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

// The machine of a game started from a launcher, which goes back to it each time with what was saved on its disks.
internal sealed partial class MachineSession
{
    /// <summary>
    ///  Gets the machines of games started from a launcher.
    /// </summary>
    internal LaunchedMachines Launched { get; }

    /// <summary>
    ///  Gets whether a launcher's game was to start here and no machine is shown yet, only the one that stands in.
    /// </summary>
    internal bool AwaitsGame => _machines?.IsForLauncher == true && MachineFile is null;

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
        Show(machineFile);
        if (!Host.HasJournal)
        {
            throw new InvalidOperationException($"{Name} is already open in another Retrocore window.");
        }

        List<string> notes = [];
        if (Crashed is not null)
        {
            ResolveCrash(recover: true);
            notes.Add($"{Name} did not stop cleanly last time. The changes to its disks were recovered.");
        }

        if (OutsideMedia().Count != 0 && BringMedia() is { Count: > 0 } left)
        {
            throw new IOException($"{Path.GetFileName(left[0])} could not be copied.");
        }

        if (MachineFile is not { } path || Path.GetDirectoryName(path) is not { } folder) { return notes; }
        if (Hosting.MachineFile.Read(path).Launched?.Media is not { } first)
        {
            Dictionary<string, string> media = [];
            foreach (DeviceState device in Host.DeviceStates())
            {
                if (device.Media is { } medium && Own(folder, medium.Label) is { } inside)
                {
                    media[device.Id] = inside;
                }
            }

            LaunchedMachines.Change(path, game => game with { Media = media });
            return notes;
        }

        foreach ((string id, string inside) in first)
        {
            string image = Path.Join(folder, MediaReferences.Separated(inside));
            if (Host.DeviceStates().FirstOrDefault(device => device.Id == id) is not { } drive
                || SameFile(drive.Media?.Label, image))
            {
                continue;
            }

            // Another of the game's disks, from the last time. One changed that could not be saved stays, as its changes
            // are only in the journal.
            if (Device(id, "insert", new JsonObject { ["path"] = image })?["outcome"]?.GetValue<string>() == "changed")
            {
                notes.Add($"{Path.GetFileName(drive.Media?.Label)} has changes that could not be saved, so it stays in {drive.Info.Name}.");
            }
        }

        return notes;
    }

    /// <summary>
    ///  Saves a launched game's changed disks and tapes to the machine's own copies, as its window closes. What a copy
    ///  cannot hold, or cannot be written now, stays in the recovery journal, which puts it back the next time.
    /// </summary>
    internal void SaveLaunched()
    {
        if (MachineFile is not { } path || !Launched.Has(path) || Path.GetDirectoryName(path) is not { } folder)
        {
            return;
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
    }

    // An image's path in a machine's folder, or null for one elsewhere.
    private static string? Own(string folder, string? image) =>
        image is not null && Path.IsPathFullyQualified(image) ? MediaLibrary.Inside(folder, image) : null;
}
