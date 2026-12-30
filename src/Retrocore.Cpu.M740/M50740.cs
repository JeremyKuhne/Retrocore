// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M740;

/// <summary>
///  Mitsubishi's M50740, a single-chip 740-series microcontroller: 96 bytes of RAM, 3K of ROM, four eight-bit ports,
///  three timers and five interrupts. The Apple IIgs has one for its keyboard, mouse and Apple Desktop Bus.
/// </summary>
/// <remarks>
///  <para>
///   Follows its data sheet in Mitsubishi's <em>Single-Chip 8-Bit Microcomputers Data Book</em> (1984), pages 3-3 to
///   3-14. With a 4K ROM it is the M50741, whose data sheet has not been found: Apple's firmware for that chip uses
///   the same RAM and registers, and starts at <c>$1000</c>.
///  </para>
///  <para>
///   One <see cref="StepCycle"/> is a cycle of the internal clock, four of the oscillator's; the timers count every
///   sixteen of the oscillator's. An access of the I/O expander's addresses, <c>$D0</c> to <c>$DF</c>, takes twice as
///   long.
///  </para>
///  <para>
///   Where the data sheet is silent: a write of a timer or prescaler loads its count as well as its latch, which
///   Apple's firmware depends on; the event counter counts the falling edges that request the CNTR interrupt; and
///   addresses with nothing at them read all ones, the I/O expander's too. The pulse output mode counts but does not
///   drive the CNTR pin, and the processor mode bits do nothing.
///  </para>
///  <para>
///   After <c>STP</c>, timers 1 and 2 count again as soon as the oscillator restarts, as the data sheet's Fig. 4 has
///   them, straight from its divider; the software manual says that only timer X's registers change. A <c>BBC</c> or
///   <c>BBS</c> right after a write of an interrupt request bit sees the new value, where the manual (section 4.2) says
///   the old one.
///  </para>
/// </remarks>
/// <typeparam name="TPins">What the ports connect to.</typeparam>
public sealed class M50740<TPins> where TPins : IM50740Pins
{
    /// <summary>
    ///  The M50740's ROM size.
    /// </summary>
    public const int RomSize = 0xC00;

    /// <summary>
    ///  The M50741's ROM size.
    /// </summary>
    public const int M50741RomSize = 0x1000;

    /// <summary>
    ///  The RAM's size.
    /// </summary>
    public const int RamSize = 0x60;

    private const ushort AddressMask = 0x1FFF;
    private const int CyclesPerCount = 4;

    // The interrupt control register's request and enable bits, and the timer control register's bits.
    private const byte CounterRequest = 0x80;
    private const byte Timer1Request = 0x20;
    private const byte Timer2Request = 0x08;
    private const byte PinRequest = 0x02;
    private const byte InterruptRequests = CounterRequest | Timer1Request | Timer2Request | PinRequest;
    private const byte TimerXRequest = 0x80;
    private const byte TimerXEnable = 0x40;
    private const byte TimerXStop = 0x20;
    private const byte TimerXMode = 0x0C;
    private const byte EventCounterMode = 0x08;
    private const byte PulseWidthMode = 0x0C;

    private readonly byte[] _rom;
    private readonly int _romStart;
    private readonly byte[] _ram = new byte[RamSize];
    private readonly byte[] _latches = new byte[4];
    private readonly byte[] _directions = new byte[4];
    private TPins _pins;
    private M50740Timer _prescaler12;
    private M50740Timer _timer1;
    private M50740Timer _timer2;
    private M50740Timer _prescalerX;
    private M50740Timer _timerX;
    private byte _interruptControl;
    private byte _timerControl;
    private bool _interruptPin = true;
    private bool _counterPin = true;
    private bool _expanderAccess;
    private bool _stopped;
    private bool _restarting;

    /// <summary>
    ///  Creates the microcontroller in reset, with its RAM clear.
    /// </summary>
    /// <param name="rom">The ROM, 3K or the M50741's 4K, copied. It ends at <c>$1FFF</c>.</param>
    /// <param name="pins">What the ports connect to. A struct is stored by value.</param>
    /// <exception cref="ArgumentException"><paramref name="rom"/> is neither size.</exception>
    public M50740(ReadOnlySpan<byte> rom, TPins pins)
    {
        ArgumentNullException.ThrowIfNull(pins);
        if (rom.Length is not (RomSize or M50741RomSize))
        {
            throw new ArgumentException("The M50740's ROM is 3K, and the M50741's 4K.", nameof(rom));
        }

        _rom = rom.ToArray();
        _romStart = AddressMask + 1 - rom.Length;
        _pins = pins;
        Processor = new(new M50740InternalBus<TPins>(this), AddressMask);
        Reset();
    }

