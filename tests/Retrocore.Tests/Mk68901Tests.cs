// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The MK68901 as the SGS-Thomson data sheet (December 1988) describes it: the lines, the interrupt controller, the
///  timers and the serial port.
/// </summary>
[TestClass]
public class Mk68901Tests
{
    private const int Gpip = 0x00;
    private const int Aer = 0x01;
    private const int Ddr = 0x02;
    private const int Iera = 0x03;
    private const int Ierb = 0x04;
    private const int Ipra = 0x05;
    private const int Iprb = 0x06;
    private const int Isra = 0x07;
    private const int Isrb = 0x08;
    private const int Imra = 0x09;
    private const int Imrb = 0x0A;
    private const int Vr = 0x0B;
    private const int Tacr = 0x0C;
    private const int Tbcr = 0x0D;
    private const int Tcdcr = 0x0E;
    private const int Tadr = 0x0F;
    private const int Tbdr = 0x10;
    private const int Tcdr = 0x11;
    private const int Tddr = 0x12;
    private const int Scr = 0x13;
    private const int Ucr = 0x14;
    private const int Rsr = 0x15;
    private const int Tsr = 0x16;
    private const int Udr = 0x17;

    /// <summary>
    ///  Reset clears every register but the timers' and the serial port's data and the transmitter's status, stops the
    ///  timers with their counters kept, and drives their outputs low (pin descriptions, RESET; timers).
    /// </summary>
    [TestMethod]
    public void ResetKeepsTheTimerData()
    {
        Mk68901 chip = new();
        for (int register = Aer; register <= Vr; register++) { chip.Write(register, 0xFF); }
        chip.Write(Tddr, 3);
        chip.Write(Tcdcr, 0x01);
        chip.Advance(16);
        chip.TimerDOutput.Should().BeTrue();
        chip.Read(Tddr).Should().Be(2);

        chip.Reset();
        for (int register = Gpip; register <= Tcdcr; register++)
        {
            chip.Read(register).Should().Be(0, $"register ${register:X2}");
        }

        chip.TimerDOutput.Should().BeFalse();
        chip.Read(Tddr).Should().Be(2);
        chip.Read(Ucr).Should().Be(0);
        chip.Read(Rsr).Should().Be(0);
        chip.Read(Tsr).Should().Be(0x80, "the transmit buffer is empty");
        chip.Advance(1000);
        chip.Read(Tddr).Should().Be(2);

        chip.Write(Tsr, 0x25);
        chip.Reset();
        chip.Read(Tsr).Should().Be(0xA4, "reset turns the transmitter off and leaves the rest of its status");
    }

    /// <summary>
    ///  Reading the data register gives an output's bit from the register and an input's from its pin.
    /// </summary>
    [TestMethod]
    public void LinesAreOutputsWhereTheDirectionSaysSo()
    {
        Mk68901 chip = new() { Inputs = 0xAA };
        chip.Write(Ddr, 0x0F);
        chip.Write(Gpip, 0x55);
        chip.Read(Gpip).Should().Be(0xA5);
        chip.Lines.Should().Be(0xA5);
    }

