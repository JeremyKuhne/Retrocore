// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  What Ricoh's RP5C01 and RP5C15 real-time clocks share: BCD counters from seconds to years in 4-bit registers, in
///  banks that the mode register chooses.
/// </summary>
/// <remarks>
///  <para>
///   Written from the RP5C15's data sheet (EK-086-9908, June 1995). "The model's reading" marks what it leaves open.
///  </para>
///  <para>
///   The alarm and clock output pins aren't modelled: their registers hold what is written and nothing follows from it.
///  </para>
/// </remarks>
public abstract class RicohClock
{
    /// <summary>
    ///  The rate of the clock's crystal.
    /// </summary>
    public const int CrystalHertz = 32_768;

    // Bank 0, the counters. Each tens counter follows its units.
    private const int Second = 0x0;
    private const int Minute = 0x2;
    private const int Hour = 0x4;
    private const int DayOfWeek = 0x6;
    private const int Day = 0x7;
    private const int Month = 0x9;
    private const int Year = 0xB;

    // Bank 1.
    private const int HourSystem = 0xA;
    private const int LeapYear = 0xB;

    // Every bank.
    private const int Mode = 0xD;
    private const int Test = 0xE;
    private const int ResetControl = 0xF;

    // Mode bits.
    private const byte TimerEnable = 0x8;

    // The afternoon bit of the ten hours counter, in the 12-hour system.
    private const byte Afternoon = 0x2;

    // The bits each counter has; the rest read 0 (the address mapping table).
    private static readonly byte[] s_counterBits = [0xF, 0x7, 0xF, 0x7, 0xF, 0x3, 0x7, 0xF, 0x3, 0xF, 0x1, 0xF, 0xF];

    private readonly byte[] _counters = new byte[13];
    private readonly byte[] _settings = new byte[13];

    // The bits each of bank 1's registers has, and the mode register's.
    private readonly byte[] _settingBits;
    private readonly byte _modeBits;
    private byte _mode = TimerEnable;

    // The crystal's cycles since the last second.
    private long _cycles;

    // A second that ended while the timer was disabled waits for it to be enabled.
    private bool _carryHeld;

    /// <summary>
    ///  Creates the clock, running in the 24-hour system from midnight, January 1, of year 0, a leap year. The data
    ///  sheet doesn't say how the chip powers up.
    /// </summary>
    /// <param name="settingBits">The bits that each of bank 1's 13 registers has.</param>
    /// <param name="modeBits">The bits the mode register has.</param>
    private protected RicohClock(byte[] settingBits, byte modeBits)
    {
        _settingBits = settingBits;
        _modeBits = modeBits;
        _settings[HourSystem] = 1;
        _counters[Day] = _counters[Month] = 1;
    }

    private bool Is24Hour => _settings[HourSystem] != 0;

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">The register, on A3 to A0.</param>
    /// <returns>The value, in the low four bits. The test and reset registers are write-only and read 0.</returns>
    public byte Read(int register) => (register & 0xF) switch
    {
        Mode => _mode,
        Test or ResetControl => 0,
        int number => Bank(SelectedBank)[number]
    };

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register, on A3 to A0.</param>
    /// <param name="value">The value, in the low four bits.</param>
    public void Write(int register, byte value)
    {
        int number = register & 0xF;
        switch (number)
        {
            case Mode:
                _mode = (byte)(value & _modeBits);
                if ((_mode & TimerEnable) != 0 && _carryHeld)
                {
                    _carryHeld = false;
                    CountSecond();
                }

                break;
            case Test:
                break;
            case ResetControl:
                if ((value & 1) != 0) { _settings.AsSpan(Minute, Day + 2 - Minute).Clear(); }
                if ((value & 2) != 0) { RestartSecond(); }
                break;
            default:
                WriteBank(SelectedBank, number, value);
                break;
        }
    }

