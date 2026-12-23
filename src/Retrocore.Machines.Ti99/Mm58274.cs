// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The clock on Myarc's Hard and Floppy Disk Controller, National's MM58274: 16 registers of four bits.
/// </summary>
/// <remarks>
///  <para>
///   Written from how the card's DSR ROM reads and sets it, as National's data sheet wasn't at hand. Register 0 is the
///   control register: the ROM reads it before and after the time and reads the time again if its bit 3 says that the
///   time changed in between, and stops the clock with bit 2 to set it. Registers 1-13 are digits of the time, each pair
///   the lower first: tenths of a second alone in 1, then seconds, minutes, hours, day, month and year. 14 is the day
///   of the week, and 15 the leap year and 24-hour settings, which the ROM writes with bit 0 for 24 hours; the clock
///   here keeps 24 hours and knows the leap years.
///  </para>
///  <para>
///   The clock keeps the host's local time (<see cref="Now"/>), and what a program sets is kept as the difference from
///   it. The interrupt and test features aren't modelled.
///  </para>
/// </remarks>
public sealed class Mm58274
{
    private const int DigitCount = 16;
    private const int Control = 0;
    private const int Weekday = 14;
    private const int Settings = 15;
    private const byte Changed = 0x08;
    private const byte Stop = 0x04;

    // The digits while the clock is stopped, and the registers that aren't digits.
    private readonly byte[] _registers = new byte[DigitCount];
    private TimeSpan _ahead;
    private int _weekdaysAhead;
    private long _seen;
    private bool _stopped;

    /// <summary>
    ///  Gets or sets the time source, the host's local time unless a caller fixes it.
    /// </summary>
    public Func<DateTime> Now { get; set; } = static () => DateTime.Now;

    /// <summary>
    ///  Gets the time the clock has.
    /// </summary>
    public DateTime Time => Now() + _ahead;

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">The register; the low four bits are decoded.</param>
    /// <returns>The four bits.</returns>
    public byte Read(int register)
    {
        byte value = Peek(register);
        if ((register & 0x0F) == Control)
        {
            _seen = Tenths;
        }

        return value;
    }

    /// <summary>
    ///  Gets what a read of a register would give, with no effect.
    /// </summary>
    /// <param name="register">The register; the low four bits are decoded.</param>
    /// <returns>The four bits.</returns>
    public byte Peek(int register)
    {
        register &= 0x0F;
        if (register == Control)
        {
            return !_stopped && Tenths != _seen ? Changed : (byte)0;
        }

        return _stopped || register == Settings ? _registers[register] : Digit(Time, register);
    }

    /// <summary>
    ///  Writes a register. A digit takes effect while the clock is stopped.
    /// </summary>
    /// <param name="register">The register; the low four bits are decoded.</param>
    /// <param name="value">The value, in its low four bits.</param>
    public void Write(int register, byte value)
    {
        register &= 0x0F;
        value &= 0x0F;
        if (register != Control)
        {
            if (_stopped || register == Settings)
            {
                _registers[register] = value;
            }

            return;
        }

        bool stop = (value & Stop) != 0;
        if (stop && !_stopped)
        {
            DateTime time = Time;
            for (int digit = Control + 1; digit <= Weekday; digit++)
            {
                _registers[digit] = Digit(time, digit);
            }
        }
        else if (!stop && _stopped)
        {
            Start();
        }

        _stopped = stop;
    }

    private long Tenths => Time.Ticks / (TimeSpan.TicksPerSecond / 10);

    private byte Digit(DateTime time, int register) => (byte)(register switch
    {
        1 => time.Millisecond / 100,
        2 or 3 => Of(time.Second, register),
        4 or 5 => Of(time.Minute, register),
        6 or 7 => Of(time.Hour, register),
        8 or 9 => Of(time.Day, register),
        10 or 11 => Of(time.Month, register),
        12 or 13 => Of(time.Year % 100, register),
        _ => (((int)time.DayOfWeek + _weekdaysAhead) % 7) + 1
    });

    private static int Of(int number, int register) => (register & 1) == 0 ? number % 10 : number / 10;

    // Runs on from the digits set; ones that are no time leave the clock as it was. Years from 80 are the 1900s'.
    private void Start()
    {
        int Pair(int low) => _registers[low] + (10 * _registers[low + 1]);

        int year = Pair(12), month = Pair(10), day = Pair(8);
        year += year < 80 ? 2000 : 1900;
        if (_registers.AsSpan(1, 13).ContainsAnyExceptInRange((byte)0, (byte)9)
            || month is 0 or > 12
            || day == 0
            || day > DateTime.DaysInMonth(year, month)
            || Pair(6) > 23
            || Pair(4) > 59
            || Pair(2) > 59)
        {
            return;
        }

        DateTime time = new(year, month, day, Pair(6), Pair(4), Pair(2), _registers[1] * 100);
        _ahead = time - Now();
        _weekdaysAhead = (_registers[Weekday] + 6 - (int)time.DayOfWeek + 7) % 7;
    }
}
