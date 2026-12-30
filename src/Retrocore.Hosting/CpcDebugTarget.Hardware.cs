// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Cpc;

namespace Retrocore.Hosting;

internal sealed partial class CpcDebugTarget
{
    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        CpcBus bus = _machine.Bus;
        bool hasDisks = bus.Drives.Count > 0;
        return
        [
            new(
                "model",
                ModelName,
                "Z80A at 4 MHz",
                _machine.Model switch
                {
                    CpcModel.Cpc464 => "Amstrad's CPC 464 (1984), with a cassette recorder in its case.",
                    CpcModel.Cpc664 => "Amstrad's CPC 664 (1985), with a disk drive in its case.",
                    _ => "Amstrad's CPC 6128 (1985), with a disk drive in its case and 128 KB."
                }),
            new(
                "rom",
                "ROM",
                $"Firmware and Locomotive BASIC {(_machine.Model == CpcModel.Cpc464 ? "1.0" : "1.1")} (32K)"
                    + (hasDisks ? ", AMSDOS (16K)" : ""),
                $"MAME's {SetName(_machine.Model)} set from romDirectory, {RomVariable} or the cache's {RomFolder} folder."),
            new(
                "memory",
                "Memory",
                _machine.Model == CpcModel.Cpc6128 ? $"128 KB of RAM, in arrangement {bus.Arrangement}" : "64 KB of RAM",
                _machine.Model == CpcModel.Cpc6128
                    ? "Eight blocks of 16 KB, four of them at a time in one of eight arrangements, which the gate array's port "
                        + "$7Fxx chooses."
                    : "The ROMs are over the first and last 16 KB, for reading only. The Z80 waits for the gate array."),
            .. hasDisks ? [DisksRow()] : (IEnumerable<HardwareRow>)[],
            new(
                "cassette",
                "Cassette",
                Path.GetFileName(bus.CassetteDrive.Media?.Label) ?? "empty",
                (!hasDisks ? "" : "|TAPE turns BASIC's commands from the disks to it. ")
                    + "A .cdt or .tzx tape or a .wav recording, which RUN\" loads and starts.",
                [bus.CassetteDrive.Id]),
            new(
                "video",
                "Video",
                "Gate array and HD6845S",
                "Mode 0 has 160 dots across in 16 colors, mode 1 320 in 4 and mode 2 640 in 2, of 27. The gate array's "
                    + "interrupt is the Z80's INT."),
            new(
                "sound",
                "Sound",
                SoundMode == "off" ? "off" : "AY-3-8912, in stereo",
                "The launch's sound option: speaker or off."),
            new(
                "joysticks",
                "Joysticks",
                $"{_joysticks.ControllersText}; joystick 1 {Held(0)}, joystick 2 {Held(1)}",
                "The first game controller is joystick 1 and a second joystick 2, unless the controllers option is false."),
            LaunchPrinter.Row(
                bus.PrinterPort,
                "the printer port",
                "Printing waits until Record names a file, which gets it as it is.")
        ];
    }

    private HardwareRow DisksRow() => new(
        "disks",
        "Disks",
        string.Join(
            ", ",
            _machine.Bus.Drives.Select(drive => $"{drive.Info.ShortName}: {Path.GetFileName(drive.Media?.Label) ?? "empty"}")),
        "The launch's disks: .dsk, .ipf, IMD, DMK, HFE or flux images of 3-inch disks. CAT lists the disk in drive A, |CPM starts "
            + "one with CP/M, and drive B is the external one.",
        [.. _machine.Bus.Drives.Select(drive => drive.Id)]);

    private string Held(int number)
    {
        CpcJoystick held = _machine.Bus.Keyboard.Joystick(number);
        return held == CpcJoystick.None ? "centered" : held.ToString().ToLowerInvariant();
    }
}
