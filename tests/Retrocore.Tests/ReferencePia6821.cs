// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  The 6821 PIA ticked every cycle to end a C2 pulse, frozen as it was before it ended pulses lazily, as the
///  reference the lazy <see cref="Retrocore.Machines.Chips.Pia6821"/> is compared against.
/// </summary>
/// <remarks>
///  <para>
///   The machine sets the input pins and control-line inputs, and reads the outputs after each access. Register
///   select 0 is the port A data or direction register (as control register A bit 2 chooses), 1 control register A,
///   2 the port B data or direction register, and 3 control register B.
///  </para>
///  <para>
///   A control register's bits: 0 enables the C1 interrupt; 1 picks C1's active edge (0 falling, 1 rising); 2
///   selects the data register rather than the direction register; 3-5 control C2; 6 is the C2 interrupt flag and 7
///   the C1 interrupt flag, both read-only and cleared by reading the port's data register. With bit 5 clear, C2 is
///   an input like C1, bit 3 enabling its interrupt and bit 4 picking its edge. With bits 5 and 4 set, C2 outputs bit
///   3. With bit 5 set and bit 4 clear, C2 is a strobe: it goes low on a read of port A's data (CA2) or a write of
///   port B's data (CB2), and returns high on C1's active edge (bit 3 clear, the handshake) or after one cycle (bit 3
///   set, the pulse).
///  </para>
///  <para>
///   The machine calls <see cref="Tick"/> once a cycle, after the devices that watch C2, to end a pulse; so a pulse
///   is low for the rest of the cycle of its access, as those devices see it.
///  </para>
/// </remarks>
internal sealed class ReferencePia6821
{
    private ReferencePia6821Port _a;
    private ReferencePia6821Port _b;

    /// <summary>
    ///  Creates a reset PIA.
    /// </summary>
    public ReferencePia6821() => Reset();

    /// <summary>
    ///  Gets or sets the levels on port A's pins from outside, which a read sees on its input bits.
    /// </summary>
    public byte PortAInput { get; set; } = 0xFF;

    /// <summary>
    ///  Gets or sets the levels on port B's pins from outside, which a read sees on its input bits.
    /// </summary>
    public byte PortBInput { get; set; } = 0xFF;

    /// <summary>
    ///  Gets what port A drives: the output register on output pins, and high on input pins, as pull-ups leave them.
    /// </summary>
    public byte PortAOutput => (byte)((_a.Output & _a.Direction) | ~_a.Direction);

    /// <summary>
    ///  Gets the output register on output pins, and high (released) on three-state input pins.
    /// </summary>
    /// <remarks>
    ///  High on an input is a release sentinel, not an internal pull-up or a physical pin level. Use
    ///  <see cref="PortBDirection"/> to distinguish driven pins. Port B inputs have no internal pull-ups
    ///  (Motorola MC6821 data sheet, Peripheral Interface B).
    /// </remarks>
    public byte PortBOutput => (byte)((_b.Output & _b.Direction) | ~_b.Direction);

    /// <summary>
    ///  Gets port A's direction register; a set bit is an output.
    /// </summary>
    public byte PortADirection => _a.Direction;

    /// <summary>
    ///  Gets port B's direction register; a set bit is an output.
    /// </summary>
    public byte PortBDirection => _b.Direction;

    /// <summary>
    ///  Gets control register A, its interrupt flags included.
    /// </summary>
    public byte ControlA => _a.Control;

    /// <summary>
    ///  Gets control register B, its interrupt flags included.
    /// </summary>
    public byte ControlB => _b.Control;

    /// <summary>
    ///  Gets the level CA2 outputs; high while it is an input.
    /// </summary>
    public bool CA2Output => _a.C2Out;

    /// <summary>
    ///  Gets the level CB2 outputs; high while it is an input.
    /// </summary>
    public bool CB2Output => _b.C2Out;

    /// <summary>
    ///  Gets a count that changes whenever what the PIA drives may have changed: <see cref="PortAOutput"/>,
    ///  <see cref="PortBOutput"/>, <see cref="CA2Output"/> or <see cref="CB2Output"/>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A machine that wires the outputs to other devices can skip doing so while the count is the one it last saw.
    ///   The count can change without an output changing, but an output never changes without the count.
    ///  </para>
    /// </remarks>
    public uint OutputVersion { get; private set; }

    /// <summary>
    ///  Gets whether IRQA is asserted.
    /// </summary>
    public bool InterruptA => _a.Interrupt;

    /// <summary>
    ///  Gets whether IRQB is asserted.
    /// </summary>
    public bool InterruptB => _b.Interrupt;

    /// <summary>
    ///  Gets or sets the level on CA1, setting its flag on the active edge.
    /// </summary>
    public bool CA1
    {
        get => _a.C1;
        set
        {
            // An active edge returns a strobe that waits for it.
            bool c2 = _a.C2Out;
            _a.SetC1(value);
            if (_a.C2Out != c2) { OutputVersion++; }
        }
    }

    /// <summary>
    ///  Gets or sets the level on CB1, setting its flag on the active edge.
    /// </summary>
    public bool CB1
    {
        get => _b.C1;
        set
        {
            bool c2 = _b.C2Out;
            _b.SetC1(value);
            if (_b.C2Out != c2) { OutputVersion++; }
        }
    }

