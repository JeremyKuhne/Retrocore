// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Spectrum;

namespace Retrocore.Hosting;

internal sealed partial class SpectrumDebugTarget
{
    /// <summary>
    ///  The joysticks row's value with no interface for one.
    /// </summary>
    internal const string NoInterface = "no interface";

    // The launch's snapshot, or null.
    private string? _snapshot;

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        SpectrumBus bus = _machine.Bus;
        return
        [
            new(
                "model",
                ModelName,
                bus.Is128 ? "Z80A at 3.55 MHz" : "Z80A at 3.5 MHz",
                _machine.Model switch
                {
                    SpectrumModel.Spectrum128 => "Sinclair's ZX Spectrum 128 (1986), a PAL machine.",
                    SpectrumModel.Plus2 => "Amstrad's grey ZX Spectrum +2 (1986), a PAL machine.",
                    SpectrumModel.Plus2A => "Amstrad's black ZX Spectrum +2A (1987), a PAL machine.",
                    SpectrumModel.Plus3 => "Amstrad's ZX Spectrum +3 (1987), a PAL machine.",
                    _ => "Sinclair's ZX Spectrum (1982), a PAL machine."
                }),
            new(
                "rom",
                "ROM",
                !bus.TakesCartridges
                    ? "+3 BASIC, +3DOS and 48 BASIC (64K)"
                    : bus.Is128 ? "128 BASIC and 48 BASIC (32K)" : "Sinclair BASIC (16K)",
                $"MAME's {RomFiles(_machine.Model).Set} set from romDirectory, {RomVariable} or the cache's {RomFolder} folder, or "
                    + "the SDK's build of it."),
            new(
                "memory",
                "Memory",
                bus.Is128 ? BanksText() : Is16K ? "16 KB of RAM" : "48 KB of RAM",
                MemoryHelp()),
            .. bus.TakesCartridges ? [CartridgeRow()] : (IEnumerable<HardwareRow>)[],
            .. bus.Drives.Count > 0 ? [DisksRow()] : (IEnumerable<HardwareRow>)[],
            .. bus.Interface1 is { } interface1 ? [Interface1Row(interface1)] : (IEnumerable<HardwareRow>)[],
            new(
                "cassette",
                "Cassette",
                Path.GetFileName(bus.CassetteDrive.Media?.Label) ?? "empty",
                "A .tap or .tzx tape or a .wav recording. BASIC loads a program with LOAD \"\", and the tape runs while a "
                    + "program listens.",
                [bus.CassetteDrive.Id]),
            new(
                "snapshot",
                "Snapshot",
                _snapshot is null ? "none" : Path.GetFileName(_snapshot),
                "The launch's executable option: a .sna or .z80 file that the machine starts from."),
            new("video", "Video", bus.TakesCartridges ? "ULA" : "Gate array", "256 by 192 dots; its interrupt is the Z80's INT."),
            new(
                "sound",
                "Sound",
                SoundMode == "off" ? "off" : bus.Is128 ? "Loudspeaker and AY-3-8912" : "Loudspeaker",
                "The launch's sound option: speaker or off."),
            new(
                "joysticks",
                "Joysticks",
                JoysticksText(),
                "The launch's joystickInterface option: kempston, sinclair, which has two, cursor or none. The first game "
                    + "controller is joystick 1 and a second, on sinclair, joystick 2, unless the controllers option is false."),
            PrinterRow()
        ];
    }

    private HardwareRow PrinterRow()
    {
        SpectrumBus bus = _machine.Bus;
        if (bus.PrinterPort is { } port) { return LaunchPrinter.Row(port, "the printer port"); }
        return bus.Interface1?.Serial.Printer is { } printer
            ? LaunchPrinter.SerialRow(printer, "the ZX Interface 1's serial port")
            : LaunchPrinter.Row(bus.ZxPrinter);
    }

    private string MemoryHelp()
    {
        if (!_machine.Bus.TakesCartridges)
        {
            return "Eight pages of 16 KB: 5 at $4000, 2 at $8000 and the one that port $7FFD chooses at $C000, or four that "
                + "port $1FFD chooses in all of the Z80's space. The Z80 waits for the gate array in 4 to 7.";
        }

        return _machine.Bus.Is128
            ? "Eight pages of 16 KB: 5 at $4000, 2 at $8000 and the one that port $7FFD chooses at $C000. The Z80 waits for "
                + "the ULA in the odd ones."
            : "From $4000, where the screen is. The Z80 waits for the ULA in the first 16 KB.";
    }

    private HardwareRow CartridgeRow() => new(
        "cartridge",
        "Cartridge",
        Path.GetFileName(_machine.Bus.CartridgeSlot.Media?.Label) ?? "none",
        "A ROM cartridge in the ZX Interface 2, 16K in place of the Spectrum's ROM from the next reset.",
        [_machine.Bus.CartridgeSlot.Id]);

    private HardwareRow DisksRow() => new(
        "disks",
        "Disks",
        string.Join(
            ", ",
            _machine.Bus.Drives.Select(drive => $"{drive.Info.ShortName}: {Path.GetFileName(drive.Media?.Label) ?? "empty"}")),
        "The launch's disks: .dsk, .ipf, IMD, DMK, HFE or flux images of 3-inch disks. The menu's Loader starts the one in drive "
            + "A, and drive B is the external one.",
        [.. _machine.Bus.Drives.Select(drive => drive.Id)]);

    private string BanksText()
    {
        SpectrumBus bus = _machine.Bus;
        int register = bus.BankRegister;
        string memory = bus.IsAllRam
            ? $"pages {string.Join(", ", Enumerable.Range(0, 4).Select(slot => bus.PageAt((ushort)(slot * SpectrumBus.PageSize))))}"
                + " from $0000"
            : $"page {register & 7} at $C000, ROM {bus.RomNumber}";

        return $"128 KB of RAM; {memory}, the screen in page {bus.ShownPage}{((register & 0x20) != 0 ? ", locked" : "")}";
    }

    private string JoysticksText() => _machine.Bus.JoystickInterface switch
    {
        SpectrumJoystickInterface.None => NoInterface,
        SpectrumJoystickInterface.Sinclair =>
            $"Sinclair; {_joysticks.ControllersText}; joystick 1 {Held(0)}, joystick 2 {Held(1)}",
        var one => $"{one}; {_joysticks.ControllersText}; joystick {Held(0)}"
    };

    private string Held(int number)
    {
        SpectrumJoystick held = _machine.Bus.Joystick(number);
        return held == SpectrumJoystick.None ? "centered" : held.ToString().ToLowerInvariant();
    }
}
