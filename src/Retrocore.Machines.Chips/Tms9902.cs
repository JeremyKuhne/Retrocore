// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Texas Instruments TMS 9902 Asynchronous Communications Controller: one serial port with its own data rate
///  generators and an interval timer, reached through 32 CRU bits.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the <i>TMS 9902A Asynchronous Communications Controller</i> data manual (1984), cited by section,
///   with the <i>TMS 9902</i> preliminary data sheet (January 1977) beside it. The CRU bits are addressed by the select
///   lines S0-S4, given here as 0-31. Written (§2.1.1, Table 1): 31 RESET, 21 DSCENB, 20 TIMENB, 19 XBIENB, 18 RIENB,
///   17 BRKON, 16 RTSON, 15 TSTMD, 14-11 the register load flags LDCTRL, LDIR, LRDR and LXDR, and 10-0 the register the
///   highest flag set picks (Table 2): the control register (bits 7-0), the interval register (7-0), the receive and
///   transmit data rate registers (10-0, both when both flags are set), or with no flag set and BRKON clear the
///   transmit buffer (7-0). Writing bit 7 of the control or interval register clears its flag, and bit 10 of the
///   receive data rate register LRDR; LXDR is cleared by writing a zero to bit 11 (§2.1.1, Table 4). Read (§2.1.3,
///   Table 5): 31 INT, 30 FLAG, 29 DSCH, 28 CTS, 27 DSR, 26 RTS, 25 TIMELP, 24 TIMERR, 23 XSRE, 22 XBRE, 21 RBRL, 20
///   DSCINT, 19 TIMINT, 17 XBINT, 16 RBINT, 15 RIN, 14 RSBD, 13 RFBD, 12 RFER, 11 ROVER, 10 RPER, 9 RCVERR and 7-0 the
///   receive buffer; 18 and 8 read 0.
///  </para>
///  <para>
///   <see cref="Advance"/> counts φ clocks, which the chip divides by 3, or by 4 with the control register's CLK4M,
///   for its internal clock (§2.1.2.1). The interval timer (§2.4, Figure 6) is an 8-bit counter that counts down once
///   each 64 internal clocks (2 in test mode) from RESET on, LDIR or not; reaching zero reloads it from the interval
///   register and sets TIMELP, and TIMERR too if TIMELP was still set, and clearing LDIR reloads it and starts the 64
///   clocks again (a zero written to LDIR while it is already clear does nothing, the model's reading). A counter
///   loaded with 0 wraps, so an interval register of 0 takes 256 counts (the model's reading). The data rate registers
///   give half a bit as (RDV8 or XDV8 ? 8 : 1) times their 10-bit count internal clocks (§2.1.2.3-2.1.2.4); a count of
///   0 is taken as 1024 (the model's reading).
///  </para>
///  <para>
///   Characters cross the line whole, as <see cref="Uart6402"/>'s do. The transmitter (§2.2) runs while RTS is active
///   and the CTS input active: a character in the buffer moves to the shift register, setting XBRE, and
///   <see cref="Transmitted"/> receives it, masked to the character length, once its start bit, data, parity and stop
///   bits (1, 1½ or 2) have taken their time; then XSRE sets. RTS goes active when RTSON is set and inactive once
///   RTSON is clear, both registers are empty and BRKON is clear. A break sends nothing. The far end delivers each
///   character with <see cref="Receive"/>, paced by <see cref="ClocksPerCharacter"/>: it goes into the receive buffer
///   as its stop bit is sampled (§2.3), setting RBRL, with ROVER set if RBRL was still set; a whole character has
///   correct parity and a stop bit, so RPER and RFER clear. RIN reads 1 (the idle line) and RSBD and RFBD 0, as no
///   character is ever part way in, except that in test mode a break reads RIN as 0. In test mode (TSTMD) RTS drives
///   CTS, DSR reads active and the transmitter's characters come back to the receiver; the CTS and DSR inputs and
///   <see cref="Receive"/> still act (the model doesn't cut them off).
///  </para>
///  <para>
///   The CTS and DSR inputs (<see cref="ClearToSend"/>, <see cref="DataSetReady"/>) and the RTS output
///   (<see cref="RequestToSend"/>) are given as active, the pins' low level; changing an input sets DSCH (§2.1.3).
///   <see cref="Interrupt"/> is INT's active level (§2.5).
///  </para>
/// </remarks>
public sealed class Tms9902
{
    /// <summary>
    ///  The internal clocks per count of the interval timer (§2.4).
    /// </summary>
    public const int ClocksPerTimerCount = 64;

