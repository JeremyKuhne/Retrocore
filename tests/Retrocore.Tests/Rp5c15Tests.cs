// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The RP5C15 as Ricoh's data sheet (EK-086-9908) describes it: the two banks, the counters' carries, the leap year
///  counter, the adjust bit and the timer enable.
/// </summary>
[TestClass]
public class Rp5c15Tests
{
    /// <summary>
    ///  Registers hold only the bits the address map gives them, in the bank the mode register picks; the test and
    ///  reset registers are write-only.
    /// </summary>
    [TestMethod]
    public void EachBankKeepsItsBits()
    {
        Rp5c15 clock = new();
        clock.Write(0xD, 0x0);
        for (int register = 0; register <= 0xC; register++) { clock.Write(register, 0xFF); }
        clock.Write(0xD, 0x1);
        for (int register = 2; register <= 0xC; register++) { clock.Write(register, 0xFF); }
        clock.Write(0x0, 0xFF);

        Digits(clock, 0, 13).Should().Equal([0x7, 0, 0xF, 0x7, 0xF, 0x3, 0x7, 0xF, 0x3, 0, 0x1, 0x3, 0]);
        clock.Read(0xD).Should().Be(0x1);
        clock.Read(0xE).Should().Be(0);
        clock.Read(0xF).Should().Be(0);
        clock.Write(0xD, 0xE);
        clock.Read(0xD).Should().Be(0xC);
        clock.Write(0xD, 0x0);
        Digits(clock, 0, 13).Should().Equal([0xF, 0x7, 0xF, 0x7, 0xF, 0x3, 0x7, 0xF, 0x3, 0xF, 0x1, 0xF, 0xF]);
    }

    /// <summary>
    ///  A second counts through every counter as the calendar does, February's length from the leap year counter.
    /// </summary>
    /// <param name="before">The time.</param>
    /// <param name="after">A second later.</param>
    [TestMethod]
    [DataRow("1985-12-31T23:59:59", "1986-01-01T00:00:00")]
    [DataRow("1988-02-28T23:59:59", "1988-02-29T00:00:00")]
    [DataRow("1988-02-29T23:59:59", "1988-03-01T00:00:00")]
    [DataRow("1990-02-28T23:59:59", "1990-03-01T00:00:00")]
    [DataRow("1990-04-30T23:59:59", "1990-05-01T00:00:00")]
    [DataRow("1990-07-31T09:59:59", "1990-07-31T10:00:00")]
    [DataRow("1990-07-31T19:09:59", "1990-07-31T19:10:00")]
    public void ASecondCarriesThroughTheCalendar(string before, string after)
    {
        Rp5c15 clock = new();
        clock.SetTime(Parse(before), 1980);
        clock.Advance(Rp5c15.CrystalHertz - 1);
        Digits(clock, 0, 13).Should().Equal(Digits(Parse(before)));
        clock.Advance(1);
        Digits(clock, 0, 13).Should().Equal(Digits(Parse(after)));
    }

    /// <summary>
    ///  The leap year counter goes on through the years: eight of them, counted day by day, end where the calendar's
    ///  do.
    /// </summary>
    [TestMethod]
    public void TheLeapYearCounterFollowsTheYears()
    {
        Rp5c15 clock = new();
        DateTime time = new(1985, 1, 1, 0, 0, 0, DateTimeKind.Unspecified);
        clock.SetTime(time, 1980);
        while (time.Year < 1993)
        {
            clock.Advance(Rp5c15.CrystalHertz * 86_400L);
            time = time.AddDays(1);
            Digits(clock, 0, 13).Should().Equal(Digits(time), time.ToString("s"));
        }
    }

