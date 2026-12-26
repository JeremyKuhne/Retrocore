// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  One of the PCjr's two cartridge slots, whose contacts reset the machine as a cartridge goes in or comes out.
/// </summary>
/// <param name="id">The device's identifier.</param>
/// <param name="name">The device's name.</param>
/// <param name="changed">Puts a cartridge, or null for none, on the bus and resets the machine.</param>
internal sealed class PcjrCartridgeSlot(string id, string name, Action<PcjrCartridge?> changed)
    : CartridgeSlot<PcjrCartridge>(
        id,
        new DeviceInfo
        {
            Name = name,
            Description = "A ROM cartridge of up to 64K.",
            Controller = "Cartridge slot",
            Formats = ["rom", "bin"]
        },
        CartridgeSlotCapabilities.Insert | CartridgeSlotCapabilities.Eject | CartridgeSlotCapabilities.ResetsMachine)
{
    /// <inheritdoc/>
    protected override void OnChanged(PcjrCartridge? cartridge) => changed(cartridge);
}
