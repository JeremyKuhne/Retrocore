// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Cop400;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa's two COP421s, both running Apple's 341-0064A firmware: the I/O board's, which reads the mouse, keeps the
///  clock, switches the power and talks to the 68000 through the keyboard VIA, and the keyboard's, which scans the
///  keys and sends them to the I/O board's COP over the keyboard line.
/// </summary>
/// <remarks>
///  <para>
///   The wiring is MAME's (<c>lisa.cpp</c>) but for the keyboard line and the keyboard's L port (below). The I/O
///   board's COP reads and drives the keyboard VIA's port A on its L port, reads the VIA's CA2 on SI and drives its
///   CA1 from SO, and drives the keyboard line, low while it has SK high. Its D port switches the power (bit 0),
///   selects what G bits 0-1 read (bits 1-2: the mouse's horizontal lines, its vertical lines, its button, or the
///   keyboard line with bit 1 high) and drives the VIA's PB6 (bit 3). G3 reads the power button, 0 while it is
///   pressed and for 5 ms after the COP turns the power on; G2 reads 1. While the COP drives no L port, the VIA's
///   port A inputs read 0, as in MAME.
///  </para>
///  <para>
///   The keyboard's COP selects a line of the key matrix with D and SK, and reads it on G. While its SO is high, G
///   reads <c>$E</c> with bit 0 the inverse of the keyboard line, and its SK high pulls the line low. Its L port reads
///   the layout's ID (<see cref="KeyboardLayout"/>), which it sends after its reset code, and its SI reads 0.
///  </para>
///  <para>
///   Unlike MAME, which pulls the line low whenever the keyboard's SK is high and reads 1 on its L port, the keyboard
///   only drives the line while SO is high: with MAME's wiring, the keyboard's scan of the half of the matrix SK high
///   selects holds the line low for about 600 µs every 1.2 ms, which the I/O board's COP takes for the keyboard being
///   unplugged (<c>$80 $FD</c>). This way the line carries what the LisaKeys project describes for a real keyboard:
///   the I/O board's COP pulls it low for about 20 µs every millisecond, a keyboard with a code answers about 10 µs
///   later with a start bit and the code's bits, and after its reset it sends <c>$80</c> and the layout's ID
///   (<c>$BF</c> for the US layout).
///  </para>
///  <para>
///   As in MAME, the power button is held for the first 100 ms after power-up, so the Lisa turns itself on.
///  </para>
/// </remarks>
public sealed class LisaCops
{
    /// <summary>
    ///  The US keyboard layout's ID (the LisaKeys project's; its UK layout is <c>$AF</c>, German <c>$AE</c> and French
    ///  <c>$AD</c>).
    /// </summary>
    public const byte UsLayout = 0xBF;

    /// <summary>
    ///  The firmware's size.
    /// </summary>
    public const int RomSize = Cop421Processor<LisaIoCopPins>.RomSize;

    /// <summary>
    ///  The 68000 clocks the power button is held for after power-up: 100 ms.
    /// </summary>
    public const ulong PowerButtonClocks = 509_376;

    /// <summary>
    ///  The 68000 clocks G3 reads 0 for after the COP turns the power on: 5 ms.
    /// </summary>
    public const ulong PowerOnClocks = 25_469;

    /// <summary>
    ///  The keyboard matrix's lines.
    /// </summary>
    public const int KeyLines = 32;

    // A COP cycle is 16 periods of the 3.93216 MHz crystal and a 68000 clock 4 of 20.37504 MHz: 2,653/128 clocks.
    private const ulong ClocksPerCycleTimes128 = 2653;

    private readonly Via6522 _via;
    private readonly byte[] _keys = new byte[KeyLines];
    // Where the I/O board's COP keeps the clock's nibbles and its clock mode, and the mode's bits: power, and the
    // clock running with the timer off.
    private const int ClockNibbles = 0x10;
    private const int ClockMode = 0x3B;
    private const int PowerModeBit = 0b0100;
    private const int TimerOffMode = 0b0001;

    private ulong _clock;
    private ulong _powerButtonRelease = PowerButtonClocks;
    private bool _powerButton;
    private ulong _powerOnRelease;
    private int _select;
    private bool _ioSerialClock;
    private bool _keyboardSerialClock;
    private bool _keyboardSerialOutput;
    private byte _keyboardD;

    /// <summary>
    ///  Creates the COPs, at power-up.
    /// </summary>
    /// <param name="rom">The 1K firmware, 341-0064A, copied.</param>
    /// <param name="keyboardVia">The keyboard VIA, which the I/O board's COP talks to.</param>
    /// <exception cref="ArgumentException"><paramref name="rom"/> is not 1K.</exception>
    public LisaCops(ReadOnlySpan<byte> rom, Via6522 keyboardVia)
    {
        ArgumentNullException.ThrowIfNull(keyboardVia);
        _via = keyboardVia;
        _keys.AsSpan().Fill(0xF);
        IoCop = new Cop421Processor<LisaIoCopPins>(rom, new LisaIoCopPins(this));
        KeyboardCop = new Cop421Processor<LisaKeyboardCopPins>(rom, new LisaKeyboardCopPins(this));
    }

