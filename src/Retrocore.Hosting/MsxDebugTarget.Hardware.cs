// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;

namespace Retrocore.Hosting;

internal sealed partial class MsxDebugTarget
{
    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new("model", ModelName, ProcessorText(), _machine.Bus.Model switch
        {
            MsxModel.Cx5m => IsPal
                ? "Yamaha's CX5M music computer (1984), a PAL MSX."
                : "Yamaha's CX5MU music computer (1984), the CX5M for North America.",
            MsxModel.Nms8250 => "Philips's NMS 8250 (1986), a PAL MSX2.",
            MsxModel.FsA1wx => "Panasonic's FS-A1WX (1988), an NTSC MSX2+ for Japan.",
            MsxModel.FsA1st => "Panasonic's FS-A1ST (1990), an NTSC MSX turbo R for Japan. Its BIOS's CHGCPU changes between "
                + "its processors; the one that runs is shown.",
            _ => "Spectravideo's SVI-728 (1984), an MSX."
        }),
        RomRow(),
        MemoryRow(),
        .. CartridgeRows(_launchCartridge, "cartridge", _secondLaunchCartridge is null ? "" : " 1", CartridgeSlotNumber),
        .. _secondLaunchCartridge is { } second ? CartridgeRows(second, "cartridge2", " 2", 2) : [],
        new(
            "disks",
            "Disks",
            DisksText(),
            IsMsx2
                ? $"The disk interface in slot {(_machine.Bus.Firmware is null ? "3-3" : "3-2")}, from the launch's disks "
                    + "(.dsk, IMD, DMK, HFE or flux captures). The machine starts the MSX-DOS disk in drive A, or else Disk "
                    + "BASIC."
                : $"The disk interface at $4000 of slot {(_machine.Bus.Model == MsxModel.Cx5m ? 2 : 3)}, from the launch's diskController option or its disks (.dsk, IMD, "
                    + "DMK, HFE or flux captures). "
                    + (Library is null
                        ? "Its ROM is MAME's fscf351 set, in romDirectory or its fscf351 folder, or the SDK's build of it. "
                        : "Its ROM is the ROM library's; the launch's roms option chooses it. ")
                    + "The machine starts the MSX-DOS disk in drive A, or else Disk BASIC.",
            [.. _machine.Bus.DiskInterface?.Drives.Select(drive => drive.Id) ?? []]),
        .. CassetteRows(),
        LaunchPrinter.Row(_machine.Bus.PrinterPort, "the printer port"),
        new("video", "Video", _machine.Bus.Model switch
        {
            MsxModel.Nms8250 => "V9938",
            MsxModel.FsA1wx or MsxModel.FsA1st => "V9958",
            _ => IsPal ? "TMS9929A" : "TMS9918A"
        }, _machine.Bus.SystemIc is null ? "Its interrupt is the Z80's INT." : "Its interrupt is both processors' INT."),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : SoundChips(),
            "Three tones and noise, "
                + (HasMusic ? "nine FM channels, " : _machine.Bus.FmUnit is null ? "" : "the FM unit's eight channels, ")
                + (_machine.Bus.SystemIc is null ? "" : "PCM recordings, ")
                + "the key click and a cartridge's SCC; the launch's sound option: speaker or off."),
        .. FmUnitRows(),
        .. BatteryRows(),
        .. ProgramSwitchRows(),
        new(
            "joysticks",
            "Joysticks",
            JoysticksText(),
            "The first game controller is joystick 1 and the second joystick 2, unless the launch's controllers "
                + "option is false. The display's keys can move them too.")
    ];

    private string ProcessorText() => _machine.Bus.SystemIc is not { } system
        ? "Z80A at 3.58 MHz"
        : _machine.Processor.Model == Z80Model.Z80
            ? "Z80A at 3.58 MHz"
            : system.IsRomInRam ? "R800 at 7.16 MHz, the ROMs in RAM" : "R800 at 7.16 MHz";

    // The SVI-728's one slot is its board's slot 2.
    private int CartridgeSlotNumber => _machine.Bus.Model == MsxModel.Svi728 ? 2 : 1;

    private string SoundChips() => !HasMusic
        ? _machine.Bus.Model != MsxModel.Cx5m ? "AY-3-8910" : _machine.Bus.FmUnit is null ? "YM2149" : "YM2149 and YM2151"
        : _machine.Bus.SystemIc is null ? "AY-3-8910 and YM2413" : "AY-3-8910, YM2413 and PCM";

    private IEnumerable<HardwareRow> CassetteRows() => !_machine.Bus.HasCassette
        ? []
        :
        [
            new(
                "cassette",
                "Cassette",
                Path.GetFileName(_machine.Bus.CassetteDrive.Media?.Label) ?? "empty",
                "A .cas tape or a .wav recording. BASIC loads a program with CLOAD, RUN\"CAS:\" or BLOAD\"CAS:\",R.",
                [_machine.Bus.CassetteDrive.Id])
        ];

    private bool HasMusic => _machine.Bus.Audio.Music is not null;

    private HardwareRow MemoryRow() => _machine.Bus.Model switch
    {
        MsxModel.Cx5m => new("memory", "Memory", "32 KB of RAM, 16 KB of video RAM", "Slot 0, from $8000."),
        MsxModel.Nms8250 => new(
            "memory",
            "Memory",
            "128 KB of RAM, 128 KB of video RAM",
            "Slot 3-2, eight 16K segments; BASIC uses the two at $8000 and $C000. Each page shows segment "
                + $"{SegmentsText()}."),
        MsxModel.FsA1wx => new(
            "memory",
            "Memory",
            "64 KB of RAM, 128 KB of video RAM",
            "Slot 3-0, four 16K segments; BASIC uses the two at $8000 and $C000. Each page shows segment "
                + $"{SegmentsText()}."),
        MsxModel.FsA1st => new(
            "memory",
            "Memory",
            "256 KB of RAM, 128 KB of video RAM",
            "Slot 3-0, sixteen 16K segments; BASIC uses the two at $8000 and $C000, and in the R800's RAM mode the last four "
                + $"have copies of the ROMs. Each page shows segment {SegmentsText()}."),
        _ => new("memory", "Memory", "64 KB of RAM, 16 KB of video RAM", "Slot 1; BASIC uses the half from $8000.")
    };

    private bool HasDisks => _machine.Bus.DiskInterface is not null;

    // The library's set and chips say what they are.
    private HardwareRow RomRow() => Library is not null ? RomRow(text: "", origin: "") : _machine.Bus.Model switch
    {
        MsxModel.Cx5m => new(
            "rom",
            "ROM",
            "BIOS and MSX BASIC 1.0 (32K)" + (SdkRoms ? ", from the SDK's source" : ""),
            SdkRoms
                ? "Built from the SDK's Msx.asm. Slot 0."
                : $"MAME's {(IsPal ? Cx5mSetName : Cx5muSetName)} set from romDirectory, RETROCORE_MSX_ROMS or the cache's "
                    + "msx-roms/extract folder. Slot 0."),
        MsxModel.Nms8250 => new(
            "rom",
            "ROM",
            "BIOS and MSX BASIC 2.1 (48K)" + (SdkRoms ? ", from the SDK's source" : ""),
            RomsText(NmsSetName) + "32K in slot 0 and 16K in slot 3-0."),
        MsxModel.FsA1wx => new(
            "rom",
            "ROM",
            "BIOS and MSX BASIC 3.0 (48K), Kanji, FM music and " + (HasPrograms ? "2 MB of programs" : "no programs"),
            $"{RomsText(WxSetName)}BASIC is in slot 0-0, FM music's in 0-2, the extension and Kanji driver in 3-1 and "
                + $"{ProgramsText}."),
        MsxModel.FsA1st => new(
            "rom",
            "ROM",
            $"BIOS and MSX BASIC 4.0 (48K), {(HasDisks ? "MSX-DOS2, " : "")}Kanji, FM music and {(HasPrograms ? "" : "no ")}programs",
            $"{RomsText(StSetName)}BASIC is in slot 0-0, FM music's in 0-2, the extension and Kanji driver in 3-1, "
                + $"{(HasDisks ? "MSX-DOS2's in 3-2 " : "")}and {ProgramsText}."),
        _ => new(
            "rom",
            "ROM",
            "BIOS and MSX BASIC 1.0 (32K)" + (SdkRoms ? ", from the SDK's source" : ""),
            SdkRoms
                ? "Built from the SDK's Msx.asm. Slot 0."
                : "MAME's dump from romDirectory, RETROCORE_MSX_ROMS or the cache's msx-roms/extract folder. Slot 0.")
    };

    private string ProgramsText => HasPrograms ? "the programs in 3-3" : "nothing in 3-3, where Panasonic's programs are";

    private string RomsText(string set) => SdkRoms
        ? "Built from the SDK's sources. "
        : $"MAME's {set} set from romDirectory, RETROCORE_MSX_ROMS or the cache's msx-roms/extract folder. ";

    private IEnumerable<HardwareRow> FmUnitRows() => _machine.Bus.Model != MsxModel.Cx5m
        ? []
        :
        [
            new(
                "fmUnit",
                "FM unit",
                _machine.Bus.FmUnit is null ? "none" : "YM2151, music keyboard and MIDI" + (SdkFmUnit ? ", on the SDK's build" : ""),
                "The FM synthesizer in slot 3, which the launch's fmUnit option false leaves out. CALL MUSIC in BASIC starts "
                    + $"its program, {FmUnitOrigin}. MIDI OUT goes to a file, and what the host sends goes to MIDI IN.",
                [.. _machine.Bus.FmUnit is { } unit ? [unit.Midi.Id] : Array.Empty<string>()])
        ];

    private string FmUnitOrigin => (Library, SdkFmUnit) switch
    {
        (not null, _) => "the SFG-05's from the ROM library",
        (_, true) => "built from the SDK's FmUnit.asm",
        _ => "MAME's dump of the SFG-05's"
    };

    private IEnumerable<HardwareRow> BatteryRows() => _machine.Bus.Clock is null
        ? []
        :
        [
            new(
                "batteryRam",
                _machine.Bus.Firmware is null ? "Clock's memory file" : "Battery's memory file",
                _batteryMemory?.Path ?? "none",
                "The launch's batteryRam option: the file that keeps the RP5C01 clock's memory between sessions, as its "
                    + "battery does: what BASIC's SET SCREEN, SET TITLE and the like store"
                    + (_machine.Bus.Firmware is null ? "." : ", and with it the 16K of RAM that the built-in programs use."))
        ];

    private IEnumerable<HardwareRow> ProgramSwitchRows() => ProgramSwitch is not { } isOn
        ? []
        :
        [
            new(
                "programSwitch",
                "Program switch",
                isOn ? "on" : "off",
                "The launch's programSwitch option: the switch on the front. The machine starts Panasonic's built-in "
                    + "programs with it on, and MSX BASIC or a disk with it off."
                    + (HasPrograms ? "" : " This machine's ROMs have no programs, so it stays off."))
        ];

    private bool? ProgramSwitch => _machine.Bus.PanasonicPorts?.ProgramSwitch ?? _machine.Bus.SystemIc?.ProgramSwitch;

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
