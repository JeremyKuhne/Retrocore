// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Motorola MC146818 real-time clock: seconds to years, a daily alarm, a periodic interrupt and a square wave, with
///  50 bytes of memory that its battery keeps.
/// </summary>
/// <remarks>
///  <para>
///   Addresses 0 to 9 are the seconds, their alarm, the minutes, their alarm, the hours, their alarm, the day of the
///   week (1 is Sunday), the date, the month and the year, and <c>0Ah</c> to <c>0Dh</c> registers A to D. The rest is
///   memory. Each <see cref="Tick"/> is a pulse of the 32.768 kHz crystal. Register A can name a faster time base,
///   which this crystal then runs as slowly as it would the chip.
///  </para>
///  <para>
///   Once a second the chip adds one to the time. It says so in register A's update-in-progress bit 244 µs before, and
///   takes 1984 µs, in which the ten time bytes are off the bus: a read gives <c>FFh</c> here, as the data sheet leaves
///   it undefined, and a write does nothing. The first update comes half a second after the divider leaves its reset.
///  </para>
///  <para>
///   All this is from Motorola's data sheet, <i>MC146818 Real-Time Clock Plus RAM</i> (ADI856R3).
///  </para>
/// </remarks>
public sealed class Mc146818
{
    /// <summary>
    ///  The bytes, with the clock's.
    /// </summary>
    public const int Size = 64;

    /// <summary>
    ///  The crystal's pulses in a second.
    /// </summary>
    public const int TicksPerSecond = 32_768;

    private const int Seconds = 0;
    private const int SecondsAlarm = 1;
    private const int Minutes = 2;
    private const int MinutesAlarm = 3;
    private const int Hours = 4;
    private const int HoursAlarm = 5;
    private const int DayOfWeek = 6;
    private const int Date = 7;
    private const int Month = 8;
    private const int Year = 9;
    private const int RegisterA = 0x0A;
    private const int RegisterB = 0x0B;
    private const int RegisterC = 0x0C;
    private const int RegisterD = 0x0D;

    // Register A's update in progress, and register B's bits.
    private const byte Updating = 0x80;
    private const byte Set = 0x80;
    private const byte SquareWaveEnable = 0x08;
    private const byte Binary = 0x04;
    private const byte TwentyFourHours = 0x02;
    private const byte DaylightSaving = 0x01;

    // Register C's flags; register B has the enable of each in the same bit.
    private const byte Request = 0x80;
    private const byte Periodic = 0x40;
    private const byte Alarm = 0x20;
    private const byte UpdateEnded = 0x10;
    private const byte Sources = Periodic | Alarm | UpdateEnded;

    private const byte Valid = 0x80;
    private const byte Afternoon = 0x80;
    private const byte AnyTime = 0xC0;

    // The pulses from the update-in-progress bit to the update, 244 µs, and to its end 1984 µs later.
    private const int UpdateStart = 8;
    private const int UpdateEnd = UpdateStart + 65;

    private static readonly int[] s_daysInMonth = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

    private readonly byte[] _bytes = new byte[Size];
    private int _divider;

    // The pulses since the update-in-progress bit came on, or -1 between updates.
    private int _update = -1;

    // Whether the hour that daylight saving's end repeats has been put back.
    private bool _isHourRepeated;

    /// <summary>
    ///  Gets whether the chip asks for an interrupt.
    /// </summary>
    public bool Interrupt => (_bytes[RegisterC] & _bytes[RegisterB] & Sources) != 0;

    /// <summary>
    ///  Gets the level of the square wave's output, which is low while register B has it off.
    /// </summary>
    public bool SquareWave =>
        (_bytes[RegisterB] & SquareWaveEnable) != 0 && Period is > 0 and int period && (_divider & (period >> 1)) != 0;

    /// <summary>
    ///  Gets or sets whether the battery has kept the bytes, which register D's bit 7 says. Reading that register sets
    ///  it for the next time.
    /// </summary>
    public bool IsValid
    {
        get => (_bytes[RegisterD] & Valid) != 0;
        set => _bytes[RegisterD] = value ? Valid : (byte)0;
    }

