// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  CPU-cycle 6526 CIA: two parallel ports, two interval timers, a time-of-day clock, a shift register and FLAG.
/// </summary>
/// <remarks>
///  <para>
///   Written from the 6526 data sheet. Each cycle of its <see cref="CycleClock"/> is one φ2 cycle, after that cycle's
///   register access, which the chip runs lazily: a register access, a change of CNT or FLAG, a time-of-day tick that
///   advances the clock or a look at what only a cycle can change (the interrupt, port B's timer outputs, CNT and SP)
///   catches it up to the clock, the last only once one of its events is due. While nothing is under way but the timers
///   counting φ2, it crosses the cycles to the one before the next underflow in one step, and whole turns of a timer A
///   whose underflows nothing can see; anything else (a start, stop or load reaching a timer, an underflow's pulse, a
///   CNT edge, an interrupt control register read or an interrupt being armed) runs a cycle at a time. A CIA built
///   without a clock keeps its own, which <see cref="Tick"/> advances.
///  </para>
///  <para>
///   A timer starts counting two cycles after the write that starts it and stops two cycles after the write that stops
///   it, counting the write's own cycle as the first. A forced load, or a load from a high-byte write while the timer
///   is stopped, reaches the counter in the cycle after the write, and the cycle after that loads the latch again
///   rather than counting. The counter at 0, after a cycle's count, is the underflow when the timer counts in the next
///   cycle: it reloads the latch in place of showing 0, and is a load, so a latch of N underflows every N + 1 cycles. A
///   counter at 0 whose timer will not count next, as it is stopping or waits on CNT or timer A, stays at 0 until it
///   does. CNT edges and timer A's underflows count two cycles after they come, and a change between counting φ2 and
///   the other input takes effect two cycles after the write, as a start does. An underflow stops the timer if RUNMODE
///   was one-shot before the cycle's write or is after it. These are what Lorenz's CIA1TA, CIA1TB, CIA1TB123, CIA1TAB,
///   CIA1PB6, CIA1PB7, CNTO2 and FLIPOS programs measure, run against this chip by <c>C64TestProgramTests</c>.
///  </para>
///  <para>
///   The original 6526 pulls its IRQ pin low and sets bit 7 of the interrupt control register a cycle after the flag,
///   the 8521 in the same cycle. A read of the register lets the pin go at once; the 6526 clears the flags at once and
///   bit 7 a cycle later, the 8521 both a cycle later. A read in the cycle an interrupt is due keeps the pin from
///   falling; an 8521 read in the cycle a flag is set delays its interrupt a cycle; and a 6526 timer B underflow in a
///   read's cycle interrupts but hides its flag from the next read. These are what VICE's dd0dtest and
///   cia-timer-oldcias programs measure.
///  </para>
///  <para>
///   The serial port sends a byte on eight falls of CNT, which each underflow of timer A turns over while there is a
///   bit to send or CNT is low. The shift register sets its flag four cycles after the underflow of the eighth
///   fall, not at the rise that follows, and takes a byte waiting in the data register then; once the flag has been
///   set, it takes a byte in the cycle that writes it. Only the start of an underflow turns CNT over, so a timer A with
///   a latch of 0, which underflows every cycle, leaves it low. These are what VICE's <c>cia-sdr-init</c>,
///   <c>cia-sdr-load</c>, <c>cia-sdr-delay</c> and <c>cia-sdr-icr</c> programs measure, whose expected values were
///   taken from real chips; the data sheet gives the rate, the order of the bits and that waiting bytes follow on.
///   <c>cia-sdr-icr</c> also finds the flag set as the port is turned to output again after being turned to input with
///   CNT low, which <see cref="HoldsBit"/> follows. Its <c>test2</c> variant expects a latch of 0 to send whole bytes,
///   against its other programs, and is not followed.
///  </para>
///  <para>
///   The time-of-day clock follows VICE's <c>CIA/tod</c> programs: it is stopped after a reset, its digits count in
///   binary, and the alarm's flag is set as the time comes to match it, whether by counting or by a write.
///  </para>
///  <para>
///   A high-byte write does not start a stopped timer, even in one-shot mode, as VICE's <c>irqdelay-cia1-4-old</c>
///   program shows on a 6526. The 6526's IRQ pin a cycle after the flag is what VICE's <c>irqdelay</c> programs
///   measure. The PC handshake pin is not modelled; the 64 has it only on the user port.
///  </para>
/// </remarks>
public sealed class Cia6526
{
    private const byte TimerAFlag = 1;
    private const byte TimerBFlag = 2;
    private const byte AlarmFlag = 4;
    private const byte SerialFlag = 8;
    private const byte FlagPinFlag = 16;

    private const byte Start = Cia6526Timer.Start;
    private const byte PortBOutputOn = 2;
    private const byte OneShot = 8;
    private const byte ForceLoad = 16;
    private const byte SerialOutput = 64;

