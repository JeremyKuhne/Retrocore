// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Altair;

/// <summary>
///  MITS's 88-C700, the interface board of the Altair C700 printer: a Centronics port with an acknowledge latch and an
///  interrupt.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>Altair C700 Printer User's Guide</i> (MITS, March 1977) and its schematic, figure 3. The board takes two
///   ports: status and control at the even one, the characters at the odd one.
///  </para>
///  <para>
///   Status bit 0 is the acknowledge latch, which the end of the printer's <c>ACK</c> pulse sets and the next character
///   clears. Bit 1 is high while the printer is not busy: the guide's table 1 has it the other way around, but the
///   schematic has one inverter between <c>BUSY</c> and the bus, and the BIOSes of the Altair's CP/M wait for a 1. Bit 2
///   is high without paper, bit 3 while the printer is not selected and bit 4 on a fault. Bit 5 is an optional line of
///   the printer, <c>LN CT</c> on the schematic, which nothing drives here, so it reads 0. Bit 6 is high while
///   interrupts are enabled, and bit 7 while the board requests one.
///  </para>
///  <para>
///   Control bit 1 enables the interrupt. Position 4 of switch SW2 chooses its cause, and is on here: the acknowledge
///   latch, rather than the end of <c>BUSY</c>. The next character clears the request; disabling interrupts does not.
///   Control bit 0 low resets the printer over the cable's <c>PRIME</c> line, which <see cref="ParallelPort"/> doesn't
///   carry. The bus's power-on clear is the only one that reaches the board, so RESET and CLR leave it as it is.
///  </para>
/// </remarks>
public sealed class AltairPrinterCard
{
    /// <summary>
    ///  Status bit 0, the acknowledge latch: the printer took the last character.
    /// </summary>
    public const byte Acknowledged = 0x01;

    /// <summary>
    ///  Status bit 1: the printer is not busy.
    /// </summary>
    public const byte NotBusy = 0x02;

    /// <summary>
    ///  Status bit 2: the printer is out of paper.
    /// </summary>
    public const byte PaperEmpty = 0x04;

    /// <summary>
    ///  Status bit 3: the printer is not selected.
    /// </summary>
    public const byte NotSelected = 0x08;

    /// <summary>
    ///  Status bit 4: the printer has a fault.
    /// </summary>
    public const byte Fault = 0x10;

    /// <summary>
    ///  Status bit 6: interrupts are enabled.
    /// </summary>
    public const byte InterruptEnabled = 0x40;

    /// <summary>
    ///  Status bit 7: the board requests an interrupt.
    /// </summary>
    public const byte InterruptRequested = 0x80;

    private const byte EnableInterrupt = 0x02;

    private bool _pulsing;
    private bool _acknowledged;
    private bool _enabled;

    /// <summary>
    ///  Creates the board.
    /// </summary>
    internal AltairPrinterCard() => Cable.LinesChanged = LinesChanged;

    /// <summary>
    ///  Gets the printer's cable and what is at its end.
    /// </summary>
    public ParallelPort Cable { get; } = new(AltairTiming.ClockHertz, "the 88-C700, ports $02 and $03");

    /// <summary>
    ///  Gets the printer, whose output the host sends to a file.
    /// </summary>
    public OutputDevice Device => Cable.Device;

    /// <summary>
    ///  Gets whether the board requests an interrupt.
    /// </summary>
    public bool Interrupt { get; private set; }

    /// <summary>
    ///  Gets the status as a read returns it.
    /// </summary>
    public byte Status
    {
        get
        {
            PrinterLines lines = Cable.Lines;
            byte status = _acknowledged ? Acknowledged : (byte)0;
            if ((lines & PrinterLines.Busy) == 0) { status |= NotBusy; }
            if ((lines & PrinterLines.PaperOut) != 0) { status |= PaperEmpty; }
            if ((lines & PrinterLines.Selected) == 0) { status |= NotSelected; }
            if ((lines & PrinterLines.Fault) != 0) { status |= Fault; }
            if (_enabled) { status |= InterruptEnabled; }
            if (Interrupt) { status |= InterruptRequested; }
            return status;
        }
    }

    /// <summary>
    ///  Reads a port. Nothing on the board answers a read of the data port, so the bus's pull-ups do.
    /// </summary>
    /// <param name="register">0 status, 1 data.</param>
    /// <returns>The value.</returns>
    public byte Read(int register) => (register & 1) == 0 ? Status : (byte)0xFF;

    /// <summary>
    ///  Writes a port: the control, or a character for the printer.
    /// </summary>
    /// <param name="register">0 control, 1 data.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        if ((register & 1) == 0)
        {
            _enabled = (value & EnableInterrupt) != 0;
            return;
        }

        _acknowledged = false;
        Interrupt = false;
        Cable.Strobe(value);
    }

    /// <summary>
    ///  Advances the printer one CPU cycle.
    /// </summary>
    internal void Tick() => Cable.Advance(1);

    // The latch is clocked as ACK goes back up, and its rising output clocks the interrupt.
    private void LinesChanged()
    {
        bool pulsing = (Cable.Lines & PrinterLines.Acknowledge) != 0;
        if (_pulsing && !pulsing && !_acknowledged)
        {
            _acknowledged = true;
            if (_enabled) { Interrupt = true; }
        }

        _pulsing = pulsing;
    }
}
