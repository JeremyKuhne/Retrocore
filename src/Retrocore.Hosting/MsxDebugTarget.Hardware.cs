// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;

namespace Retrocore.Hosting;

internal sealed partial class MsxDebugTarget
{
    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        IsNms
            ? new("model", ModelName, "Z80A at 3.58 MHz", "Philips's NMS 8250 (1986), a PAL MSX2.")
            : new("model", ModelName, "Z80A at 3.58 MHz", "Spectravideo's SVI-728 (1984), an MSX."),
        RomRow(),
        IsNms
            ? new(
                "memory",
                "Memory",
                "128 KB of RAM, 128 KB of video RAM",
                "Slot 3-2, eight 16K segments; BASIC uses the two at $8000 and $C000. Each page shows segment "
                    + $"{SegmentsText()}.")
            : new("memory", "Memory", "64 KB of RAM, 16 KB of video RAM", "Slot 1; BASIC uses the half from $8000."),
        .. CartridgeRows(_launchCartridge, "cartridge", IsNms ? " 1" : "", IsNms ? 1 : 2),
        .. _secondLaunchCartridge is { } second ? CartridgeRows(second, "cartridge2", " 2", 2) : [],
        new(
            "disks",
            "Disks",
            DisksText(),
            IsNms
                ? "The disk interface in slot 3-3, from the launch's disks (.dsk, IMD, DMK, HFE or flux captures). The machine "
                    + "starts the MSX-DOS disk in drive A, or else Disk BASIC."
                : "The disk interface at $4000 of slot 3, from the launch's diskController option or its disks (.dsk, IMD, "
                    + "DMK, HFE or flux captures), with MAME's fscf351 ROM in romDirectory or its fscf351 folder. The "
                    + "machine starts the MSX-DOS disk in drive A, or else Disk BASIC.",
            [.. _machine.Bus.DiskInterface?.Drives.Select(drive => drive.Id) ?? []]),
        new(
            "cassette",
            "Cassette",
            Path.GetFileName(_machine.Bus.CassetteDrive.Media?.Label) ?? "empty",
            "A .cas tape or a .wav recording. BASIC loads a program with CLOAD, RUN\"CAS:\" or BLOAD\"CAS:\",R.",
            [_machine.Bus.CassetteDrive.Id]),
        LaunchPrinter.Row(_machine.Bus.PrinterPort, "the printer port"),
        new("video", "Video", IsNms ? "V9938" : IsPal ? "TMS9929A" : "TMS9918A", "Its interrupt is the Z80's INT."),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : "AY-3-8910",
            "Three tones and noise, the key click and a cartridge's SCC; the launch's sound option: speaker or off."),
        .. ClockRows(),
        new(
            "joysticks",
            "Joysticks",
            JoysticksText(),
            "The first game controller is joystick 1 and the second joystick 2, unless the launch's controllers "
                + "option is false. The display's keys can move them too.")
    ];

    private HardwareRow RomRow() => IsNms
        ? new(
            "rom",
            "ROM",
            "BIOS and MSX BASIC 2.1 (48K)",
            "MAME's nms8250 set from romDirectory, RETROCORE_MSX_ROMS or the cache's msx-roms/extract folder. 32K in "
                + "slot 0 and 16K in slot 3-0.")
        : new(
            "rom",
            "ROM",
            "BIOS and MSX BASIC 1.0 (32K)" + (SdkRoms ? ", from the SDK's source" : ""),
            SdkRoms
                ? "Built from the SDK's Msx.asm. Slot 0."
                : "MAME's dump from romDirectory, RETROCORE_MSX_ROMS or the cache's msx-roms/extract folder. Slot 0.");

    private IEnumerable<HardwareRow> ClockRows() => _machine.Bus.Clock is null
        ? []
        :
        [
            new(
                "batteryRam",
                "Clock's memory file",
                _clockMemory?.Path ?? "none",
                "The launch's batteryRam option: the file that keeps the RP5C01 clock's memory between sessions, as its "
                    + "battery does: what BASIC's SET SCREEN, SET TITLE and the like store.")
        ];

    // The RAM's segment at $0000, $4000, $8000 and $C000.
    private string SegmentsText() => string.Join(
        ", ",
        Enumerable.Range(0, 4).Select(page => _machine.Bus.RamIndex((ushort)(page << 14)) >> 14));

    private static IEnumerable<HardwareRow> CartridgeRows(LaunchCartridge launch, string option, string which, int number) =>
    [
        new(
            option,
            $"Cartridge{which}",
            CartridgeText(launch.Slot),
            $"A ROM cartridge in slot {number}, which the BIOS starts at the next reset; its board, as its program tells it "
                + $"or the launch's {option}Board names it, and the bank in each 8K from $4000.",
            [launch.Slot.Id]),
        new(
            $"{option}Ram",
            $"Cartridge{which} RAM file",
            launch.RamPath ?? "none",
            $"The launch's {option}Ram option: the file that keeps the cartridge's RAM between sessions, as its battery "
                + "does; saved as the session ends, at checkpoints, and as the cartridge comes out.")
    ];

    private static string CartridgeText(ICartridgeSlot<MsxCartridge> slot)
    {
        if (slot.Cartridge is not { } cartridge) { return "none"; }
        string name = Path.GetFileName(slot.Mount?.Label) ?? "ROM cartridge";
        if (cartridge.Board == MsxCartridgeBoard.Standard) { return $"{name} (${cartridge.Start:X4})"; }
        string banks = string.Join(' ', cartridge.Banks.ToArray());
        return $"{name} ({MsxCartridgeBoards.NameOf(cartridge.Board)}, banks {banks})";
    }

    private string JoysticksText() =>
        $"{_joysticks.ControllersText}; joystick 1 {Held(0)}, joystick 2 {Held(1)}";

    private string Held(int port)
    {
        MsxJoystick held = _machine.Bus.Joystick(port);
        return held == MsxJoystick.None
            ? "centered"
            : held.ToString().Replace("Trigger", "trigger ").ToLowerInvariant();
    }
}