    // The cycles after the underflow that sends a byte's last bit until its flag, and those the serial port takes to
    // settle after CNT or the data register changes, which cover the flag's.
    private const int SerialFlagCycles = 4;
    private const int SerialSettlingCycles = 6;

    private readonly CycleClock _clock;
    private readonly bool _ownsClock;
    private readonly Cia6526Timer _timerA = new();
    private readonly Cia6526Timer _timerB = new();
    private readonly byte[] _todLatch = new byte[4];
    private byte _pra;
    private byte _prb;
    private byte _ddra;
    private byte _ddrb;
    private byte _cra;
    private byte _crb;
    private byte _icrFlags;
    private byte _icrMask;
    private bool _ir;
    private bool _irq;
    private bool _irqArming;
    private bool _irqArmingRead;
    private byte _newFlags;
    private bool _maskRaise;
    private byte _ack;
    private byte _ackNext;
    private byte _portAInput = 255;
    private byte _portBInput = 255;
    private bool _cnt = true;
    private bool _cntRose;
    private bool _icrRead;

    // Whether the interrupt control register was read a cycle ago (bit 0) and two cycles ago (bit 1).
    private byte _icrReads;
    private bool _timerBHidden;
    private bool _flag = true;
    private byte _todTenths;
    private byte _todSeconds;
    private byte _todMinutes;
    private byte _todHours;
    private byte _alarmTenths;
    private byte _alarmSeconds;
    private byte _alarmMinutes;
    private byte _alarmHours;
    private bool _todLatched;
    private bool _todStopped = true;
    private bool _alarmMatched;
    private int _todDivider;
    private byte _sdr;
    private byte _shifter;

    // The bits shifted in of the byte coming in, and those still to send of the byte going out.
    private int _shiftBits;
    private int _bitsToSend;
    private bool _sdrWritten;

    // The cycles until the flag of a byte whose last bit has gone, or 0.
    private int _serialFlagCycles;

    // The cycles the serial port still has to run one at a time.
    private int _serialSettling;

    // Whether CNT was low as an output in each of the last cycles, the latest in bit 0.
    private int _cntLow;

    // Whether timer A ran out in the last cycle with CNT to turn over, so that another underflow now turns nothing.
    private bool _serialUnderflow;
    private bool _lastBitSent;
    private bool _heldBit;

    // The SP pin's level as an output: high until a byte goes out, then each bit's from CNT's fall, and the last bit's
    // once the byte has gone.
    private bool _serialOut = true;
    private bool _cntOutput = true;
    private uint _outputVersion;

    // The clock's count the chip has run to, and the count after the cycle of its next event.
    private long _cycle;
    private long _nextEvent;

    /// <summary>
    ///  Creates a reset CIA of the given revision.
    /// </summary>
    /// <param name="revision">The chip, which decides when an interrupt reaches the IRQ pin.</param>
    public Cia6526(Cia6526Revision revision = Cia6526Revision.Mos6526)
        : this(new CycleClock(), ownsClock: true, revision)
    {
    }

    /// <summary>
    ///  Creates a reset CIA of the given revision, running as a machine's clock counts.
    /// </summary>
    /// <param name="clock">The machine's clock, which the machine advances once a cycle.</param>
    /// <param name="revision">The chip, which decides when an interrupt reaches the IRQ pin.</param>
    public Cia6526(CycleClock clock, Cia6526Revision revision = Cia6526Revision.Mos6526)
        : this(clock, ownsClock: false, revision)
    {
    }

    private Cia6526(CycleClock clock, bool ownsClock, Cia6526Revision revision)
    {
        ArgumentNullException.ThrowIfNull(clock);
        _clock = clock;
        _ownsClock = ownsClock;
        Revision = revision;
        Reset();
    }

    /// <summary>
    ///  Gets the chip's revision.
    /// </summary>
    public Cia6526Revision Revision { get; }

    /// <summary>
    ///  Gets whether the IRQ pin is low: an enabled interrupt's flag is set and the interrupt control register has
    ///  not been read since.
    /// </summary>
    public bool InterruptRequested
    {
        get
        {
            SyncEvents();
            return _irq;
        }
    }

    /// <summary>
    ///  Gets the clock's count from which the chip's interrupt or outputs can next change by themselves.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Until the clock reaches it, <see cref="InterruptRequested"/>, the outputs and <see cref="OutputVersion"/>
    ///   stay as they are unless a register access or a pin changes them, which wakes its <see cref="CycleClock"/>.
    ///   A machine can keep them from one look to the next, looking again once its clock's
    ///   <see cref="CycleClock.NextEvent"/> comes.
    ///  </para>
    /// </remarks>
    public long NextEventCycle => _nextEvent;

    /// <summary>
    ///  Gets timer A's latch, the value it loads, which writes set and reads do not show.
    /// </summary>
    public ushort TimerALatch => _timerA.Latch;

