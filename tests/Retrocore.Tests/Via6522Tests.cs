// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  Directed VIA register, timer, interrupt, handshake and shift tests.
/// </summary>
[TestClass]
public class Via6522Tests
{
    /// <summary>
    ///  Live inspection respects DDRs, captured inputs and timer PB7 without counting PB6 transitions.
    /// </summary>
    /// <param name="latch">Whether edge-captured inputs are selected.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void PeekWithLivePinsPreservesCapturedInputsAndPulseCount(bool latch)
    {
        Via6522 via = new();
        via.PortAInput = 0x5A;
        via.PortBInput = 0xE5;
        via.Write(3, 0xF0);
        via.Write(2, 0x8F);
        via.Write(1, 0xC3);
        via.Write(0, 0x3C);
        via.Write(11, latch ? (byte)0xA3 : (byte)0xA0);
        via.CA1 = false;
        via.CB1 = false;
        via.Write(4, 1);
        via.Write(5, 0);
        via.Write(8, 1);
        via.Write(9, 0);
        byte flags = via.Peek(13);
        via.Peek(1, 0xFF, 0xBF).Should().Be(latch ? (byte)0xCA : (byte)0xCF);
        via.Peek(15, 0xFF, 0xBF).Should().Be(latch ? (byte)0xCA : (byte)0xCF);
        via.Peek(0, 0xFF, 0xBF).Should().Be(latch ? (byte)0x6C : (byte)0x3C, "T1 overrides PB7 in both paths");
        via.PortAInput.Should().Be(0x5A);
        via.PortBInput.Should().Be(0xE5);
        via.Peek(8).Should().Be(1);
        via.Peek(13).Should().Be(flags);
        via.PortBInput = 0xBF;
        via.Peek(8).Should().Be(0, "inspection left the falling PB6 edge for real input sampling");
    }

    /// <summary>
    ///  Verifies timed one-shots expire at N+2 and remain masked until enabled, and that a read of timer 1 in the cycle
    ///  that sets its flag leaves it set, as the BBC Micro's TestTimings disk lists.
    /// </summary>
    /// <param name="timer">The timer number.</param>
    /// <param name="period">The programmed count.</param>
    [TestMethod]
    [DataRow(1, 0)]
    [DataRow(1, 1)]
    [DataRow(1, 255)]
    [DataRow(1, 65535)]
    [DataRow(2, 0)]
    [DataRow(2, 1)]
    [DataRow(2, 255)]
    [DataRow(2, 65535)]
    public void OneShotTimerExpiryMaskingAndAccessClears(int timer, int period)
    {
        Via6522 via = new();
        byte low = timer == 1 ? (byte)4 : (byte)8;
        byte high = (byte)(low + 1);
        byte flag = timer == 1 ? (byte)64 : (byte)32;
        via.Write(low, (byte)period);
        via.Write(high, (byte)(period >> 8));
        via.Peek(low).Should().Be((byte)period);
        Advance(via, period + 1);
        via.Peek(13).Should().Be(0);
        via.Tick();
        via.Peek(13).Should().Be(flag);
        via.InterruptRequested.Should().BeFalse();
        via.Write(14, (byte)(128 | flag));
        via.InterruptRequested.Should().BeTrue();
        via.Peek(13).Should().Be((byte)(128 | flag));
        via.Peek(low).Should().Be(255);
        via.Read(high).Should().Be(255);
        via.InterruptRequested.Should().BeTrue();
        via.Read(low).Should().Be(255);
        via.InterruptRequested.Should().Be(timer == 1);
        via.Tick();
        via.Read(low);
        via.InterruptRequested.Should().BeFalse();
        Advance(via, 65536);
        via.Peek(13).Should().Be(0);
        via.Write(high, (byte)(period >> 8));
        Advance(via, period + 2);
        via.InterruptRequested.Should().BeTrue();
        via.Write(13, flag);
        via.Peek(13).Should().Be(0);
    }

