// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Z80 PIO: two 8-bit ports, A and B, each in output (mode 0), input (1), bidirectional (2) or bit control
///  (3) mode, with an interrupt vector each.
/// </summary>
/// <remarks>
///  <para>
///   Control words: bit 0 clear is the vector; <c>$xF</c> sets the mode in bits 6-7, and mode 3 takes the direction of
///   each bit next (1 input); <c>$x7</c> is the interrupt control word (bit 7 enable, bit 6 AND, bit 5 active high, bit
///   4 the mask follows, whose set bits are not watched); <c>$x3</c> sets only the enable. In mode 3 the port
///   interrupts when the watched inputs make its condition true: any of them active, or with AND all. Port A outranks
///   port B. Of the handshake, only port B's strobe is here (<see cref="StrobeB"/>), for output, so a port in mode 1 or 2
///   never interrupts, nor does port A in mode 0.
///  </para>
///  <para>
///   A mode 3 interrupt comes only when the inputs change so that the condition goes from false to true: "A Mode 3
///   interrupt will be generated only if the result of a Mode 3 logical operation changes from false to true" (Zilog's
///   Z80-PIO Technical Manual, 1977, section 5.4). So writing the interrupt control word or the mask while the
///   condition already holds does not interrupt, nor does any other control word; the port waits for the inputs to make
///   the condition false and then true again. The condition becoming true makes an interrupt pending whether or not the
///   port's interrupt is enabled; it reaches the CPU once it is ("If an interrupt is pending when the enable flag is
///   set, it will then be enabled onto the CPU interrupt request line", section 4.4). Among control words, only an
///   interrupt control word with bit 4 set, the mask following, resets a pending interrupt, and none is latched until
///   that mask is written (section 7.2: "interrupts are enabled by the rising edge of the first M1 following the
///   setting of the mask"; that M1 is not modeled).
///  </para>
/// </remarks>
public sealed class Z80Pio : IZ80DaisyDevice
{
    private readonly Z80PioPort _portA;
    private readonly Z80PioPort _portB;
    private int _mode3Mask;
    private int _enabledPendingMask;
    private int _inServiceMask;

    /// <summary>
    ///  Creates the PIO.
    /// </summary>
    /// <param name="inputA">Reads port A's input pins.</param>
    /// <param name="inputB">Reads port B's input pins.</param>
    /// <param name="outputB">Takes what port B outputs.</param>
    public Z80Pio(Func<byte> inputA, Func<byte> inputB, Action<byte>? outputB = null)
    {
        _portA = new(inputA, sink: null);
        _portB = new(inputB, outputB);
    }

    /// <summary>
    ///  Gets a port's mode, 0-3.
    /// </summary>
    /// <param name="port">0 for A, 1 for B.</param>
    /// <returns>The mode.</returns>
    public int Mode(int port) => port switch
    {
        0 => _portA.Mode,
        1 => _portB.Mode,
        _ => throw new ArgumentOutOfRangeException(nameof(port))
    };

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">0 A data, 1 B data, 2 A control, 3 B control.</param>
    /// <returns>The value.</returns>
    public byte Read(int register)
    {
        Z80PioPort port = (register & 1) == 0 ? _portA : _portB;
        if ((register & 2) != 0) { return 0xFF; }
        return port.Mode switch
        {
            0 => port.Output,
            3 => (byte)((port.Input() & port.Direction) | (port.Output & ~port.Direction)),
            _ => port.Input()
        };
    }

    /// <summary>
    ///  Reads a register without side effects, for the debugger.
    /// </summary>
    /// <param name="register">0 A data, 1 B data, 2 A control, 3 B control.</param>
    /// <returns>The value.</returns>
    public byte Peek(int register) => Read(register);

    /// <summary>
    ///  Resets the PIO, as the Z80's reset does: both ports go to mode 1, their pins float, and their interrupts are
    ///  disabled and masked. The output latches keep their values, as the chip's do.
    /// </summary>
    public void Reset()
    {
        ResetPort(_portA);
        ResetPort(_portB);
        _mode3Mask = 0;
        _enabledPendingMask = 0;
        _inServiceMask = 0;
    }

