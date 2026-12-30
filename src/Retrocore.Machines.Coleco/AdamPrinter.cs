// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The Adam's printer: ADAMnet device 2, a 6801 in single-chip mode running its 2K mask ROM (<c>printer.u2</c>) that
///  drives a daisy wheel printer's mechanism, and what it types as text.
/// </summary>
/// <remarks>
///  <para>
///   Follows MAME 0.289's <c>printer.cpp</c> (BSD-3-Clause, copyright holder Curt Coder), whose license
///   THIRD-PARTY-NOTICES carries, for the 6801's wiring; <see cref="AdamPrinterMechanism"/> says how the mechanism,
///   which MAME leaves out, was worked out.
///  </para>
///  <para>
///   <see cref="Output"/> takes what the hammer types as text, each character as it is typed: before it, a carriage
///   return and line feed for each line the paper has moved on, a carriage return when it is at or left of the last
///   character's column, and spaces to its column, so a page typed over reads back with the overstrikes.
///  </para>
/// </remarks>
public sealed class AdamPrinter
{
    private readonly AdamPrinterPins _pins;
    private int _line;
    private int _column = 1;

    /// <summary>
    ///  Creates the printer on the network, reset.
    /// </summary>
    /// <param name="rom">The 6801's ROM, 2K.</param>
    /// <param name="net">The network.</param>
    internal AdamPrinter(ReadOnlySpan<byte> rom, AdamNet net)
    {
        _pins = new(new AdamPrinterMechanism { Struck = Typed }, net);
        Processor = new(bus: default, _pins, rom);
        Processor.AllowSleep();
        Processor.Reset();
    }

    /// <summary>
    ///  Gets the 6801.
    /// </summary>
    public M6801Microcomputer<AdamNoBus, AdamPrinterPins> Processor { get; }

    /// <summary>
    ///  Gets the mechanism, with the page it has typed.
    /// </summary>
    public AdamPrinterMechanism Mechanism => _pins.Mechanism;

    /// <summary>
    ///  Gets the printer as the hosts see it: what it types, as text, to a file named with Record.
    /// </summary>
    public OutputDevice Output { get; } = OutputDevice.Printer(
        "Daisy wheel printer, 80 columns",
        "Its own 6801 on ADAMnet, device 2");

    /// <summary>
    ///  Gets or sets whether the self-test switch is held, so the firmware types its test line over and over from its
    ///  next reset.
    /// </summary>
    public bool SelfTest
    {
        get => _pins.SelfTest;
        set => _pins.SelfTest = value;
    }

    /// <summary>
    ///  Resets the 6801.
    /// </summary>
    public void Reset() => Processor.Reset();

    /// <summary>
    ///  Runs one E cycle: the 6801's, then the platen's.
    /// </summary>
    internal void StepCycle()
    {
        Processor.StepOrSleep();
        Mechanism.Step();
    }

    // Sends a character typed at its line and column, after the moves that take the text there.
    private void Typed(int line, int column, char character)
    {
        if (line > _line)
        {
            for (; _line < line; _line++)
            {
                Output.Send((byte)'\r');
                Output.Send((byte)'\n');
            }

            _column = 1;
        }

        if (column < _column)
        {
            Output.Send((byte)'\r');
            _column = 1;
        }

        for (; _column < column; _column++)
        {
            Output.Send((byte)' ');
        }

        Output.Send((byte)character);
        _column++;
    }
}