    /// <summary>
    ///  Gets or sets the level driven into CA2 while it is an input, setting its flag on the active edge.
    /// </summary>
    public bool CA2
    {
        get => _a.C2In;
        set => _a.SetC2(value);
    }

    /// <summary>
    ///  Gets or sets the level driven into CB2 while it is an input, setting its flag on the active edge.
    /// </summary>
    public bool CB2
    {
        get => _b.C2In;
        set => _b.SetC2(value);
    }

    /// <summary>
    ///  Reads a register as the CPU does, clearing a port's flags when its data register is read.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A 6502 held by RDY reads again on every held cycle. Repeated reads act as one: the flags are already clear
    ///   and a handshake strobe already low; a pulse starts again with each read, so CA2 stays low until the reads
    ///   stop, as on the chip. The chip also keeps a C1 edge from setting a flag until it is
    ///   deselected (Motorola MC6821 data sheet); this model sets the flag on such an edge, and the next read
    ///   clears it.
    ///  </para>
    /// </remarks>
    /// <param name="register">The register select, 0-3.</param>
    /// <returns>The value.</returns>
    public byte Read(int register)
    {
        switch (register & 3)
        {
            case 0:
                if ((_a.Control & ReferencePia6821Port.DataRegister) == 0)
                {
                    return _a.Direction;
                }

                // Port A reads its pins, output pins included.
                byte a = (byte)((_a.Output & _a.Direction) | (PortAInput & ~_a.Direction));
                _a.ClearFlags();
                bool c2 = _a.C2Out;
                _a.Strobe();
                if (_a.C2Out != c2) { OutputVersion++; }
                return a;
            case 1:
                return _a.Control;
            case 2:
                if ((_b.Control & ReferencePia6821Port.DataRegister) == 0)
                {
                    return _b.Direction;
                }

                // Port B reads its output register on output pins.
                byte b = (byte)((_b.Output & _b.Direction) | (PortBInput & ~_b.Direction));
                _b.ClearFlags();
                return b;
            default:
                return _b.Control;
        }
    }

    /// <summary>
    ///  Reads a register without side effects.
    /// </summary>
    /// <param name="register">The register select, 0-3.</param>
    /// <returns>The value.</returns>
    public byte Peek(int register) => (register & 3) switch
    {
        0 => (_a.Control & ReferencePia6821Port.DataRegister) == 0
            ? _a.Direction
            : (byte)((_a.Output & _a.Direction) | (PortAInput & ~_a.Direction)),
        1 => _a.Control,
        2 => (_b.Control & ReferencePia6821Port.DataRegister) == 0
            ? _b.Direction
            : (byte)((_b.Output & _b.Direction) | (PortBInput & ~_b.Direction)),
        _ => _b.Control
    };

    /// <summary>
    ///  Inspects a register with current external pin levels without sampling edges or changing stored inputs.
    /// </summary>
    /// <param name="register">The register select, 0-3.</param>
    /// <param name="portAInput">The external port A levels.</param>
    /// <param name="portBInput">The external port B levels.</param>
    /// <returns>The value.</returns>
    public byte Peek(int register, byte portAInput, byte portBInput) => (register & 3) switch
    {
        0 when (_a.Control & ReferencePia6821Port.DataRegister) != 0 =>
            (byte)((_a.Output & _a.Direction) | (portAInput & ~_a.Direction)),
        2 when (_b.Control & ReferencePia6821Port.DataRegister) != 0 =>
            (byte)((_b.Output & _b.Direction) | (portBInput & ~_b.Direction)),
        _ => Peek(register)
    };

    /// <summary>
    ///  Writes a register as the CPU does.
    /// </summary>
    /// <param name="register">The register select, 0-3.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        OutputVersion++;
        switch (register & 3)
        {
            case 0:
                if ((_a.Control & ReferencePia6821Port.DataRegister) == 0) { _a.Direction = value; }
                else { _a.Output = value; }
                return;
            case 1:
                _a.WriteControl(value);
                return;
            case 2:
                if ((_b.Control & ReferencePia6821Port.DataRegister) == 0)
                {
                    _b.Direction = value;
                    return;
                }

                _b.Output = value;
                _b.Strobe();
                return;
            default:
                _b.WriteControl(value);
                return;
        }
    }

    /// <summary>
    ///  Advances one cycle, ending a C2 pulse. It does nothing unless a pulse is under way.
    /// </summary>
    /// <returns>Whether a pulse ended, taking <see cref="CA2Output"/> or <see cref="CB2Output"/> high.</returns>
    public bool Tick() => (_a.Pulse || _b.Pulse) && EndPulses();

    /// <summary>
    ///  Clears every register, as the RESET line does; the control lines become inputs.
    /// </summary>
    public void Reset()
    {
        _a = new ReferencePia6821Port { C1 = _a.C1, C2In = _a.C2In };
        _b = new ReferencePia6821Port { C1 = _b.C1, C2In = _b.C2In };
        _a.C2Out = true;
        _b.C2Out = true;
        OutputVersion++;
    }

    // Out of line, so the check in Tick stays small enough to inline into every machine's cycle.
    private bool EndPulses()
    {
        _a.EndPulse();
        _b.EndPulse();
        OutputVersion++;
        return true;
    }
}
