// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class MsxDebugTarget
{
    // The options that each name a file for memory with a battery.
    private static readonly string[] s_memoryFiles = ["cartridgeRam", "cartridge2Ram", "batteryRam"];

    private readonly LaunchCartridge _launchCartridge;
    private readonly LaunchCartridge? _secondLaunchCartridge;

    /// <summary>
    ///  Gets the file the launch's cartridge keeps its RAM in between sessions, or null when the launch named none.
    /// </summary>
    internal string? CartridgeRamPath => _launchCartridge.RamPath;

    /// <inheritdoc/>
    public string RecordingName => IsMsx2 ? "A cartridge's or the battery's memory file" : "The cartridge RAM file";

    /// <inheritdoc/>
    public void SaveRecordings() => SaveFiles(onlyChanged: false);

    /// <inheritdoc/>
    public void CheckpointRecordings() => SaveFiles(onlyChanged: true);

    // A file that can't be written doesn't keep the others from being.
    private void SaveFiles(bool onlyChanged)
    {
        try
        {
            _launchCartridge.SaveRam(onlyChanged);
        }
        finally
        {
            try
            {
                _secondLaunchCartridge?.SaveRam(onlyChanged);
            }
            finally
            {
                SaveBatteryMemory(onlyChanged);
            }
        }
    }

    private void SaveBatteryMemory(bool onlyChanged)
    {
        if (_batteryMemory is { } file && _machine.Bus.Clock is { } clock)
        {
            file.Save(BatteryMemory(clock), onlyChanged);
        }
    }

    private void InsertLaunchCartridges(JsonObject args)
    {
        MsxBus bus = _machine.Bus;
        if (_launchCartridge.Mount(args) is { } mount) { bus.MountCartridgeAtLaunch(mount); }
        if (_secondLaunchCartridge is { } second)
        {
            if (second.Mount(args) is { } secondMount) { bus.MountSecondCartridgeAtLaunch(secondMount); }
        }
        else if (args.String("cartridge2") is not null
            || args.String("cartridge2Board") is not null
            || args.String("cartridge2Ram") is not null)
        {
            if (bus.Model == MsxModel.Cx5m)
            {
                throw new ArgumentException(
                    $"The {ModelName}'s disk interface is in its second cartridge slot: leave out cartridge2, or the disks and "
                        + "diskController.");
            }

            throw new ArgumentException(
                $"The {ModelName} has one cartridge slot: cartridge2 is for models {Cx5mModel}, "
                    + $"{NmsSetName}, {WxSetName} and {StSetName}.");
        }
    }

    // Each file is written whole, so two in one would lose the first.
    private static void RequireOwnFiles(JsonObject args)
    {
        foreach (string option in s_memoryFiles) { MediaLibraries.MemoryFile(args, option); }
        string[] options = [.. s_memoryFiles.Where(option => args.FullPath(option) is not null)];
        for (int index = 1; index < options.Length; index++)
        {
            string path = args.FullPath(options[index]) ?? "";
            string? same = options[..index]
                .FirstOrDefault(option => string.Equals(args.FullPath(option), path, LaunchMedia.PathComparison));

            if (same is not null)
            {
                throw new ArgumentException($"{same} and {options[index]} need a file each, not {path} for both.");
            }
        }
    }

    // The slot's own launch cartridge, to say which file has the RAM of the one in it.
    private LaunchCartridge LaunchCartridgeOf(ICartridgeSlot<MsxCartridge> slot) =>
        _secondLaunchCartridge is { } second && ReferenceEquals(slot, second.Slot) ? second : _launchCartridge;
}
