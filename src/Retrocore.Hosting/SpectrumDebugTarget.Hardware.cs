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
    public override IReadOnlyList<HardwareRow> Hardware() =>
    [
        new(
            "model",
            ModelName,
            _machine.Bus.Is128 ? "Z80A at 3.55 MHz" : "Z80A at 3.5 MHz",
            _machine.Model switch
            {
                SpectrumModel.Spectrum128 => "Sinclair's ZX Spectrum 128 (1986), a PAL machine.",
                SpectrumModel.Plus2 => "Amstrad's grey ZX Spectrum +2 (1986), a PAL machine.",
                _ => "Sinclair's ZX Spectrum (1982), a PAL machine."
            }),
        new(
            "rom",
            "ROM",
            _machine.Bus.Is128 ? "128 BASIC and 48 BASIC (32K)" : "Sinclair BASIC (16K)",
            $"MAME's {RomFiles(_machine.Model).Set} set from romDirectory, {RomVariable} or the cache's {RomFolder} folder."),
        new(
            "memory",
            "Memory",
            _machine.Bus.Is128 ? BanksText() : Is16K ? "16 KB of RAM" : "48 KB of RAM",
            _machine.Bus.Is128
                ? "Eight pages of 16 KB: 5 at $4000, 2 at $8000 and the one that port $7FFD chooses at $C000. The Z80 waits "
                    + "for the ULA in the odd ones."
                : "From $4000, where the screen is. The Z80 waits for the ULA in the first 16 KB."),
        new(
            "cartridge",
            "Cartridge",
            Path.GetFileName(_machine.Bus.CartridgeSlot.Media?.Label) ?? "none",
            "A ROM cartridge in the ZX Interface 2, 16K in place of the Spectrum's ROM from the next reset.",
            [_machine.Bus.CartridgeSlot.Id]),
        new(
            "cassette",
            "Cassette",
            Path.GetFileName(_machine.Bus.CassetteDrive.Media?.Label) ?? "empty",
            "A .tap or .tzx tape or a .wav recording. BASIC loads a program with LOAD \"\", and the tape runs while a "
                + "program listens.",
            [_machine.Bus.CassetteDrive.Id]),
        new(
            "snapshot",
            "Snapshot",
            _snapshot is null ? "none" : Path.GetFileName(_snapshot),
            "The launch's executable option: a .sna or .z80 file that the machine starts from."),
        new("video", "Video", "ULA", "256 by 192 dots; its interrupt is the Z80's INT."),
        new(
            "sound",
            "Sound",
            SoundMode == "off" ? "off" : _machine.Bus.Is128 ? "Loudspeaker and AY-3-8912" : "Loudspeaker",
            "The launch's sound option: speaker or off."),
        new(
            "joysticks",
            "Joysticks",
            JoysticksText(),
            "The launch's joystickInterface option: kempston, sinclair, which has two, cursor or none. The first game "
                + "controller is joystick 1 and a second, on sinclair, joystick 2, unless the controllers option is false.")
    ];

    private string BanksText()
    {
        SpectrumBus bus = _machine.Bus;
        int register = bus.BankRegister;
        return $"128 KB of RAM; page {register & 7} at $C000, ROM {(register >> 4) & 1}, the screen in page {bus.ShownPage}"
            + ((register & 0x20) != 0 ? ", locked" : "");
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
