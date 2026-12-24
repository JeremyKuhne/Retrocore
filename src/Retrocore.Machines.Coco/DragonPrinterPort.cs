// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  The Dragon's parallel printer port, a Centronics interface: PIA 0's port B holds the character, PIA 1's PA1 strobes
///  it, PB0 reads the printer's busy line and CA1 takes its acknowledge.
/// </summary>
/// <remarks>
///  <para>
///   From <i>Inside the Dragon</i>, section 8.4.2. An inverting buffer drives the strobe, so the program strobes by
///   setting PA1 and clearing it again, and the printer takes the character as PA1 rises. PA1 before the program has made
///   it an output, as after a reset, is ignored here, though the board's pull-up would strobe a real printer then.
///  </para>
///  <para>
///   PB0 reads 1 while the printer is busy. It acknowledges each character with a low pulse on CA1, which the Dragon's ROM
///   does not use.
///  </para>
///  <para>
///   Nothing else gates the strobe (sheet 2 of Dragon Data's drawing SA2120), and PA2 to PA7 of the same port are the
///   DAC, so a program that sets PA1 with a sound sample strobes too. The ROM's <c>SOUND</c> and <c>PLAY</c> do, writing
///   <c>$7E</c> for the middle level, and the printer takes whatever port B of PIA 0 then holds.
///  </para>
/// </remarks>
public sealed class DragonPrinterPort
{
    private bool _strobe;

    /// <summary>
    ///  Creates the port.
    /// </summary>
    /// <param name="timeRate">The rate that the machine's time units pass at.</param>
    internal DragonPrinterPort(ClockRate timeRate) => Port = new(
        (long)Math.Round(timeRate.Hertz),
        "PIA 0's port B holds the character; PIA 1: PA1 strobes, PB0 reads busy, CA1 acknowledge");

    /// <summary>
    ///  Gets the port and what is at the end of its cable.
    /// </summary>
    public ParallelPort Port { get; }

    /// <summary>
    ///  Gets the printer, whose output the host sends to a file.
    /// </summary>
    public OutputDevice Device => Port.Device;

    /// <summary>
    ///  Gets whether the printer can't take a character, as PB0 reads it.
    /// </summary>
    internal bool IsBusy => (Port.Lines & PrinterLines.Busy) != 0;

    /// <summary>
    ///  Advances the port by a cycle.
    /// </summary>
    /// <param name="units">The cycle's time units.</param>
    /// <param name="strobe">Whether the program drives PA1 high, which pulls the printer's strobe low.</param>
    /// <param name="data">What PIA 0's port B outputs.</param>
    /// <returns>The acknowledge line's level, low as a character is taken.</returns>
    internal bool Tick(int units, bool strobe, byte data)
    {
        bool taken = strobe && !_strobe;
        _strobe = strobe;
        Port.Advance(units);
        if (taken) { Port.Strobe(data); }
        return (Port.Lines & PrinterLines.Acknowledge) == 0;
    }
}