    private const int TestModeClocksPerTimerCount = 2;

    private byte _control;
    private byte _interval;
    private int _receiveRate;
    private int _transmitRate;
    private byte _transmitBuffer;

    private bool _loadControl;
    private bool _loadInterval;
    private bool _loadReceiveRate;
    private bool _loadTransmitRate;
    private bool _requestToSendOn;
    private bool _breakOn;
    private bool _testMode;
    private bool _statusChangeEnabled;
    private bool _timerEnabled;
    private bool _transmitEnabled;
    private bool _receiveEnabled;

    private bool _statusChange;
    private bool _timerElapsed;
    private bool _timerError;
    private bool _shiftEmpty;
    private bool _bufferEmpty;
    private bool _received;
    private bool _overrun;
    private byte _receiveBuffer;
    private bool _requestToSend;

    private bool _clearToSend;
    private bool _dataSetReady;

    private long _phase;
    private int _timer;
    private int _timerPrescaler;
    private byte _shiftData;
    private long _shiftRemaining;

    /// <summary>
    ///  Creates a 9902 as RESET leaves it.
    /// </summary>
    public Tms9902() => Reset();

    /// <summary>
    ///  Gets or sets what receives each character the transmitter sends, as its last stop bit leaves.
    /// </summary>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets whether INT is active: an enabled interrupt condition is present (§2.5).
    /// </summary>
    public bool Interrupt =>
        (_statusChange && _statusChangeEnabled)
            || (_timerElapsed && _timerEnabled)
            || (_bufferEmpty && _transmitEnabled)
            || (_received && _receiveEnabled);

    /// <summary>
    ///  Gets whether the RTS output is active (low).
    /// </summary>
    public bool RequestToSend => _requestToSend;

    /// <summary>
    ///  Gets or sets whether the CTS input is active (low); a change sets DSCH.
    /// </summary>
    public bool ClearToSend
    {
        get => _clearToSend;
        set
        {
            if (value != _clearToSend)
            {
                _clearToSend = value;
                _statusChange = true;
                UpdateTransmitter();
            }
        }
    }

    /// <summary>
    ///  Gets or sets whether the DSR input is active (low); a change sets DSCH.
    /// </summary>
    public bool DataSetReady
    {
        get => _dataSetReady;
        set
        {
            if (value != _dataSetReady)
            {
                _dataSetReady = value;
                _statusChange = true;
            }
        }
    }

    /// <summary>
    ///  Gets the control register: SBS1, SBS2, PENB, PODD, CLK4M, unused, RCL1 and RCL0 from bit 7 down (§2.1.2.1).
    /// </summary>
    public byte Control => _control;

    /// <summary>
    ///  Gets the interval register (§2.1.2.2).
    /// </summary>
    public byte Interval => _interval;

    /// <summary>
    ///  Gets the receive data rate register: RDV8 in bit 10 and the count in bits 9-0 (§2.1.2.3).
    /// </summary>
    public int ReceiveRate => _receiveRate;

    /// <summary>
    ///  Gets the transmit data rate register: XDV8 in bit 10 and the count in bits 9-0 (§2.1.2.4).
    /// </summary>
    public int TransmitRate => _transmitRate;

    /// <summary>
    ///  Gets whether the receive buffer holds a character the processor has not taken (RBRL).
    /// </summary>
    public bool IsReceiveBufferLoaded => _received;

    /// <summary>
    ///  Gets whether the receiver can take another character without overrunning: RBRL is clear.
    /// </summary>
    public bool CanReceive => !_received;

    /// <summary>
    ///  Gets the number of data bits in a character, 5 to 8 (§2.1.2.1).
    /// </summary>
    public int CharacterLength => 5 + (_control & 0x03);

    /// <summary>
    ///  Gets the φ clocks one received character takes on the line: its start bit, data bits, parity bit if enabled
    ///  and the one stop bit the receiver tests, at the receive data rate.
    /// </summary>
    public long ClocksPerCharacter =>
        (1 + CharacterLength + (ParityEnabled ? 1 : 0) + 1) * 2L * HalfBit(_receiveRate) * Divider;

