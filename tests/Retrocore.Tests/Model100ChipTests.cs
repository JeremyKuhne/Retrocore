// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Tests;

/// <summary>
///  The Model 100's chips, as their data sheets describe them: the 8155's ports and timer, the HD44102's addressing
///  and reads, the uPD1990AC's shift register, commands and TP, and the IM6402's format and timing.
/// </summary>
[TestClass]
public sealed class Model100ChipTests
{
    /// <summary>
    ///  A continuous square wave of count 6 is high for 3 counts and low for 3, latching TC at each terminal count
    ///  until a status read clears it.
    /// </summary>
    [TestMethod]
    public void TimerMakesASquareWave()
    {
        Pio8155 pio = new();
        pio.Write(4, 6);
        pio.Write(5, 0x40);
        pio.Write(0, 0xC0);
        pio.TimerRunning.Should().BeTrue();

        List<bool> levels = [];
        for (int count = 0; count < 12; count++)
        {
            pio.Tick();
            levels.Add(pio.TimerOutput);
        }

        levels.Should().Equal(true, true, false, false, false, true, true, true, false, false, false, true);
        pio.Peek(0).Should().Be(0x40);
        pio.Read(0).Should().Be(0x40);
        pio.Read(0).Should().Be(0);
    }

    /// <summary>
    ///  A stopped timer's count registers read back the count and mode written, and a running one's the mode it runs.
    /// </summary>
    [TestMethod]
    public void StoppedTimerReadsWhatWasWritten()
    {
        Pio8155 pio = new();
        pio.Write(4, 6);
        pio.Write(5, 0x40);
        pio.Peek(4).Should().Be(6);
        pio.Peek(5).Should().Be(0x40);
        pio.Write(0, 0xC0);
        pio.Write(5, 0x80);
        pio.Peek(5).Should().Be(0x40, "the running timer keeps its mode until the next start");
    }

    /// <summary>
    ///  A start command while a single square wave runs takes the new count and mode at its terminal count, rather
    ///  than stopping there.
    /// </summary>
    [TestMethod]
    public void StartWhileRunningReloadsAtTerminalCount()
    {
        Pio8155 pio = new();
        pio.Write(4, 4);
        pio.Write(5, 0x00);
        pio.Write(0, 0xC0);
        pio.Tick();
        pio.Write(4, 6);
        pio.Write(5, 0x40);
        pio.Write(0, 0xC0);
        for (int count = 0; count < 3; count++) { pio.Tick(); }
        pio.TimerRunning.Should().BeTrue("the start took effect at terminal count");
        pio.Peek(4).Should().Be(6);
        pio.Peek(5).Should().Be(0x40);
        for (int count = 0; count < 12; count++) { pio.Tick(); }
        pio.TimerRunning.Should().BeTrue("the new mode is continuous");

        // A square wave that is low at terminal count reloads into a pulse mode high, and a pending stop after
        // terminal count gives way to the start.
        Pio8155 pulse = new();
        pulse.Write(4, 4);
        pulse.Write(5, 0x00);
        pulse.Write(0, 0xC0);
        pulse.Tick();
        pulse.Tick();
        pulse.TimerOutput.Should().BeFalse();
        pulse.Write(0, 0x80);
        pulse.Write(4, 5);
        pulse.Write(5, 0xC0);
        pulse.Write(0, 0xC0);
        pulse.Tick();
        pulse.Tick();
        pulse.TimerRunning.Should().BeTrue();
        pulse.TimerOutput.Should().BeTrue("a pulse mode holds TIMER OUT high until terminal count");
        pulse.Peek(5).Should().Be(0xC0);

        // Continuous pulses reloading at terminal count keep that count's pulse low, then go high.
        Pio8155 pulses = new();
        pulses.Write(4, 3);
        pulses.Write(5, 0xC0);
        pulses.Write(0, 0xC0);
        pulses.Write(4, 4);
        pulses.Write(0, 0xC0);
        pulses.Tick();
        pulses.Tick();
        pulses.TimerOutput.Should().BeTrue();
        pulses.Tick();
        pulses.TimerOutput.Should().BeFalse("the terminal count's pulse");
        pulses.Peek(4).Should().Be(4, "the new count is loaded");
        pulses.Tick();
        pulses.TimerOutput.Should().BeTrue();
    }

    /// <summary>
    ///  An odd count's square wave is high one count longer than it is low.
    /// </summary>
    [TestMethod]
    public void OddCountIsHighLonger()
    {
        Pio8155 pio = new();
        pio.Write(4, 5);
        pio.Write(5, 0x40);
        pio.Write(0, 0xC0);
        List<bool> levels = [];
        for (int count = 0; count < 5; count++)
        {
            pio.Tick();
            levels.Add(pio.TimerOutput);
        }

        levels.Should().Equal(true, true, false, false, true);
    }