    /// <summary>
    ///  Gets the I/O board's COP.
    /// </summary>
    public Cop421Processor<LisaIoCopPins> IoCop { get; }

    /// <summary>
    ///  Gets the keyboard's COP.
    /// </summary>
    public Cop421Processor<LisaKeyboardCopPins> KeyboardCop { get; }

    /// <summary>
    ///  Sets the real-time clock the I/O board's COP keeps and starts it, with the alarm timer off, as the 68000 does
    ///  with the clock commands (the manual, 2.5.4): <c>$2C</c> (set mode, the clock stopped), the 16 nibbles
    ///  <c>aaaaa y ddd hh mm ss t</c>, then <c>$25</c> (the clock running, the timer off).
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The firmware keeps the nibbles in its RAM from <c>$10</c>, the tenths first and the alarm's top nibble at
    ///   <c>$1F</c>, as the commands leave them, and the mode's low bits at <c>$3B</c>, the power bit (4) kept. Call it
    ///   once the COP has run its start-up, which sets its RAM, such as once the power is on.
    ///  </para>
    /// </remarks>
    /// <param name="year">The year's nibble, 0-15: years from 1980.</param>
    /// <param name="day">The day of the year, 1-366.</param>
    /// <param name="hour">The hour, 0-23.</param>
    /// <param name="minute">The minute, 0-59.</param>
    /// <param name="second">The second, 0-59.</param>
    /// <param name="tenths">The tenths of a second, 0-9.</param>
    /// <exception cref="ArgumentOutOfRangeException">A value is out of its range.</exception>
    public void SetClock(int year, int day, int hour, int minute, int second, int tenths)
    {
        Range(year, 0, 15);
        Range(day, 1, 366);
        Range(hour, 0, 23);
        Range(minute, 0, 59);
        Range(second, 0, 59);
        Range(tenths, 0, 9);
        static void Range(
            int value,
            int minimum,
            int maximum,
            [CallerArgumentExpression(nameof(value))] string? name = null)
        {
            ArgumentOutOfRangeException.ThrowIfLessThan(value, minimum, name);
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, maximum, name);
        }

        Span<byte> ram = IoCop.Ram;
        ReadOnlySpan<int> nibbles =
        [
            tenths, second % 10, second / 10, minute % 10, minute / 10, hour % 10, hour / 10,
            day % 10, day / 10 % 10, day / 100, year, 0, 0, 0, 0, 0
        ];

