// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The MC146818's time, alarm, interrupts and memory, against Motorola's data sheet.
/// </summary>
[TestClass]
public class Mc146818Tests
{
    private const int Second = Mc146818.TicksPerSecond;

    /// <summary>
    ///  The time goes on across minutes, hours, months and leap years, in BCD and in binary, with 24 hours and with 12.
    /// </summary>
    /// <param name="registerB">Register B.</param>
    /// <param name="year">The year.</param>
    /// <param name="month">The month.</param>
    /// <param name="hours">The hours' byte for 23 or 11 PM.</param>
    /// <param name="expected">The ten bytes a second after 23:59:59 on the 28th, with alarms of 0.</param>
    [TestMethod]
    [DataRow(0x02, 1984, 2, 0x23, "00 00 00 00 00 00 04 29 02 84")]
    [DataRow(0x02, 1985, 2, 0x23, "00 00 00 00 00 00 06 01 03 85")]
    [DataRow(0x06, 1985, 2, 23, "00 00 00 00 00 00 06 01 03 55")]
    [DataRow(0x00, 1985, 2, 0x91, "00 00 00 00 12 00 06 01 03 85")]
    public void TimeAdvances(int registerB, int year, int month, int hours, string expected)
    {
        Mc146818 clock = Create((byte)registerB, new(year, month, 28, 23, 59, 59));
        clock.Peek(4).Should().Be((byte)hours);
        Run(clock, Second);
        Convert.ToHexString([.. Enumerable.Range(0, 10).Select(clock.Peek)]).Should().Be(expected.Replace(" ", ""));
    }

    /// <summary>
    ///  The year's last second sets the date, the month and the year, whose 99 turns to 0.
    /// </summary>
    [TestMethod]
    public void CenturyEnds()
    {
        Mc146818 clock = Create(0x02, new(1999, 12, 31, 23, 59, 59));
        Run(clock, Second);
        (clock.Peek(7), clock.Peek(8), clock.Peek(9)).Should().Be(((byte)1, (byte)1, (byte)0));
    }

    /// <summary>
    ///  Daylight saving goes from 1:59:59 to 3 on April's last Sunday, and back to 1, once, on October's.
    /// </summary>
    [TestMethod]
    public void DaylightSaving()
    {
        Mc146818 clock = Create(0x03, new(1986, 4, 27, 1, 59, 59));
        Run(clock, Second);
        clock.Peek(4).Should().Be(0x03);
        clock.SetTime(new(1986, 10, 26, 1, 59, 59));
        Run(clock, Second);
        clock.Peek(4).Should().Be(0x01);
        clock.Write(0, 0x59);
        clock.Write(2, 0x59);
        Run(clock, Second);
        clock.Peek(4).Should().Be(0x02);
    }

    /// <summary>
    ///  Register A says that an update is near 244 µs before it, when the time's bytes go off the bus, and the update
    ///  ends 1984 µs later, with its interrupt.
    /// </summary>
    [TestMethod]
    public void UpdateCycle()
    {
        Mc146818 clock = Create(0x12, new(1986, 3, 4, 5, 6, 7));
        int start = 0;
        while ((clock.Peek(0x0A) & 0x80) == 0)
        {
            clock.Tick();
            start++;
        }

        start.Should().Be(Second / 2);
        Run(clock, 7);
        clock.Read(0).Should().Be(0x07);
        Run(clock, 1);
        clock.Read(0).Should().Be(0xFF);
        clock.Write(0, 0x30);
        Run(clock, 64);
        clock.Interrupt.Should().BeFalse();
        Run(clock, 1);
        clock.Interrupt.Should().BeTrue();
        clock.Read(0).Should().Be(0x08);
        clock.Read(0x0C).Should().Be(0x90);
        clock.Read(0x0C).Should().Be(0);
        clock.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  The alarm comes at its time, or every second, minute or hour with a byte from <c>C0h</c> up.
    /// </summary>
    [TestMethod]
    public void AlarmComes()
    {
        Mc146818 clock = Create(0x22, new(1986, 3, 4, 5, 6, 7));
        clock.Write(1, 0x09);
        clock.Write(3, 0x06);
        clock.Write(5, 0xFF);
        Run(clock, Second);
        clock.Interrupt.Should().BeFalse();
        Run(clock, Second);
        clock.Read(0x0C).Should().Be(0xB0);
        Run(clock, Second);
        clock.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  The periodic interrupt and the square wave have the rates of the data sheet's table 5.
    /// </summary>
    /// <param name="registerA">Register A.</param>
    /// <param name="ticks">The crystal's pulses in a period.</param>
    [TestMethod]
    [DataRow(0x26, 32)]
    [DataRow(0x2F, 16384)]
    [DataRow(0x21, 128)]
    [DataRow(0x23, 4)]
    public void PeriodicRates(int registerA, int ticks)
    {
        Mc146818 clock = Create(0x4A, new(1986, 3, 4, 5, 6, 7));
        clock.Write(0x0A, (byte)registerA);
        Run(clock, ticks);
        clock.Read(0x0C);
        int interrupts = 0;
        int rises = 0;
        bool wave = clock.SquareWave;
        for (int index = 0; index < ticks * 8; index++)
        {
            clock.Tick();
            if ((clock.Read(0x0C) & 0x40) != 0) { interrupts++; }
            if (clock.SquareWave && !wave) { rises++; }
            wave = clock.SquareWave;
        }

        (interrupts, rises).Should().Be((8, 8));
        clock.Write(0x0B, 0x02);
        clock.SquareWave.Should().BeFalse();
    }

    /// <summary>
    ///  Register B's bit 7 and the divider's reset stop the time, and the first update comes half a second after the
    ///  divider goes on.
    /// </summary>
    [TestMethod]
    public void TimeStops()
    {
        Mc146818 clock = Create(0x02, new(1986, 3, 4, 5, 6, 7));
        clock.Write(0x0B, 0x82);
        Run(clock, Second * 3);
        clock.Write(0x0B, 0x02);
        clock.Write(0x0A, 0x60);
        Run(clock, Second * 3);
        clock.Peek(0).Should().Be(0x07);
        clock.Write(0x0A, 0x20);
        Run(clock, (Second / 2) + 72);
        clock.Peek(0x0A).Should().Be(0xA0);
        Run(clock, 1);
        clock.Peek(0).Should().Be(0x08);
    }

    /// <summary>
    ///  RESET turns the interrupts and the square wave off, and keeps the memory; register D says once that the battery
    ///  failed.
    /// </summary>
    [TestMethod]
    public void ResetAndBattery()
    {
        Mc146818 clock = Create(0xFA, new(1986, 3, 4, 5, 6, 7));
        clock.Write(0x3F, 0xA5);
        clock.Reset();
        clock.Read(0x0B).Should().Be(0x82);
        clock.Read(0x7F).Should().Be(0xA5);
        clock.IsValid.Should().BeFalse();
        clock.Write(0x0D, 0x80);
        clock.Read(0x0D).Should().Be(0);
        clock.Read(0x0D).Should().Be(0x80);
    }

    private static Mc146818 Create(byte registerB, DateTime time)
    {
        Mc146818 clock = new();
        clock.Write(0x0A, 0x20);
        clock.Write(0x0B, registerB);
        clock.SetTime(time);
        return clock;
    }

    private static void Run(Mc146818 clock, int ticks)
    {
        for (int index = 0; index < ticks; index++) { clock.Tick(); }
    }
}