    /// <summary>
    ///  The 12-hour system marks the afternoon in the ten hours counter's D1.
    /// </summary>
    /// <param name="hour">The hour.</param>
    /// <param name="units">Its units.</param>
    /// <param name="tens">Its tens, with the afternoon bit.</param>
    [TestMethod]
    [DataRow(0, 2, 1)]
    [DataRow(1, 1, 0)]
    [DataRow(11, 1, 1)]
    [DataRow(12, 2, 3)]
    [DataRow(13, 1, 2)]
    [DataRow(23, 1, 3)]
    public void TheTwelveHourSystemMarksTheAfternoon(int hour, int units, int tens)
    {
        Rp5c15 clock = new();
        clock.Write(0xD, 0x9);
        clock.Write(0xA, 0);
        clock.Write(0xD, 0x8);
        DateTime time = new(1990, 6, 15, hour, 0, 0, DateTimeKind.Unspecified);
        clock.SetTime(time, 1980);
        clock.Read(4).Should().Be((byte)units);
        clock.Read(5).Should().Be((byte)tens);

        // The hour before counts to the same.
        clock.SetTime(time.AddSeconds(-1), 1980);
        clock.Advance(Rp5c15.CrystalHertz);
        clock.Read(4).Should().Be((byte)units);
        clock.Read(5).Should().Be((byte)tens);
        clock.Read(7).Should().Be(5);
    }

    /// <summary>
    ///  Adjust sets the seconds to 0 and the smaller counters too, and counts a minute from 30 seconds up.
    /// </summary>
    /// <param name="second">The second.</param>
    /// <param name="minute">The minute after.</param>
    [TestMethod]
    [DataRow(29, 0)]
    [DataRow(30, 1)]
    [DataRow(59, 1)]
    public void AdjustRoundsToTheMinute(int second, int minute)
    {
        Rp5c15 clock = new();
        clock.SetTime(new DateTime(1990, 1, 1, 0, 0, second, DateTimeKind.Unspecified), 1980);
        clock.Advance(Rp5c15.CrystalHertz / 2);
        clock.Write(0xD, 0x9);
        clock.Write(0x1, 1);
        clock.Read(0x1).Should().Be(0);
        clock.Write(0xD, 0x8);
        Digits(clock, 0, 4).Should().Equal([0, 0, (byte)minute, 0]);
        clock.Advance(Rp5c15.CrystalHertz - 1);
        clock.Read(0).Should().Be(0);
        clock.Advance(1);
        clock.Read(0).Should().Be(1);
    }

    /// <summary>
    ///  While the timer is disabled the counters hold, and a second that ends then is counted when it is enabled.
    /// </summary>
    [TestMethod]
    public void ADisabledTimerHoldsACarry()
    {
        Rp5c15 clock = new();
        clock.Write(0xD, 0x0);
        clock.Advance(Rp5c15.CrystalHertz + 100);
        clock.Read(0).Should().Be(0);
        clock.Write(0xD, 0x8);
        clock.Read(0).Should().Be(1);
        clock.Advance(Rp5c15.CrystalHertz - 100);
        clock.Read(0).Should().Be(2);
    }

    /// <summary>
    ///  The reset register clears the alarm registers with D0 and the counters below a second with D1.
    /// </summary>
    [TestMethod]
    public void TheResetRegisterClearsAlarmsAndFractions()
    {
        Rp5c15 clock = new();
        clock.Write(0xD, 0x9);
        for (int register = 2; register <= 8; register++) { clock.Write(register, 1); }
        clock.Write(0xF, 0x1);
        Digits(clock, 2, 7).Should().Equal(new byte[7]);
        clock.Read(0xA).Should().Be(1, "the hour system is no alarm register");

        clock.Write(0xD, 0x8);
        clock.Advance(Rp5c15.CrystalHertz - 1);
        clock.Write(0xF, 0x2);
        clock.Advance(1);
        clock.Read(0).Should().Be(0);
    }

    private static DateTime Parse(string time) => DateTime.Parse(time, System.Globalization.CultureInfo.InvariantCulture);

    private static byte[] Digits(Rp5c15 clock, int first, int count) =>
        [.. Enumerable.Range(first, count).Select(clock.Read)];

    private static byte[] Digits(DateTime time)
    {
        int year = time.Year - 1980;
        return
        [
            (byte)(time.Second % 10), (byte)(time.Second / 10),
            (byte)(time.Minute % 10), (byte)(time.Minute / 10),
            (byte)(time.Hour % 10), (byte)(time.Hour / 10),
            (byte)time.DayOfWeek,
            (byte)(time.Day % 10), (byte)(time.Day / 10),
            (byte)(time.Month % 10), (byte)(time.Month / 10),
            (byte)(year % 10), (byte)(year / 10)
        ];
    }
}