        for (int index = 0; index < nibbles.Length; index++) { ram[ClockNibbles + index] = (byte)nibbles[index]; }
        ram[ClockMode] = (byte)((ram[ClockMode] & PowerModeBit) | TimerOffMode);
    }

    /// <summary>
    ///  Gets whether the I/O board's COP has the power on. Until it does, the 68000 waits in reset (see
    ///  <see cref="LisaMachine"/>).
    /// </summary>
    public bool PowerOn { get; private set; }

    /// <summary>
    ///  Gets whether the I/O board's COP drives the VIA's PB6 high (its D3).
    /// </summary>
    public bool CopReady { get; private set; }

    /// <summary>
    ///  Gets or sets whether the power button is pressed. It reads pressed for the first
    ///  <see cref="PowerButtonClocks"/> after power-up unless set.
    /// </summary>
    public bool PowerButtonPressed
    {
        get => _powerButton || _clock < _powerButtonRelease;
        set
        {
            _powerButton = value;
            _powerButtonRelease = 0;
        }
    }

    /// <summary>
    ///  Gets or sets the mouse's horizontal lines, in bits 0-1 as the I/O board's COP reads them.
    /// </summary>
    public byte MouseHorizontal { get; set; }

    /// <summary>
    ///  Gets or sets the mouse's vertical lines, in bits 0-1 as the I/O board's COP reads them.
    /// </summary>
    public byte MouseVertical { get; set; }

    /// <summary>
    ///  Gets or sets whether the mouse button is pressed.
    /// </summary>
    public bool MouseButtonPressed { get; set; }

    /// <summary>
    ///  Gets the key matrix: 32 lines of four keys, a key's bit 0 while it is pressed. Line <c>$10</c> + n is read
    ///  with SK low and D at n, line n with SK high.
    /// </summary>
    public Span<byte> Keys => _keys;

    /// <summary>
    ///  Gets or sets the keyboard layout's ID, which the keyboard's COP reads on its L port and sends after its reset
    ///  code: <see cref="UsLayout"/> by default.
    /// </summary>
    public byte KeyboardLayout { get; set; } = UsLayout;

    /// <summary>
    ///  Gets whether the keyboard line is high: the I/O board's COP doesn't have SK high, and the keyboard's doesn't
    ///  have both SO and SK high.
    /// </summary>
    public bool KeyboardLine => !(_ioSerialClock || (_keyboardSerialOutput && _keyboardSerialClock));

    /// <summary>
    ///  Gets the instruction cycles run since power-up.
    /// </summary>
    public ulong Cycles => IoCop.Cycles;

    private ulong _cachedCycles;
    private ulong _nextCycleClock = (ClocksPerCycleTimes128 + 127) >> 7;

    /// <summary>
    ///  Gets the 68000 clock the next cycle ends at.
    /// </summary>
    public ulong NextCycleClock
    {
        get
        {
            ulong cycles = IoCop.Cycles;
            if (cycles != _cachedCycles)
            {
                _cachedCycles = cycles;
                _nextCycleClock = (((cycles + 1) * ClocksPerCycleTimes128) + 127) >> 7;
            }

            return _nextCycleClock;
        }
    }

    /// <summary>
    ///  Runs both COPs one instruction cycle, the one ending at <see cref="NextCycleClock"/>.
    /// </summary>
    public void Step()
    {
        _clock = NextCycleClock;
        IoCop.Step();
        KeyboardCop.Step();
        ulong cycles = IoCop.Cycles;
        _cachedCycles = cycles;
        _nextCycleClock = (((cycles + 1) * ClocksPerCycleTimes128) + 127) >> 7;
    }

    /// <summary>
    ///  Reads the I/O board's COP's L port: what the keyboard VIA's port A drives.
    /// </summary>
    /// <returns>The pins' levels.</returns>
    internal byte ReadIoL() => _via.PortAOutput;

    /// <summary>
    ///  Drives the keyboard VIA's port A inputs from the I/O board's COP's L port.
    /// </summary>
    /// <param name="value">Q, or 0 while the COP doesn't drive the port.</param>
    internal void WriteIoL(byte value)
    {
        if (_via.PortAInput != value)
        {
            _via.PortAInput = value;
        }
    }

    /// <summary>
    ///  Reads the I/O board's COP's G port.
    /// </summary>
    /// <returns>The power button on bit 3, 1 on bit 2, and what D selects on bits 0-1.</returns>
    internal byte ReadIoG()
    {
        int g = (PowerButtonPressed || _clock < _powerOnRelease ? 0 : 8) | 4;
        g |= _select switch
        {
            0 => MouseHorizontal & 3,
            1 => MouseVertical & 3,
            2 => MouseButtonPressed ? 2 : 3,
            _ => KeyboardLine ? 3 : 2
        };

        return (byte)g;
    }

    /// <summary>
    ///  Takes the I/O board's COP's D port: the power, the G select and PB6.
    /// </summary>
    /// <param name="value">The levels, in bits 0-3.</param>
    internal void WriteIoD(byte value)
    {
        bool on = (value & 1) != 0;
        if (on && !PowerOn)
        {
            _powerOnRelease = _clock + PowerOnClocks;
        }

        PowerOn = on;
        _select = (value >> 1) & 3;
        CopReady = (value & 8) != 0;
        byte portB = (byte)((_via.PortBInput & ~0x40) | (CopReady ? 0x40 : 0));
        if (_via.PortBInput != portB)
        {
            _via.PortBInput = portB;
        }
    }

    /// <summary>
    ///  Reads the I/O board's COP's SI: the keyboard VIA's CA2.
    /// </summary>
    /// <returns>The level.</returns>
    internal bool ReadIoSI() => _via.CA2Output;

    /// <summary>
    ///  Drives the keyboard VIA's CA1 from the I/O board's COP's SO.
    /// </summary>
    /// <param name="level">The level.</param>
    internal void WriteIoSO(bool level)
    {
        if (_via.CA1 != level)
        {
            _via.CA1 = level;
        }
    }

    /// <summary>
    ///  Takes the I/O board's COP's SK, which pulls the keyboard line low.
    /// </summary>
    /// <param name="level">The level.</param>
    internal void WriteIoSK(bool level) => _ioSerialClock = level;

    /// <summary>
    ///  Reads the keyboard's COP's G port.
    /// </summary>
    /// <returns>The selected key line, or, while SO is high, <c>$E</c> and the inverse keyboard line.</returns>
    internal byte ReadKeyboardG() => _keyboardSerialOutput
        ? (byte)(0xE | (KeyboardLine ? 0 : 1))
        : _keys[(_keyboardSerialClock ? 0 : 0x10) | _keyboardD];

    /// <summary>
    ///  Takes the keyboard's COP's D port, which selects a key line.
    /// </summary>
    /// <param name="value">The levels, in bits 0-3.</param>
    internal void WriteKeyboardD(byte value) => _keyboardD = (byte)(value & 0xF);

    /// <summary>
    ///  Takes the keyboard's COP's SO, which switches what G reads and lets SK drive the keyboard line.
    /// </summary>
    /// <param name="level">The level.</param>
    internal void WriteKeyboardSO(bool level) => _keyboardSerialOutput = level;

    /// <summary>
    ///  Takes the keyboard's COP's SK, which selects a half of the key matrix and, while SO is high, pulls the keyboard
    ///  line low.
    /// </summary>
    /// <param name="level">The level.</param>
    internal void WriteKeyboardSK(bool level) => _keyboardSerialClock = level;

    /// <summary>
    ///  Reads the keyboard's COP's L port.
    /// </summary>
    /// <returns>The layout's ID.</returns>
    internal byte ReadKeyboardL() => KeyboardLayout;
}