    /// <summary>
    ///  Verifies continuous T1 cadence, PB7 toggles and a latch update without timer restart.
    /// </summary>
    [TestMethod]
    public void FreeRunningTimerUsesLatchAndExactCadence()
    {
        Via6522 via = new();
        via.Write(2, 128);
        via.Write(11, 192);
        via.Write(14, 192);
        via.Write(4, 2);
        via.Write(5, 0);
        (via.PortB & 128).Should().Be(0);
        for (int expiration = 0; expiration < 6; expiration++)
        {
            Advance(via, 3);
            via.InterruptRequested.Should().BeFalse();
            via.Tick();
            via.InterruptRequested.Should().BeTrue();
            (via.PortB & 128).Should().Be((expiration & 1) == 0 ? 128 : 0);
            via.Write(13, 64);
        }

        via.Tick();
        via.Write(6, 4);
        via.Write(7, 0);
        Advance(via, 3);
        via.InterruptRequested.Should().BeTrue("the count under way goes on");
        via.Write(13, 64);
        Advance(via, 5);
        via.InterruptRequested.Should().BeFalse();
        via.Tick();
        via.InterruptRequested.Should().BeTrue();
        via.Write(7, 0);
        via.InterruptRequested.Should().BeFalse();
    }

    /// <summary>
    ///  Verifies T2 pulse counting ignores CPU clocks and rising PB6 edges.
    /// </summary>
    [TestMethod]
    public void Timer2CountsOnlyFallingPb6AndOnlyInterruptsOnce()
    {
        Via6522 via = new();
        via.Write(11, 32);
        via.Write(14, 160);
        via.Write(8, 1);
        via.Write(9, 0);
        Advance(via, 1000);
        via.Peek(8).Should().Be(1);
        via.PortBInput = 191;
        via.Peek(8).Should().Be(0);
        via.InterruptRequested.Should().BeFalse();
        via.PortBInput = 255;
        via.Peek(8).Should().Be(0);
        via.PortBInput = 191;
        via.InterruptRequested.Should().BeTrue();
        via.Read(8);
        for (int pulse = 0; pulse < 65536; pulse++)
        {
            via.PortBInput = 255;
            via.PortBInput = 191;
        }

        via.InterruptRequested.Should().BeFalse();
    }

    /// <summary>
    ///  Verifies T2 observes physical PB6 rather than input state hidden by an output DDR.
    /// </summary>
    [TestMethod]
    public void Timer2PulseCountingHonorsPortBDirection()
    {
        Via6522 via = new();
        via.Write(0, 64);
        via.Write(2, 64);
        via.Write(11, 32);
        via.Write(8, 1);
        via.Write(9, 0);
        via.PortBInput = 191;
        via.Peek(8).Should().Be(1);
        via.Write(0, 0);
        via.Peek(8).Should().Be(0);
        via.Write(0, 64);
        via.Write(2, 0);
        via.Peek(13).Should().Be(32);
    }

    /// <summary>
    ///  Verifies IER set/clear semantics never discard pending flags and IFR bit 7 is computed.
    /// </summary>
    [TestMethod]
    public void InterruptEnableAndFlagWritesAreIndependent()
    {
        Via6522 via = new();
        via.CA1 = false;
        via.CB1 = false;
        via.Peek(13).Should().Be(18);
        via.Peek(14).Should().Be(128);
        via.Write(14, 130);
        via.InterruptRequested.Should().BeTrue();
        via.Write(14, 2);
        via.InterruptRequested.Should().BeFalse();
        via.Peek(13).Should().Be(18);
        via.Write(14, 144);
        via.Write(13, 128);
        via.Peek(13).Should().Be(146);
        via.Write(13, 16);
        via.Peek(13).Should().Be(2);
        via.Write(14, 130);
        via.Write(15, 123);
        via.Read(15);
        via.InterruptRequested.Should().BeTrue();
        via.Read(1);
        via.InterruptRequested.Should().BeFalse();
    }