    /// <summary>
    ///  Gets the processor.
    /// </summary>
    public M740Processor<M50740InternalBus<TPins>> Processor { get; }

    /// <summary>
    ///  Gets what the ports connect to.
    /// </summary>
    public ref TPins Pins => ref _pins;

    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the cycles run since power-up, each four of the oscillator's.
    /// </summary>
    public ulong Cycles { get; private set; }

    /// <summary>
    ///  Gets or sets the INT pin's level, whose fall requests an interrupt.
    /// </summary>
    public bool InterruptPin
    {
        get => _interruptPin;
        set
        {
            if (_interruptPin && !value) { _interruptControl |= PinRequest; }
            _interruptPin = value;
        }
    }

    /// <summary>
    ///  Gets or sets the CNTR pin's level, whose fall requests an interrupt, and which timer X can count or be held by.
    /// </summary>
    public bool CounterPin
    {
        get => _counterPin;
        set
        {
            if (_counterPin && !value)
            {
                _interruptControl |= CounterRequest;
                if ((_timerControl & TimerXMode) == EventCounterMode && !_stopped) { CountTimerX(); }
            }

            _counterPin = value;
        }
    }

    /// <summary>
    ///  Gets whether an enabled interrupt waits. Each request is one bit above its enable.
    /// </summary>
    internal bool InterruptPending =>
        (_interruptControl & (_interruptControl << 1) & InterruptRequests) != 0
            || (_timerControl & (TimerXRequest | TimerXEnable)) == (TimerXRequest | TimerXEnable);

    /// <summary>
    ///  Resets the chip: the ports become inputs, timer X counts the clock from its longest prescale, and no
    ///  interrupt is enabled or waits. RAM, the ports' latches and the other timers keep their contents.
    /// </summary>
    public void Reset()
    {
        for (int port = 0; port < _directions.Length; port++)
        {
            _directions[port] = 0;
            DrivePort(port);
        }

        _interruptControl = 0;
        _timerControl = 0;
        ClearTimerX();
        _stopped = false;
        _restarting = false;
        _expanderAccess = false;
        Processor.Reset();
    }

    /// <summary>
    ///  Takes another chip's state.
    /// </summary>
    /// <param name="other">The other, whose pins are its own and keep theirs.</param>
    public void CopyFrom(M50740<TPins> other)
    {
        ArgumentNullException.ThrowIfNull(other);
        Processor.CopyFrom(other.Processor);
        other._ram.CopyTo(_ram, 0);
        other._latches.CopyTo(_latches, 0);
        other._directions.CopyTo(_directions, 0);
        _prescaler12 = other._prescaler12;
        _timer1 = other._timer1;
        _timer2 = other._timer2;
        _prescalerX = other._prescalerX;
        _timerX = other._timerX;
        _interruptControl = other._interruptControl;
        _timerControl = other._timerControl;
        _interruptPin = other._interruptPin;
        _counterPin = other._counterPin;
        _expanderAccess = other._expanderAccess;
        _stopped = other._stopped;
        _restarting = other._restarting;
        Cycles = other.Cycles;
    }

    /// <summary>
    ///  Runs one cycle of the internal clock, four of the oscillator's.
    /// </summary>
    public void StepCycle()
    {
        if (_stopped)
        {
            // An interrupt starts the oscillator again, and timer X, forced to count it, holds the processor until it
            // overflows.
            _restarting |= InterruptPending && !Processor.InterruptsDisabled;
            if (!_restarting) { return; }
        }
        else if (_expanderAccess)
        {
            _expanderAccess = false;
        }
        else
        {
            Processor.Step();
        }

        if (++Cycles % CyclesPerCount == 0) { CountTimers(); }

        // STP's own last cycle counts, and then the oscillator stops.
        if (Processor.IsStopped && !_stopped)
        {
            _stopped = true;
            ClearTimerX();
        }
    }