    /// <summary>
    ///  Gets timer B's latch.
    /// </summary>
    public ushort TimerBLatch => _timerB.Latch;

    /// <summary>
    ///  Gets the interrupt mask: the sources whose flags interrupt, as writes to the interrupt control register with
    ///  bit 7 set and clear set and clear them.
    /// </summary>
    public byte InterruptMask => _icrMask;

    /// <summary>
    ///  Gets the time-of-day alarm, as BCD tenths, seconds, minutes and hours (bit 7 PM), which writes with CRB's bit 7
    ///  set store.
    /// </summary>
    public (byte Tenths, byte Seconds, byte Minutes, byte Hours) Alarm =>
        (_alarmTenths, _alarmSeconds, _alarmMinutes, _alarmHours);

    /// <summary>
    ///  Gets or sets what other devices do to PA's pins: a bit is 0 where a device pulls the pin low, as a key or a
    ///  joystick does, and 1 where nothing does.
    /// </summary>
    public byte PortAInput
    {
        get => _portAInput;
        set => _portAInput = value;
    }

    /// <summary>
    ///  Gets or sets what other devices do to PB's pins: a bit is 0 where a device pulls the pin low.
    /// </summary>
    public byte PortBInput
    {
        get => _portBInput;
        set => _portBInput = value;
    }

    /// <summary>
    ///  Gets PA's pins, as a read of the port register returns them: what the port drives, pulled low wherever
    ///  another device pulls, output pins included.
    /// </summary>
    public byte PortA => (byte)(PortAOutput & _portAInput);

    /// <summary>
    ///  Gets PB's pins, as a read of the port register returns them, with PB6 and PB7 carrying timer A's and timer B's
    ///  outputs when their control registers say.
    /// </summary>
    public byte PortB => (byte)(PortBOutput & _portBInput);

    /// <summary>
    ///  Gets what PA drives: the output register on output pins, and high on input pins, as pull-ups leave them.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The 64's keyboard joins CIA 1's two ports, so the machine works out each port's <see cref="PortAInput"/> and
    ///   <see cref="PortBInput"/> from the other's driven levels. PB6 and PB7 can change as the cycles run when a
    ///   timer drives them.
    ///  </para>
    /// </remarks>
    public byte PortAOutput => (byte)((_pra & _ddra) | ~_ddra);

    /// <summary>
    ///  Gets what PB drives: the output register on output pins and high on input pins, except that PB6 and PB7
    ///  carry timer A's and timer B's outputs, whatever the data direction register says, while their control
    ///  registers' PBON bits are set.
    /// </summary>
    public byte PortBOutput
    {
        get
        {
            SyncEvents();
            return DrivenPortB;
        }
    }

    /// <summary>
    ///  Gets or sets what other devices do to the CNT pin: false where one pulls it low.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The pin is low when either another device or the CIA pulls it, so its level is this and
    ///   <see cref="CntOutput"/> together. A rising level counts for a timer counting CNT and, in input mode, shifts
    ///   <see cref="SerialDataInput"/> into the shift register.
    ///  </para>
    /// </remarks>
    public bool Cnt
    {
        get => _cnt;
        set
        {
            Sync();
            bool before = CntLevel;
            _cnt = value;
            CntChanged(before);
            Changed();
        }
    }

    /// <summary>
    ///  Gets what the CIA drives on the CNT pin: the shift register's clock, low from the underflow that sends a bit to
    ///  the next one, the last bit's too, else high.
    /// </summary>
    public bool CntOutput
    {
        get
        {
            SyncEvents();
            return _cntOutput;
        }
    }

    /// <summary>
    ///  Gets a count that changes whenever what the CIA drives may have changed: <see cref="PortAOutput"/>,
    ///  <see cref="PortBOutput"/> (the timers' PB6 and PB7 included), <see cref="CntOutput"/> or
    ///  <see cref="SerialDataOutput"/>.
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
    ///  Gets or sets the SP pin as an input, which a rising CNT shifts in while the shift register is in input mode.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Only a rising CNT reads the pin, so setting it needs no catching up.
    ///  </para>
    /// </remarks>
    public bool SerialDataInput { get; set; } = true;

    /// <summary>
    ///  Gets the SP pin as an output: high until a byte goes out, then each bit from the fall of CNT that sends it, and
    ///  the last bit once the byte has gone (the data sheet's serial port).
    /// </summary>
    public bool SerialDataOutput
    {
        get
        {
            SyncEvents();
            return _serialOut;
        }
    }

    /// <summary>
    ///  Gets or sets the FLAG pin. A falling edge sets the FLAG interrupt.
    /// </summary>
    public bool Flag
    {
        get => _flag;
        set
        {
            Sync();
            if (_flag && !value)
            {
                SetFlags(FlagPinFlag);
            }

            _flag = value;
            Changed();
        }
    }