    private static void ResetPort(Z80PioPort port)
    {
        port.Mode = 1;
        port.Direction = 0xFF;
        port.Mask = 0xFF;
        port.AwaitingDirection = false;
        port.AwaitingMask = false;
        port.Enabled = false;
        port.Matched = false;
        port.Pending = false;
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">0 A data, 1 B data, 2 A control, 3 B control.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        int bit = 1 << (register & 1);
        Z80PioPort port = (register & 1) == 0 ? _portA : _portB;
        if ((register & 2) == 0)
        {
            port.Output = value;
            if (port.Mode != 1) { port.Sink?.Invoke(value); }
            return;
        }

        if (port.AwaitingDirection)
        {
            port.Direction = value;
            port.AwaitingDirection = false;
            port.Matched = Matches(port);
            return;
        }

        if (port.AwaitingMask)
        {
            port.Mask = value;
            port.AwaitingMask = false;
            port.Matched = Matches(port);
            return;
        }

        if ((value & 1) == 0)
        {
            port.Vector = value;
        }
        else if ((value & 0x0F) == 0x0F)
        {
            port.Mode = value >> 6;
            port.AwaitingDirection = port.Mode == 3;
            port.Matched = port.Mode == 3 && Matches(port);
        }
        else if ((value & 0x0F) == 0x07)
        {
            port.All = (value & 0x40) != 0;
            port.High = (value & 0x20) != 0;
            port.AwaitingMask = (value & 0x10) != 0;
            port.Enabled = (value & 0x80) != 0;
            if (port.AwaitingMask) { port.Pending = false; }
            port.Matched = Matches(port);
        }
        else if ((value & 0x0F) == 0x03)
        {
            port.Enabled = (value & 0x80) != 0;
        }

        SyncPortMasks(bit, port);
    }

    /// <summary>
    ///  Watches the bit control ports' inputs, interrupting when their condition becomes true.
    /// </summary>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void Tick()
    {
        int mask = _mode3Mask;
        if (mask == 0) { return; }
        if ((mask & 1) != 0) { TickPort(1, _portA); }
        if ((mask & 2) != 0) { TickPort(2, _portB); }
    }

    /// <summary>
    ///  Ends a pulse on port B's strobe input, by which what is on an output port (mode 0) says that it has taken the
    ///  character: the port interrupts ("The positive edge of the strobe pulse automatically generates an INT
    ///  request if the interrupt enable flip flop has been set", Zilog's manual, section 5.1). The port in another mode
    ///  ignores it here.
    /// </summary>
    public void StrobeB()
    {
        if (_portB.Mode == 0)
        {
            _portB.Pending = true;
            SyncPortMasks(2, _portB);
        }
    }

    private void TickPort(int bit, Z80PioPort port)
    {
        bool match = Matches(port);
        if (match && !port.Matched && !port.AwaitingMask)
        {
            port.Pending = true;
            if (port.Enabled) { _enabledPendingMask |= bit; }
        }

        port.Matched = match;
    }

    // Whether a port's watched inputs satisfy its condition: any of them active, or with AND all.
    private static bool Matches(Z80PioPort port)
    {
        byte watched = (byte)(port.Direction & ~port.Mask);
        if (watched == 0) { return false; }
        byte input = port.Input();
        byte active = (byte)((port.High ? input : ~input) & watched);
        return port.All ? active == watched : active != 0;
    }

    private void SyncPortMasks(int bit, Z80PioPort port)
    {
        if (port.Mode == 3) { _mode3Mask |= bit; }
        else { _mode3Mask &= ~bit; }

        if (port.Pending && port.Enabled) { _enabledPendingMask |= bit; }
        else { _enabledPendingMask &= ~bit; }
    }

    /// <inheritdoc/>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public int PollInterrupt()
    {
        int mask = _enabledPendingMask | _inServiceMask;
        if (mask == 0) { return -1; }
        if ((_inServiceMask & 1) != 0) { return -2; }
        if ((_enabledPendingMask & 1) != 0) { return _portA.Vector; }
        return (_inServiceMask & 2) != 0 ? -2 : _portB.Vector;
    }

    /// <inheritdoc/>
    public byte? PendingVector => PollInterrupt() is >= 0 and int vector ? (byte)vector : null;

    /// <inheritdoc/>
    public bool InService => _inServiceMask != 0;

    /// <inheritdoc/>
    void IZ80DaisyDevice.Acknowledge()
    {
        if ((_enabledPendingMask & 1) != 0)
        {
            _portA.Pending = false;
            _enabledPendingMask &= ~1;
            _inServiceMask |= 1;
        }
        else if ((_enabledPendingMask & 2) != 0)
        {
            _portB.Pending = false;
            _enabledPendingMask &= ~2;
            _inServiceMask |= 2;
        }
    }

    /// <inheritdoc/>
    void IZ80DaisyDevice.ReturnFromInterrupt()
    {
        if ((_inServiceMask & 1) != 0)
        {
            _inServiceMask &= ~1;
        }
        else if ((_inServiceMask & 2) != 0)
        {
            _inServiceMask &= ~2;
        }
    }
}