    /// <summary>
    ///  A single square wave stops at its terminal count, and the stop command stops a continuous one at once.
    /// </summary>
    [TestMethod]
    public void TimerStops()
    {
        Pio8155 pio = new();
        pio.Write(4, 4);
        pio.Write(5, 0x00);
        pio.Write(0, 0xC0);
        for (int count = 0; count < 4; count++) { pio.Tick(); }
        pio.TimerRunning.Should().BeFalse();
        pio.TimerOutput.Should().BeTrue();

        pio.Write(5, 0x40);
        pio.Write(0, 0xC0);
        pio.Tick();
        pio.Tick();
        pio.Tick();
        pio.TimerOutput.Should().BeFalse();
        pio.Write(0, 0x40);
        pio.TimerRunning.Should().BeFalse();
        pio.TimerOutput.Should().BeTrue();
    }

    /// <summary>
    ///  Output ports read back their latches, input ports their pins, and port C its pins in its six bits.
    /// </summary>
    [TestMethod]
    public void PortsReadLatchesOrPins()
    {
        Pio8155 pio = new() { PortAInput = 0x5A, PortCInput = 0x15 };
        List<byte> written = [];
        pio.PortAWritten = written.Add;
        pio.Write(1, 0x81);
        pio.Read(1).Should().Be(0x5A, "port A is an input until the command makes it an output");
        pio.Write(0, 0x03);
        pio.Read(1).Should().Be(0x81);
        pio.Read(3).Should().Be(0xD5);
        written.Should().Equal(0x81);
    }

    /// <summary>
    ///  Setting an address and writing moves along the page, wrapping from 49 to 0; down mode moves the other way.
    /// </summary>
    [TestMethod]
    public void LcdWritesMoveAlongThePage()
    {
        Lcd44102 lcd = new();
        lcd.Write(data: false, (byte)(0x80 | 48));
        lcd.Write(data: true, 0x11);
        lcd.Write(data: true, 0x22);
        lcd.Write(data: true, 0x33);
        lcd[2, 48].Should().Be(0x11);
        lcd[2, 49].Should().Be(0x22);
        lcd[2, 0].Should().Be(0x33);

        lcd.Write(data: false, 0x3A);
        lcd.Write(data: false, (byte)(0x40 | 1));
        lcd.Write(data: true, 0x44);
        lcd.Write(data: true, 0x55);
        lcd[1, 1].Should().Be(0x44);
        lcd[1, 0].Should().Be(0x55);
        lcd.Column.Should().Be(49);
    }

    /// <summary>
    ///  The first read after setting an address is a dummy; each read then gives the byte at the address before it.
    /// </summary>
    [TestMethod]
    public void LcdReadsNeedADummy()
    {
        Lcd44102 lcd = new();
        lcd.Write(data: false, 10);
        lcd.Write(data: true, 0xA1);
        lcd.Write(data: true, 0xB2);
        lcd.Write(data: false, 10);
        _ = lcd.Read(data: true);
        lcd.Read(data: true).Should().Be(0xA1);
        lcd.Read(data: true).Should().Be(0xB2);
    }

    /// <summary>
    ///  The display shows nothing until it is turned on; the status shows it off and counting up from reset; the
    ///  start page scrolls the rows.
    /// </summary>
    [TestMethod]
    public void LcdStatusAndStartPage()
    {
        Lcd44102 lcd = new();
        lcd.Read(data: false).Should().Be(0x60);
        lcd.Write(data: false, 0);
        lcd.Write(data: true, 0x01);
        lcd.Dot(0, 0).Should().BeFalse();
        lcd.Write(data: false, 0x39);
        lcd.Read(data: false).Should().Be(0x40);
        lcd.Dot(0, 0).Should().BeTrue("bit 0 is the top dot of the page");
        lcd.Write(data: false, 0x7E);
        lcd.StartPage.Should().Be(1);
        lcd.Dot(24, 0).Should().BeTrue("page 0 is shown below pages 1 to 3");
        lcd.Dot(0, 0).Should().BeFalse();
    }