    /// <summary>
    ///  Verifies DDRs, port latches and capture on the active CA1/CB1 edges.
    /// </summary>
    [TestMethod]
    public void PortsMixDdrsAndCaptureInputOnControlEdges()
    {
        Via6522 via = new();
        via.PortAInput = 0x5A;
        via.PortBInput = 0xA5;
        via.Write(1, 0xC3);
        via.Write(0, 0x3C);
        via.Peek(1).Should().Be(0x5A);
        via.Peek(0).Should().Be(0xA5);
        via.Write(3, 0xF0);
        via.Write(2, 0x0F);
        via.Peek(1).Should().Be(0xCA);
        via.Peek(0).Should().Be(0xAC);
        via.Write(11, 3);
        via.CA1 = false;
        via.CB1 = false;
        via.PortAInput = 0xFF;
        via.PortBInput = 0xFF;
        via.Peek(1).Should().Be(0xCA);
        via.Peek(0).Should().Be(0xAC);
        via.PortA.Should().Be(0xCF);
        via.PortB.Should().Be(0xFC);
        via.Write(12, 17);
        via.CA1 = true;
        via.CB1 = true;
        via.Peek(1).Should().Be(0xCF);
        via.Peek(0).Should().Be(0xFC);
    }

    /// <summary>
    ///  Verifies independent input flags, no-handshake alias and handshake versus pulse outputs.
    /// </summary>
    [TestMethod]
    public void ControlPinsHaveIndependentFlagsAndHandshakeOutputs()
    {
        Via6522 via = new();
        via.Write(12, 0x22);
        via.CA2 = false;
        via.CB2 = false;
        via.Peek(13).Should().Be(9);
        via.Read(1);
        via.Read(0);
        via.Peek(13).Should().Be(9);
        via.Write(13, 9);
        via.Write(12, 0x88);
        via.Write(15, 1);
        via.CA2Output.Should().BeTrue();
        via.Read(15);
        via.CA2Output.Should().BeTrue();
        via.Read(1);
        via.CA2Output.Should().BeFalse();
        via.Read(0);
        via.CB2Output.Should().BeTrue();
        via.Write(0, 1);
        via.CB2Output.Should().BeFalse();
        via.Tick();
        via.CA2Output.Should().BeFalse();
        via.CB2Output.Should().BeFalse();
        via.CA1 = false;
        via.CB1 = false;
        via.CA2Output.Should().BeTrue();
        via.CB2Output.Should().BeTrue();
        via.Write(12, 0xAA);
        via.Write(1, 0);
        via.Write(0, 0);
        via.CA2Output.Should().BeFalse();
        via.CB2Output.Should().BeFalse();
        via.Tick();
        via.CA2Output.Should().BeTrue();
        via.CB2Output.Should().BeTrue();
        via.Write(12, 0xCC);
        via.CA2Output.Should().BeFalse();
        via.CB2Output.Should().BeFalse();
        via.Write(12, 0xEE);
        via.CA2Output.Should().BeTrue();
        via.CB2Output.Should().BeTrue();
    }

    /// <summary>
    ///  Verifies dependent control flags clear on access and positive edges can be selected.
    /// </summary>
    [TestMethod]
    public void ControlInputPositiveEdgesAndDependentClears()
    {
        Via6522 via = new();
        via.CA2 = false;
        via.CB2 = false;
        via.Read(1);
        via.Peek(13).Should().Be(8);
        via.Write(0, 0);
        via.Peek(13).Should().Be(0);
        via.Write(12, 0x44);
        via.CA2 = true;
        via.CB2 = true;
        via.Peek(13).Should().Be(9);
        via.Read(1);
        via.Read(0);
        via.Peek(13).Should().Be(0);
    }

