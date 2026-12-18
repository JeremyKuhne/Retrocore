// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  The direct cartridge slot or the four Multi-Pak slots, kept by physical id across mounts.
/// </summary>
internal sealed class CocoCartridgeSlots
{
    private readonly CocoBus _bus;
    private readonly CocoCartridgeSlot _direct;
    private readonly CocoCartridgeSlot[] _multiPak;
    private readonly IDevice[] _directDevices;
    private readonly IDevice[] _multiPakDevices;

    /// <summary>
    ///  Creates the slots for a bus.
    /// </summary>
    /// <param name="bus">The bus with the port.</param>
    internal CocoCartridgeSlots(CocoBus bus)
    {
        _bus = bus;
        _direct = new(bus, 0);
        _multiPak = [new(bus, 1), new(bus, 2), new(bus, 3), new(bus, 4)];
        _directDevices = [_direct];
        _multiPakDevices = [.. _multiPak];
    }

    /// <summary>
    ///  Gets the slots currently installed: the direct slot, or the Multi-Pak's four.
    /// </summary>
    internal IReadOnlyList<IDevice> Devices
    {
        get
        {
            if (_bus.MultiPak is null)
            {
                _direct.Sync();
                return _directDevices;
            }

            foreach (CocoCartridgeSlot slot in _multiPak) { slot.Sync(); }
            return _multiPakDevices;
        }
    }

    /// <summary>
    ///  Describes a launch's ROM pack in its physical slot without marking a runtime reset.
    /// </summary>
    /// <param name="slot">The direct slot (0), or a Multi-Pak slot (1 to 4).</param>
    /// <param name="mount">The cartridge and its source.</param>
    internal void MountAtLaunch(int slot, CartridgeMount<CocoCartridge> mount)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(slot);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(slot, CocoMultiPak.SlotCount);
        (slot == 0 ? _direct : _multiPak[slot - 1]).MountAtLaunch(mount);
    }

    /// <summary>
    ///  Acknowledges the machine's reset for each slot that had a pending change.
    /// </summary>
    internal void AcknowledgeReset()
    {
        _direct.AcknowledgeReset();
        foreach (CocoCartridgeSlot slot in _multiPak) { slot.AcknowledgeReset(); }
    }
}