    /// <summary>
    ///  A time read loads the shift register, and shifting reads the time out from bit 0: BCD seconds, minutes,
    ///  hours and day, then the day of the week and the month.
    /// </summary>
    [TestMethod]
    public void ClockReadsOutItsTime()
    {
        Rtc1990 clock = new(4096);
        clock.SetTime(new DateTime(2026, 11, 26, 9, 30, 45));
        Command(clock, 3);
        Command(clock, 1);
        ulong value = 0;
        for (int bit = 0; bit < 40; bit++)
        {
            if (clock.DataOut) { value |= 1UL << bit; }
            clock.SetInputs(1, clock: true, dataIn: false);
            clock.SetInputs(1, clock: false, dataIn: false);
        }

        value.Should().Be(0xB4_26_09_30_45UL, "Thursday is 4 and November is $B");
    }

    /// <summary>
    ///  A TP command leaves the register mode as it was: after a time read and register shift, setting TP to 256 Hz
    ///  still shifts the time out.
    /// </summary>
    [TestMethod]
    public void TimingPulseCommandKeepsTheRegisterMode()
    {
        Rtc1990 clock = new(4096);
        clock.SetTime(new DateTime(2026, 11, 26, 9, 30, 45));
        Command(clock, 3);
        Command(clock, 1);
        Command(clock, 5);
        clock.TimingPulseHertz.Should().Be(256);
        int seconds = 0;
        for (int bit = 0; bit < 8; bit++)
        {
            if (clock.DataOut) { seconds |= 1 << bit; }
            clock.SetInputs(5, clock: true, dataIn: false);
            clock.SetInputs(5, clock: false, dataIn: false);
        }

        seconds.Should().Be(0x45);
    }

    /// <summary>
    ///  Shifting a time in and a time-set command set the counters, which then count on with the clock.
    /// </summary>
    [TestMethod]
    public void ClockSetsAndKeepsTime()
    {
        Rtc1990 clock = new(4096);
        Command(clock, 1);
        ulong value = 0xC2_31_23_59_58UL;
        for (int bit = 0; bit < 40; bit++)
        {
            bool dataIn = ((value >> bit) & 1) != 0;
            clock.SetInputs(1, clock: false, dataIn);
            clock.SetInputs(1, clock: true, dataIn);
        }

        Command(clock, 2);
        clock.Time(2026).Should().Be(new DateTime(2026, 12, 31, 23, 59, 58));
        clock.Weekday.Should().Be(2);
        for (int tick = 0; tick < 2 * 4096; tick++) { clock.Tick(); }
        clock.Time(2026).Should().Be(new DateTime(2026, 1, 1, 0, 0, 0), "the year is not the chip's");
        clock.Weekday.Should().Be(3);
    }

    /// <summary>
    ///  TP runs at 64 Hz from power-on, and the TP commands set it to 256 and 2048 Hz.
    /// </summary>
    [TestMethod]
    public void ClockTimingPulse()
    {
        Rtc1990 clock = new(Machines.Trs80Model100.Trs80Model100Timing.ClockHertz);
        clock.TimingPulseHertz.Should().Be(64);
        Command(clock, 5);
        clock.TimingPulseHertz.Should().Be(256);
        int rises = 0;
        bool last = clock.TimingPulse;
        for (int tick = 0; tick < Machines.Trs80Model100.Trs80Model100Timing.ClockHertz; tick++)
        {
            clock.Tick();
            if (clock.TimingPulse && !last) { rises++; }
            last = clock.TimingPulse;
        }

        rises.Should().Be(256);
        Command(clock, 6);
        clock.TimingPulseHertz.Should().Be(2048);
    }

    private static void Command(Rtc1990 clock, int command)
    {
        clock.SetInputs(command, clock: false, dataIn: false);
        clock.SetStrobe(strobe: true);
        clock.SetStrobe(strobe: false);
    }

    /// <summary>
    ///  The IM6402's control register picks the length, parity and stop bits, and so a character's 16x clocks: 8N1 is
    ///  10 bits, 7E2 11, and 5N2 7½ (a stop bit and a half).
    /// </summary>
    [TestMethod]
    public void UartFormatSetsTheCharacterLength()
    {
        Uart6402 uart = new();
        uart.WriteControl(0x1C);
        (uart.WordLength, uart.ParityEnabled, uart.ClocksPerCharacter).Should().Be((8, false, 160));
        uart.WriteControl(0x13);
        (uart.WordLength, uart.ParityEnabled, uart.ClocksPerCharacter).Should().Be((7, true, 176));
        uart.WriteControl(0x05);
        (uart.WordLength, uart.ParityEnabled, uart.ClocksPerCharacter).Should().Be((5, false, 120));
    }