    /// <summary>
    ///  Reads an address as the processor does.
    /// </summary>
    /// <param name="address">The address, 13 bits.</param>
    /// <returns>The byte.</returns>
    internal byte Read(ushort address)
    {
        if (address >= _romStart) { return _rom[address - _romStart]; }
        if (address < RamSize) { return _ram[address]; }

        switch (address)
        {
            case 0xE0 or 0xE2 or 0xE4 or 0xE8:
                return ReadPort(PortOf(address));
            case 0xE1 or 0xE3 or 0xE5 or 0xE9:
                return _directions[PortOf(address)];
            case 0xF9:
                return _prescaler12.Count;
            case 0xFA:
                return _timer1.Count;
            case 0xFB:
                return _timer2.Count;
            case 0xFC:
                return _prescalerX.Count;
            case 0xFD:
                return _timerX.Count;
            case 0xFE:
                return _interruptControl;
            case 0xFF:
                return _timerControl;
            default:
                _expanderAccess = address is >= 0xD0 and <= 0xDF;
                return 0xFF;
        }
    }

    /// <summary>
    ///  Writes an address as the processor does.
    /// </summary>
    /// <param name="address">The address, 13 bits.</param>
    /// <param name="value">The byte.</param>
    internal void Write(ushort address, byte value)
    {
        if (address < RamSize)
        {
            _ram[address] = value;
            return;
        }

        switch (address)
        {
            case 0xE0 or 0xE2 or 0xE4 or 0xE8:
                _latches[PortOf(address)] = value;
                DrivePort(PortOf(address));
                break;
            case 0xE1 or 0xE3 or 0xE5 or 0xE9:
                _directions[PortOf(address)] = value;
                DrivePort(PortOf(address));
                break;
            case 0xF9:
                _prescaler12.Load(value);
                break;
            case 0xFA:
                _timer1.Load(value);
                break;
            case 0xFB:
                _timer2.Load(value);
                break;
            case 0xFC:
                _prescalerX.Load(value);
                break;
            case 0xFD:
                _timerX.Load(value);
                break;
            case 0xFE:
                // A program can clear a request but not make one.
                _interruptControl = (byte)(value & (_interruptControl | ~InterruptRequests));
                break;
            case 0xFF:
                _timerControl = (byte)(value & (_timerControl | ~TimerXRequest));
                break;
            default:
                _expanderAccess = address is >= 0xD0 and <= 0xDF;
                break;
        }
    }

    /// <summary>
    ///  Takes the waiting interrupt of the highest priority, clearing its request.
    /// </summary>
    /// <returns>The address of its vector.</returns>
    internal ushort AcknowledgeInterrupt()
    {
        int waiting = _interruptControl & (_interruptControl << 1);
        if ((waiting & CounterRequest) != 0)
        {
            _interruptControl &= unchecked((byte)~CounterRequest);
            return 0x1FFC;
        }

        if ((_timerControl & (TimerXRequest | TimerXEnable)) == (TimerXRequest | TimerXEnable))
        {
            _timerControl &= unchecked((byte)~TimerXRequest);
            return 0x1FFA;
        }

        if ((waiting & Timer1Request) != 0)
        {
            _interruptControl &= unchecked((byte)~Timer1Request);
            return 0x1FF8;
        }

        if ((waiting & Timer2Request) != 0)
        {
            _interruptControl &= unchecked((byte)~Timer2Request);
            return 0x1FF6;
        }

        _interruptControl &= unchecked((byte)~PinRequest);
        return 0x1FF4;
    }

    // Port 3's registers are at $E8 and $E9, after a gap.
    private static int PortOf(ushort address) => address >= 0xE8 ? 3 : (address - 0xE0) >> 1;

    // An output reads its latch, whatever its pin's level.
    private byte ReadPort(int port) =>
        (byte)((_latches[port] & _directions[port]) | (_pins.ReadPort(port) & ~_directions[port]));

    private void DrivePort(int port) => _pins.WritePort(port, _latches[port], _directions[port]);

    private void ClearTimerX()
    {
        _prescalerX.Load(0xFF);
        _timerX.Load(0x01);
    }

    private void CountTimers()
    {
        if (_prescaler12.CountPrescaler())
        {
            if (_timer1.CountTimer()) { _interruptControl |= Timer1Request; }
            if (_timer2.CountTimer()) { _interruptControl |= Timer2Request; }
        }

        int mode = _timerControl & TimerXMode;
        if (_stopped || (mode != EventCounterMode && (mode != PulseWidthMode || !_counterPin))) { CountTimerX(); }
    }

    private void CountTimerX()
    {
        if ((_timerControl & TimerXStop) != 0 || !_prescalerX.CountPrescaler() || !_timerX.CountTimer()) { return; }

        _timerControl |= TimerXRequest;
        if (_stopped)
        {
            _stopped = false;
            _restarting = false;
            Processor.Resume();
        }
    }
}