    /// <summary>
    ///  Each line interrupts on the edge its bit of the active edge register names, 1 for rising, on its own channel
    ///  (figure 9): the vector is the vector register's upper four bits and the channel.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="channel">Its channel.</param>
    [TestMethod]
    [DataRow(0, 0)]
    [DataRow(1, 1)]
    [DataRow(2, 2)]
    [DataRow(3, 3)]
    [DataRow(4, 6)]
    [DataRow(5, 7)]
    [DataRow(6, 14)]
    [DataRow(7, 15)]
    public void ALineInterruptsOnItsActiveEdge(int line, int channel)
    {
        Mk68901 chip = Listening();
        byte bit = (byte)(1 << line);

        chip.Inputs = bit;
        chip.InterruptRequest.Should().BeFalse("the falling edge is active");
        chip.Inputs = 0;
        chip.InterruptRequest.Should().BeTrue();
        Acknowledge(chip).Should().Be((byte)(0x40 | channel));
        chip.InterruptRequest.Should().BeFalse();

        chip.Write(Aer, bit);
        ClearPending(chip);
        chip.Inputs = bit;
        Acknowledge(chip).Should().Be((byte)(0x40 | channel));
        chip.Inputs = 0;
        chip.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  Writing the edge register can itself cause an interrupt: the edge bit and the line are exclusive-ORed into the
    ///  detector, so a high line whose edge bit becomes 1 falls there.
    /// </summary>
    [TestMethod]
    public void WritingTheEdgeRegisterCanInterrupt()
    {
        Mk68901 chip = Listening();
        chip.Inputs = 0x01;
        chip.Write(Aer, 0x01);
        Acknowledge(chip).Should().Be(0x40);
        chip.Write(Aer, 0x00);
        chip.InterruptRequest.Should().BeFalse();
    }

    /// <summary>
    ///  A disabled channel latches nothing, and disabling one drops its pending interrupt but leaves it in service. A
    ///  masked channel latches but doesn't request.
    /// </summary>
    [TestMethod]
    public void EnableAndMaskDiffer()
    {
        Mk68901 chip = new();
        chip.Write(Vr, 0x48);
        Pulse(chip, 0x01);
        chip.Read(Iprb).Should().Be(0);

        chip.Write(Ierb, 0x01);
        Pulse(chip, 0x01);
        chip.Read(Iprb).Should().Be(0x01);
        chip.InterruptRequest.Should().BeFalse();
        chip.TryAcknowledge(out _).Should().BeFalse();
        chip.Write(Imrb, 0x01);
        chip.InterruptRequest.Should().BeTrue();

        Acknowledge(chip);
        Pulse(chip, 0x01);
        chip.Write(Ierb, 0x00);
        chip.Read(Iprb).Should().Be(0);
        chip.Read(Isrb).Should().Be(0x01);
    }

    /// <summary>
    ///  In the software end-of-interrupt mode a channel in service holds off itself and those below it, which latch
    ///  all the same, and not those above it, until a 0 written to its bit ends it; 1s written change nothing.
    /// </summary>
    [TestMethod]
    public void AChannelInServiceHoldsOffLowerOnes()
    {
        Mk68901 chip = Listening(vector: 0x48);
        Pulse(chip, 0x10);
        Acknowledge(chip).Should().Be(0x46);
        chip.Read(Isrb).Should().Be(0x40);

        Pulse(chip, 0x11);
        chip.Read(Iprb).Should().Be(0x41);
        chip.InterruptRequest.Should().BeFalse();

        Pulse(chip, 0x80);
        Acknowledge(chip).Should().Be(0x4F);
        chip.Read(Isra).Should().Be(0x80);
        chip.Write(Isra, 0x7F);
        chip.InterruptRequest.Should().BeFalse("channel 6 is still in service");
        chip.Write(Isrb, 0xFF);
        chip.Read(Isrb).Should().Be(0x40);
        chip.Write(Isrb, 0xBF);
        Acknowledge(chip).Should().Be(0x46);
        chip.Write(Isrb, 0xBF);
        Acknowledge(chip).Should().Be(0x40);
    }

    /// <summary>
    ///  The automatic end-of-interrupt mode holds every in-service bit reset, those already set too.
    /// </summary>
    [TestMethod]
    public void AutomaticEndOfInterruptKeepsNothingInService()
    {
        Mk68901 chip = Listening(vector: 0x48);
        Pulse(chip, 0x80);
        Acknowledge(chip);
        chip.Read(Isra).Should().Be(0x80);
        chip.Write(Vr, 0x47);
        chip.Read(Vr).Should().Be(0x40, "the low three bits are unused");
        chip.Read(Isra).Should().Be(0);
        Pulse(chip, 0x80);
        Acknowledge(chip).Should().Be(0x4F);
        chip.Read(Isra).Should().Be(0);
    }

    /// <summary>
    ///  Writing a 0 to a pending bit clears it, and a 1 leaves it.
    /// </summary>
    [TestMethod]
    public void AZeroClearsAPendingBit()
    {
        Mk68901 chip = Listening();
        Pulse(chip, 0xC3);
        chip.Write(Ipra, 0xBF);
        chip.Write(Iprb, 0xFE);
        chip.Read(Ipra).Should().Be(0x80);
        chip.Read(Iprb).Should().Be(0x02);
    }

    /// <summary>
    ///  The data sheet's example: a prescale of 10 and a data register of 100 interrupt every 1000 timer clocks, and
    ///  the output's cycle takes 2000.
    /// </summary>
    [TestMethod]
    public void ADelayTimerTimesOutAfterItsCounts()
    {
        Mk68901 chip = Listening();
        chip.Write(Tadr, 100);
        chip.Write(Tacr, 0x02);
        chip.ClocksToNextEvent.Should().Be(1000);
        chip.Advance(9);
        chip.Read(Tadr).Should().Be(100);
        chip.Advance(1);
        chip.Read(Tadr).Should().Be(99);
        chip.Advance(989);
        chip.Read(Tadr).Should().Be(1);
        chip.InterruptRequest.Should().BeFalse();
        chip.Advance(1);
        chip.Read(Tadr).Should().Be(100, "the count after 1 reloads");
        chip.TimerAOutput.Should().BeTrue();
        Acknowledge(chip).Should().Be(0x4D);
        chip.Advance(999);
        chip.TimerAOutput.Should().BeTrue();
        chip.Advance(1);
        chip.TimerAOutput.Should().BeFalse();
    }

    /// <summary>
    ///  Each control value has its prescale (figures 12 and 14), on every timer, and each timer its channel (figure 9).
    /// </summary>
    /// <param name="control">The control value.</param>
    /// <param name="prescale">Its prescale.</param>
    [TestMethod]
    [DataRow(1, 4)]
    [DataRow(2, 10)]
    [DataRow(3, 16)]
    [DataRow(4, 50)]
    [DataRow(5, 64)]
    [DataRow(6, 100)]
    [DataRow(7, 200)]
    public void EveryTimerHasEveryPrescale(int control, int prescale)
    {
        (int Control, int Value, int Data, int Channel)[] timers =
        [
            (Tacr, control, Tadr, 13),
            (Tbcr, control, Tbdr, 8),
            (Tcdcr, control << 4, Tcdr, 5),
            (Tcdcr, control, Tddr, 4)
        ];

        foreach ((int register, int value, int data, int channel) in timers)
        {
            Mk68901 chip = Listening();
            chip.Write(data, 3);
            chip.Write(register, (byte)value);
            chip.Read(register).Should().Be((byte)value);
            chip.Advance((3 * prescale) - 1);
            chip.InterruptRequest.Should().BeFalse();
            chip.Advance(1);
            Acknowledge(chip).Should().Be((byte)(0x40 | channel));
        }
    }

    /// <summary>
    ///  A data register of 0 counts 256, and reads 0 when loaded.
    /// </summary>
    [TestMethod]
    public void ZeroCounts256()
    {
        Mk68901 chip = Listening();
        chip.Write(Tcdr, 0);
        chip.Write(Tcdcr, 0x10);
        chip.Read(Tcdr).Should().Be(0);
        chip.Advance(4);
        chip.Read(Tcdr).Should().Be(255);
        chip.ClocksToNextEvent.Should().Be(255 * 4);
    }

    /// <summary>
    ///  Data written to a running timer waits for its next time-out; stopping keeps the count but loses the
    ///  prescaler's part of one.
    /// </summary>
    [TestMethod]
    public void ARunningTimerTakesNewDataAtItsTimeOut()
    {
        Mk68901 chip = new();
        chip.Write(Tbdr, 5);
        chip.Write(Tbcr, 0x01);
        chip.Advance(4);
        chip.Write(Tbdr, 9);
        chip.Read(Tbdr).Should().Be(4);
        chip.Advance(16);
        chip.Read(Tbdr).Should().Be(9);

        chip.Advance(7);
        chip.Read(Tbdr).Should().Be(8);
        chip.Write(Tbcr, 0x00);
        chip.Advance(100);
        chip.Read(Tbdr).Should().Be(8);
        chip.Write(Tbcr, 0x01);
        chip.Advance(3);
        chip.Read(Tbdr).Should().Be(8);
        chip.Advance(1);
        chip.Read(Tbdr).Should().Be(7);
    }

    /// <summary>
    ///  Running many clocks at once leaves the timers as running them one by one does.
    /// </summary>
    [TestMethod]
    public void ManyClocksAtOnceMatchOneByOne()
    {
        Random random = new(68901);
        Mk68901 fast = Listening();
        Mk68901 slow = Listening();
        for (int step = 0; step < 500; step++)
        {
            int register = random.Next(Tacr, Tddr + 1);
            byte value = register <= Tcdcr ? (byte)random.Next(256) : (byte)random.Next(6);
            fast.Write(register, value);
            slow.Write(register, value);

            int clocks = random.Next(3000);
            fast.Advance(clocks);
            for (int clock = 0; clock < clocks; clock++) { slow.Advance(1); }

            for (int check = Gpip; check <= Udr; check++)
            {
                fast.Peek(check).Should().Be(slow.Peek(check), $"step {step}, register ${check:X2}");
            }

            fast.TimerAOutput.Should().Be(slow.TimerAOutput);
            fast.TimerBOutput.Should().Be(slow.TimerBOutput);
            fast.TimerCOutput.Should().Be(slow.TimerCOutput);
            fast.TimerDOutput.Should().Be(slow.TimerDOutput);
            fast.ClocksToNextEvent.Should().Be(slow.ClocksToNextEvent);
            ClearPending(fast);
            ClearPending(slow);
        }
    }

    /// <summary>
    ///  Event count mode counts the input's active edges, which line 3's edge bit names for timer B, and time doesn't
    ///  count; the output reset bit forces the output low and reads 0.
    /// </summary>
    [TestMethod]
    public void EventCountCountsActiveEdges()
    {
        Mk68901 chip = Listening();
        chip.TimerBInput = true;
        chip.Write(Tbdr, 2);
        chip.Write(Tbcr, 0x08);
        chip.Advance(10_000);
        chip.TimerBInput = false;
        chip.Read(Tbdr).Should().Be(1);
        chip.TimerBInput = true;
        chip.Read(Tbdr).Should().Be(1);
        chip.InterruptRequest.Should().BeFalse();
        chip.TimerBInput = false;
        chip.Read(Tbdr).Should().Be(2);
        chip.TimerBOutput.Should().BeTrue();
        Acknowledge(chip).Should().Be(0x48);

        chip.Write(Tbcr, 0x18);
        chip.TimerBOutput.Should().BeFalse();
        chip.Read(Tbcr).Should().Be(0x08);

        chip.TimerBInput = true;
        chip.Write(Aer, 0x08);
        chip.Read(Tbdr).Should().Be(1, "altering the edge bit can count");
        chip.TimerBInput = false;
        chip.Read(Tbdr).Should().Be(1);
        chip.TimerBInput = true;
        chip.Read(Tbdr).Should().Be(2);
    }

    /// <summary>
    ///  In event count mode line 4's channel still follows line 4, not timer A's input.
    /// </summary>
    [TestMethod]
    public void EventCountLeavesTheLinesChannelAlone()
    {
        Mk68901 chip = Listening();
        chip.Write(Tadr, 10);
        chip.Write(Tacr, 0x08);
        chip.TimerAInput = true;
        chip.TimerAInput = false;
        chip.InterruptRequest.Should().BeFalse();
        Pulse(chip, 0x10);
        Acknowledge(chip).Should().Be(0x46);
    }

    /// <summary>
    ///  Pulse width mode runs the timer while its input is active, and the end of the pulse, the edge opposite to the
    ///  edge bit's, interrupts on the line's channel, which no longer hears the line.
    /// </summary>
    [TestMethod]
    public void PulseWidthRunsWhileTheInputIsActive()
    {
        Mk68901 chip = Listening();
        chip.Write(Aer, 0x10);
        chip.Write(Tadr, 200);
        chip.Write(Tacr, 0x09);
        ClearPending(chip);
        chip.Advance(1000);
        chip.Read(Tadr).Should().Be(200);

        chip.TimerAInput = true;
        chip.InterruptRequest.Should().BeFalse();
        chip.Advance(40);
        chip.TimerAInput = false;
        chip.Advance(1000);
        chip.Read(Tadr).Should().Be(190);
        Acknowledge(chip).Should().Be(0x46);

        Pulse(chip, 0x10);
        chip.InterruptRequest.Should().BeFalse();

        // Between pulses the timer is stopped: it takes new data at once, and has lost its part of a count.
        chip.Write(Tadr, 100);
        chip.Read(Tadr).Should().Be(100);
        chip.TimerAInput = true;
        chip.Advance(43);
        chip.TimerAInput = false;
        chip.Read(Tadr).Should().Be(90);
        chip.TimerAInput = true;
        chip.Advance(3);
        chip.Read(Tadr).Should().Be(90);
        chip.Advance(1);
        chip.Read(Tadr).Should().Be(89);
        chip.Write(Tadr, 50);
        chip.Read(Tadr).Should().Be(89, "a running timer waits for its time-out");
    }

    /// <summary>
    ///  A character leaves the transmit buffer at the next serial clock, which interrupts, and the line a character's
    ///  time later: with timer D at a prescale of 4 and a count of 2, ÷16 and 8 bits with one stop bit, that is 10
    ///  bits of 16 clocks of two time-outs of 8 timer clocks, 9600 bits a second from 2.4576 MHz.
    /// </summary>
    [TestMethod]
    public void ACharacterTakesItsTime()
    {
        Mk68901 chip = Serial(out List<byte> sent);
        chip.CyclesPerCharacter.Should().Be(2560);
        (2_457_600 / (2560 / 10)).Should().Be(9600);

        // The mark ahead of the first character takes a bit.
        chip.Write(Tsr, 0x01);
        chip.Write(Udr, 0x41);
        chip.Read(Tsr).Should().Be(0x01);
        chip.Advance(chip.ClocksToNextEvent);
        chip.Read(Tsr).Should().Be(0x81);
        Acknowledge(chip).Should().Be(0x4A);

        chip.Write(Udr, 0x42);
        chip.ClocksToNextEvent.Should().Be(2560);
        chip.Advance(2559);
        sent.Should().BeEmpty();
        chip.Advance(1);
        sent.Should().Equal([0x41]);
        Acknowledge(chip).Should().Be(0x4A, "the second character follows at once");

        chip.Advance(2560);
        sent.Should().Equal([0x41, 0x42]);
        Acknowledge(chip).Should().Be(0x49, "nothing follows: an underrun");
        chip.Read(Tsr).Should().Be(0xC1);
        chip.Read(Tsr).Should().Be(0x81, "reading clears the underrun");
        chip.Advance(100_000);
        chip.InterruptRequest.Should().BeFalse("one underrun for each load");
        chip.ClocksToNextEvent.Should().Be(long.MaxValue, "all is idle but timer D, whose channel is off");
    }

    /// <summary>
    ///  An unused baud clock still has the right phase once observed or enabled as an interrupt source.
    /// </summary>
    [TestMethod]
    public void IdleBaudClockKeepsItsPhase()
    {
        Mk68901 chip = new();
        chip.Write(Tddr, 3);
        chip.Write(Tcdcr, 1);
        chip.Advance(1000);
        chip.TimerDOutput.Should().BeTrue();
        chip.Advance(19);
        chip.Write(Ierb, 0x10);
        chip.Write(Imrb, 0x10);
        chip.TimerDOutput.Should().BeFalse();
        chip.ClocksToNextEvent.Should().Be(1);
        chip.InterruptRequest.Should().BeFalse();
        chip.Advance(1);
        chip.TimerDOutput.Should().BeTrue();
        chip.InterruptRequest.Should().BeTrue();
    }

    /// <summary>
    ///  A character still in the buffer at a reset is sent once the transmitter is set up again, and then underruns.
    /// </summary>
    [TestMethod]
    public void ACharacterKeptThroughAResetUnderruns()
    {
        Mk68901 chip = Serial(out List<byte> sent);
        chip.Write(Udr, 0x41);
        chip.Reset();
        chip.Read(Tsr).Should().Be(0);
        chip.Write(Ucr, 0x88);
        chip.Write(Tcdcr, 0x01);
        chip.Write(Tsr, 0x01);
        chip.Advance(10_000);
        sent.Should().Equal([0x41]);
        chip.Read(Tsr).Should().Be(0xC1);
        chip.Advance(10_000);
        chip.Read(Tsr).Should().Be(0x81, "one underrun for each load");
    }

    /// <summary>
    ///  The control register sets the word, parity and stop bits, and so a character's time, and masks what is sent
    ///  and received.
    /// </summary>
    /// <param name="control">The control register.</param>
    /// <param name="halfBits">The character's length in half bits.</param>
    /// <param name="mask">The word's bits.</param>
    [TestMethod]
    [DataRow(0x88, 20, 0xFF)]
    [DataRow(0x90, 21, 0xFF)]
    [DataRow(0x98, 22, 0xFF)]
    [DataRow(0x8E, 22, 0xFF)]
    [DataRow(0xA8, 18, 0x7F)]
    [DataRow(0xC8, 16, 0x3F)]
    [DataRow(0xE8, 14, 0x1F)]
    public void TheFormatSetsTheCharactersTime(int control, int halfBits, int mask)
    {
        Mk68901 chip = Serial(out List<byte> sent);
        chip.Write(Ucr, (byte)(control | 1));
        chip.Read(Ucr).Should().Be((byte)control);
        chip.CyclesPerCharacter.Should().Be(halfBits * 128);

        chip.Write(Tsr, 0x01);
        chip.Write(Udr, 0xFF);
        chip.Advance(10_000);
        sent.Should().Equal([(byte)mask]);
        chip.Write(Rsr, 0x01);
        chip.Receive(0xFF);
        chip.Read(Udr).Should().Be((byte)mask);
    }

    /// <summary>
    ///  A transmitter turned off finishes its character, keeps the one in its buffer, and reports the end; auto
    ///  turnaround then turns the receiver on.
    /// </summary>
    [TestMethod]
    public void TurningTheTransmitterOffEndsTheTransmission()
    {
        Mk68901 chip = Serial(out List<byte> sent);
        chip.Write(Tsr, 0x01);
        chip.Write(Udr, 0x31);
        chip.Advance(chip.ClocksToNextEvent);
        chip.Write(Udr, 0x32);
        chip.Write(Tsr, 0x20);
        ClearPending(chip);
        chip.Read(Tsr).Should().Be(0x20);
        chip.Read(Rsr).Should().Be(0);
        chip.Advance(10_000);
        sent.Should().Equal([0x31]);
        chip.Read(Tsr).Should().Be(0x30, "END, and the buffer still full");
        chip.Read(Rsr).Should().Be(0x01);
        Acknowledge(chip).Should().Be(0x49);

        chip.Write(Tsr, 0x01);
        chip.Read(Tsr).Should().Be(0x01);
        chip.Advance(10_000);
        sent.Should().Equal([0x31, 0x32]);
    }

    /// <summary>
    ///  A break waits for the character being sent, interrupts at each character's time, holds the buffer, and on
    ///  its end lets the buffer go, or underruns with none.
    /// </summary>
    [TestMethod]
    public void ABreakHoldsTheBuffer()
    {
        Mk68901 chip = Serial(out List<byte> sent);
        chip.Write(Tsr, 0x09);
        chip.Read(Tsr).Should().Be(0x81, "a break needs the transmitter on already");
        chip.Advance(1000);
        chip.Write(Tsr, 0x09);
        chip.Advance(16);
        chip.IsSendingBreak.Should().BeTrue();
        chip.Write(Udr, 0x55);
        ClearPending(chip);
        chip.Advance(2560);
        Acknowledge(chip).Should().Be(0x49);
        chip.Advance(2560);
        Acknowledge(chip).Should().Be(0x49);
        sent.Should().BeEmpty();
        chip.Read(Tsr).Should().Be(0x09);

        chip.Write(Tsr, 0x01);
        chip.IsSendingBreak.Should().BeFalse();
        chip.Advance(3000);
        sent.Should().Equal([0x55]);

        chip.Read(Tsr);
        chip.Write(Tsr, 0x09);
        chip.Advance(16);
        chip.Write(Tsr, 0x01);
        chip.Read(Tsr).Should().Be(0xC1, "the buffer is empty at the break's end");
    }

    /// <summary>
    ///  A transmitter turned off in a break and on again before the character's boundary ends the break there.
    /// </summary>
    [TestMethod]
    public void TurningTheTransmitterOffAndOnEndsABreak()
    {
        Mk68901 chip = Serial(out List<byte> sent);
        chip.Write(Tsr, 0x01);
        chip.Advance(1000);
        chip.Write(Tsr, 0x09);
        chip.Advance(16);
        chip.Write(Udr, 0x55);
        chip.Write(Tsr, 0x00);
        chip.Write(Tsr, 0x01);
        chip.IsSendingBreak.Should().BeTrue();
        chip.Advance(2560);
        chip.IsSendingBreak.Should().BeFalse();
        chip.Advance(2560);
        sent.Should().Equal([0x55]);
    }

    /// <summary>
    ///  Leaving loopback, or a reset, in a looped break gives the receiver its line back.
    /// </summary>
    /// <param name="reset">Whether to reset rather than write the status.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void LeavingLoopbackEndsALoopedBreak(bool reset)
    {
        Mk68901 chip = Serial(out _);
        chip.Write(Rsr, 0x01);
        chip.Write(Tsr, 0x07);
        chip.Advance(1000);
        chip.Write(Tsr, 0x0F);
        chip.Advance(16);
        chip.Read(Rsr).Should().Be(0x09);
        if (reset)
        {
            chip.Reset();
            chip.Write(Tcdcr, 0x01);
            chip.Write(Ucr, 0x88);
            chip.Write(Tsr, 0x01);
            chip.Write(Rsr, 0x01);
        }
        else
        {
            chip.Write(Tsr, 0x01);
        }

        chip.Read(Rsr).Should().Be(0x01);
        chip.ReceiveBreak(active: true);
        chip.Read(Rsr).Should().Be(0x09);
    }

    /// <summary>
    ///  A received character fills the buffer and interrupts; reading it empties the buffer. The receiver takes
    ///  nothing while it is off or its clock is stopped.
    /// </summary>
    [TestMethod]
    public void AReceivedCharacterFillsTheBuffer()
    {
        Mk68901 chip = Serial(out _);
        chip.CanReceive.Should().BeFalse();
        chip.Receive(0x20);
        chip.InterruptRequest.Should().BeFalse();

        chip.Write(Rsr, 0x01);
        chip.CanReceive.Should().BeTrue();
        chip.Receive(0x21);
        chip.CanReceive.Should().BeFalse();
        Acknowledge(chip).Should().Be(0x4C);
        chip.Read(Rsr).Should().Be(0x81);
        chip.Read(Udr).Should().Be(0x21);
        chip.Read(Rsr).Should().Be(0x01);

        chip.Write(Tcdcr, 0x00);
        chip.CanReceive.Should().BeFalse();
        chip.CyclesPerCharacter.Should().Be(0);
    }

    /// <summary>
    ///  A character that comes while the buffer is full is lost; the overrun flag and its interrupt wait for the
    ///  buffer to be read, and nothing more is received until the status is.
    /// </summary>
    [TestMethod]
    public void AnOverrunShowsOnceTheBufferIsRead()
    {
        Mk68901 chip = Serial(out _);
        chip.Write(Rsr, 0x01);
        chip.Receive(0x31);
        Acknowledge(chip);
        chip.Receive(0x32);
        chip.Read(Rsr).Should().Be(0x81);
        chip.InterruptRequest.Should().BeFalse();
        chip.Read(Udr).Should().Be(0x31);
        Acknowledge(chip).Should().Be(0x4B);
        chip.Receive(0x33);
        chip.InterruptRequest.Should().BeFalse();
        chip.Read(Rsr).Should().Be(0x41);
        chip.Read(Rsr).Should().Be(0x01);
        chip.Receive(0x34);
        chip.Read(Udr).Should().Be(0x34);
    }

    /// <summary>
    ///  With the error channel disabled an error takes the full channel.
    /// </summary>
    [TestMethod]
    public void AnErrorTakesTheFullChannelWhenItsOwnIsOff()
    {
        Mk68901 chip = Serial(out _);
        chip.Write(Iera, 0x10);
        chip.Write(Rsr, 0x01);
        chip.ReceiveBreak(active: true);
        Acknowledge(chip).Should().Be(0x4C);
    }

    /// <summary>
    ///  A break's flag stays until the break has ended and the status has been read, and interrupts at both ends; it
    ///  waits for a full buffer to be read.
    /// </summary>
    [TestMethod]
    public void ABreakInterruptsAtBothEnds()
    {
        Mk68901 chip = Serial(out _);
        chip.Write(Rsr, 0x01);
        chip.ReceiveBreak(active: true);
        Acknowledge(chip).Should().Be(0x4B);
        chip.Read(Rsr).Should().Be(0x09);
        chip.Read(Rsr).Should().Be(0x09);
        chip.ReceiveBreak(active: false);
        Acknowledge(chip).Should().Be(0x4B);
        chip.Read(Rsr).Should().Be(0x01);

        chip.ReceiveBreak(active: true);
        Acknowledge(chip);
        chip.ReceiveBreak(active: false);
        chip.InterruptRequest.Should().BeFalse("the start hasn't been read");
        chip.Read(Rsr).Should().Be(0x09);
        Acknowledge(chip).Should().Be(0x4B);
        chip.Read(Rsr).Should().Be(0x01);

        chip.Receive(0x41);
        Acknowledge(chip);
        chip.ReceiveBreak(active: true);
        chip.Read(Rsr).Should().Be(0x81);
        chip.Read(Udr);
        chip.Read(Rsr).Should().Be(0x09);
    }

    /// <summary>
    ///  High and low together loop the transmitter back to the receiver, whose line outside is then unheard.
    /// </summary>
    [TestMethod]
    public void LoopbackReceivesWhatIsSent()
    {
        Mk68901 chip = Serial(out List<byte> sent);
        chip.Write(Rsr, 0x01);
        chip.Write(Tsr, 0x07);
        chip.Receive(0x11);
        chip.Read(Rsr).Should().Be(0x01);
        chip.Write(Udr, 0x5A);
        chip.Advance(5000);
        chip.Read(Udr).Should().Be(0x5A);
        sent.Should().BeEmpty();
    }

    /// <summary>
    ///  Peeking at the registers changes nothing, unlike reading them.
    /// </summary>
    [TestMethod]
    public void PeekHasNoEffects()
    {
        Mk68901 chip = Serial(out _);
        chip.Write(Rsr, 0x01);
        chip.Receive(0x31);
        chip.Peek(Udr).Should().Be(0x31);
        chip.Peek(Rsr).Should().Be(0x81);
        chip.Receive(0x32);
        chip.Read(Udr);
        chip.Peek(Rsr).Should().Be(0x41);
        chip.Peek(Rsr).Should().Be(0x41);
        chip.Write(Scr, 0x16);
        chip.Read(Scr).Should().Be(0x16);
        chip.Write(Ucr, 0xA4);
        chip.Write(Scr, 0x96);
        chip.Read(Scr).Should().Be(0x96, "7 bits and their parity bit");
        chip.Write(Ucr, 0xA0);
        chip.Write(Scr, 0x96);
        chip.Read(Scr).Should().Be(0x16);
    }

    // Every channel enabled and unmasked, automatic end of interrupt unless the vector register says otherwise.
    private static Mk68901 Listening(byte vector = 0x40)
    {
        Mk68901 chip = new();
        chip.Write(Vr, vector);
        foreach (int register in (int[])[Iera, Ierb, Imra, Imrb]) { chip.Write(register, 0xFF); }
        return chip;
    }

    // 9600 bits a second from timer D, 8 bits, one stop bit, with the serial channels' interrupts on.
    private static Mk68901 Serial(out List<byte> sent)
    {
        List<byte> characters = [];
        sent = characters;
        Mk68901 chip = new() { Transmitted = characters.Add };
        chip.Write(Vr, 0x40);
        chip.Write(Iera, 0x1E);
        chip.Write(Imra, 0x1E);
        chip.Write(Tddr, 2);
        chip.Write(Tcdcr, 0x01);
        chip.Write(Ucr, 0x88);
        return chip;
    }

    private static byte Acknowledge(Mk68901 chip)
    {
        chip.TryAcknowledge(out byte vector).Should().BeTrue();
        return vector;
    }

    private static void ClearPending(Mk68901 chip)
    {
        chip.Write(Ipra, 0);
        chip.Write(Iprb, 0);
    }

    // Raises and lowers lines, whose falling edge is the active one after a reset.
    private static void Pulse(Mk68901 chip, byte lines)
    {
        chip.Inputs |= lines;
        chip.Inputs &= (byte)~lines;
    }
}