    /// <summary>
    ///  Verifies both external serial modes transfer MSB-first and acknowledge completion.
    /// </summary>
    [TestMethod]
    public void ExternalSerialTransfersInputAndOutputBytes()
    {
        Via6522 input = new();
        input.Write(11, 12);
        input.Write(14, 132);
        input.Write(10, 0);
        const byte Data = 0xA6;
        for (int bit = 7; bit >= 0; bit--)
        {
            input.CB1 = false;
            input.CB2 = (Data & (1 << bit)) != 0;
            input.InterruptRequested.Should().BeFalse();
            input.CB1 = true;
        }

        input.Peek(10).Should().Be(Data);
        input.InterruptRequested.Should().BeTrue();
        input.Read(10).Should().Be(Data);
        input.InterruptRequested.Should().BeFalse();
        Via6522 output = new();
        output.Write(11, 28);
        output.Write(10, Data);
        int received = 0;
        for (int bit = 0; bit < 8; bit++)
        {
            received = (received << 1) | (output.CB2Output ? 1 : 0);
            output.CB1 = false;
            output.Peek(13).Should().Be(bit == 7 ? (byte)4 : (byte)0);
            output.CB1 = true;
        }

        received.Should().Be(Data);
        output.Peek(13).Should().Be(4);
        output.Peek(10).Should().Be(Data);
        output.Write(10, 0x51);
        output.Peek(13).Should().Be(0);
    }

    /// <summary>
    ///  Verifies unrelated ACR bits do not terminate an in-progress serial transfer.
    /// </summary>
    [TestMethod]
    public void AuxiliaryControlTimerChangesPreserveActiveSerialMode()
    {
        Via6522 via = new();
        via.Write(11, 8);
        via.CB2 = true;
        via.Write(10, 0);
        Advance(via, 9);
        via.Peek(10).Should().Be(15);
        via.Write(11, 72);
        Advance(via, 8);
        via.Peek(10).Should().Be(255);
        via.Peek(13).Should().Be(4);
    }

    /// <summary>
    ///  Verifies generated serial modes, timer-low clock cadence and mode-four recycling.
    /// </summary>
    /// <param name="mode">The shift mode.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(4)]
    [DataRow(5)]
    [DataRow(6)]
    public void GeneratedSerialModesUseTheirClockAndCompletionRules(int mode)
    {
        Via6522 via = new();
        via.Write(8, 2);
        via.Write(9, 0);
        via.Write(11, (byte)(mode << 2));
        via.CB2 = true;
        via.Write(10, 0xA5);
        int halfPeriod = mode is 2 or 6 ? 1 : 4;

        // The first half is the chip's start, or timer 2's load and the two cycles from its underflow.
        int firstHalf = mode is 2 or 6 ? 2 : 6;
        for (int bit = 0; bit < 8; bit++)
        {
            Advance(via, (bit == 0 ? firstHalf : halfPeriod) - 1);
            via.CB1Output.Should().BeTrue();
            via.Tick();
            via.CB1Output.Should().BeFalse();
            (via.Peek(13) & 4).Should().Be(0);

            Advance(via, halfPeriod);
            via.CB1Output.Should().BeTrue();
        }

        if (mode == 4)
        {
            (via.Peek(13) & 4).Should().Be(0);
            via.Peek(10).Should().Be(0xA5);
            Advance(via, 128);
            (via.Peek(13) & 4).Should().Be(0);
            via.Peek(10).Should().Be(0xA5);
        }
        else
        {
            (via.Peek(13) & 4).Should().Be(4);
            via.Peek(10).Should().Be(mode < 4 ? (byte)255 : (byte)0xA5);
            via.Read(10);
            (via.Peek(13) & 4).Should().Be(0);
        }
    }