    /// <summary>
    ///  Runs cycles of the crystal.
    /// </summary>
    /// <param name="cycles">The cycles, zero or more.</param>
    public void Advance(long cycles)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(cycles);
        _cycles += cycles;
        while (_cycles >= CrystalHertz)
        {
            _cycles -= CrystalHertz;
            if ((_mode & TimerEnable) != 0) { CountSecond(); }
            else { _carryHeld = true; }
        }
    }

    /// <summary>
    ///  Sets the counters to a time, in the hour system selected, with the leap year counter to match.
    /// </summary>
    /// <param name="time">The time.</param>
    /// <param name="baseYear">The year the machine's software takes the year counter's 0 to be.</param>
    public void SetTime(DateTime time, int baseYear)
    {
        SetPair(Second, time.Second);
        SetPair(Minute, time.Minute);
        SetHour(time.Hour);
        _counters[DayOfWeek] = (byte)time.DayOfWeek;
        SetPair(Day, time.Day);
        SetPair(Month, time.Month);
        SetPair(Year, (((time.Year - baseYear) % 100) + 100) % 100);

        // The years after 1900 and before 2100 are leap every fourth.
        _settings[LeapYear] = (byte)(time.Year & 3);
        RestartSecond();
    }

    private int SelectedBank => _mode & 3;

    /// <summary>
    ///  Gets a bank's registers: 0 the counters, 1 the settings.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <returns>Its 13 registers.</returns>
    private protected virtual Span<byte> Bank(int bank) => bank == 0 ? _counters : _settings;

    /// <summary>
    ///  Writes one of a bank's registers.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <param name="register">The register, 0 to 12.</param>
    /// <param name="value">The value.</param>
    private protected virtual void WriteBank(int bank, int register, byte value) =>
        Bank(bank)[register] = (byte)(value & (bank == 0 ? s_counterBits : _settingBits)[register]);

    private void RestartSecond()
    {
        _cycles = 0;
        _carryHeld = false;
    }

    /// <summary>
    ///  Rounds to the nearest minute.
    /// </summary>
    private protected void AdjustSeconds()
    {
        bool up = Pair(Second) >= 30;
        SetPair(Second, 0);
        RestartSecond();
        if (up) { CountMinute(); }
    }

    private void CountSecond()
    {
        if (Counts(Second, last: 59, first: 0)) { CountMinute(); }
    }

    private void CountMinute()
    {
        if (Counts(Minute, last: 59, first: 0) && CountHour()) { CountDay(); }
    }

    // Counts an hour, and says whether that was midnight.
    private bool CountHour()
    {
        if (Is24Hour) { return Counts(Hour, last: 23, first: 0); }

        // 12, 1 to 11, with the afternoon bit turning over as 11 becomes 12: the model's reading, as the data sheet
        // gives only the bit.
        int hour = _counters[Hour] + (10 * (_counters[Hour + 1] & 1));
        int half = _counters[Hour + 1] & Afternoon;
        if (hour == 11) { half ^= Afternoon; }
        hour = hour >= 12 ? 1 : hour + 1;
        _counters[Hour] = (byte)(hour % 10);
        _counters[Hour + 1] = (byte)((hour / 10) | half);
        return hour == 12 && half == 0;
    }

    private void CountDay()
    {
        _counters[DayOfWeek] = (byte)(_counters[DayOfWeek] >= 6 ? 0 : _counters[DayOfWeek] + 1);
        int length = Pair(Month) switch
        {
            2 => _settings[LeapYear] == 0 ? 29 : 28,
            4 or 6 or 9 or 11 => 30,
            _ => 31
        };

        if (!Counts(Day, length, first: 1) || !Counts(Month, last: 12, first: 1)) { return; }
        _ = Counts(Year, last: 99, first: 0);
        _settings[LeapYear] = (byte)((_settings[LeapYear] + 1) & 3);
    }

    // Counts a pair of digits, and says whether it went from its last value, or past it, to its first.
    private bool Counts(int register, int last, int first)
    {
        int value = Pair(register);
        bool carries = value >= last;
        SetPair(register, carries ? first : value + 1);
        return carries;
    }

    private int Pair(int register) => _counters[register] + (10 * _counters[register + 1]);

    private void SetPair(int register, int value)
    {
        _counters[register] = (byte)(value % 10);
        _counters[register + 1] = (byte)(value / 10);
    }

    private void SetHour(int hour)
    {
        if (Is24Hour)
        {
            SetPair(Hour, hour);
            return;
        }

        SetPair(Hour, hour % 12 == 0 ? 12 : hour % 12);
        if (hour >= 12) { _counters[Hour + 1] |= Afternoon; }
    }
}