    private bool ParityEnabled => (_control & 0x20) != 0;

    private int Divider => (_control & 0x08) != 0 ? 4 : 3;

    // A break holds XOUT at 0 while the transmitter is active with both registers empty (§2.1.1, bit 17).
    private bool Breaking => _breakOn && TransmitterActive && _shiftEmpty && _bufferEmpty;

    private bool TransmitterActive => _requestToSend && (_testMode || _clearToSend);

    /// <summary>
    ///  Reads a CRU bit (§2.1.3, Table 5).
    /// </summary>
    /// <param name="select">The select lines S0-S4, 0 to 31.</param>
    /// <returns>The bit.</returns>
    public bool ReadBit(int select) => select switch
    {
        31 => Interrupt,
        30 => _loadControl || _loadInterval || _loadReceiveRate || _loadTransmitRate || _breakOn,
        29 => _statusChange,
        28 => _testMode ? _requestToSend : _clearToSend,
        27 => _testMode || _dataSetReady,
        26 => _requestToSend,
        25 => _timerElapsed,
        24 => _timerError,
        23 => _shiftEmpty,
        22 => _bufferEmpty,
        21 => _received,
        20 => _statusChange && _statusChangeEnabled,
        19 => _timerElapsed && _timerEnabled,
        17 => _bufferEmpty && _transmitEnabled,
        16 => _received && _receiveEnabled,
        15 => !(_testMode && Breaking),
        11 or 9 => _overrun,
        >= 0 and <= 7 => (_receiveBuffer & (1 << select)) != 0,
        _ => false
    };

    /// <summary>
    ///  Writes a CRU bit (§2.1.1, Table 1).
    /// </summary>
    /// <param name="select">The select lines S0-S4, 0 to 31.</param>
    /// <param name="value">The bit.</param>
    public void WriteBit(int select, bool value)
    {
        switch (select)
        {
            case 31:
                Reset();
                return;
            case 21:
                _statusChangeEnabled = value;
                _statusChange = false;
                break;
            case 20:
                _timerEnabled = value;
                _timerElapsed = false;
                _timerError = false;
                break;
            case 19:
                _transmitEnabled = value;
                break;
            case 18:
                _receiveEnabled = value;
                _received = false;
                break;
            case 17:
                _breakOn = value;
                break;
            case 16:
                _requestToSendOn = value;
                if (value)
                {
                    _requestToSend = true;
                }

                break;
            case 15:
                _testMode = value;
                break;
            case 14:
                _loadControl = value;
                break;
            case 13:
                SetLoadInterval(value);
                break;
            case 12:
                _loadReceiveRate = value;
                break;
            case 11:
                _loadTransmitRate = value;
                break;
            case >= 0 and <= 10:
                WriteData(select, value);
                break;
        }

        UpdateTransmitter();
    }

    /// <summary>
    ///  Delivers a character from the line to the receiver, as its stop bit is sampled (§2.3).
    /// </summary>
    /// <param name="value">The character; bits past the character length are dropped.</param>
    public void Receive(byte value)
    {
        _receiveBuffer = (byte)(value & ((1 << CharacterLength) - 1));
        _overrun = _received;
        _received = true;
    }

    /// <summary>
    ///  Runs the timer and the transmitter for a number of φ clocks.
    /// </summary>
    /// <param name="clocks">The φ clocks.</param>
    public void Advance(long clocks)
    {
        _phase += clocks;
        long internalClocks = _phase / Divider;
        _phase %= Divider;
        if (internalClocks == 0)
        {
            return;
        }

        RunTimer(internalClocks);

        UpdateTransmitter();
        RunTransmitter(internalClocks);
    }

    /// <summary>
    ///  Resets the chip, as a write to bit 31 does (§2.1.1): interrupts disabled, the transmitter and receiver idle,
    ///  RTS inactive, the load flags set and BRKON clear. RTSON, TSTMD and ROVER clear too, and the registers, DSCH and
    ///  the interval timer's count are kept and its 64-clock prescaler starts again (the model's reading of what §2.1.1
    ///  leaves unsaid).
    /// </summary>
    public void Reset()
    {
        _statusChangeEnabled = false;
        _timerEnabled = false;
        _transmitEnabled = false;
        _receiveEnabled = false;
        _requestToSendOn = false;
        _requestToSend = false;
        _breakOn = false;
        _testMode = false;
        _loadControl = true;
        _loadInterval = true;
        _loadReceiveRate = true;
        _loadTransmitRate = true;
        _shiftEmpty = true;
        _bufferEmpty = true;
        _shiftRemaining = 0;
        _received = false;
        _overrun = false;
        _timerElapsed = false;
        _timerError = false;
        _timerPrescaler = 0;
    }