    // What PB drives as the chip stands, without catching up: for the cycles themselves.
    private byte DrivenPortB
    {
        get
        {
            int output = _prb;
            int direction = _ddrb;
            if ((_cra & PortBOutputOn) != 0)
            {
                output = (output & ~64) | (_timerA.Output(_cra) ? 64 : 0);
                direction |= 64;
            }

            if ((_crb & PortBOutputOn) != 0)
            {
                output = (output & ~128) | (_timerB.Output(_crb) ? 128 : 0);
                direction |= 128;
            }

            return (byte)((output & direction) | ~direction);
        }
    }

    private bool CntLevel => _cnt && _cntOutput;

    /// <summary>
    ///  Reads a register, with the side effects of the access: the interrupt control register clears its flags,
    ///  at once or a cycle later as the revision has it, and the hours register latches the time-of-day clock until
    ///  tenths are read.
    /// </summary>
    /// <param name="register">The register number; the low four bits are decoded.</param>
    /// <returns>The register's value.</returns>
    public byte Read(byte register)
    {
        Sync();
        byte value = PeekRegister(register);
        switch (register & 15)
        {
            case 8:
                _todLatched = false;
                break;
            case 11:
                if (!_todLatched)
                {
                    _todLatch[0] = _todTenths;
                    _todLatch[1] = _todSeconds;
                    _todLatch[2] = _todMinutes;
                    _todLatch[3] = _todHours;
                    _todLatched = true;
                }

                break;
            case 13:
                value = ReadInterruptControl();
                break;
        }

        Changed();
        return value;
    }

