// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Zx81;

namespace Retrocore.Hosting;

internal sealed partial class Zx81DebugTarget
{
    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        int ram = _machine.Bus.Ram.Length / 1024;
        bool hasPack = ram != Zx81Machine.InternalRam(_machine.Model);
        bool is60Hertz = _machine.Bus.Is60Hertz;
        return
        [
            new(
                "model",
                ModelName,
                "Z80A at 3.25 MHz",
                _machine.Model switch
                {
                    Zx81Model.Zx80 => "Sinclair's ZX80 (1980), for 50 Hz television.",
                    Zx81Model.Ts1000 => "Timex's ZX81 (1982), for 60 Hz television.",
                    Zx81Model.Ts1500 => "Timex's TS1000 with 16 KB (1983), for 60 Hz television.",
                    _ => "Sinclair's ZX81 (1981), for 50 Hz television."
                }),
            new(
                "rom",
                "ROM",
                HasZx80Rom ? "ZX80 BASIC (4K)" : "ZX81 BASIC (8K)",
                $"MAME's {RomFiles(_machine.Model).Set} set from romDirectory, {RomVariable} or the cache's {RomFolder} folder"
                    + (Zx81SdkModules.Version(_machine.Model) is null ? "." : ", or the SDK's build of it.")),
            new(
                "memory",
                "Memory",
                hasPack ? $"{ram} KB of RAM, in a RAM pack" : $"{ram} KB of RAM",
                "The launch's ramKilobytes option. It is at $4000, and again at $C000, where the Z80 runs the text to make "
                    + "the picture."),
            new(
                "cassette",
                "Cassette",
                Path.GetFileName(_machine.Bus.CassetteDrive.Media?.Label) ?? "empty",
                (HasZx80Rom ? "A .tzx tape, a .o program or a .wav recording. LOAD" : "A .tzx tape, a .p or .p81 program or a .wav recording. LOAD \"\"")
                    + " loads the next program, and the tape runs while it listens.",
                [_machine.Bus.CassetteDrive.Id]),
            new(
                "program",
                "Program",
                _program is null ? "none" : Path.GetFileName(_program),
                "The launch's executable option: a .p, .p81 or .o file that the machine starts with."),
            new(
                "video",
                "Video",
                _machine.Model == Zx81Model.Zx80 ? "Z80 and logic chips" : "Z80 and ULA",
                $"32 by 24 characters, black on white, at {(is60Hertz ? 60 : 50)} Hz. "
                    + (HasZx80Rom
                        ? "The Z80 makes the picture itself, so there is none while a program runs."
                        : "The Z80 makes the picture itself, so there is none in FAST while a program runs."))
        ];
    }
}