    private static int HalfBit(int rate)
    {
        int count = rate & 0x3FF;
        return ((rate & 0x400) != 0 ? 8 : 1) * (count == 0 ? 1024 : count);
    }

    private void WriteData(int bit, bool value)
    {
        if (_loadControl)
        {
            if (bit <= 7)
            {
                _control = Set(_control, bit, value);
                _loadControl = bit != 7;
            }
        }
        else if (_loadInterval)
        {
            if (bit <= 7)
            {
                _interval = Set(_interval, bit, value);
                if (bit == 7)
                {
                    SetLoadInterval(value: false);
                }
            }
        }
        else if (_loadReceiveRate || _loadTransmitRate)
        {
            int mask = 1 << bit;
            if (_loadTransmitRate)
            {
                _transmitRate = value ? _transmitRate | mask : _transmitRate & ~mask;
            }

            if (_loadReceiveRate)
            {
                _receiveRate = value ? _receiveRate | mask : _receiveRate & ~mask;
                _loadReceiveRate = bit != 10;
            }
        }
        else if (!_breakOn && bit <= 7)
        {
            _transmitBuffer = Set(_transmitBuffer, bit, value);
            if (bit == 7)
            {
                _bufferEmpty = false;
            }
        }
    }

    private static byte Set(byte register, int bit, bool value) =>
        (byte)(value ? register | (1 << bit) : register & ~(1 << bit));

    private void SetLoadInterval(bool value)
    {
        if (_loadInterval && !value)
        {
            // Clearing LDIR loads the interval register into the timer, starting the interval (§2.4).
            _timer = _interval;
            _timerPrescaler = 0;
        }

        _loadInterval = value;
    }

    private void RunTimer(long internalClocks)
    {
        int perCount = _testMode ? TestModeClocksPerTimerCount : ClocksPerTimerCount;
        long counts = (_timerPrescaler + internalClocks) / perCount;
        _timerPrescaler = (int)((_timerPrescaler + internalClocks) % perCount);
        while (counts > 0)
        {
            // The counts until zero: a counter at 0 wraps to 255 first.
            int toZero = _timer == 0 ? 256 : _timer;
            if (counts < toZero)
            {
                _timer = (int)(toZero - counts);
                return;
            }

            counts -= toZero;
            _timer = _interval;
            _timerError |= _timerElapsed;
            _timerElapsed = true;
        }
    }

    private void RunTransmitter(long internalClocks)
    {
        while (internalClocks > 0 && !_shiftEmpty)
        {
            long step = Math.Min(internalClocks, _shiftRemaining);
            _shiftRemaining -= step;
            internalClocks -= step;
            if (_shiftRemaining > 0)
            {
                return;
            }

            _shiftEmpty = true;
            byte character = (byte)(_shiftData & ((1 << CharacterLength) - 1));
            Transmitted?.Invoke(character);
            if (_testMode)
            {
                Receive(character);
            }

            UpdateTransmitter();
        }
    }

    // Moves a waiting character into the idle shift register while the transmitter is active, and lets RTS go once
    // nothing is left to send (§2.2).
    private void UpdateTransmitter()
    {
        if (_shiftEmpty && !_bufferEmpty && TransmitterActive)
        {
            _shiftData = _transmitBuffer;
            _bufferEmpty = true;
            _shiftEmpty = false;
            _shiftRemaining = CharacterHalfBits() * (long)HalfBit(_transmitRate);
        }

        if (!_requestToSendOn && _shiftEmpty && _bufferEmpty && !_breakOn)
        {
            _requestToSend = false;
        }
    }

    // The half bits a transmitted character takes: start bit, data, parity and the stop bits SBS1 and SBS2 pick.
    private int CharacterHalfBits()
    {
        int stopHalves = (_control >> 6) switch
        {
            0 => 3,
            1 => 4,
            _ => 2
        };

        return (2 * (1 + CharacterLength + (ParityEnabled ? 1 : 0))) + stopHalves;
    }
}