    /// <summary>
    ///  Reads a register without its side effects.
    /// </summary>
    /// <param name="register">The register number; the low four bits are decoded.</param>
    /// <returns>The register's value.</returns>
    public byte Peek(byte register)
    {
        Sync();
        return PeekRegister(register);
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register number; the low four bits are decoded.</param>
    /// <param name="value">The value.</param>
    public void Write(byte register, byte value)
    {
        Sync();
        WriteRegister(register, value);
        Changed();
    }

    /// <summary>
    ///  Advances the CIA's own clock a cycle, for a CIA built without a machine's.
    /// </summary>
    /// <exception cref="InvalidOperationException">The CIA runs on a machine's clock.</exception>
    public void Tick()
    {
        if (!_ownsClock)
        {
            throw new InvalidOperationException("A CIA on a machine's clock runs as that clock counts.");
        }

        _clock.Advance();
    }

    private byte PeekRegister(byte register) => (register & 15) switch
    {
        0 => PortA,
        1 => (byte)(DrivenPortB & _portBInput),
        2 => _ddra,
        3 => _ddrb,
        4 => (byte)_timerA.Counter,
        5 => (byte)(_timerA.Counter >> 8),
        6 => (byte)_timerB.Counter,
        7 => (byte)(_timerB.Counter >> 8),
        8 => _todLatched ? _todLatch[0] : _todTenths,
        9 => _todLatched ? _todLatch[1] : _todSeconds,
        10 => _todLatched ? _todLatch[2] : _todMinutes,
        11 => _todLatched ? _todLatch[3] : _todHours,
        12 => _sdr,
        13 => InterruptControl,
        14 => _cra,
        _ => _crb
    };

    private void WriteRegister(byte register, byte value)
    {
        // The time of day, the timers' low latches and the interrupt mask drive no output.
        if ((register & 15) is not (4 or 6 or 8 or 9 or 10 or 11 or 13))
        {
            _outputVersion++;
        }

        switch (register & 15)
        {
            case 0:
                _pra = value;
                break;
            case 1:
                _prb = value;
                break;
            case 2:
                _ddra = value;
                break;
            case 3:
                _ddrb = value;
                break;
            case 4:
                _timerA.Latch = (ushort)((_timerA.Latch & 0xFF00) | value);
                break;
            case 5:
                WriteLatchHigh(_timerA, _cra, value);
                break;
            case 6:
                _timerB.Latch = (ushort)((_timerB.Latch & 0xFF00) | value);
                break;
            case 7:
                WriteLatchHigh(_timerB, _crb, value);
                break;
            case 8:
                WriteTod(0, value);
                break;
            case 9:
                WriteTod(1, value);
                break;
            case 10:
                WriteTod(2, value);
                break;
            case 11:
                WriteTod(3, value);
                break;
            case 12:
                _sdr = value;
                if ((_cra & SerialOutput) != 0)
                {
                    _sdrWritten = true;
                    _serialSettling = SerialSettlingCycles;
                }

                break;
            case 13:
                _icrMask = (value & 128) != 0 ? (byte)(_icrMask | (value & 31)) : (byte)(_icrMask & ~value & 31);

                // A mask write that leaves a set flag's interrupt enabled, with the pin high, raises it as a newly set
                // flag would, but not on the 8521 in the cycle after a read, whose acknowledgement is still to come. On
                // the 6526, a mask write leaving none enabled two cycles after a read takes back an interrupt due, as
                // VICE's dd0dtest measures.
                bool enabled = (_icrFlags & _icrMask) != 0;
                if (enabled && !_irq && !(Revision == Cia6526Revision.Mos8521 && (_icrReads & 1) != 0))
                {
                    _maskRaise = true;
                }
                else if (!enabled && Revision == Cia6526Revision.Mos6526 && (_icrReads & 2) != 0)
                {
                    _irqArming = false;
                }

                break;
            case 14:
                if (((_cra ^ value) & SerialOutput) != 0)
                {
                    bool before = CntLevel;
                    if ((value & SerialOutput) == 0)
                    {
                        _heldBit = HoldsBit;
                    }
                    else if (_heldBit)
                    {
                        _heldBit = false;
                        SetFlags(SerialFlag);
                    }

                    _sdrWritten = false;
                    _serialOut = true;
                    _shiftBits = _bitsToSend = _serialFlagCycles = _serialSettling = _cntLow = 0;
                    _serialUnderflow = false;
                    _cntOutput = true;
                    _outputVersion++;
                    CntChanged(before);
                }

                _cra = WriteControl(_timerA, _cra, value);
                break;
            case 15:
                _crb = WriteControl(_timerB, _crb, value);
                break;
        }
    }

    // Completes one φ2 cycle: counts the timers, shifts the shift register on timer A's underflows, sets the
    // interrupts' flags, and pulls the IRQ pin low when an enabled flag is set.
    private void Step()
    {
        // A timer that drives PB6 or PB7 pulses or toggles it as it runs out.
        bool timerOutputs = ((_cra | _crb) & PortBOutputOn) != 0;
        byte portB = timerOutputs ? DrivenPortB : (byte)0;
        bool cntRose = _cntRose;
        _cntRose = false;
        bool underflowA = _timerA.Tick(ref _cra, (_cra & 32) == 0, cntRose && (_cra & 32) != 0);
        bool countB = ((_crb >> 5) & 3) switch
        {
            0 => true,
            1 => cntRose,
            2 => underflowA,
            _ => underflowA && CntLevel
        };

        bool underflowB = _timerB.Tick(ref _crb, ((_crb >> 5) & 3) == 0, countB && ((_crb >> 5) & 3) != 0);
        if (underflowA)
        {
            SetFlags(TimerAFlag);
        }

        if ((_cra & SerialOutput) != 0)
        {
            StepSerialOutput(underflowA);
        }

        if (underflowB)
        {
            // On the 6526, an underflow in the cycle the interrupt control register is read still interrupts, but the
            // next read does not show its flag, as VICE's cia-timer-oldcias program measures.
            SetFlags(TimerBFlag);
            _timerBHidden = _icrRead && Revision == Cia6526Revision.Mos6526;
        }

        if (timerOutputs && DrivenPortB != portB)
        {
            _outputVersion++;
        }

        UpdateInterrupt();
    }

    /// <summary>
    ///  Takes one cycle of the TOD pin's mains-frequency input. Every sixth, or fifth when control register A's bit
    ///  7 selects 50 Hz, advances the clock by a tenth of a second.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The divider counts to six, where it wraps, and is compared with five or six only as it counts, so choosing
    ///   50 Hz when it has already reached five takes it round again, as VICE's <c>hzsync6</c> program measures.
    ///  </para>
    /// </remarks>
    public void TodTick()
    {
        if (_todStopped)
        {
            return;
        }

        if (++_todDivider != ((_cra & 128) != 0 ? 5 : 6))
        {
            // Six is as far as it counts: past five at 50 Hz, it wraps to zero.
            if (_todDivider == 6)
            {
                _todDivider = 0;
            }

            return;
        }

        // The alarm's flag counts from now, after the cycles not yet run.
        Sync();
        _todDivider = 0;
        AdvanceTod();
        CheckAlarm();
        Changed();
    }

    /// <summary>
    ///  Resets the registers, timers and shift register, and sets the clock to 1:00:00.0 AM, stopped until tenths
    ///  are written, without changing the levels other devices put on the pins.
    /// </summary>
    public void Reset()
    {
        // Reset replaces everything the cycles not yet run would have changed.
        _cycle = _clock.Cycles;
        _pra = _prb = _ddra = _ddrb = _cra = _crb = _icrFlags = _icrMask = 0;
        _ir = _irq = _irqArming = _irqArmingRead = _maskRaise = _icrRead = _timerBHidden = _cntRose = false;
        _newFlags = _ack = _ackNext = _icrReads = 0;
        _timerA.Reset();
        _timerB.Reset();
        _todTenths = _todSeconds = _todMinutes = 0;
        _todHours = 1;
        _alarmTenths = _alarmSeconds = _alarmMinutes = _alarmHours = 0;
        _todLatched = _alarmMatched = false;
        _todStopped = true;
        _todDivider = 0;
        _sdr = _shifter = 0;
        _shiftBits = _bitsToSend = _serialFlagCycles = _serialSettling = _cntLow = 0;
        _sdrWritten = _serialUnderflow = _lastBitSent = _heldBit = false;
        _serialOut = true;
        _cntOutput = true;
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
    // outputs. Between events the timers only count, or timer A goes round unseen and turns its toggle over, which no
    // such member shows.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void SyncEvents()
    {
        long now = _clock.Cycles;
        if (now >= _nextEvent)
        {
            CatchUp(now);
        }
    }

    // Whether the next cycle can change more than the counters: a start, stop or load reaching a timer, an underflow's
    // pulse to end, a CNT edge to count, an interrupt control register read to acknowledge or forget, or an interrupt
    // to raise.
    private bool RunsEveryCycle => _cntRose
        || _icrRead
        || _icrReads != 0
        || _irqArming
        || _maskRaise
        || _serialSettling != 0
        || (_newFlags | _ack | _ackNext) != 0
        || !_timerA.Settled(_cra, (_cra & 32) == 0)
        || !_timerB.Settled(_crb, (_crb & 96) == 0);

    // Whether each timer counts φ2, the only source that runs while nothing else is under way.
    private bool TimerACountsCycles => _timerA.Counting && (_cra & 32) == 0;

    private bool TimerBCountsCycles => _timerB.Counting && (_crb & 96) == 0;

    // Whether timer A only goes round, for a timer that counts φ2: its flag is set and doesn't interrupt, and nothing
    // else takes its underflows. The 1571's DOS leaves it so, running out every seven cycles.
    private bool TimerAGoesUnseen => (_icrMask & TimerAFlag) == 0
        && (_icrFlags & TimerAFlag) != 0
        && (_cra & (OneShot | PortBOutputOn)) == 0
        && (_crb & 64) == 0
        && _bitsToSend == 0
        && _cntOutput
        && _timerA.Counter <= _timerA.Latch;

    // Runs the cycles from the chip's count to the clock's: a cycle at a time while something is under way, otherwise
    // the counters straight down to the cycle before the next underflow, or to the clock, whichever is first, and over
    // whole turns of a timer A that goes unseen.
    private void CatchUp(long now)
    {
        while (_cycle < now)
        {
            if (!RunsEveryCycle)
            {
                long cycles = now - _cycle;
                bool countA = TimerACountsCycles;
                bool countB = TimerBCountsCycles;
                if (countB) { cycles = Math.Min(cycles, _timerB.Counter - 1); }
                if (countA)
                {
                    if (cycles > _timerA.Latch && TimerAGoesUnseen)
                    {
                        long turned = _timerA.GoRound(cycles);
                        if (countB) { _timerB.CountDown(turned); }
                        _cycle += turned;
                        continue;
                    }

                    cycles = Math.Min(cycles, _timerA.Counter - 1);
                }

                if (cycles > 0)
                {
                    if (countA) { _timerA.CountDown(cycles); }
                    if (countB) { _timerB.CountDown(cycles); }
                    _cycle += cycles;
                    continue;
                }
            }

            Step();
            _cycle++;
        }

        Schedule();
        _clock.Wake(_nextEvent);
    }

    // Finds the next event after a register access or a pin changed the chip, and has the clock's machine look at it
    // now, as its interrupt or outputs may have changed.
    private void Changed()
    {
        Schedule();
        _clock.Wake(_cycle);
    }

    // Finds the clock's count after the cycle of the chip's next event: the next cycle while something is under way,
    // else the underflow of a timer counting φ2 that something can see.
    private void Schedule()
    {
        if (RunsEveryCycle)
        {
            _nextEvent = _cycle + 1;
            return;
        }

        long next = long.MaxValue;
        if (TimerACountsCycles && !TimerAGoesUnseen)
        {
            next = _cycle + Math.Max((int)_timerA.Counter, 1);
        }

        if (TimerBCountsCycles)
        {
            next = Math.Min(next, _cycle + Math.Max((int)_timerB.Counter, 1));
        }

        _nextEvent = next;
    }

    // A high-byte write to a stopped timer loads its counter, and does not start it, even in one-shot mode: VICE's
    // irqdelay-cia1-4-old and irqdelay-cia1-oneshot-4-old programs see no underflow from it.
    private static void WriteLatchHigh(Cia6526Timer timer, byte control, byte value)
    {
        timer.Latch = (ushort)((value << 8) | (timer.Latch & 255));
        if ((control & Start) == 0)
        {
            timer.LoadRequested = true;
        }
    }

    private static byte WriteControl(Cia6526Timer timer, byte control, byte value)
    {
        if ((control & Start) == 0 && (value & Start) != 0)
        {
            timer.Toggle = true;
        }

        if ((value & ForceLoad) != 0)
        {
            timer.LoadRequested = true;
        }

        return (byte)(value & ~ForceLoad);
    }

    // Each digit is a binary counter that carries as it passes 9 (or the seconds' and minutes' high digit 5), and
    // otherwise wraps within its bits: so $0F goes to $00 and $79 to $00, neither carrying, as VICE's fix-sec and
    // fix-min programs measure.
    private static byte IncrementSexagesimal(byte value, out bool carry)
    {
        carry = false;
        int low = value & 15;
        if (low != 9)
        {
            return (byte)((value & 0x70) | ((low + 1) & 15));
        }

        int high = value >> 4;
        if (high == 5)
        {
            carry = true;
            return 0;
        }

        return (byte)(((high + 1) & 7) << 4);
    }

    // The interrupt control register as a read would return it: the flags, but for a hidden timer B flag, and bit 7.
    private byte InterruptControl =>
        (byte)((_icrFlags & (_timerBHidden ? ~TimerBFlag : 0xFF)) | (_ir ? 128 : 0));

    // Sets interrupt flags, which the acknowledgement of a read before they were set leaves set.
    private void SetFlags(byte flags)
    {
        _icrFlags |= flags;
        _newFlags |= flags;
        _ack &= (byte)~flags;
        _ackNext &= (byte)~flags;
    }

    // A read of the interrupt control register returns the flags and bit 7 and lets the IRQ pin go. The 6526 clears
    // the flags at once and bit 7 a cycle later; the 8521 clears both a cycle later, so a read in the next cycle sees
    // them again, but for bit 7 in one corner: when an earlier read's acknowledgement, from the cycle before, lands
    // in the cycle of a read that showed bit 7 of an interrupt then due, bit 7 goes a cycle early, which no program
    // here measures. A read in the cycle an interrupt is due keeps the pin from falling: the 6526 still sets bit 7 in
    // that cycle, and the 8521 shows it in this read. These are what VICE's dd0dtest program measures, reading $DD0D
    // twice in a row with INC $DD0D,X.
    private byte ReadInterruptControl()
    {
        if (_timerBHidden)
        {
            _icrFlags &= unchecked((byte)~TimerBFlag);
            _timerBHidden = false;
        }

        byte value = InterruptControl;
        if (Revision == Cia6526Revision.Mos8521 && _irqArming && _icrFlags != 0)
        {
            _ir = true;
            value |= 128;
        }

        if (Revision == Cia6526Revision.Mos6526)
        {
            _icrFlags = 0;
            _ackNext |= 128;
        }
        else if (value != 0)
        {
            _ackNext |= (byte)(value | 128);
        }

        // A flag the read returns, set by FLAG, CNT or the alarm earlier in its cycle, no longer raises an interrupt:
        // what the acknowledgement implies, as no program here measures it.
        _newFlags &= (byte)~value;

        _irqArmingRead = _irqArming;
        _irq = false;
        _icrRead = true;
        return value;
    }

    // Completes a cycle's interrupt: the acknowledgement of a read a cycle ago, then an interrupt due from the cycle
    // before, then a flag newly set while enabled, or a mask write leaving a set one enabled. That pulls the IRQ pin
    // low and sets bit 7 in this cycle on the 8521, and a cycle later on the 6526 or on an 8521 read in this cycle.
    private void UpdateInterrupt()
    {
        if (_ack != 0)
        {
            _icrFlags &= (byte)(~_ack & 31);
            _ir &= (_ack & 128) == 0;
        }

        _ack = _ackNext;
        _ackNext = 0;
        if (_irqArming)
        {
            _ir |= !(_irqArmingRead && Revision == Cia6526Revision.Mos8521);
            _irq |= !_irqArmingRead;
            _irqArming = _irqArmingRead = false;
        }

        if ((_newFlags & _icrMask) != 0 || _maskRaise)
        {
            if (Revision == Cia6526Revision.Mos6526 || _icrRead)
            {
                _irqArming = true;
            }
            else
            {
                _ir = _irq = true;
            }
        }

        _newFlags = 0;
        _maskRaise = false;
        _icrReads = (byte)(((_icrReads << 1) | (_icrRead ? 1 : 0)) & 3);
        _icrRead = false;
    }

    private void CntChanged(bool before)
    {
        if (before || !CntLevel)
        {
            return;
        }

        _cntRose = true;
        if ((_cra & 64) == 0)
        {
            ShiftIn();
        }
    }

    private void WriteTod(int index, byte value)
    {
        bool alarm = (_crb & 128) != 0;
        switch (index)
        {
            case 0:
                value &= 15;
                if (alarm)
                {
                    _alarmTenths = value;
                }
                else
                {
                    _todTenths = value;
                    _todStopped = false;
                }

                break;
            case 1:
                value &= 127;
                if (alarm)
                {
                    _alarmSeconds = value;
                }
                else
                {
                    _todSeconds = value;
                }

                break;
            case 2:
                value &= 127;
                if (alarm)
                {
                    _alarmMinutes = value;
                }
                else
                {
                    _todMinutes = value;
                }

                break;
            default:
                value &= 0x9F;
                if (alarm)
                {
                    _alarmHours = value;
                }
                else
                {
                    // The chip turns AM to PM, and PM to AM, as twelve o'clock is written.
                    _todHours = (value & 31) == 0x12 ? (byte)(value ^ 128) : value;
                    _todStopped = true;
                    _todDivider = 0;
                }

                break;
        }

        CheckAlarm();
    }

    private void AdvanceTod()
    {
        _todTenths = (byte)((_todTenths + 1) & 15);
        if (_todTenths != 10)
        {
            return;
        }

        _todTenths = 0;
        _todSeconds = IncrementSexagesimal(_todSeconds, out bool carry);
        if (!carry)
        {
            return;
        }

        _todMinutes = IncrementSexagesimal(_todMinutes, out carry);
        if (!carry)
        {
            return;
        }

        // The hours' high digit is one bit, and carries nothing: $19 goes to $1A, as VICE's fix-hour program
        // measures.
        int hour = _todHours & 31;
        int meridiem = _todHours & 128;
        if (hour == 0x11)
        {
            _todHours = (byte)(0x12 | (meridiem ^ 128));
        }
        else if (hour == 0x12)
        {
            _todHours = (byte)(1 | meridiem);
        }
        else if (hour == 9)
        {
            _todHours = (byte)(0x10 | meridiem);
        }
        else
        {
            _todHours = (byte)((hour & 0x10) | ((hour + 1) & 15) | meridiem);
        }
    }

    // The flag is set as the time comes to match the alarm, not while it stays matched: writing the time it already
    // shows raises no second alarm, as VICE's 4tod and 5tod programs measure.
    private void CheckAlarm()
    {
        bool matched = _todTenths == _alarmTenths && _todSeconds == _alarmSeconds;
        matched = matched && _todMinutes == _alarmMinutes && _todHours == _alarmHours;
        if (matched && !_alarmMatched)
        {
            SetFlags(AlarmFlag);
        }

        _alarmMatched = matched;
    }

    // Whether turning the port to input now leaves its flag to be set as it is turned to output again: with CNT low,
    // seen four and five cycles late, and in the second cycle after a fall that sent a bit but the last. VICE's
    // cia-sdr-icr programs measure it by stopping the port in each cycle of a byte.
    private bool HoldsBit => (_cntLow & 0b11000) != 0 || ((_cntLow & 0b111) == 0b011 && !_lastBitSent);

    // Runs a cycle of the serial port as an output: CNT turns over as timer A runs out, a fall sending the next bit,
    // and the flag follows the last bit's fall. The next byte is taken as the flag is set, or in the write's cycle once
    // it has been, and its top bit goes out at the next fall.
    private void StepSerialOutput(bool underflow)
    {
        // A byte that waits follows the last one without a gap even at a latch of 1, whose underflow for the next fall
        // comes as the flag is set: transmission is continuous while the processor stays a byte ahead (the data sheet).
        if (_serialFlagCycles != 0 && --_serialFlagCycles == 0)
        {
            SetFlags(SerialFlag);
            TakeSerialByte();
        }

        underflow = underflow && (_bitsToSend != 0 || !_cntOutput);
        if (underflow && !_serialUnderflow)
        {
            ShiftOut();
        }

        _serialUnderflow = underflow;
        _cntLow = ((_cntLow << 1) | (_cntOutput ? 0 : 1)) & 0b11111;
        if (_bitsToSend == 0 && _serialFlagCycles == 0)
        {
            TakeSerialByte();
        }

        if (_serialSettling != 0)
        {
            _serialSettling--;
        }
    }

    private void TakeSerialByte()
    {
        if (_sdrWritten)
        {
            _shifter = _sdr;
            _sdrWritten = false;
            _bitsToSend = 8;
        }
    }

    private void ShiftOut()
    {
        bool before = CntLevel;
        _cntOutput = !_cntOutput;
        _outputVersion++;
        CntChanged(before);
        _serialSettling = SerialSettlingCycles;
        if (_cntOutput)
        {
            return;
        }

        // The bit is valid until the next fall (the data sheet's serial port).
        _serialOut = (_shifter & 128) != 0;
        _shifter <<= 1;
        _lastBitSent = --_bitsToSend == 0;
        if (_lastBitSent)
        {
            _serialFlagCycles = SerialFlagCycles;
        }
    }

    private void ShiftIn()
    {
        _shifter = (byte)((_shifter << 1) | (SerialDataInput ? 1 : 0));
        if (++_shiftBits < 8)
        {
            return;
        }

        _shiftBits = 0;
        _sdr = _shifter;
        SetFlags(SerialFlag);
    }
}