    // The divider's stages for the time base that register A names, or 0 for the reset and the chip's test settings.
    private int Stages => (_bytes[RegisterA] >> 4 & 7) switch
    {
        0 => 22,
        1 => 20,
        2 => 15,
        _ => 0
    };

    // The pulses in a period of the tap that register A selects, or 0 for none. The slowest is always half a second.
    // With the crystal of 32.768 kHz the two fastest taps of the others don't exist, and give the eighth and ninth.
    private int Period
    {
        get
        {
            int rate = _bytes[RegisterA] & 0x0F;
            int stages = Stages;
            if (rate == 0 || stages == 0) { return 0; }
            if (stages == 15 && rate < 3) { rate += 7; }
            return 1 << (stages - 16 + rate);
        }
    }

    /// <summary>
    ///  Takes RESET, which turns off the interrupts and the square wave, and leaves the time and the memory.
    /// </summary>
    public void Reset()
    {
        _bytes[RegisterB] &= unchecked((byte)~(Sources | SquareWaveEnable));
        _bytes[RegisterC] = 0;
    }

    /// <summary>
    ///  Runs one pulse of the crystal.
    /// </summary>
    public void Tick()
    {
        int stages = Stages;
        if (stages == 0) { return; }
        _divider = (_divider + 1) & ((1 << stages) - 1);
        if (Period is > 0 and int period && (_divider & (period - 1)) == period >> 1)
        {
            _bytes[RegisterC] |= Periodic;
        }

        if ((_bytes[RegisterB] & Set) != 0) { return; }
        if (_divider == 1 << (stages - 1))
        {
            _update = 0;
        }
        else if (_update >= 0 && ++_update == UpdateEnd)
        {
            _update = -1;
            Advance();
            if (IsAlarm) { _bytes[RegisterC] |= Alarm; }
            _bytes[RegisterC] |= UpdateEnded;
        }
    }

    /// <summary>
    ///  Reads a byte. Register C's flags clear once they are read.
    /// </summary>
    /// <param name="address">The address; only bits 0 to 5 count.</param>
    /// <returns>The byte.</returns>
    public byte Read(int address)
    {
        byte value = Peek(address);
        switch (address & (Size - 1))
        {
            case RegisterC:
                _bytes[RegisterC] = 0;
                break;
            case RegisterD:
                IsValid = true;
                break;
        }

        return value;
    }

    /// <summary>
    ///  Gets what <see cref="Read"/> would read, without clearing anything.
    /// </summary>
    /// <param name="address">The address; only bits 0 to 5 count.</param>
    /// <returns>The byte.</returns>
    public byte Peek(int address)
    {
        address &= Size - 1;
        return address switch
        {
            <= Year when _update >= UpdateStart => 0xFF,
            RegisterA when _update >= 0 => (byte)(_bytes[RegisterA] | Updating),
            RegisterC when Interrupt => (byte)(_bytes[RegisterC] | Request),
            _ => _bytes[address]
        };
    }

    /// <summary>
    ///  Writes a byte.
    /// </summary>
    /// <param name="address">The address; only bits 0 to 5 count.</param>
    /// <param name="value">The byte.</param>
    public void Write(int address, byte value)
    {
        address &= Size - 1;
        switch (address)
        {
            case Seconds:
                if (_update < UpdateStart) { _bytes[Seconds] = (byte)(value & 0x7F); }
                break;
            case <= Year:
                if (_update < UpdateStart) { _bytes[address] = value; }
                break;
            case RegisterA:
                _bytes[RegisterA] = (byte)(value & 0x7F);
                if (Stages == 0)
                {
                    _divider = 0;
                    _update = -1;
                }

                break;
            case RegisterB:
                _bytes[RegisterB] = value;
                if ((value & Set) != 0)
                {
                    _bytes[RegisterB] &= unchecked((byte)~UpdateEnded);
                    _update = -1;
                }

                break;
            case RegisterC or RegisterD:
                break;
            default:
                _bytes[address] = value;
                break;
        }
    }

