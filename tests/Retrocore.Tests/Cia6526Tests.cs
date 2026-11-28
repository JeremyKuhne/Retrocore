// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  Directed tests of the 6526 CIA's timers, interrupts, time-of-day clock, shift register and ports.
/// </summary>
[TestClass]
public class Cia6526Tests
{
    private const byte TimerALow = 4;
    private const byte TimerAHigh = 5;
    private const byte TimerBLow = 6;
    private const byte TimerBHigh = 7;
    private const byte Tenths = 8;
    private const byte Seconds = 9;
    private const byte Minutes = 10;
    private const byte Hours = 11;
    private const byte SerialData = 12;
    private const byte InterruptControl = 13;
    private const byte ControlA = 14;
    private const byte ControlB = 15;

    /// <summary>
    ///  A continuous timer loaded by its high byte and started in the same cycle first underflows N + 2 cycles later,
    ///  as the load and the start each wait, and then every N + 1 cycles.
    /// </summary>
    /// <param name="timerB">Whether to test timer B rather than timer A.</param>
    /// <param name="latch">The latch.</param>
    [TestMethod]
    [DataRow(false, 1)]
    [DataRow(false, 2)]
    [DataRow(false, 100)]
    [DataRow(false, 65535)]
    [DataRow(true, 1)]
    [DataRow(true, 300)]
    public void ContinuousTimerUnderflowsEveryLatchPlusOneCycles(bool timerB, int latch)
    {
        Cia6526 cia = new(Cia6526Revision.Mos8521);
        byte flag = timerB ? (byte)2 : (byte)1;
        cia.Write(timerB ? TimerBLow : TimerALow, (byte)latch);
        cia.Write(timerB ? TimerBHigh : TimerAHigh, (byte)(latch >> 8));
        cia.Write(InterruptControl, (byte)(128 | flag));
        cia.Write(timerB ? ControlB : ControlA, 1);

        Advance(cia, latch + 1);
        cia.Peek(InterruptControl).Should().Be(0);
        cia.InterruptRequested.Should().BeFalse();
        cia.Tick();
        cia.InterruptRequested.Should().BeTrue();
        cia.Read(InterruptControl).Should().Be((byte)(128 | flag));
        cia.InterruptRequested.Should().BeFalse();
        cia.Peek(InterruptControl).Should().Be(0, "reading the register clears it");

        for (int period = 0; period < 3; period++)
        {
            Advance(cia, latch);
            cia.Peek(InterruptControl).Should().Be(0);
            cia.Tick();
            cia.Read(InterruptControl).Should().Be((byte)(128 | flag));
        }
    }

