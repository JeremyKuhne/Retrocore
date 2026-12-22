// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;
using Retrocore.Machines.Chips;

namespace Retrocore.Hosting;

/// <summary>
///  The PIA's registers for the Variables view's Chips scope, read without side effects: the controller ports, the XL's
///  and XE's memory switches, the 1200XL's lights and the serial bus's lines.
/// </summary>
/// <param name="machine">The machine.</param>
internal sealed class AtariPiaView(AtariMachine machine)
{
    private readonly Pia6821 _pia = machine.Bus.Pia;

    // The control register's bits 3 to 5 at %110 drive C2 low by hand.
    private static bool DrivesLow(byte control, bool level) => (control & 0x30) == 0x30 && !level;

    // What the machine reads of a port with its data register chosen: the output bits from it, the input bits from the lines.
    private static int Read(byte output, byte input, byte direction) => (output & direction) | (input & ~direction);

    private static string OnOff(bool on) => on ? "on" : "off";

    /// <summary>
    ///  Gets the PIA's summary: the 1200XL's lights, the cassette's motor and the serial bus's command line.
    /// </summary>
    /// <returns>The text.</returns>
    internal string Summary() => machine.Model == AtariModel.Atari1200XL ? $"{Lights()}; {Serial()}" : Serial();

    /// <summary>
    ///  Gets the PIA's registers.
    /// </summary>
    /// <returns>The registers.</returns>
    internal IReadOnlyList<DebugChipRegister> Registers()
    {
        string portB = machine.Model.IsXl ? Memory() : "controller ports 3 and 4";
        List<DebugChipRegister> registers =
        [
            new("$D300 Port A (PORTA)", $"${Read(_pia.PortAOutput, _pia.PortAInput, _pia.PortADirection):X2}: controller ports 1 and 2", 0xD300),
            new("$D301 Port B (PORTB)", $"${Read(_pia.PortBOutput, _pia.PortBInput, _pia.PortBDirection):X2}: {portB}", 0xD301),
            new("$D302 Port A control (PACTL)", $"${_pia.ControlA:X2}: cassette motor {OnOff(Motor)}", 0xD302),
            new(
                "$D303 Port B control (PBCTL)",
                $"${_pia.ControlB:X2}: command line {(Command ? "low, a command frame" : "high")}",
                0xD303),
            new("Port A direction", $"${_pia.PortADirection:X2}: 1 bits are outputs"),
            new("Port B direction", $"${_pia.PortBDirection:X2}: 1 bits are outputs")
        ];

        if (machine.Model == AtariModel.Atari1200XL) { registers.Add(new("Lights", Lights())); }
        return registers;
    }

    private bool Motor => DrivesLow(_pia.ControlA, _pia.CA2Output);

    private bool Command => DrivesLow(_pia.ControlB, _pia.CB2Output);

    private string Serial() => $"cassette motor {OnOff(Motor)}, command line {(Command ? "low" : "high")}";

    private string Lights() =>
        $"L1, keyboard disabled: {OnOff(machine.Bus.KeyboardLight)}; L2, international characters: {OnOff(machine.Bus.InternationalLight)}";

    private string Memory()
    {
        byte value = _pia.PortBOutput;
        string text = $"OS ROM {OnOff((value & 0x01) != 0)}, self-test {OnOff((value & 0x81) == 0x01)}";
        if (machine.Model != AtariModel.Atari1200XL) { text += $", BASIC {OnOff((value & 0x02) == 0)}"; }
        if (machine.Model != AtariModel.Atari130XE) { return text; }
        return $"{text}, bank {(value >> 2) & 3} for {((value & 0x30) switch
        {
            0x00 => "the 6502 and ANTIC",
            0x10 => "ANTIC",
            0x20 => "the 6502",
            _ => "neither the 6502 nor ANTIC"
        })}";
    }
}