    /// <summary>
    ///  Timer 1 goes round from its latch as a one-shot too, showing $FF for the cycle between, and only a load has it
    ///  set its flag again, free running or not: as VICE's viavarious programs carry from a VIC-20 and 1541s.
    /// </summary>
    [TestMethod]
    public void OneShotTimer1ReloadsWithoutInterruptingAgain()
    {
        Via6522 via = new();
        via.Write(4, 2);
        via.Write(5, 0);
        List<byte> seen = [];
        for (int cycle = 0; cycle < 12; cycle++)
        {
            seen.Add(via.Peek(4));
            via.Tick();
        }

        seen.Should().Equal(2, 2, 1, 0, 255, 2, 1, 0, 255, 2, 1, 0);
        via.Read(4);
        via.Write(11, 64);
        Advance(via, 100);
        via.Peek(13).Should().Be(0, "a one-shot that has fired stays quiet in free-running mode");
        via.Write(5, 0);
        Advance(via, 4);
        via.Read(4);
        Advance(via, 4);
        via.Peek(13).Should().Be(64);
    }

    /// <summary>
    ///  Timer 1's PB7 is in the port register on an input pin too, is high until the auxiliary control register turns it
    ///  on, and a load takes it low only once it has: as the same programs measured.
    /// </summary>
    [TestMethod]
    public void Timer1sPB7ReadsWhateverItsDirection()
    {
        Via6522 via = new();
        via.PortBInput = 0;
        via.Write(4, 2);
        via.Write(5, 0);
        via.Peek(0).Should().Be(0);
        via.Write(11, 128);
        via.Peek(0).Should().Be(128, "the load came first");
        (via.PortB & 128).Should().Be(0, "the pin is an input");
        via.Write(5, 0);
        via.Peek(0).Should().Be(0);
        Advance(via, 4);
        via.Peek(0).Should().Be(128);
        via.Write(5, 0);
        via.Write(11, 0);
        via.Write(11, 128);
        via.Peek(0).Should().Be(128, "turning it off set it");
    }

    /// <summary>
    ///  As timer 2 clocks the shift register, its low byte goes round from its latch and its high byte counts the
    ///  rounds, so its flag comes after (high + 1) x (low + 2) cycles: as VICE's via20 and via21 measured.
    /// </summary>
    /// <param name="low">The low latch.</param>
    /// <param name="high">The high byte loaded.</param>
    [TestMethod]
    [DataRow(0x01, 0)]
    [DataRow(0x18, 0)]
    [DataRow(0x04, 1)]
    [DataRow(0x00, 3)]
    public void Timer2sLowByteGoesRoundAsItClocksShifts(int low, int high)
    {
        Via6522 via = new();
        via.Write(11, 0x10);
        via.Write(8, (byte)low);
        via.Write(9, (byte)high);
        Advance(via, ((high + 1) * (low + 2)) - 1);
        via.Peek(13).Should().Be(0);
        via.Tick();
        via.Peek(13).Should().Be(32);
        via.Peek(8).Should().Be(255);
        via.Tick();
        via.Peek(8).Should().Be((byte)low);
    }

    /// <summary>
    ///  Timer 2 clocks the shift register as it counts PB6's pulses too: each round of its low byte turns the clock over.
    /// </summary>
    [TestMethod]
    public void Timer2ClocksShiftsFromPB6sPulses()
    {
        Via6522 via = new();
        via.Write(11, 0x34);
        via.Write(8, 1);
        via.Write(9, 0);
        via.Write(10, 0xA5);
        Advance(via, 100);
        via.CB1Output.Should().BeTrue();
        List<bool> clock = [];
        for (int pulse = 0; pulse < 8; pulse++)
        {
            via.PortBInput = 0xBF;
            Advance(via, 4);
            via.PortBInput = 0xFF;
            Advance(via, 4);
            clock.Add(via.CB1Output);
        }

        clock.Should().Equal(true, false, false, true, true, false, false, true);
    }