    /// <summary>
    ///  The counter shows the load in the cycle after the write and counts from the cycle after that, and an
    ///  underflow reloads it from the latch and holds it for a cycle, so it never reads zero.
    /// </summary>
    [TestMethod]
    public void CounterLoadsWaitsAndReloads()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 3);
        cia.Write(TimerAHigh, 0);
        cia.Write(ControlA, 1);
        cia.Peek(TimerALow).Should().Be(255, "the load reaches the counter a cycle later");
        List<byte> counts = [];
        for (int cycle = 0; cycle < 10; cycle++)
        {
            cia.Tick();
            counts.Add(cia.Peek(TimerALow));
        }

        counts.Should().Equal(255, 3, 2, 1, 3, 3, 2, 1, 3, 3);
        cia.Peek(TimerAHigh).Should().Be(0);
    }

    /// <summary>
    ///  A one-shot timer underflows once, clears its START bit and keeps its latch in the counter.
    /// </summary>
    [TestMethod]
    public void OneShotTimerStopsAtItsUnderflow()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 5);
        cia.Write(TimerAHigh, 0);
        cia.Write(ControlA, 9);
        Advance(cia, 7);
        cia.Peek(InterruptControl).Should().Be(1);
        (cia.Peek(ControlA) & 1).Should().Be(0);
        cia.Read(InterruptControl);
        Advance(cia, 100);
        cia.Peek(InterruptControl).Should().Be(0);
        cia.Peek(TimerALow).Should().Be(5);
    }

    /// <summary>
    ///  A stop takes effect two cycles after its write, so the counter counts twice more.
    /// </summary>
    [TestMethod]
    public void StopCountsTwoMoreCycles()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 0);
        cia.Write(TimerAHigh, 1);
        cia.Write(ControlA, 1);
        Advance(cia, 12);
        int before = cia.Peek(TimerALow) | (cia.Peek(TimerAHigh) << 8);
        cia.Write(ControlA, 0);
        Advance(cia, 10);
        (cia.Peek(TimerALow) | (cia.Peek(TimerAHigh) << 8)).Should().Be(before - 2);
    }

    /// <summary>
    ///  A forced load reaches the counter in the cycle after the write, which does not count, and does not stay set
    ///  in the control register.
    /// </summary>
    [TestMethod]
    public void ForcedLoadReachesTheCounterNextCycle()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 0);
        cia.Write(TimerAHigh, 1);
        cia.Write(ControlA, 1);
        Advance(cia, 12);
        int before = cia.Peek(TimerALow) | (cia.Peek(TimerAHigh) << 8);
        cia.Write(TimerALow, 0x40);
        cia.Write(ControlA, 0x11);
        cia.Peek(ControlA).Should().Be(1);
        cia.Tick();
        (cia.Peek(TimerALow) | (cia.Peek(TimerAHigh) << 8)).Should().Be(before - 1);
        cia.Tick();
        (cia.Peek(TimerALow) | (cia.Peek(TimerAHigh) << 8)).Should().Be(0x140);
        cia.Tick();
        (cia.Peek(TimerALow) | (cia.Peek(TimerAHigh) << 8)).Should().Be(0x13F);
    }

    /// <summary>
    ///  Timer B counts timer A's underflows, and in mode 3 only those while CNT is high.
    /// </summary>
    [TestMethod]
    public void TimerBCountsTimerAUnderflows()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 2);
        cia.Write(TimerAHigh, 0);
        cia.Write(TimerBLow, 3);
        cia.Write(TimerBHigh, 0);
        cia.Write(ControlA, 1);
        cia.Write(ControlB, 0x41);

        // Timer A underflows at cycles 3, 6 and 9 from the writes, and timer B counts each.
        Advance(cia, 9);
        (cia.Peek(InterruptControl) & 2).Should().Be(0);
        cia.Tick();
        (cia.Peek(InterruptControl) & 2).Should().Be(2);

        cia.Read(InterruptControl);
        cia.Write(ControlB, 0x61);
        cia.Cnt = false;
        Advance(cia, 60);
        (cia.Peek(InterruptControl) & 2).Should().Be(0, "CNT is low");
        cia.Cnt = true;
        Advance(cia, 12);
        (cia.Peek(InterruptControl) & 2).Should().Be(2);
    }

    /// <summary>
    ///  The original 6526's IRQ pin falls a cycle after the flag is set, and the 8521's in the same cycle.
    /// </summary>
    [TestMethod]
    public void OriginalRevisionRaisesTheIrqACycleLater()
    {
        foreach (Cia6526Revision revision in (Cia6526Revision[])[Cia6526Revision.Mos6526, Cia6526Revision.Mos8521])
        {
            Cia6526 cia = new(revision);
            cia.Write(TimerALow, 4);
            cia.Write(TimerAHigh, 0);
            cia.Write(InterruptControl, 0x81);
            cia.Write(ControlA, 9);
            Advance(cia, 6);
            cia.Peek(InterruptControl).Should().Be(revision == Cia6526Revision.Mos8521 ? (byte)0x81 : (byte)1);
            cia.InterruptRequested.Should().Be(revision == Cia6526Revision.Mos8521);
            cia.Tick();
            cia.InterruptRequested.Should().BeTrue();
        }
    }

    /// <summary>
    ///  A flag set while its interrupt is masked raises the IRQ once the mask enables it, and clearing the mask's bit
    ///  leaves the flag set.
    /// </summary>
    [TestMethod]
    public void MaskEnablesAndDisablesInterrupts()
    {
        Cia6526 cia = new(Cia6526Revision.Mos8521);
        cia.Flag = false;
        cia.Peek(InterruptControl).Should().Be(16);
        cia.Tick();
        cia.InterruptRequested.Should().BeFalse();
        cia.Write(InterruptControl, 0x90);
        cia.Tick();
        cia.InterruptRequested.Should().BeTrue();
        cia.Read(InterruptControl).Should().Be(0x90);
        cia.Flag = true;
        cia.Flag = false;
        cia.Write(InterruptControl, 0x10);
        cia.Tick();
        cia.InterruptRequested.Should().BeFalse();
        cia.Peek(InterruptControl).Should().Be(16);
    }

    /// <summary>
    ///  PB6 carries timer A's output when CRA's PBON bit is set: a toggle that a start sets high and each underflow
    ///  inverts, or a pulse high for the cycle after each underflow.
    /// </summary>
    [TestMethod]
    public void TimerOutputsOnPortB()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 1);
        cia.Write(TimerAHigh, 0);
        cia.Write(ControlA, 7);
        (cia.PortB & 64).Should().Be(64);
        Advance(cia, 3);
        (cia.PortB & 64).Should().Be(0, "the first underflow inverts it");
        Advance(cia, 2);
        (cia.PortB & 64).Should().Be(64);

        cia.Write(ControlA, 3);
        List<int> pulses = [];
        for (int cycle = 0; cycle < 6; cycle++)
        {
            cia.Tick();
            pulses.Add(cia.PortB & 64);
        }

        pulses.Should().Equal(0, 64, 0, 64, 0, 64);
        (cia.PortBOutput & 64).Should().Be(64, "PB6 is driven though DDRB makes it an input");
    }

    /// <summary>
    ///  The clock advances a tenth every six TOD cycles, or five at 50 Hz, carries through the seconds, minutes and
    ///  hours, and turns AM to PM at twelve.
    /// </summary>
    [TestMethod]
    public void TimeOfDayCountsAndCarries()
    {
        Cia6526 cia = new();
        SetTime(cia, 0x11, 0x59, 0x59, 9);
        TodTicks(cia, 5);
        cia.Peek(Tenths).Should().Be(9);
        cia.TodTick();
        ReadTime(cia).Should().Equal(0x92, 0, 0, 0);

        SetTime(cia, 0x92, 0x59, 0x59, 9);
        cia.Peek(Hours).Should().Be(0x12, "writing twelve inverts AM and PM");
        cia.Write(ControlA, 128);
        TodTicks(cia, 4);
        cia.Peek(Tenths).Should().Be(9);
        cia.TodTick();
        ReadTime(cia).Should().Equal(0x01, 0, 0, 0);

        SetTime(cia, 0x09, 0x09, 0x09, 9);
        TodTicks(cia, 5);
        ReadTime(cia).Should().Equal(0x09, 0x09, 0x10, 0);
    }

    /// <summary>
    ///  Writing the hours stops the clock until tenths are written, and reading the hours latches the clock until
    ///  tenths are read.
    /// </summary>
    [TestMethod]
    public void TimeOfDayStopsAndLatches()
    {
        Cia6526 cia = new();
        cia.Write(Hours, 0x03);
        TodTicks(cia, 60);
        cia.Peek(Tenths).Should().Be(0, "the clock is stopped");
        cia.Write(Tenths, 0);
        TodTicks(cia, 6);
        cia.Peek(Tenths).Should().Be(1);

        cia.Read(Hours).Should().Be(0x03);
        TodTicks(cia, 12);
        cia.Peek(Tenths).Should().Be(1, "the latch holds the time read");
        cia.Read(Tenths).Should().Be(1);
        cia.Peek(Tenths).Should().Be(3);
    }

    /// <summary>
    ///  With CRB's bit 7 set, the time registers write the alarm, and the clock reaching it sets the alarm's flag.
    /// </summary>
    [TestMethod]
    public void AlarmSetsItsFlag()
    {
        Cia6526 cia = new();
        cia.Write(ControlB, 128);
        cia.Write(Hours, 0x01);
        cia.Write(Minutes, 0);
        cia.Write(Seconds, 0);
        cia.Write(Tenths, 2);
        cia.Write(ControlB, 0);
        cia.Read(InterruptControl);
        ReadTime(cia).Should().Equal((byte[])[0x01, 0, 0, 0], "the alarm's writes leave the clock as reset");
        TodTicks(cia, 11);
        (cia.Peek(InterruptControl) & 4).Should().Be(0);
        cia.TodTick();
        (cia.Peek(InterruptControl) & 4).Should().Be(4);
    }

    /// <summary>
    ///  In output mode, the shift register sends a byte top bit first on CNT, which toggles at each of timer A's
    ///  underflows, and sets its flag when the eighth bit has gone.
    /// </summary>
    [TestMethod]
    public void ShiftRegisterSendsOnTimerA()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 1);
        cia.Write(TimerAHigh, 0);
        cia.Write(ControlA, 0x41);
        cia.Write(SerialData, 0xA5);
        int bits = 0;
        int sent = 0;
        bool cnt = cia.Cnt;
        for (int cycle = 0; cycle < 32; cycle++)
        {
            cia.Tick();
            if (cnt && !cia.Cnt)
            {
                sent = (sent << 1) | (cia.SerialDataOutput ? 1 : 0);
                bits++;
            }

            cnt = cia.Cnt;
            (cia.Peek(InterruptControl) & 8).Should().Be(0);
        }

        cia.Tick();
        (cia.Peek(InterruptControl) & 8).Should().Be(8);
        bits.Should().Be(8);
        sent.Should().Be(0xA5);
        cia.Cnt.Should().BeTrue();
        cia.SerialDataOutput.Should().BeTrue();
    }

    /// <summary>
    ///  In input mode, each rising CNT shifts SP in, and the eighth fills the data register and sets the flag.
    /// </summary>
    [TestMethod]
    public void ShiftRegisterReceivesOnCnt()
    {
        Cia6526 cia = new();
        for (int bit = 7; bit >= 0; bit--)
        {
            cia.SerialDataInput = ((0x3C >> bit) & 1) != 0;
            cia.Cnt = false;
            cia.Cnt = true;
        }

        cia.Peek(SerialData).Should().Be(0x3C);
        cia.Peek(InterruptControl).Should().Be(8);
    }

    /// <summary>
    ///  The ports mix their output registers and inputs by the data direction registers.
    /// </summary>
    [TestMethod]
    public void PortsFollowTheirDataDirection()
    {
        Cia6526 cia = new();
        cia.PortAInput = 0x0F;
        cia.Write(0, 0xA0);
        cia.Write(2, 0xF0);
        cia.PortA.Should().Be(0xAF);
        cia.PortAOutput.Should().Be(0xAF);
        cia.PortAInput = 0;
        cia.Read(0).Should().Be(0xA0);
        cia.PortAOutput.Should().Be(0xAF, "input pins are pulled high");
    }

    private static void SetTime(Cia6526 cia, byte hours, byte minutes, byte seconds, byte tenths)
    {
        cia.Write(Hours, hours);
        cia.Write(Minutes, minutes);
        cia.Write(Seconds, seconds);
        cia.Write(Tenths, tenths);
    }

    private static byte[] ReadTime(Cia6526 cia) =>
        [cia.Peek(Hours), cia.Peek(Minutes), cia.Peek(Seconds), cia.Peek(Tenths)];

    private static void TodTicks(Cia6526 cia, int ticks)
    {
        for (int tick = 0; tick < ticks; tick++)
        {
            cia.TodTick();
        }
    }

    private static void Advance(Cia6526 cia, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            cia.Tick();
        }
    }
}
