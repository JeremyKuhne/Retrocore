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
    ///  A continuous timer loaded by its high byte and started in the same cycle first underflows in the (N + 3)th
    ///  cycle, as the load and the start each wait and the counter shows 0 for a cycle, and then every N + 1 cycles.
    /// </summary>
    /// <param name="timerB">Whether to test timer B rather than timer A.</param>
    /// <param name="latch">The latch.</param>
    [TestMethod]
    [DataRow(false, 0)]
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

        Advance(cia, latch + 2);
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
    ///  The load reaches the counter at the end of the cycle after the write's, the next cycle loads the latch again
    ///  rather than counting, and the counter reloads it in place of reaching 0, the underflow, which is a load too: a
    ///  latch of 3 reads 3, 3, 2, 1, as Lorenz's CIA1TB123 and CIA1TAB measure a 6526.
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

        counts.Should().Equal(255, 3, 3, 2, 1, 3, 3, 2, 1, 3);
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
        cia.Peek(InterruptControl).Should().Be(0);
        cia.Tick();
        cia.Peek(InterruptControl).Should().Be(1);
        (cia.Peek(ControlA) & 1).Should().Be(0);
        cia.Read(InterruptControl);
        Advance(cia, 100);
        cia.Peek(InterruptControl).Should().Be(0);
        cia.Peek(TimerALow).Should().Be(5);
    }

    /// <summary>
    ///  In one-shot mode, writing a stopped timer's high byte loads its counter and starts it, as MAME's 6526 does and
    ///  Lorenz's CIA1PB6 relies on; in continuous mode it only loads it.
    /// </summary>
    [TestMethod]
    public void HighByteWriteStartsAOneShotTimer()
    {
        Cia6526 cia = new();
        cia.Write(ControlA, 8);
        cia.Write(TimerALow, 3);
        cia.Write(TimerAHigh, 0);
        cia.Peek(ControlA).Should().Be(9);
        Advance(cia, 5);
        cia.Peek(InterruptControl).Should().Be(0);
        cia.Tick();
        cia.Peek(InterruptControl).Should().Be(1);
        (cia.Peek(ControlA) & 1).Should().Be(0);

        cia.Write(ControlB, 0);
        cia.Write(TimerBLow, 3);
        cia.Write(TimerBHigh, 0);
        cia.Peek(ControlB).Should().Be(0);
        Advance(cia, 2);
        cia.Peek(TimerBLow).Should().Be(3);
        Advance(cia, 10);
        cia.Peek(TimerBLow).Should().Be(3, "it is still stopped");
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
    ///  A forced load reaches the counter at the end of the cycle after the write's, which does not count, nor does
    ///  the cycle after, and does not stay set in the control register.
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
        (cia.Peek(TimerALow) | (cia.Peek(TimerAHigh) << 8)).Should().Be(0x140);
        cia.Tick();
        (cia.Peek(TimerALow) | (cia.Peek(TimerAHigh) << 8)).Should().Be(0x13F);
    }

    /// <summary>
    ///  Timer B counts timer A's underflows, so it underflows every (A + 1) × (B + 1) cycles, and in mode 3 counts
    ///  only those while CNT is high.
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

        // Timer B counts timer A's underflows two cycles after them, and underflows at the 4th.
        int first = 0;
        while ((cia.Peek(InterruptControl) & 2) == 0)
        {
            cia.Tick();
            first++;
            first.Should().BeLessThan(30);
        }

        first.Should().Be(15);
        cia.Read(InterruptControl);
        Advance(cia, 11);
        (cia.Peek(InterruptControl) & 2).Should().Be(0);
        cia.Tick();
        (cia.Peek(InterruptControl) & 2).Should().Be(2, "every 3 × 4 cycles");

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
            Advance(cia, 7);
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
    ///  inverts, or a pulse high for each underflow's cycle.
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
        (cia.PortB & 64).Should().Be(64);
        cia.Tick();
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
        cia.Tick();
        (cia.PortBOutput & 64).Should().Be(0, "PB6 is driven low though DDRB makes it an input");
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

        // The alarm compares as its registers are written (provisional until C1e), so the hours' write matched the
        // reset clock's 1:00:00.0.
        cia.Read(InterruptControl).Should().Be(4);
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
        bool cnt = cia.CntOutput;
        for (int cycle = 0; cycle < 33; cycle++)
        {
            cia.Tick();
            if (cnt && !cia.CntOutput)
            {
                sent = (sent << 1) | (cia.SerialDataOutput ? 1 : 0);
                bits++;
            }

            cnt = cia.CntOutput;
            (cia.Peek(InterruptControl) & 8).Should().Be(0);
        }

        cia.Tick();
        (cia.Peek(InterruptControl) & 8).Should().Be(8);
        bits.Should().Be(8);
        sent.Should().Be(0xA5);
        cia.CntOutput.Should().BeTrue();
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
    ///  A port drives its output register's bits where its data direction register says and pulls the rest high,
    ///  and a read returns the pins, which another device can pull low, output pins included, as a joystick does
    ///  CIA 1's port A.
    /// </summary>
    [TestMethod]
    public void PortsReadThePins()
    {
        Cia6526 cia = new();
        cia.Write(0, 0xA0);
        cia.Write(2, 0xF0);
        cia.PortA.Should().Be(0xAF);
        cia.PortAOutput.Should().Be(0xAF);
        cia.PortAInput = 0x7E;
        cia.Read(0).Should().Be(0x2E);
        cia.PortAOutput.Should().Be(0xAF, "what the port drives does not change");

        cia.Write(1, 0xFF);
        cia.Write(3, 0xFF);
        cia.PortBInput = 0xFB;
        cia.Read(1).Should().Be(0xFB);
        cia.Reset();
        cia.PortBInput.Should().Be(0xFB, "a reset leaves what other devices do");
        cia.Read(1).Should().Be(0xFB);
    }

    /// <summary>
    ///  Timer A counting CNT counts its rising edges two cycles after them. Unlike a timer counting φ2, which reloads
    ///  in place of showing 0, it stays at 0 until the next edge, and underflows the cycle after that edge rather than
    ///  counting it two cycles on; Lorenz's CIA1TAB shows timer B, counting timer A, doing the same.
    /// </summary>
    [TestMethod]
    public void TimerACountsCntEdges()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 2);
        cia.Write(TimerAHigh, 0);
        cia.Write(ControlA, 0x21);
        Advance(cia, 20);
        cia.Peek(TimerALow).Should().Be(2, "nothing clocks CNT");
        for (int edge = 0; edge < 2; edge++)
        {
            cia.Cnt = false;
            cia.Tick();
            cia.Cnt = true;
            cia.Tick();
            (cia.Peek(InterruptControl) & 1).Should().Be(0);
        }

        cia.Peek(TimerALow).Should().Be(1, "the second edge has not counted yet");
        cia.Tick();
        cia.Peek(TimerALow).Should().Be(1);
        cia.Tick();
        cia.Peek(TimerALow).Should().Be(0, "it counts two cycles on");
        cia.Cnt = false;
        cia.Cnt = true;
        cia.Tick();
        cia.Peek(InterruptControl).Should().Be(0);
        cia.Tick();
        cia.Peek(InterruptControl).Should().Be(1, "the edge after 0 is the underflow, a cycle before it would count");
        cia.Peek(TimerALow).Should().Be(2);
    }

    /// <summary>
    ///  The original 6526 loses timer B's flag when the interrupt control register is read in the cycle timer B
    ///  underflows; the 8521 keeps it.
    /// </summary>
    /// <param name="revision">The chip.</param>
    [TestMethod]
    [DataRow(Cia6526Revision.Mos6526)]
    [DataRow(Cia6526Revision.Mos8521)]
    public void ReadingAsTimerBUnderflowsLosesItsFlagOnTheOriginalChip(Cia6526Revision revision)
    {
        Cia6526 cia = new(revision);
        cia.Write(TimerBLow, 4);
        cia.Write(TimerBHigh, 0);
        cia.Write(InterruptControl, 0x82);
        cia.Write(ControlB, 9);
        Advance(cia, 6);
        cia.Read(InterruptControl).Should().Be(0);
        cia.Tick();
        (cia.Peek(InterruptControl) & 2).Should().Be(revision == Cia6526Revision.Mos6526 ? 0 : 2);
        Advance(cia, 2);
        cia.InterruptRequested.Should().Be(revision == Cia6526Revision.Mos8521);
    }

    /// <summary>
    ///  Clearing an interrupt's mask bit after it pulled the IRQ pin low leaves the pin low until the register is
    ///  read, and a write without bit 7 only clears mask bits.
    /// </summary>
    [TestMethod]
    public void MaskClearLeavesTheIrqUntilRead()
    {
        Cia6526 cia = new(Cia6526Revision.Mos8521);
        cia.Write(InterruptControl, 0x9F);
        cia.Flag = false;
        cia.Tick();
        cia.InterruptRequested.Should().BeTrue();
        cia.Write(InterruptControl, 0x7F);
        Advance(cia, 3);
        cia.InterruptRequested.Should().BeTrue();
        cia.Read(InterruptControl).Should().Be(0x90);
        cia.InterruptRequested.Should().BeFalse();
        cia.Flag = true;
        cia.Flag = false;
        Advance(cia, 3);
        cia.InterruptRequested.Should().BeFalse("every mask bit is clear");
    }

    /// <summary>
    ///  Writing the alarm neither stops nor starts the clock, and an alarm of twelve o'clock keeps AM or PM as
    ///  written.
    /// </summary>
    [TestMethod]
    public void AlarmWritesLeaveTheClock()
    {
        Cia6526 cia = new();
        cia.Write(ControlB, 128);
        cia.Write(Hours, 0x12);
        TodTicks(cia, 6);
        cia.Peek(Tenths).Should().Be(1, "the clock still runs");
        cia.Write(Tenths, 0);
        cia.Write(ControlB, 0);
        cia.Peek(Hours).Should().Be(1);
        cia.Read(InterruptControl);
        cia.Write(Hours, 0x12);
        cia.Write(Tenths, 0);
        cia.Peek(Hours).Should().Be(0x92);
        cia.Peek(InterruptControl).Should().Be(0, "the alarm is 12:00:00.0 AM and the clock 12:00:00.0 PM");
    }

    /// <summary>
    ///  PB7 carries timer B's toggle, which a start sets high and each underflow inverts.
    /// </summary>
    [TestMethod]
    public void TimerBOutputsOnPb7()
    {
        Cia6526 cia = new();
        cia.Write(TimerBLow, 1);
        cia.Write(TimerBHigh, 0);
        cia.Write(ControlB, 7);
        (cia.PortBOutput & 128).Should().Be(128);
        Advance(cia, 4);
        (cia.PortBOutput & 128).Should().Be(0);
        (cia.PortB & 128).Should().Be(0);
    }

    /// <summary>
    ///  A byte written while one shifts out follows it without a gap, and each sets the flag.
    /// </summary>
    [TestMethod]
    public void ShiftRegisterSendsBytesBackToBack()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 0);
        cia.Write(TimerAHigh, 0);
        cia.Write(ControlA, 0x41);
        cia.Write(SerialData, 0x81);
        Advance(cia, 4);
        cia.Write(SerialData, 0x7E);
        int sent = 0;
        int bits = 0;
        int flags = 0;
        bool cnt = cia.CntOutput;
        for (int cycle = 0; cycle < 40 && flags < 2; cycle++)
        {
            cia.Tick();
            if (cnt && !cia.CntOutput)
            {
                sent = (sent << 1) | (cia.SerialDataOutput ? 1 : 0);
                bits++;
            }

            cnt = cia.CntOutput;
            if ((cia.Read(InterruptControl) & 8) != 0)
            {
                flags++;
            }
        }

        flags.Should().Be(2);
        bits.Should().Be(15, "the first byte's first bit went out before the loop");
        sent.Should().Be(0x017E);
        cia.CntOutput.Should().BeTrue();
    }

    /// <summary>
    ///  The CNT pin is low when either side pulls it, and a rise the CIA makes counts for a timer counting CNT.
    /// </summary>
    [TestMethod]
    public void CntJoinsBothSides()
    {
        // Timer B counts CNT while timer A clocks the shift register out, with another device holding CNT low.
        Cia6526 cia = new();
        cia.Cnt = false;
        cia.Write(TimerALow, 1);
        cia.Write(TimerAHigh, 0);
        cia.Write(TimerBLow, 100);
        cia.Write(TimerBHigh, 0);
        cia.Write(ControlB, 0x21);
        cia.Write(ControlA, 0x41);
        cia.Write(SerialData, 0);
        Advance(cia, 40);
        cia.Peek(TimerBLow).Should().Be(100, "the pin stays low while the other device pulls it");
        cia.CntOutput.Should().BeTrue("the byte has gone");

        cia.Cnt = true;
        cia.Write(SerialData, 0);
        Advance(cia, 40);
        cia.Peek(TimerBLow).Should().Be(91, "the release's rise, then eight rises of the CIA's own CNT");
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

    /// <summary>
    ///  A high-byte write that starts a stopped one-shot timer leaves PB6's toggle as it was, low after a reset, where
    ///  START written to the control register sets it high; the underflow then toggles it (Lorenz's CIA1PB6).
    /// </summary>
    [TestMethod]
    public void HighByteStartLeavesTheToggle()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 4);
        cia.Write(ControlA, 0x0E);
        (cia.Peek(1) & 0x40).Should().Be(0, "PB6 shows the toggle, low after a reset");
        cia.Write(TimerAHigh, 0);
        (cia.Peek(ControlA) & 1).Should().Be(1, "the high-byte write starts the one-shot timer");
        cia.Tick();
        (cia.Peek(1) & 0x40).Should().Be(0, "that start leaves the toggle low");
        Advance(cia, 20);
        (cia.Peek(ControlA) & 1).Should().Be(0, "the one-shot timer ran out");
        (cia.Peek(1) & 0x40).Should().Be(0x40, "its underflow toggled PB6 high");

        Cia6526 written = new();
        written.Write(TimerALow, 4);
        written.Write(TimerAHigh, 0);
        written.Write(ControlA, 0x0F);
        written.Tick();
        (written.Peek(1) & 0x40).Should().Be(0x40, "START written to the control register sets the toggle");
    }

    /// <summary>
    ///  A one-shot timer stops at its underflow though RUNMODE is cleared in that very cycle, and a continuous one
    ///  stops when RUNMODE is set in it, as the timer stops on RUNMODE as it was before the cycle's write or after it
    ///  (Lorenz's CIA1TA, tests $19 and $0B).
    /// </summary>
    [TestMethod]
    public void OneShotClearedAtTheUnderflowStillStops()
    {
        Cia6526 cia = new();
        cia.Write(TimerALow, 6);
        cia.Write(TimerAHigh, 0);
        cia.Write(ControlA, 0x19);
        for (int cycle = 0; cia.Peek(TimerALow) != 1; cycle++)
        {
            cycle.Should().BeLessThan(20);
            cia.Tick();
        }

        // The next cycle counts from 1, the underflow; continuous mode written in it comes too late.
        cia.Write(ControlA, 0x01);
        cia.Tick();
        (cia.Peek(InterruptControl) & 1).Should().Be(1, "the timer underflowed");
        (cia.Peek(ControlA) & 1).Should().Be(0, "and stopped, RUNMODE having been one-shot before the write");
        Advance(cia, 20);
        cia.Peek(TimerALow).Should().Be(6, "it holds its latch");

        // And the other way: one-shot written in the underflow's cycle stops a continuous timer.
        Cia6526 continuous = new();
        continuous.Write(TimerALow, 6);
        continuous.Write(TimerAHigh, 0);
        continuous.Write(ControlA, 0x11);
        for (int cycle = 0; continuous.Peek(TimerALow) != 1; cycle++)
        {
            cycle.Should().BeLessThan(20);
            continuous.Tick();
        }

        continuous.Write(ControlA, 0x09);
        continuous.Tick();
        (continuous.Peek(InterruptControl) & 1).Should().Be(1, "the timer underflowed");
        (continuous.Peek(ControlA) & 1).Should().Be(0, "RUNMODE is one-shot after the write");
    }

    private static void Advance(Cia6526 cia, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            cia.Tick();
        }
    }
}