    /// <summary>
    ///  Sets the time, in the form that register B asks for.
    /// </summary>
    /// <param name="time">The time, of whose year the chip keeps the last two digits.</param>
    public void SetTime(DateTime time)
    {
        _bytes[Seconds] = Encode(time.Second);
        _bytes[Minutes] = Encode(time.Minute);
        PutHour(time.Hour);
        _bytes[DayOfWeek] = Encode((int)time.DayOfWeek + 1);
        _bytes[Date] = Encode(time.Day);
        _bytes[Month] = Encode(time.Month);
        _bytes[Year] = Encode(time.Year % 100);
        _isHourRepeated = false;
    }

    private bool IsAlarm => Matches(Seconds, SecondsAlarm) && Matches(Minutes, MinutesAlarm) && Matches(Hours, HoursAlarm);

    private bool Matches(int time, int alarm) => _bytes[alarm] >= AnyTime || _bytes[alarm] == _bytes[time];

    private void Advance()
    {
        int second = Decode(_bytes[Seconds]) + 1;
        _bytes[Seconds] = Encode(second < 60 ? second : 0);
        if (second < 60) { return; }
        int minute = Decode(_bytes[Minutes]) + 1;
        _bytes[Minutes] = Encode(minute < 60 ? minute : 0);
        if (minute < 60) { return; }
        int hour = GetHour() + 1;
        if (hour == 2 && (_bytes[RegisterB] & DaylightSaving) != 0) { hour = ChangeHour(); }
        PutHour(hour < 24 ? hour : 0);
        if (hour < 24) { return; }
        _isHourRepeated = false;
        int day = Decode(_bytes[DayOfWeek]) + 1;
        _bytes[DayOfWeek] = Encode(day <= 7 ? day : 1);
        int month = Decode(_bytes[Month]);
        int date = Decode(_bytes[Date]) + 1;
        int last = month is >= 1 and <= 12 ? s_daysInMonth[month - 1] : 31;
        if (month == 2 && Decode(_bytes[Year]) % 4 == 0) { last++; }
        _bytes[Date] = Encode(date <= last ? date : 1);
        if (date <= last) { return; }
        _bytes[Month] = Encode(month < 12 ? month + 1 : 1);
        if (month < 12) { return; }
        int year = Decode(_bytes[Year]) + 1;
        _bytes[Year] = Encode(year < 100 ? year : 0);
    }

    // The hour after 1:59:59 in the morning: 3 on April's last Sunday, and 1 again, once, on October's.
    private int ChangeHour()
    {
        int date = Decode(_bytes[Date]);
        if (Decode(_bytes[DayOfWeek]) != 1) { return 2; }
        switch (Decode(_bytes[Month]))
        {
            case 4 when date > 23:
                return 3;
            case 10 when date > 24 && !_isHourRepeated:
                _isHourRepeated = true;
                return 1;
            default:
                return 2;
        }
    }

    private int GetHour()
    {
        byte value = _bytes[Hours];
        return (_bytes[RegisterB] & TwentyFourHours) != 0
            ? Decode(value)
            : (Decode((byte)(value & 0x7F)) % 12) + ((value & Afternoon) != 0 ? 12 : 0);
    }

    private void PutHour(int hour) => _bytes[Hours] = (_bytes[RegisterB] & TwentyFourHours) != 0
        ? Encode(hour)
        : (byte)(Encode(hour % 12 == 0 ? 12 : hour % 12) | (hour >= 12 ? Afternoon : 0));

    private int Decode(byte value) => (_bytes[RegisterB] & Binary) != 0 ? value : ((value >> 4) * 10) + (value & 0x0F);

    private byte Encode(int value) =>
        (byte)((_bytes[RegisterB] & Binary) != 0 ? value : ((value / 10) << 4) | (value % 10));
}
