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
///   Control words: bit 0 clear is the vector; <c>$xF</c> sets the mode in bits 6-7, and mode 3 takes the
///   direction of each bit next (1 input); <c>$x7</c> is the interrupt control word (bit 7 enable, bit 6 AND, bit 5
///   active high, bit 4 the mask follows, whose set bits are not watched); <c>$x3</c> sets only the enable. In
///   mode 3 the port interrupts when the watched inputs become active: any of them, or with AND all. Port A
///   outranks port B. The handshake strobes are not connected here, so modes 1 and 2 never interrupt.
///  </para>
///  <para>
///   A mode 3 interrupt comes only when the inputs change so that the condition goes from false to true: "A Mode 3
///   interrupt will be generated only if the result of a Mode 3 logical operation changes from false to true" (Zilog's
///   Z80-PIO Technical Manual, 1977, section 5.4). So writing the interrupt control word or the mask while the
///   condition already holds does not interrupt, nor does any other control word; the port waits for the inputs to
///   make the condition false and then true again.
///   The condition becoming true makes an interrupt pending whether or not the port's interrupt is enabled; it reaches
///   the CPU once it is ("If an interrupt is pending when the enable flag is set, it will then be enabled onto the CPU
///   interrupt request line", section 4.4). Only an interrupt control word with bit 4 set, the mask following, resets
///   a pending interrupt, and its enable takes effect once the mask is written (section 7.2).
///  </para>
/// </remarks>
public sealed class Z80Pio : IZ80DaisyDevice
{
    private readonly Z80PioPort[] _ports;

    /// <summary>
    ///  Creates the PIO.
    /// </summary>
    /// <param name="inputA">Reads port A's input pins.</param>
    /// <param name="inputB">Reads port B's input pins.</param>
    /// <param name="outputB">Takes what port B outputs.</param>
    public Z80Pio(Func<byte> inputA, Func<byte> inputB, Action<byte>? outputB = null)
    {
        _ports = [new(inputA, sink: null), new(inputB, outputB)];
    }

    /// <summary>
    ///  Gets a port's mode, 0-3.
    /// </summary>
    /// <param name="port">0 for A, 1 for B.</param>
    /// <returns>The mode.</returns>
    public int Mode(int port) => _ports[port].Mode;

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">0 A data, 1 B data, 2 A control, 3 B control.</param>
    /// <returns>The value.</returns>
    public byte Read(int register)
    {
        Z80PioPort port = _ports[register & 1];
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
        foreach (Z80PioPort port in _ports)
        {
            port.Mode = 1;
            port.Direction = 0xFF;
            port.Mask = 0xFF;
            port.AwaitingDirection = false;
            port.AwaitingMask = false;
            port.Enabled = false;
            port.EnableAfterMask = false;
            port.Matched = false;
            port.Pending = false;
            port.InService = false;
        }
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">0 A data, 1 B data, 2 A control, 3 B control.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        Z80PioPort port = _ports[register & 1];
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
            port.Enabled = port.EnableAfterMask;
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
            port.Enabled = !port.AwaitingMask && (value & 0x80) != 0;
            port.EnableAfterMask = (value & 0x80) != 0;
            if (port.AwaitingMask) { port.Pending = false; }
            port.Matched = Matches(port);
        }
        else if ((value & 0x0F) == 0x03)
        {
            port.Enabled = (value & 0x80) != 0;
        }
    }

    /// <summary>
    ///  Watches the bit control ports' inputs, interrupting when their condition becomes true.
    /// </summary>
    public void Tick()
    {
        foreach (Z80PioPort port in _ports)
        {
            if (port.Mode != 3) { continue; }
            bool match = Matches(port);
            if (match && !port.Matched && !port.AwaitingMask) { port.Pending = true; }
            port.Matched = match;
        }
    }

    // Whether a port's watched inputs satisfy its condition: any of them active, or with AND all.
    private static bool Matches(Z80PioPort port)
    {
        byte watched = (byte)(port.Direction & ~port.Mask);
        if (watched == 0) { return false; }
        byte active = (byte)((port.High ? port.Input() : ~port.Input()) & watched);
        return port.All ? active == watched : active != 0;
    }

    /// <inheritdoc/>
    public byte? PendingVector
    {
        get
        {
            foreach (Z80PioPort port in _ports)
            {
                if (port.InService) { return null; }
                if (port.Pending && port.Enabled) { return port.Vector; }
            }

            return null;
        }
    }

    /// <inheritdoc/>
    public bool InService => _ports[0].InService || _ports[1].InService;

    /// <inheritdoc/>
    void IZ80DaisyDevice.Acknowledge()
    {
        Z80PioPort port = _ports[0].Pending && _ports[0].Enabled ? _ports[0] : _ports[1];
        port.Pending = false;
        port.InService = true;
    }

    /// <inheritdoc/>
    void IZ80DaisyDevice.ReturnFromInterrupt()
    {
        Z80PioPort port = _ports[0].InService ? _ports[0] : _ports[1];
        port.InService = false;
    }
}
