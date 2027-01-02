// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  CPU-cycle 6522 VIA with parallel ports, control pins, timers and serial shifting.
/// </summary>
/// <remarks>
///  Follows the WDC W65C22 register and timing descriptions at CPU clock boundaries.
///  Loaded timed interrupts occur after N+2 clocks; T1 continuous interrupts repeat every N+2.
///  T2 pulse counting uses falling PB6 edges. Serial input samples rising CB1; serial output
///  shifts on falling CB1. External pin changes are immediate; analog propagation and the
///  original NMOS external-shift silicon race are not modeled.
///  <see href="https://www.westerndesigncenter.com/wdc/documentation/w65c22.pdf">VIA data sheet</see>.
///  <para>
///   What the data sheet leaves out follows the values that VICE's viavarious, via_sr and via_pb7 programs carry from
///   the 6522s of VIC-20s and 1541s: timer 1 goes round from its latch as a one-shot too, without its flag; timer 2
///   starts or stops counting cycles a cycle after it is told to, and its low byte goes round by itself in the shift
///   modes it clocks (1, 4 and 5), with the high byte counting the rounds; and reading or writing the shift register
///   does not restart a transfer on the chip's own clock.
///  </para>
///  <para>
///   The timers keep time lazily. A VIA built on a machine's <see cref="CycleClock"/> runs every cycle that clock
///   has counted, but only when it has to: each member first brings the chip to the clock's count, and a member that
///   only an event can change (an interrupt, an output) does so only once one is due. The timers cross the cycles
///   to their next event in one step, however many there are: an armed timer 1's underflow, which
///   sets its flag and moves PB7, or an armed timer 2's; a one-shot timer that has fired goes on with
///   no event at all. A CA2 or CB2 pulse, a shift mode that timer 2 clocks, or the shift register while it shifts on
///   φ2 or its clock is low, runs a cycle at a time. A VIA built without a clock keeps its own, which <see cref="Tick"/> advances.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Via6522
{
    private byte _orb;
    private byte _ora;
    private byte _ddrb;
    private byte _ddra;
    private byte _acr;
    private byte _pcr;
    private byte _ifr;
    private byte _ier;
    private byte _portAInput = 255;
    private byte _portBInput = 255;
    private byte _latchedA = 255;
    private byte _latchedB = 255;
    private ushort _t1Latch;
    private ushort _t1Counter;
    private ushort _t2Latch;
    private ushort _t2Counter;
    private bool _t1Reload;

    // Whether timer 1's last underflow set its flag.
    private bool _t1Flagged;
    private bool _t2Reload;
    private bool _t2CountsPulses;
    private bool _t1Armed;
    private bool _t2Armed;
    private bool _t1Delay;
    private bool _t2Delay;
    private bool _timerB7;
    private bool _ca1 = true;
    private bool _ca2 = true;
    private bool _cb1 = true;
    private bool _cb2 = true;
    private bool _ca2Output = true;
    private bool _cb2Output = true;
    private bool _ca2Pulse;
    private bool _cb2Pulse;
    private byte _shift;
    private int _shiftBits;
    private int _shiftClock;
    private bool _shiftActive;
    private bool _serialClock = true;
    private uint _outputVersion;

    // The clock, the cycles of it the chip has run, and the count at which it next has an event: an interrupt flag
    // or an output to change, or a cycle of a shift or pulse to run.
    private readonly CycleClock _clock;
    private readonly bool _ownsClock;
    private long _cycle;
    private long _nextEvent;

    /// <summary>
    ///  Creates a reset VIA that keeps its own clock, which <see cref="Tick"/> advances.
    /// </summary>
    public Via6522()
        : this(new CycleClock(), ownsClock: true)
    {
    }

    /// <summary>
    ///  Creates a reset VIA that runs as the machine's clock counts.
    /// </summary>
    /// <param name="clock">The machine's clock, which it advances where it would have ticked the VIA.</param>
    public Via6522(CycleClock clock)
        : this(clock ?? throw new ArgumentNullException(nameof(clock)), ownsClock: false)
    {
    }

    private Via6522(CycleClock clock, bool ownsClock)
    {
        _clock = clock;
        _ownsClock = ownsClock;
        _cycle = clock.Cycles;
        _t1Latch = _t2Latch = _t1Counter = _t2Counter = ushort.MaxValue;
        Reset();
    }

    /// <summary>
    ///  Gets a count that changes whenever what the VIA drives may have changed: <see cref="PortAOutput"/>,
    ///  <see cref="PortBOutput"/>, the port B pins it drives as <see cref="PortB"/> has them (timer 1's PB7
    ///  included), <see cref="CA2Output"/>, <see cref="CB2Output"/> or <see cref="CB1Output"/>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A machine that wires the outputs to other devices can skip doing so while the count is the one it last saw.
    ///   The count can change without an output changing, but an output never changes without the count.
    ///  </para>
    /// </remarks>
    public uint OutputVersion
    {
        get
        {
            SyncEvents();
            return _outputVersion;
        }
    }

    /// <summary>
    ///  Gets the clock's count from which the chip's interrupt or outputs can next change by themselves.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Until the clock reaches it, <see cref="InterruptRequested"/>, the outputs and <see cref="OutputVersion"/>
    ///   stay as they are unless a register access or a pin changes them, which wakes its <see cref="CycleClock"/>. A
    ///   machine can keep them from one look to the next, looking again once its clock's
    ///   <see cref="CycleClock.NextEvent"/> comes.
    ///  </para>
    /// </remarks>
    public long NextEventCycle => _nextEvent;

    /// <summary>
    ///  Gets the combined enabled interrupt level.
    /// </summary>
    public bool InterruptRequested
    {
        get
        {
            SyncEvents();
            return (_ifr & _ier & 127) != 0;
        }
    }

    /// <summary>
    ///  Gets whether an enabled interrupt that an edge on a pin brought is pending: a control pin's, the shift
    ///  register's when CB1 clocks it from outside, or timer 2's when it counts PB6's pulses. Those come when the pin
    ///  changes, and the others with a cycle's end.
    /// </summary>
    public bool PinInterruptRequested
    {
        get
        {
            SyncEvents();
            int pins = 0b0001_1011 | (ShiftMode is 3 or 7 ? 4 : 0) | ((_acr & 32) != 0 ? 32 : 0);
            return (_ifr & _ier & pins) != 0;
        }
    }

    /// <summary>
    ///  Gets or sets external PA input pins.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   No cycle reads or changes the pins, so setting them needs no catching up.
    ///  </para>
    /// </remarks>
    public byte PortAInput
    {
        get => _portAInput;
        set => _portAInput = value;
    }

    /// <summary>
    ///  Gets or sets external PB input pins, including the T2 pulse-count input PB6.
    /// </summary>
    public byte PortBInput
    {
        get => _portBInput;
        set
        {
            Sync();
            byte previous = PortB;
            _portBInput = value;
            CountPortBTransition(previous);
            Changed();
        }
    }

    /// <summary>
    ///  Gets physical PA levels with DDR-selected output latches.
    /// </summary>
    public byte PortA
    {
        get
        {
            SyncEvents();
            return (byte)((_ora & _ddra) | (_portAInput & ~_ddra));
        }
    }

    /// <summary>
    ///  Gets what port A drives: the output register on output pins, and high on input pins, as pull-ups leave them.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A machine that wires a port to its own logic, as the Apple III does its environment and bank registers,
    ///   reads this rather than <see cref="PortA"/>, so that inputs from elsewhere on the port cannot change it.
    ///  </para>
    /// </remarks>
    public byte PortAOutput
    {
        get
        {
            SyncEvents();
            return (byte)((_ora & _ddra) | ~_ddra);
        }
    }

    /// <summary>
    ///  Gets what port B drives: the output register on output pins, and high on input pins, as pull-ups leave them.
    /// </summary>
    public byte PortBOutput
    {
        get
        {
            SyncEvents();
            return (byte)((_orb & _ddrb) | ~_ddrb);
        }
    }

    /// <summary>
    ///  Gets physical PB levels, including the optional timer-controlled PB7.
    /// </summary>
    public byte PortB
    {
        get
        {
            SyncEvents();
            return MixPortB(_portBInput);
        }
    }

    /// <summary>
    ///  Gets or sets CA1, capturing latched input and interrupts on the selected edge.
    /// </summary>
    public bool CA1
    {
        get => _ca1;
        set
        {
            Sync();
            SetCA1(value);
            Changed();
        }
    }

    private void SetCA1(bool value)
    {
        bool active = _ca1 != value && value == ((_pcr & 1) != 0);
        _ca1 = value;
        if (!active)
        {
            return;
        }

        _ifr |= 2;
        if ((_acr & 1) != 0)
        {
            _latchedA = _portAInput;
        }

        if (CA2Mode == 4 && !_ca2Output)
        {
            _ca2Output = true;
            _outputVersion++;
        }
    }

    /// <summary>
    ///  Gets or sets external CA2, generating interrupts in input modes.
    /// </summary>
    public bool CA2
    {
        get => _ca2;
        set
        {
            Sync();
            SetCA2(value);
            Changed();
        }
    }

    private void SetCA2(bool value)
    {
        int mode = CA2Mode;
        if (mode < 4 && _ca2 != value && value == (mode >= 2))
        {
            _ifr |= 1;
        }

        _ca2 = value;
    }

    /// <summary>
    ///  Gets or sets external CB1, including externally clocked shift modes.
    /// </summary>
    public bool CB1
    {
        get => _cb1;
        set
        {
            Sync();
            SetCB1(value);
            Changed();
        }
    }

    private void SetCB1(bool value)
    {
        bool changed = _cb1 != value;
        _cb1 = value;
        if (!changed)
        {
            return;
        }

        // CB1Output follows the pin outside the generated clock modes, and an edge can shift CB2 or restore it.
        _outputVersion++;
        int mode = ShiftMode;
        if (mode is 3 or 7)
        {
            SerialEdge(value);
        }

        if (mode != 0 || value != ((_pcr & 16) != 0))
        {
            return;
        }

        _ifr |= 16;
        if ((_acr & 2) != 0)
        {
            _latchedB = _portBInput;
        }

        if (CB2Mode == 4)
        {
            _cb2Output = true;
        }
    }

    /// <summary>
    ///  Gets or sets external CB2, used for serial input and input-mode interrupts.
    /// </summary>
    public bool CB2
    {
        get => _cb2;
        set
        {
            Sync();
            SetCB2(value);
            Changed();
        }
    }

    private void SetCB2(bool value)
    {
        int mode = CB2Mode;
        if (ShiftMode == 0 && mode < 4 && _cb2 != value && value == (mode >= 2))
        {
            _ifr |= 8;
        }

        _cb2 = value;
    }

    /// <summary>
    ///  Gets the CA2 driven level in handshake, pulse or forced-output mode.
    /// </summary>
    public bool CA2Output
    {
        get
        {
            SyncEvents();
            return _ca2Output;
        }
    }

    /// <summary>
    ///  Gets the CB2 driven level, including serial output's next most-significant bit.
    /// </summary>
    public bool CB2Output
    {
        get
        {
            SyncEvents();
            return ShiftMode >= 4 ? (_shift & 128) != 0 : _cb2Output;
        }
    }

    /// <summary>
    ///  Gets whether the VIA drives CB2, as serial output or as an output line, rather than taking it as an input.
    ///  <see cref="OutputVersion"/> changes with it.
    /// </summary>
    public bool CB2IsOutput => ShiftMode >= 4 || (ShiftMode == 0 && CB2Mode >= 4);

    /// <summary>
    ///  Gets CB1's generated serial clock, or the external pin in non-generated modes.
    /// </summary>
    public bool CB1Output
    {
        get
        {
            SyncEvents();
            return ShiftMode is 1 or 2 or 4 or 5 or 6 ? _serialClock : _cb1;
        }
    }

    private int CA2Mode => (_pcr >> 1) & 7;
    private int CB2Mode => (_pcr >> 5) & 7;
    private int ShiftMode => (_acr >> 2) & 7;

    /// <summary>
    ///  Checks whether a port B access before the next event does nothing but synchronize the timers.
    /// </summary>
    /// <param name="write">Whether the access is a write.</param>
    /// <param name="value">The byte written, if any.</param>
    /// <returns>Whether no port, interrupt flag or handshake will change.</returns>
    public bool IsInertPortBAccess(bool write, byte value) =>
        (_ifr & (CB2Mode is 1 or 3 ? 16 : 24)) == 0
            && (!write || (_orb == value && CB2Mode is not (4 or 5)));

    /// <summary>
    ///  Reads a register, acknowledging the flags assigned to that access.
    /// </summary>
    /// <param name="register">The register number; low four bits are decoded.</param>
    /// <returns>The register data before acknowledgement.</returns>
    public byte Read(byte register)
    {
        Sync();
        int address = register & 15;
        byte value = PeekRegister(register);
        switch (address)
        {
            case 0:
                AccessPort(portA: false, handshake: false);
                break;
            case 1:
                AccessPort(portA: true, handshake: true);
                break;
            case 4:
                // The flag is set in the middle of the cycle that shows $FFFF, so a read in that cycle doesn't clear it.
                if (!(_t1Reload && _t1Flagged)) { _ifr &= unchecked((byte)~64); }
                break;
            case 8:
                _ifr &= unchecked((byte)~32);
                break;
            case 10:
                StartShift();
                break;
        }

        Changed();
        return value;
    }

    /// <summary>
    ///  Reads without changing flags, handshakes, timers or shifting.
    /// </summary>
    /// <param name="register">The register number; low four bits are decoded.</param>
    /// <returns>The current register data.</returns>
    public byte Peek(byte register)
    {
        Sync();
        return PeekRegister(register);
    }

    /// <summary>
    ///  Inspects a register with current external pin levels without sampling edges or changing stored inputs.
    ///  Enabled input latches and timer-controlled PB7 still take precedence.
    /// </summary>
    /// <param name="register">The register number; low four bits are decoded.</param>
    /// <param name="portAInput">The external PA levels.</param>
    /// <param name="portBInput">The external PB levels.</param>
    /// <returns>The current register data.</returns>
    public byte Peek(byte register, byte portAInput, byte portBInput)
    {
        Sync();
        return (register & 15) switch
        {
            0 => ReadPortB((_acr & 2) != 0 ? _latchedB : portBInput),
            1 or 15 => (byte)((_ora & _ddra) | (((_acr & 1) != 0 ? _latchedA : portAInput) & ~_ddra)),
            _ => PeekRegister(register)
        };
    }

    private byte PeekRegister(byte register) => (register & 15) switch
    {
        0 => ReadPortB((_acr & 2) != 0 ? _latchedB : _portBInput),
        1 or 15 => (byte)((_ora & _ddra) | (((_acr & 1) != 0 ? _latchedA : _portAInput) & ~_ddra)),
        2 => _ddrb,
        3 => _ddra,
        4 => (byte)_t1Counter,
        5 => (byte)(_t1Counter >> 8),
        6 => (byte)_t1Latch,
        7 => (byte)(_t1Latch >> 8),
        8 => (byte)_t2Counter,
        9 => (byte)(_t2Counter >> 8),
        10 => _shift,
        11 => _acr,
        12 => _pcr,
        13 => (byte)(_ifr | ((_ifr & _ier & 127) != 0 ? 128 : 0)),
        14 => (byte)(_ier | 128),
        _ => 255
    };

    /// <summary>
    ///  Writes a register without advancing the cycle clock.
    /// </summary>
    /// <param name="register">The register number; low four bits are decoded.</param>
    /// <param name="value">The register value.</param>
    public void Write(byte register, byte value)
    {
        Sync();
        byte previousPortB = MixPortB(_portBInput);
        int previousShiftMode = ShiftMode;
        switch (register & 15)
        {
            case 0:
                _orb = value;
                AccessPort(portA: false, handshake: true);
                break;
            case 1:
                _ora = value;
                AccessPort(portA: true, handshake: true);
                break;
            case 2:
                _ddrb = value;
                break;
            case 3:
                _ddra = value;
                break;
            case 4:
            case 6:
                _t1Latch = (ushort)((_t1Latch & 0xFF00) | value);
                break;
            case 5:
                _t1Latch = (ushort)((value << 8) | (_t1Latch & 255));
                _t1Counter = _t1Latch;
                _t1Armed = _t1Delay = true;
                _t1Reload = false;
                _timerB7 = (_acr & 128) == 0;
                _ifr &= unchecked((byte)~64);
                break;
            case 7:
                _t1Latch = (ushort)((value << 8) | (_t1Latch & 255));
                _ifr &= unchecked((byte)~64);
                break;
            case 8:
                _t2Latch = (ushort)((_t2Latch & 0xFF00) | value);
                break;
            case 9:
                _t2Latch = (ushort)((value << 8) | (_t2Latch & 255));
                _t2Counter = _t2Latch;
                _t2Armed = _t2Delay = true;
                _t2Reload = false;
                _ifr &= unchecked((byte)~32);
                break;
            case 10:
                _shift = value;
                StartShift();
                break;
            case 11:
                _acr = value;
                _timerB7 |= (value & 128) == 0;
                if (ShiftMode != previousShiftMode)
                {
                    // Shifting out for ever, timer 2 needs no access to start it.
                    _shiftActive = ShiftMode == 4;
                    _serialClock = true;
                    _shiftBits = _shiftClock = 0;
                    _t2Reload &= Timer2Shifts;
                }

                break;
            case 12:
                _pcr = value;
                _ca2Pulse = _cb2Pulse = false;
                _ca2Output = CA2Mode != 6;
                _cb2Output = CB2Mode != 6;
                break;
            case 13:
                _ifr &= (byte)~(value & 127);
                break;
            case 14:
                _ier = (value & 128) != 0 ? (byte)(_ier | (value & 127)) : (byte)(_ier & ~value);
                break;
            case 15:
                _ora = value;
                break;
        }

        // Timer 1's latches, timer 2, the flags and the enables drive no output.
        if ((register & 15) is not (4 or 6 or 7 or 8 or 9 or 13 or 14))
        {
            _outputVersion++;
        }

        CountPortBTransition(previousPortB);
        Changed();
    }

    /// <summary>
    ///  Advances the VIA's own clock a cycle, for a VIA built without a machine's.
    /// </summary>
    /// <exception cref="InvalidOperationException">The VIA runs on a machine's clock.</exception>
    public void Tick()
    {
        if (!_ownsClock)
        {
            throw new InvalidOperationException("A VIA on a machine's clock runs as that clock counts.");
        }

        _clock.Advance();
    }

    // Runs one cycle: a pulse's end, the timers, and the generated shift clock's edges.
    private void Step()
    {
        if (_ca2Pulse)
        {
            _ca2Pulse = false;
            _ca2Output = true;
            _outputVersion++;
        }

        if (_cb2Pulse)
        {
            _cb2Pulse = false;
            _cb2Output = true;
            _outputVersion++;
        }

        // Timer 2's low byte turns the generated clock over two cycles after it underflows, which bit 0 keeps; φ2 does
        // so from the second cycle after a transfer starts.
        _shiftClock = Timer2Shifts ? _shiftClock << 1 : _shiftClock + 1;
        AdvanceTimer1(1);
        AdvanceTimer2(1);

        int mode = ShiftMode;
        if ((!_shiftActive && _serialClock) || mode is 0 or 3 or 7)
        {
            return;
        }

        if (Timer2Shifts ? (_shiftClock & 4) != 0 : _shiftClock >= 2)
        {
            _serialClock = !_serialClock;
            _outputVersion++;
            SerialEdge(_serialClock);
        }
    }

    /// <summary>
    ///  Resets registers and output pins without altering external input levels.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   RES leaves the timers' latches and counters and the shift register as they are, as the R6522's data sheet says.
    ///   The timers go on counting time, and set no flag until they are loaded again.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
        Sync();
        _orb = _ora = _ddrb = _ddra = _acr = _pcr = _ifr = _ier = 0;
        _t1Armed = _t2Armed = _t2Reload = false;
        _timerB7 = true;
        _ca2Output = _cb2Output = _serialClock = true;
        _ca2Pulse = _cb2Pulse = _shiftActive = false;
        _shiftBits = _shiftClock = 0;
        _latchedA = _portAInput;
        _latchedB = _portBInput;
        _outputVersion++;
        Changed();
    }

    // Brings the chip to the clock, for a member that reads or changes what a cycle can.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void Sync()
    {
        long now = _clock.Cycles;
        if (now != _cycle)
        {
            CatchUp(now);
        }
    }

    // Brings the chip to the clock if an event is due, for a member that only an event changes: the interrupt and the
    // outputs. Between events the timers only count, which no such member shows.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void SyncEvents()
    {
        long now = _clock.Cycles;
        if (now >= _nextEvent)
        {
            CatchUp(now);
        }
    }

    // A shift in progress, or a CA2 or CB2 pulse to end, changes the chip every cycle: the cycles Step runs past its
    // pulses and timers.
    private bool RunsEveryCycle =>
        _ca2Pulse || _cb2Pulse || Timer2Shifts || ((_shiftActive || !_serialClock) && ShiftMode is 2 or 6);

    // Whether timer 2's low byte clocks the shift register, and so reloads by itself.
    private bool Timer2Shifts => ShiftMode is 1 or 4 or 5;

    // Runs the cycles from the chip's count to the clock's: a cycle at a time while something changes every cycle,
    // otherwise straight to the next event or the clock, whichever is first.
    private void CatchUp(long now)
    {
        while (_cycle < now)
        {
            if (RunsEveryCycle)
            {
                Step();
                _cycle++;
                continue;
            }

            Schedule();
            long target = Math.Min(now, _nextEvent);
            long cycles = target - _cycle;
            AdvanceTimer1(cycles);
            AdvanceTimer2(cycles);
            _cycle = target;
        }

        Schedule();
        _clock.Wake(_nextEvent);
    }

    // Finds the next event after something read or changed the chip, and has the clock's machine look at it now, as
    // its interrupt or outputs may have changed.
    private void Changed()
    {
        Schedule();
        _clock.Wake(_cycle);
    }

    // Finds the clock's count after the cycle of the chip's next event: the next cycle while something changes every
    // cycle, else the underflow of a timer that will set its flag (and, for timer 1, move PB7).
    private void Schedule()
    {
        if (RunsEveryCycle)
        {
            _nextEvent = _cycle + 1;
            return;
        }

        long next = long.MaxValue;
        if (_t1Armed)
        {
            next = _cycle + (_t1Reload ? _t1Latch + 1 : _t1Counter + (_t1Delay ? 1 : 0)) + 1;
        }

        if (_t2Armed && _t2CountsPulses != ((_acr & 32) != 0))
        {
            next = _cycle + 1;
        }
        else if (_t2Armed && !_t2CountsPulses)
        {
            next = Math.Min(next, _cycle + (_t2Delay ? 1 : 0) + _t2Counter + 1);
        }

        _nextEvent = next;
    }

    // Runs timer 1 for some cycles: a load's cycle of delay, then a count each cycle. An underflow shows $FFFF for a
    // cycle, then the latch, so the timer goes round every latch + 2 cycles, one-shot too. It sets the flag, and toggles
    // PB7 if the timer drives it, when the timer is armed, as writing its high byte leaves it and free running keeps it.
    private void AdvanceTimer1(long cycles)
    {
        while (cycles > 0)
        {
            if (_t1Reload)
            {
                _t1Counter = _t1Latch;
                _t1Reload = false;
                cycles--;
                continue;
            }

            if (_t1Delay)
            {
                _t1Delay = false;
                cycles--;
                continue;
            }

            if (cycles <= _t1Counter)
            {
                _t1Counter = (ushort)(_t1Counter - cycles);
                return;
            }

            cycles -= _t1Counter + 1L;
            _t1Counter = 0xFFFF;
            _t1Reload = true;
            _t1Flagged = _t1Armed;
            if (_t1Armed)
            {
                _ifr |= 64;
                _t1Armed = (_acr & 64) != 0;
                if ((_acr & 128) != 0)
                {
                    _timerB7 = !_timerB7;
                    _outputVersion++;
                }
            }
            else
            {
                // Nothing more happens however often it goes round.
                cycles %= _t1Latch + 2L;
            }
        }
    }

    // Runs timer 2 for some cycles: counting time, a load's cycle of delay, then a count each cycle, the first underflow
    // after a load setting the flag. Counting PB6's pulses, it does nothing as cycles pass. It goes from one to the
    // other a cycle after the auxiliary control register says so.
    private void AdvanceTimer2(long cycles)
    {
        if (cycles == 0)
        {
            return;
        }

        bool pulses = _t2CountsPulses;
        _t2CountsPulses = (_acr & 32) != 0;
        if (_t2Reload)
        {
            // As it clocks the shift register, its cycles run one at a time.
            _t2Counter = (ushort)((_t2Counter & 0xFF00) | (_t2Latch & 0xFF));
            _t2Reload = false;
            return;
        }

        if (_t2Delay)
        {
            _t2Delay = false;
            cycles--;
        }
        else if (pulses != _t2CountsPulses)
        {
            cycles--;
            if (!pulses)
            {
                CountTimer2(1);
            }
        }

        if (!_t2CountsPulses)
        {
            CountTimer2(cycles);
        }
    }

    // Counts timer 2 down. As it clocks the shift register, its low byte goes on from the latch a cycle after its
    // underflow, and its high byte counts those.
    private void CountTimer2(long counts)
    {
        if (counts == 0)
        {
            return;
        }

        bool underflow = counts > _t2Counter;
        if (Timer2Shifts && (_t2Counter & 0xFF) == 0)
        {
            _t2Reload = true;
            _shiftClock |= 1;
        }

        if (underflow && _t2Armed)
        {
            _ifr |= 32;
            _t2Armed = false;
        }

        _t2Counter = unchecked((ushort)(_t2Counter - counts));
    }

    private byte MixPortB(byte input)
    {
        int output = _orb;
        if ((_acr & 128) != 0)
        {
            output = (output & 127) | (_timerB7 ? 128 : 0);
        }

        return (byte)((output & _ddrb) | (input & ~_ddrb));
    }

    // The port register reads timer 1's PB7 while the auxiliary control register turns it on, on an input pin too, as
    // VICE's viavarious programs carry from a VIC-20 and 1541s.
    private byte ReadPortB(byte input)
    {
        byte value = MixPortB(input);
        return (_acr & 128) == 0 ? value : (byte)((value & 127) | (_timerB7 ? 128 : 0));
    }

    private void AccessPort(bool portA, bool handshake)
    {
        int mode = portA ? CA2Mode : CB2Mode;
        int mask = portA ? 2 : 16;
        if (mode is not 1 and not 3)
        {
            mask |= portA ? 1 : 8;
        }

        _ifr &= (byte)~mask;
        if (!handshake || mode is not 4 and not 5)
        {
            return;
        }

        if (portA)
        {
            _ca2Output = false;
            _ca2Pulse = mode == 5;
            _outputVersion++;
        }
        else if (ShiftMode == 0)
        {
            _cb2Output = false;
            _cb2Pulse = mode == 5;
            _outputVersion++;
        }
    }

    private void CountPortBTransition(byte previous)
    {
        if ((previous & 64) != 0 && (PortB & 64) == 0 && (_acr & 32) != 0)
        {
            CountTimer2(1);
        }
    }

    // A transfer on the chip's own clock that is under way goes on.
    private void StartShift()
    {
        _ifr &= unchecked((byte)~4);
        if (_shiftActive && ShiftMode is not (0 or 3 or 7))
        {
            return;
        }

        _shiftBits = _shiftClock = 0;
        _serialClock = true;
        _shiftActive = ShiftMode != 0;
        _outputVersion++;
    }

    private void SerialEdge(bool rising)
    {
        int mode = ShiftMode;
        if (!_shiftActive)
        {
            return;
        }

        if (_shiftBits == 8)
        {
            EndShift();
            return;
        }

        if (rising != (mode < 4))
        {
            return;
        }

        _shift = mode < 4
            ? (byte)((_shift << 1) | (_cb2 ? 1 : 0))
            : (byte)((_shift << 1) | ((_shift >> 7) & 1));

        if (++_shiftBits != 8)
        {
            return;
        }

        if (mode == 4)
        {
            _shiftBits = 0;
        }
        else if (mode is not (5 or 6))
        {
            EndShift();
        }

        // Shifting out on its own clock, the transfer ends as the clock rises again.
        void EndShift()
        {
            _ifr |= 4;
            _shiftActive = false;
        }
    }
}
