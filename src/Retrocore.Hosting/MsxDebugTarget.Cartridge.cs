// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class MsxDebugTarget
{
    private readonly LaunchCartridge _launchCartridge;
    private readonly LaunchCartridge? _secondLaunchCartridge;

    /// <summary>
    ///  Gets the file the launch's cartridge keeps its RAM in between sessions, or null when the launch named none.
    /// </summary>
    internal string? CartridgeRamPath => _launchCartridge.RamPath;

    /// <summary>
    ///  Gets the file the launch's second cartridge keeps its RAM in, or null when the launch named none.
    /// </summary>
    internal string? SecondCartridgeRamPath => _secondLaunchCartridge?.RamPath;

    /// <inheritdoc/>
    public string RecordingName => IsNms ? "A cartridge's or the clock's memory file" : "The cartridge RAM file";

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
                SaveClockMemory(onlyChanged);
            }
        }
    }

    private void SaveClockMemory(bool onlyChanged)
    {
        if (_clockMemory is { } file && _machine.Bus.Clock is { } clock) { file.Save(clock.Memory, onlyChanged); }
    }

    private void InsertLaunchCartridges(JsonObject args)
    {
        MsxBus bus = _machine.Bus;
        if (_launchCartridge.Mount(args) is { } mount) { bus.MountCartridgeAtLaunch(mount); }
        if (_secondLaunchCartridge is { } second)
        {
            if (second.Mount(args) is { } secondMount) { bus.MountSecondCartridgeAtLaunch(secondMount); }
        }
        else if (args.String("cartridge2") is not null || args.String("cartridge2Ram") is not null)
        {
            throw new ArgumentException($"The {ModelName} has one cartridge slot: cartridge2 is for model {NmsSetName}.");
        }
    }

    // The slot's own launch cartridge, to say which file has the RAM of the one in it.
    private LaunchCartridge LaunchCartridgeOf(ICartridgeSlot<MsxCartridge> slot) =>
        _secondLaunchCartridge is { } second && ReferenceEquals(slot, second.Slot) ? second : _launchCartridge;
}
