// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  The Dragon 64's RS-232 port: a 6551 ACIA with its 1.8432 MHz crystal at <c>$FF04-$FF07</c>, whose interrupt drives
///  the CPU's IRQ.
/// </summary>
/// <remarks>
///  <para>
///   From sheet 3 of Dragon Data's drawing CD 41505 and appendix 5 of <i>Inside the Dragon</i>. The seven-pin socket has
///   the two data lines, DTR out and CTS in; the board ties DCD and DSR low. What is at the other end here is always
///   ready, so CTS is low.
///  </para>
///  <para>
///   The drawing has Synertek's SY6551, whose DTR bit stops the receiver and the interrupts alone, where the book says an
///   R6551. The ROM needs the drawing's: it sends with DTR off, and turns it on only to wait for a character.
///  </para>
///  <para>
///   What the program sends goes to <see cref="Device"/> and to <see cref="Transmitted"/>, and <see cref="Sender"/>, the
///   other end, sends the host's characters while the receiver is on and has room, as DTR would have it do.
///  </para>
/// </remarks>
public sealed class DragonSerialPort : ISerialLine
{
    /// <summary>
    ///  Creates the port.
    /// </summary>
    /// <param name="timeRate">The rate of the machine's time units.</param>
    internal DragonSerialPort(ClockRate timeRate)
    {
        Acia = new(timeRate) { TransmitterNeedsDtr = false, Transmitted = Send };
        Sender = new(this, CocoTiming.UnitsPerSlowCycle);
        Device.Input = Sender;
    }

    /// <summary>
    ///  Gets the ACIA.
    /// </summary>
    public Acia6551 Acia { get; }

    /// <summary>
    ///  Gets the port's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.SerialPort(
        "serial",
        "Serial port",
        "Dragon 64 RS-232 port",
        "6551 ACIA at $FF04");

    /// <summary>
    ///  Gets the far end of the line, which sends the host's characters.
    /// </summary>
    public SerialSender Sender { get; }

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the CPU cycles, at the slow rate, one character takes at the ACIA's programmed rate and format.
    /// </summary>
    public int CyclesPerCharacter =>
        (Acia.CyclesPerCharacter + CocoTiming.UnitsPerSlowCycle - 1) / CocoTiming.UnitsPerSlowCycle;

    /// <inheritdoc/>
    public bool CanReceive => Acia.CanReceive;

    /// <inheritdoc/>
    public void Receive(byte value) => Acia.Receive(value);

    /// <summary>
    ///  Gets whether the ACIA interrupts.
    /// </summary>
    internal bool Interrupt => Acia.Interrupt;

    /// <summary>
    ///  Advances the ACIA and the far end of its line.
    /// </summary>
    /// <param name="units">The cycle's time units.</param>
    internal void Tick(int units)
    {
        Sender.Advance(units);
        Acia.Advance(units);
    }

    /// <summary>
    ///  Resets the ACIA, as RESET does. The far end of the line keeps what waits there.
    /// </summary>
    internal void Reset() => Acia.Reset();

    private void Send(byte value)
    {
        Device.Send(value);
        Transmitted?.Invoke(value);
    }
}
