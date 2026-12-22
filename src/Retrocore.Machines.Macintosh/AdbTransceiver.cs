// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.Pic1650;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The Macintosh SE's Apple Desktop Bus transceiver: a PIC1654 that runs Apple's firmware, 342S0440-B, between the
///  VIA's shift register and the bus, with the keyboard and the mouse on it.
/// </summary>
/// <remarks>
///  <para>
///   The VIA says what the byte in its shift register is with two lines, the transceiver's state [1] [2]: 0, a new
///   command; 1 and 2, an even and an odd byte of its data; and 3, idle, when the transceiver repeats the last Talk by
///   itself and sends the VIA the command again once a device answers it. The prototype's manual has it repeat every
///   16.7 ms [2]; this firmware does every 10. The transceiver clocks each byte, and its interrupt line says at the end
///   of one that no more came, or that a device asks for service.
///  </para>
///  <para>
///   Which of its pins is which is in no document of the Macintosh SE's. The Front Desk Bus modem of 1984 [3] has the
///   PIC1654's supply, reset and clock pins [4], and by its pinout RB0 and RB1 are the state, RB2 the shift clock, RB3
///   the data and RB4 the interrupt. The firmware uses the last three so, but takes the state from RA0 and RA1, and
///   drives the bus from RA3, which it also reads, and with the opposite level from RA2, which a transistor inverts
///   [1, figure 8-2]. It tests RB0 and RB1 only to raise the interrupt for a repeated Talk's data while both are high,
///   as they are in state 3; here they are taken to be the state still. It never looks at its count of an outside
///   signal, so nothing is connected to that pin here.
///  </para>
///  <para>
///   The clock is the board's 3.672 MHz [1]. A machine cycle is eight periods of it, about 2.2 microseconds, which
///   makes the firmware's bits 100 microseconds long with 35 or 65 of them low, as the bus's are; the manual gives
///   this part's fastest cycle as 2 microseconds [4].
///  </para>
///  <para>
///   References: [1] <em>Guide to the Macintosh Family Hardware</em>, second edition (Apple, 1990), chapters 4 and 8;
///   [2] <em>Freeport Prototype Developer Manual</em> (Apple, July 1986), "Data Transfer Mechanism"; [3] <em>Front Desk
///   Bus</em>, revision 3.1 (Apple, October 1984), the appendix on the modem's interface; [4] <em>PIC Series
///   Microcomputer Data Manual</em> (General Instrument, 1983).
///  </para>
/// </remarks>
public sealed class AdbTransceiver : IPic1654Pins
{
    /// <summary>
    ///  The firmware's size: 512 words of 12 bits, low byte first.
    /// </summary>
    public const int FirmwareSize = 0x400;

    /// <summary>
    ///  The state in which the transceiver polls the bus by itself.
    /// </summary>
    internal const int IdleState = 3;

    // Eight periods of 3.672 MHz are 17 1/15 of the 68000's clocks: time here is counted in fifteenths of a clock.
    private const ulong Fraction = 15;
    private const ulong CycleFractions = 256;

    private const byte StateLines = 0x03;
    private const byte BusOutputInverted = 0x04;
    private const byte BusLine = 0x08;
    private const byte ShiftClock = 0x04;
    private const byte ShiftData = 0x08;
    private const byte Interrupt = 0x10;

    private readonly Via6522 _via;
    private readonly AdbBus _bus = new(MacintoshMachine.ClocksPerSecond / 1e6);
    private readonly Pic1654Processor<AdbTransceiver> _chip;
    private ulong _next;
    private bool _dataFromVia = true;

    /// <summary>
    ///  Creates the transceiver at power-up.
    /// </summary>
    /// <param name="via">The VIA whose CB1 and CB2 it is on.</param>
    /// <param name="firmware">Its ROM, 1K, copied.</param>
    /// <exception cref="ArgumentException"><paramref name="firmware"/> is not 1K of 12-bit words.</exception>
    internal AdbTransceiver(Via6522 via, ReadOnlySpan<byte> firmware)
    {
        if (firmware.Length != FirmwareSize)
        {
            throw new ArgumentException("The Apple Desktop Bus transceiver's ROM is 1K.", nameof(firmware));
        }

        Span<ushort> words = stackalloc ushort[FirmwareSize / 2];
        for (int i = 0; i < words.Length; i++)
        {
            words[i] = BinaryPrimitives.ReadUInt16LittleEndian(firmware[(i * 2)..]);
        }

        _via = via;
        _bus.Connect(Keyboard);
        _bus.Connect(Mouse);
        _chip = new(words, this);
    }

    /// <summary>
    ///  Gets the keyboard, at address 2.
    /// </summary>
    public AdbKeyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the mouse, at address 3.
    /// </summary>
    public AdbMouse Mouse { get; } = new();

    /// <summary>
    ///  Gets the bus.
    /// </summary>
    public AdbBus Bus => _bus;

    /// <summary>
    ///  Gets the microcontroller.
    /// </summary>
    public Pic1654Processor<AdbTransceiver> Chip => _chip;

    /// <summary>
    ///  Gets or sets the state the VIA drives, 0 to 3: ST0, its PB4, in bit 0 and ST1, its PB5, in bit 1.
    /// </summary>
    internal int State { get; set; } = IdleState;

    /// <summary>
    ///  Gets whether the interrupt line, the VIA's PB3, is low.
    /// </summary>
    public bool InterruptRequested { get; private set; }

    /// <summary>
    ///  Resets the microcontroller, whose reset pin is on the board's reset line [3].
    /// </summary>
    internal void Reset() => _chip.Reset();

    /// <summary>
    ///  Runs the microcontroller and the bus to a clock.
    /// </summary>
    /// <param name="clock">The 68000 clocks since power-up.</param>
    internal void RunTo(ulong clock)
    {
        ulong end = clock * Fraction;
        while (_next <= end)
        {
            _bus.Run(_next / Fraction);
            _next += (ulong)_chip.Step() * CycleFractions;
        }
    }

    /// <inheritdoc/>
    byte IPic1654Pins.ReadA() => (byte)(State | BusOutputInverted | (_bus.Line ? BusLine : 0));

    /// <inheritdoc/>
    void IPic1654Pins.WriteA(byte value) =>
        _bus.HostPullsLow = (value & (BusOutputInverted | BusLine)) != BusLine;

    /// <inheritdoc/>
    byte IPic1654Pins.ReadB() =>
        (byte)((0xFF & ~StateLines & ~ShiftData) | State | (!_via.CB2IsOutput || _dataFromVia ? ShiftData : 0));

    /// <inheritdoc/>
    void IPic1654Pins.WriteB(byte value)
    {
        // The data line settles before the clock's edge.
        bool data = (value & ShiftData) != 0;
        bool clock = (value & ShiftClock) != 0;
        if (_via.CB2 != data) { _via.CB2 = data; }
        if (_via.CB1 != clock)
        {
            // The VIA puts a bit out as the clock falls; the one here has it before the fall, and the next after it.
            if (!clock) { _dataFromVia = _via.CB2Output; }
            _via.CB1 = clock;
        }

        InterruptRequested = (value & Interrupt) == 0;
    }
}