    /// <summary>
    ///  A character written moves to the shift register at the next clock, emptying the buffer, and leaves as its
    ///  last bit does, masked to the word length; one written meanwhile waits in the buffer.
    /// </summary>
    [TestMethod]
    public void UartSendsAtItsClock()
    {
        Uart6402 uart = new();
        uart.WriteControl(0x14);
        List<byte> sent = [];
        uart.Transmitted = sent.Add;
        (uart.Status & Uart6402.TransmitBufferEmpty).Should().NotBe(0);

        uart.WriteData(0xC1);
        (uart.Status & Uart6402.TransmitBufferEmpty).Should().Be(0);
        uart.Clock();
        (uart.Status & (Uart6402.TransmitBufferEmpty | Uart6402.TransmitterEmpty)).Should().Be(Uart6402.TransmitBufferEmpty);
        uart.WriteData(0x42);
        for (int clock = 1; clock < 144; clock++) { uart.Clock(); }
        sent.Should().BeEmpty();
        uart.Clock();
        sent.Should().Equal(0x41);
        (uart.Status & Uart6402.TransmitBufferEmpty).Should().NotBe(0, "the second character went straight on");
        for (int clock = 0; clock < 144; clock++) { uart.Clock(); }
        sent.Should().Equal(0x41, 0x42);
        (uart.Status & Uart6402.TransmitterEmpty).Should().NotBe(0);
    }

    /// <summary>
    ///  A received character sets DR until it is read; one that arrives before then overwrites it and sets OE, which
    ///  the read leaves and the next character in time clears.
    /// </summary>
    [TestMethod]
    public void UartOverrunsWhenNotRead()
    {
        Uart6402 uart = new();
        uart.WriteControl(0x1C);
        uart.Receive(0x31);
        uart.HasData.Should().BeTrue();
        uart.Receive(0x32);
        (uart.Status & Uart6402.OverrunError).Should().NotBe(0);
        uart.ReadData().Should().Be(0x32);
        uart.HasData.Should().BeFalse();
        (uart.Status & Uart6402.OverrunError).Should().NotBe(0, "the read clears DR alone");
        uart.Receive(0x33);
        (uart.Status & Uart6402.OverrunError).Should().Be(0);
        uart.ReadData().Should().Be(0x33);
    }

