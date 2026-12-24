// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  The LIF line printer interface and its printer.
/// </summary>
/// <remarks>
///  <para>
///   No manual of the board has turned up, so this does what IMSAI's software shows. A byte written with bit 7 clear is
///   a character to print. Bit 7 set makes it a command: $80 starts the interface, and $82 stops the printer's motor and
///   feeds the paper to a new page, as the source of the BIOS of CP/M 1.31 has them. That BIOS never reads the port; those
///   of CP/M 2.2 and IMDOS do, and wait for bit 2 before they print. $FF tells them that there is no interface. What the
///   other bits mean is not known, so they read 0.
///  </para>
///  <para>
///   The board has a processor and memory of its own. How much it holds isn't known, so what comes while the printer is
///   busy waits here, without a limit, and bit 2 reads 0 until the printer can take the next: the BIOS that never reads
///   the port loses nothing.
///  </para>
/// </remarks>
public sealed class ImsaiLinePrinter
{
    /// <summary>
    ///  The interface's port, which the FIF's manual gives too.
    /// </summary>
    public const byte Port = 0xF6;

    private const byte Ready = 0x04;
    private const byte PowerOff = 0x82;
    private const byte FormFeed = 0x0C;

    private readonly Queue<byte> _waiting = new();

    /// <summary>
    ///  Gets the printer's cable and what is at its end.
    /// </summary>
    public ParallelPort Cable { get; } = new(
        ImsaiTiming.ClockHertz,
        "the LIF, port $F6",
        description: "Line printer");

    /// <summary>
    ///  Gets the printer, whose output the host sends to a file.
    /// </summary>
    public OutputDevice Device => Cable.Device;

    /// <summary>
    ///  Gets what the port reads.
    /// </summary>
    internal byte Status => _waiting.Count == 0 && !IsBusy ? Ready : (byte)0;

    private bool IsBusy => (Cable.Lines & PrinterLines.Busy) != 0;

    /// <summary>
    ///  Writes the port.
    /// </summary>
    /// <param name="value">A character, or a command with bit 7 set.</param>
    internal void Write(byte value)
    {
        if (value < 0x80) { Print(value); }
        else if (value == PowerOff) { Print(FormFeed); }
    }

    /// <summary>
    ///  Advances the printer one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        Cable.Advance(1);
        if (_waiting.Count != 0 && !IsBusy) { Cable.Strobe(_waiting.Dequeue()); }
    }

    private void Print(byte value)
    {
        if (Status == Ready) { Cable.Strobe(value); }
        else { _waiting.Enqueue(value); }
    }
}
