// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The printer port of IBM's cards: a data latch, a control latch, and the printer's lines as a status.
/// </summary>
/// <remarks>
///  <para>
///   From sheets 8 and 9 of the "IBM Monochrome Display and Printer Adapter" diagrams in <i>Options and Adapters</i>,
///   volume 2 (April 1984).
///  </para>
/// </remarks>
public sealed class PcPrinterPort
{
    private const int StrobeBit = 0x01;
    private const int InterruptEnable = 0x10;
    private const int ControlBits = 0x1F;

    // Without a printer the port acknowledges a character until it is next advanced, which here is 5 us, as the usual
    // printers do at the least, so that the interrupt is seen.
    private const int AcknowledgeClocks = PcTiming.ClockHertz / 200_000;

    private byte _data;
    private int _control;
    private int _clocks;

    /// <summary>
    ///  Creates the port.
    /// </summary>
    /// <param name="ports">What the port is, for the printer's description, such as <c>ports 3BCh to 3BEh</c>.</param>
    internal PcPrinterPort(string ports) => Port = new(PcTiming.ClockHertz, ports);

    /// <summary>
    ///  Gets the connector, which a printer goes to.
    /// </summary>
    public ParallelPort Port { get; }

    /// <summary>
    ///  Gets whether the port asks for its interrupt: while the printer acknowledges a character, when the control
    ///  latch enables that.
    /// </summary>
    public bool Interrupt =>
        (_control & InterruptEnable) != 0 && Port.Lines.HasFlag(PrinterLines.Acknowledge);

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">0 for the data, 1 for the status, and 2 for the control latch.</param>
    /// <returns>The byte, whose bits that nothing drives are 1.</returns>
    internal byte Read(int register)
    {
        switch (register)
        {
            case 0:
                return _data;
            case 1:
                // The error, acknowledge and busy lines read 0 while they are active.
                PrinterLines lines = Port.Lines;
                int status = 0x07;
                if (!lines.HasFlag(PrinterLines.Fault)) { status |= 0x08; }
                if (lines.HasFlag(PrinterLines.Selected)) { status |= 0x10; }
                if (lines.HasFlag(PrinterLines.PaperOut)) { status |= 0x20; }
                if (!lines.HasFlag(PrinterLines.Acknowledge)) { status |= 0x40; }
                if (!lines.HasFlag(PrinterLines.Busy)) { status |= 0x80; }
                return (byte)status;
            case 2:
                return (byte)(~ControlBits | _control);
            default:
                return 0xFF;
        }
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">0 for the data, and 2 for the control latch.</param>
    /// <param name="value">The byte.</param>
    internal void Write(int register, byte value)
    {
        switch (register)
        {
            case 0:
                _data = value;
                break;
            case 2:
                // The connector's strobe is low while its bit is 1.
                bool strobes = (value & ~_control & StrobeBit) != 0;
                _control = value & ControlBits;
                if (strobes)
                {
                    _clocks = 0;
                    Port.Strobe(_data);
                }

                break;
        }
    }

    /// <summary>
    ///  Runs one clock of the PC's processor, or as long on another machine.
    /// </summary>
    internal void Clock()
    {
        _clocks++;
        if (Port.Printer is null && _clocks < AcknowledgeClocks) { return; }
        Port.Advance(_clocks);
        _clocks = 0;
    }

    /// <summary>
    ///  Preserves the divider's phase across clocks with no printer or acknowledge present.
    /// </summary>
    /// <param name="clocks">The skipped clocks.</param>
    internal void CatchUpIdle(ulong clocks) =>
        _clocks = (_clocks + (int)(clocks % AcknowledgeClocks)) % AcknowledgeClocks;

    /// <summary>
    ///  Takes the channel's RESET DRV line, which clears the control latch.
    /// </summary>
    internal void Reset() => _control = 0;
}