    /// <summary>
    ///  Timer 2 stops counting cycles, and starts again, a cycle after the auxiliary control register has it count PB6's
    ///  pulses, and cycles again: as VICE's via9 measured.
    /// </summary>
    [TestMethod]
    public void Timer2ChangesWhatItCountsACycleLate()
    {
        Via6522 via = new();
        via.Write(8, 100);
        via.Write(9, 0);
        Advance(via, 11);
        via.Peek(8).Should().Be(90);
        via.Write(11, 32);
        via.Tick();
        via.Peek(8).Should().Be(89);
        Advance(via, 10);
        via.Peek(8).Should().Be(89);
        via.Write(11, 0);
        via.Tick();
        via.Peek(8).Should().Be(89);
        via.Tick();
        via.Peek(8).Should().Be(88);
    }

    /// <summary>
    ///  Reading or writing the shift register clears its flag, but a transfer on the chip's own clock that is under way
    ///  goes on.
    /// </summary>
    [TestMethod]
    public void ReadingTheShiftRegisterLeavesATransferUnderWay()
    {
        Via6522 via = new();
        via.CB2 = true;
        via.Write(11, 8);
        via.Write(10, 0);
        Advance(via, 9);
        via.Read(10).Should().Be(15);
        Advance(via, 8);
        via.Peek(10).Should().Be(255);
        via.Peek(13).Should().Be(4);
    }

    /// <summary>
    ///  CB2 is an output in the shift register's output modes, and, while the shift register is off, in the
    ///  PCR's output modes.
    /// </summary>
    [TestMethod]
    public void ShiftAndControlModesDriveCB2()
    {
        Via6522 via = new();
        for (int shift = 0; shift < 8; shift++)
        {
            for (int control = 0; control < 8; control++)
            {
                via.Write(11, (byte)(shift << 2));
                via.Write(12, (byte)(control << 5));
                via.CB2IsOutput.Should().Be(shift == 0 ? control >= 4 : shift >= 4);
            }
        }
    }

    /// <summary>
    ///  Verifies disabled shifting, peeks without acknowledgement and an explicit reset.
    /// </summary>
    [TestMethod]
    public void PeekAndResetDoNotHidePendingState()
    {
        Via6522 via = new();
        via.Write(10, 0x80);
        Advance(via, 100);
        via.CB1 = false;
        via.CB1 = true;
        via.Peek(10).Should().Be(0x80);
        via.CA1 = false;
        via.Write(14, 255);
        byte flags = via.Peek(13);
        for (byte register = 0; register < 16; register++)
        {
            _ = via.Peek(register);
        }

        via.Peek(13).Should().Be(flags);
        via.Reset();
        via.Peek(13).Should().Be(0);
        via.Peek(14).Should().Be(128);
        via.Peek(2).Should().Be(0);
        via.Peek(3).Should().Be(0);
        via.Peek(10).Should().Be(0x80, "RES leaves the shift register");
        via.Peek(11).Should().Be(0);
        via.Peek(12).Should().Be(0);
        via.Peek(4).Should().Be(255 - 100, "and the timers");
        via.Peek(8).Should().Be(255 - 100);
        via.CA2Output.Should().BeTrue();
        via.CB2Output.Should().BeTrue();
        via.InterruptRequested.Should().BeFalse();
    }

    /// <summary>
    ///  RES leaves the timers' latches and counters, which go on counting, but they set no flag until loaded again.
    /// </summary>
    [TestMethod]
    public void ResetLeavesTheTimersCounting()
    {
        Via6522 via = new();
        via.Write(14, 0xE0);
        via.Write(4, 0x34);
        via.Write(5, 0x12);
        via.Write(8, 0x78);
        via.Write(9, 0x56);
        Advance(via, 0x11);
        via.Reset();
        ((via.Peek(7) << 8) | via.Peek(6)).Should().Be(0x1234, "timer 1's latch");
        ((via.Peek(5) << 8) | via.Peek(4)).Should().Be(0x1224, "the first cycle after a load doesn't count");
        ((via.Peek(9) << 8) | via.Peek(8)).Should().Be(0x5668);
        Advance(via, 0x5700);
        via.Peek(13).Should().Be(0);
        via.InterruptRequested.Should().BeFalse();
    }

    private static void Advance(Via6522 via, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            via.Tick();
        }
    }
}
