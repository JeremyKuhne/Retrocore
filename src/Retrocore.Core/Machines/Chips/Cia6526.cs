// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  CPU-cycle 6526 CIA: two parallel ports, two interval timers, a time-of-day clock, a shift register and FLAG.
/// </summary>
/// <remarks>
///  <para>
///   Written from the 6526 data sheet. Each <see cref="Tick"/> is one φ2 cycle, after that cycle's register access.
///   A timer starts counting two cycles after the write that starts it and stops two cycles after the write that
///   stops it, a forced load or a load from a high-byte write reaches the counter in the cycle after the write and
///   that cycle does not count, and an underflow reloads the counter from its latch and holds it for one cycle, so
///   a continuous timer with latch N underflows every N + 1 cycles (and a latch of 0 every 2).
///  </para>
///  <para>
///   These delays and the revisions' IRQ difference are provisional: phase C1 checks them against the VICE CIA test
///   programs and MAME's <c>c64</c> traces. The PC handshake pin is not modelled; the 64 leaves it on the user port.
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
    private const byte ForceLoad = 16;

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
    private bool _irq;
    private bool _irqArming;
    private byte _portAInput = 255;
    private byte _portBInput = 255;
    private bool _cnt = true;
    private bool _cntRose;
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
    private bool _todStopped;
    private int _todDivider;
    private byte _sdr;
    private byte _shifter;
    private int _shiftBits;
    private bool _sdrWritten;
    private bool _shifting;
    private bool _cntOutput = true;

    /// <summary>
    ///  Creates a reset CIA of the given revision.
    /// </summary>
    /// <param name="revision">The chip, which decides when an interrupt reaches the IRQ pin.</param>
    public Cia6526(Cia6526Revision revision = Cia6526Revision.Mos6526)
    {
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
    public bool InterruptRequested => _irq;

    /// <summary>
    ///  Gets or sets the levels other devices put on PA's pins.
    /// </summary>
    public byte PortAInput
    {
        get => _portAInput;
        set => _portAInput = value;
    }

    /// <summary>
    ///  Gets or sets the levels other devices put on PB's pins.
    /// </summary>
    public byte PortBInput
    {
        get => _portBInput;
        set => _portBInput = value;
    }

    /// <summary>
    ///  Gets PA's pins: the output register where the data direction register makes a pin an output, else the input.
    /// </summary>
    public byte PortA => (byte)((_pra & _ddra) | (_portAInput & ~_ddra));

    /// <summary>
    ///  Gets PB's pins, with PB6 and PB7 carrying timer A's and timer B's outputs when their control registers say.
    /// </summary>
    public byte PortB => MixPortB(_portBInput);

    /// <summary>
    ///  Gets what PA drives: the output register on output pins, and high on input pins, as pull-ups leave them.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The 64's keyboard and joysticks pull lines low between the two CIA 1 ports, so the machine combines each
    ///   port's driven levels with the other's rather than reading <see cref="PortA"/>.
    ///  </para>
    /// </remarks>
    public byte PortAOutput => (byte)((_pra & _ddra) | ~_ddra);

    /// <summary>
    ///  Gets what PB drives: the output register, or the timers' outputs on PB6 and PB7, on output pins, and high on
    ///  input pins.
    /// </summary>
    public byte PortBOutput => MixPortB(255, drivenOnly: true);

    /// <summary>
    ///  Gets or sets the CNT pin. A rising edge counts for a timer counting CNT and, in input mode, shifts
    ///  <see cref="SerialDataInput"/> into the shift register.
    /// </summary>
    public bool Cnt
    {
        get => (_cra & 64) != 0 ? _cntOutput : _cnt;
        set
        {
            bool rose = !_cnt && value;
            _cnt = value;
            if (!rose)
            {
                return;
            }

            _cntRose = true;
            if ((_cra & 64) == 0)
            {
                ShiftIn();
            }
        }
    }

    /// <summary>
    ///  Gets or sets the SP pin as an input, which a rising CNT shifts in while the shift register is in input mode.
    /// </summary>
    public bool SerialDataInput { get; set; } = true;

    /// <summary>
    ///  Gets the SP pin as an output: the shift register's top bit while it shifts out, else high.
    /// </summary>
    public bool SerialDataOutput => !_shifting || (_shifter & 128) != 0;

    /// <summary>
    ///  Gets or sets the FLAG pin. A falling edge sets the FLAG interrupt.
    /// </summary>
    public bool Flag
    {
        get => _flag;
        set
        {
            if (_flag && !value)
            {
                _icrFlags |= FlagPinFlag;
            }

            _flag = value;
        }
    }

    /// <summary>
    ///  Reads a register, with the side effects of the access: the interrupt control register clears its flags,
    ///  and the hours register latches the time-of-day clock until tenths are read.
    /// </summary>
    /// <param name="register">The register number; the low four bits are decoded.</param>
    /// <returns>The register's value.</returns>
    public byte Read(byte register)
    {
        byte value = Peek(register);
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
                _icrFlags = 0;
                _irq = _irqArming = false;
                break;
        }

        return value;
    }

    /// <summary>
    ///  Reads a register without its side effects.
    /// </summary>
    /// <param name="register">The register number; the low four bits are decoded.</param>
    /// <returns>The register's value.</returns>
    public byte Peek(byte register) => (register & 15) switch
    {
        0 => PortA,
        1 => PortB,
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
        13 => (byte)(_icrFlags | (_irq ? 128 : 0)),
        14 => _cra,
        _ => _crb
    };

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register number; the low four bits are decoded.</param>
    /// <param name="value">The value.</param>
    public void Write(byte register, byte value)
    {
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
                if ((_cra & 64) != 0)
                {
                    _sdrWritten = true;
                }

                break;
            case 13:
                _icrMask = (value & 128) != 0 ? (byte)(_icrMask | (value & 31)) : (byte)(_icrMask & ~value & 31);
                break;
            case 14:
                if (((_cra ^ value) & 64) != 0)
                {
                    _shifting = _sdrWritten = false;
                    _shiftBits = 0;
                    _cntOutput = true;
                }

                _cra = WriteControl(_timerA, _cra, value);
                break;
            case 15:
                _crb = WriteControl(_timerB, _crb, value);
                break;
        }
    }

    /// <summary>
    ///  Completes one φ2 cycle: counts the timers, shifts the shift register on timer A's underflows, and raises the
    ///  IRQ pin's interrupts.
    /// </summary>
    public void Tick()
    {
        bool cntRose = _cntRose;
        _cntRose = false;
        bool underflowA = _timerA.Tick(ref _cra, (_cra & 32) == 0 || cntRose);
        bool countB = ((_crb >> 5) & 3) switch
        {
            0 => true,
            1 => cntRose,
            2 => underflowA,
            _ => underflowA && _cnt
        };

        bool underflowB = _timerB.Tick(ref _crb, countB);
        if (underflowA)
        {
            _icrFlags |= TimerAFlag;
            if ((_cra & 64) != 0)
            {
                ShiftOut();
            }
        }

        if (underflowB)
        {
            _icrFlags |= TimerBFlag;
        }

        if ((_icrFlags & _icrMask) == 0)
        {
            _irqArming = false;
        }
        else if (!_irq)
        {
            if (Revision == Cia6526Revision.Mos8521 || _irqArming)
            {
                _irq = true;
            }
            else
            {
                _irqArming = true;
            }
        }
    }

    /// <summary>
    ///  Takes one cycle of the TOD pin's mains-frequency input. Every sixth, or fifth when control register A's bit
    ///  7 selects 50 Hz, advances the clock by a tenth of a second.
    /// </summary>
    public void TodTick()
    {
        if (_todStopped || ++_todDivider < ((_cra & 128) != 0 ? 5 : 6))
        {
            return;
        }

        _todDivider = 0;
        AdvanceTod();
        CheckAlarm();
    }

    /// <summary>
    ///  Resets the registers, timers and shift register, and sets the clock to 1:00:00.0 AM, without changing the
    ///  levels other devices put on the pins.
    /// </summary>
    public void Reset()
    {
        _pra = _prb = _ddra = _ddrb = _cra = _crb = _icrFlags = _icrMask = 0;
        _irq = _irqArming = false;
        _timerA.Reset();
        _timerB.Reset();
        _todTenths = _todSeconds = _todMinutes = 0;
        _todHours = 1;
        _alarmTenths = _alarmSeconds = _alarmMinutes = _alarmHours = 0;
        _todLatched = _todStopped = false;
        _todDivider = 0;
        _sdr = _shifter = 0;
        _shiftBits = 0;
        _sdrWritten = _shifting = false;
        _cntOutput = true;
    }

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

    private static byte IncrementBcd(byte value) => (value & 15) == 9 ? (byte)((value & 0xF0) + 16) : (byte)(value + 1);

    private byte MixPortB(byte input, bool drivenOnly = false)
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

        return drivenOnly
            ? (byte)((output & direction) | ~direction)
            : (byte)((output & direction) | (input & ~direction));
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
        _todSeconds = IncrementBcd(_todSeconds);
        if (_todSeconds != 0x60)
        {
            return;
        }

        _todSeconds = 0;
        _todMinutes = IncrementBcd(_todMinutes);
        if (_todMinutes != 0x60)
        {
            return;
        }

        _todMinutes = 0;
        int hour = _todHours & 31;
        int meridiem = _todHours & 128;
        _todHours = hour switch
        {
            0x11 => (byte)(0x12 | (meridiem ^ 128)),
            0x12 => (byte)(1 | meridiem),
            _ => (byte)(IncrementBcd((byte)hour) | meridiem)
        };
    }

    private void CheckAlarm()
    {
        if (_todTenths == _alarmTenths
            && _todSeconds == _alarmSeconds
            && _todMinutes == _alarmMinutes
            && _todHours == _alarmHours)
        {
            _icrFlags |= AlarmFlag;
        }
    }

    private void ShiftOut()
    {
        if (!_shifting)
        {
            if (!_sdrWritten)
            {
                return;
            }

            _shifter = _sdr;
            _sdrWritten = false;
            _shifting = true;
            _shiftBits = 0;
            _cntOutput = false;
            return;
        }

        _cntOutput = !_cntOutput;
        if (!_cntOutput)
        {
            return;
        }

        // CNT rose, so the receiver has taken the top bit; the next bit goes out as CNT falls.
        _shifter <<= 1;
        if (++_shiftBits < 8)
        {
            return;
        }

        _icrFlags |= SerialFlag;
        _shiftBits = 0;
        if (_sdrWritten)
        {
            _shifter = _sdr;
            _sdrWritten = false;
        }
        else
        {
            _shifting = false;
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
        _icrFlags |= SerialFlag;
    }
}