    /// <summary>
    ///  Framing and parity errors follow the received frame: <see cref="Uart6402.ReadData"/> clears DR alone while
    ///  leaving FE and PE latched, PI high inhibits PE, a break sets FE (and PE under odd parity), the next clean
    ///  character or <see cref="Uart6402.Reset"/> clears them, and snapshots preserve them.
    /// </summary>
    [TestMethod]
    public void UartTracksFramingParityBreakAndSnapshots()
    {
        Uart6402 uart = new();

        // 5-bit, 6-bit, and 8-bit word lengths mask high bits before computing parity.
        uart.WriteControl(0x02); // 5E1
        uart.WordLength.Should().Be(5);
        uart.ParityBit(0xE3).Should().BeFalse("0xE3 & 0x1F = 0x03 (two 1-bits)");
        uart.WriteControl(0x0A); // 6E1
        uart.WordLength.Should().Be(6);
        uart.ParityBit(0xE3).Should().BeTrue("0xE3 & 0x3F = 0x23 (three 1-bits)");
        uart.WriteControl(0x1A); // 8E1
        uart.WordLength.Should().Be(8);
        uart.ParityBit(0x80).Should().BeTrue("bit 7 is included in 8-bit mode");

        // 7E1: CLS=7 (0x10), PI=0 (parity enabled), EPE=1 (0x02, even parity), SBS=0 (1 stop bit).
        uart.WriteControl(0x12);
        (uart.WordLength, uart.ParityEnabled, uart.EvenParity).Should().Be((7, true, true));
        uart.ParityBit(0x41).Should().BeFalse("0x41 has two 1-bits, already even");
        uart.ParityBit(0x43).Should().BeTrue("0x43 has three 1-bits, so even parity needs 1");
        uart.ParityBit(0xC1).Should().BeFalse("bit 7 is masked off in 7-bit mode");

        // Receive a frame with both framing and parity errors.
        uart.Receive(0xC1, framingError: true, parityError: true);
        (uart.Status & (Uart6402.DataReady | Uart6402.FramingError | Uart6402.ParityError))
            .Should().Be(Uart6402.DataReady | Uart6402.FramingError | Uart6402.ParityError);

        // Overrunning an unread character with a break latches OE and FE together while clearing PE under 7E1.
        byte allFlags = Uart6402.DataReady | Uart6402.OverrunError | Uart6402.FramingError | Uart6402.ParityError;
        uart.ReceiveBreak();
        (uart.Status & allFlags).Should().Be(Uart6402.DataReady | Uart6402.OverrunError | Uart6402.FramingError);
        _ = uart.ReadData();

        // Re-latch 0x41 with FE and PE for the snapshot and DRR checks below.
        uart.Receive(0xC1, framingError: true, parityError: true);
        (uart.Status & allFlags).Should().Be(Uart6402.DataReady | Uart6402.FramingError | Uart6402.ParityError);

        // Snapshot captures and restores FE and PE alongside the receive buffer.
        Uart6402.Snapshot captured = uart.CaptureState();

        // Reading data pulses DRR (clears DR alone; FE and PE stay).
        uart.ReadData().Should().Be(0x41);
        (uart.Status & (Uart6402.DataReady | Uart6402.FramingError | Uart6402.ParityError))
            .Should().Be(Uart6402.FramingError | Uart6402.ParityError);

        // Raising PI (0x04) inhibits PE immediately while leaving FE intact.
        uart.WriteControl(0x16);
        uart.ParityEnabled.Should().BeFalse();
        (uart.Status & (Uart6402.FramingError | Uart6402.ParityError)).Should().Be(Uart6402.FramingError);

        // Receiving a frame with parityError=true while PI is high does not latch PE.
        uart.Receive(0x42, framingError: false, parityError: true);
        uart.WriteControl(0x12);
        (uart.Status & (Uart6402.FramingError | Uart6402.ParityError)).Should().Be(0);
        uart.ReadData().Should().Be(0x42);

        // Break under even parity (7E1): all-zero bits have even parity (0 ones), so FE=1, PE=0, data=0x00.
        uart.ReceiveBreak();
        uart.ReceiveData.Should().Be(0x00);
        (uart.Status & (Uart6402.FramingError | Uart6402.ParityError)).Should().Be(Uart6402.FramingError);
        uart.ReadData().Should().Be(0x00);

        // Break under odd parity (7O1, control 0x10): all-zero bits violate odd parity, so FE=1 and PE=1.
        uart.WriteControl(0x10);
        uart.EvenParity.Should().BeFalse();
        uart.ParityBit(0x00).Should().BeTrue();
        uart.ParityBit(0x01).Should().BeFalse();
        uart.ReceiveBreak();
        (uart.Status & (Uart6402.FramingError | Uart6402.ParityError))
            .Should().Be(Uart6402.FramingError | Uart6402.ParityError);

        // A clean whole-character Receive clears FE and PE.
        _ = uart.ReadData();
        uart.Receive(0x55);
        (uart.Status & (Uart6402.OverrunError | Uart6402.FramingError | Uart6402.ParityError)).Should().Be(0);

        // Restoring the snapshot brings back DR, FE, PE, Control, and ReceiveData; Reset clears DR/OE/FE/PE.
        Uart6402 restored = new();
        restored.RestoreState(captured);
        restored.Control.Should().Be(0x12);
        restored.ReceiveData.Should().Be(0x41);
        (restored.Status & (Uart6402.DataReady | Uart6402.FramingError | Uart6402.ParityError))
            .Should().Be(Uart6402.DataReady | Uart6402.FramingError | Uart6402.ParityError);

        restored.Reset();
        restored.Control.Should().Be(0x12);
        (restored.Status & (Uart6402.DataReady | Uart6402.OverrunError | Uart6402.FramingError | Uart6402.ParityError))
            .Should().Be(0);

        Action restoreDefault = () => restored.RestoreState(snapshot: default);
        restoreDefault.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  When the TPDD drive is disconnected or the line is closed, <see cref="Trs80Model100Serial.Tick"/> clears both
    ///  queued drive bytes and <see cref="Trs80Model100Serial.DriveWait"/> once, then runs idle ticks with zero
    ///  allocations.
    /// </summary>
    [TestMethod]
    public void IdleSerialTickClearsPendingDriveQueueAndWaitOnce()
    {
        Pio8155 pio = new();
        Trs80Model100Serial serial = new(pio)
        {
            FromDriveQueue = [0x41, 0x42],
            DriveWait = 25
        };

        serial.Tick(poweredOff: false);
        serial.FromDriveQueue.Should().BeEmpty();
        serial.DriveWait.Should().Be(0);

        // Even when the queue is already empty, a non-zero DriveWait is cleared on disconnect/idle.
        serial.DriveWait = 12;
        serial.Tick(poweredOff: false);
        serial.DriveWait.Should().Be(0);

        void IdleTicks()
        {
            for (int cycle = 0; cycle < 64; cycle++)
            {
                serial.Tick(poweredOff: false);
            }
        }

        IdleTicks();
        Allocations.During(IdleTicks).Should().Be(0);
    }
}
