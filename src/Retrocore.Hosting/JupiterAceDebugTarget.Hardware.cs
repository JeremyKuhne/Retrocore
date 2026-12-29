// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

internal sealed partial class JupiterAceDebugTarget
{
    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        int pack = _machine.Bus.RamPack.Length / 1024;
        return
        [
            new("model", ModelName, "Z80A at 3.25 MHz", "Jupiter Cantab's Jupiter Ace (1982), for 50 Hz television."),
            new(
                "rom",
                "ROM",
                "FORTH (8K)",
                $"MAME's {RomSet} set from romDirectory, {RomVariable} or the cache's {RomFolder} folder, or the SDK's build of it."),
            new(
                "memory",
                "Memory",
                pack == 0 ? "3 KB of RAM" : $"{InternalRam + pack} KB of RAM, {pack} of them in a RAM pack",
                "The launch's ramKilobytes option. The screen and the characters' shapes have 1 KB each, and FORTH the rest, from $3C00."),
            new(
                "cassette",
                "Cassette",
                Path.GetFileName(_machine.Bus.CassetteDrive.Media?.Label) ?? "empty",
                "A .tap or .tzx tape or a .wav recording. LOAD and a file's name start it.",
                [_machine.Bus.CassetteDrive.Id]),
            new(
                "snapshot",
                "Snapshot",
                _snapshot is null ? "none" : Path.GetFileName(_snapshot),
                "The launch's executable option: an .ace file that the machine goes on from."),
            new(
                "sound",
                "Sound",
                SoundMode == "off" ? "off" : "Loudspeaker",
                "The launch's sound option: speaker or off."),
            new(
                "video",
                "Video",
                "32 by 24 characters",
                "White on black at 50 Hz, with 128 shapes that a program can change.")
        ];
    }
}
