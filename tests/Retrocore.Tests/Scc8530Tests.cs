// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Z8530's register access, reset values, local loopback, character timing and interrupts.
/// </summary>
[TestClass]
public class Scc8530Tests
{
    /// <summary>
    ///  After reset RR0 reads transmit buffer empty and underrun, RR1 all sent with residue code 3, WR9 the hardware
    ///  reset command, and WR14 <c>$20</c>, local loopback off; a read of the control port with the pointer at 0 reads
    ///  RR0.
    /// </summary>
    [TestMethod]
    public void ResetValues()
    {
        Scc8530 scc = new();
        scc.ReadControl(channelB: false).Should().Be(0x44);
        scc.ReadControl(channelB: true).Should().Be(0x44);
        scc.WriteControl(channelB: true, 1);
        scc.ReadControl(channelB: true).Should().Be(0x07);
        scc.MasterInterruptControl.Should().Be(0xC0);
        scc.WriteRegister(channelB: false, 4).Should().Be(0x04);
        scc.WriteRegister(channelB: false, 11).Should().Be(0x08);
        scc.WriteRegister(channelB: false, 15).Should().Be(0xF8);
        scc.WriteRegister(channelB: true, 14).Should().Be(0x20);
    }

    /// <summary>
    ///  WR0 points at a register for the next access only; command 1 points high. Each channel has its own pointer
    ///  and registers, but WR2 and WR9 are shared, and RR12, RR13 and RR15 read back WR12, WR13 and WR15.
    /// </summary>
    [TestMethod]
    public void PointerSelectsOneAccess()
    {
        Scc8530 scc = new();
        scc.WriteControl(channelB: false, 0x08 | 0x04);
        scc.WriteControl(channelB: false, 0x12);
        scc.WriteRegister(channelB: false, 12).Should().Be(0x12);
        scc.WriteRegister(channelB: true, 12).Should().Be(0);

        scc.WriteControl(channelB: true, 0x08 | 0x05);
        scc.WriteControl(channelB: true, 0x34);
        scc.WriteControl(channelB: true, 0x08 | 0x05);
        scc.ReadControl(channelB: true).Should().Be(0x34);
        scc.ReadControl(channelB: true).Should().Be(0x44, "the pointer went back to 0");

        scc.WriteControl(channelB: true, 2);
        scc.WriteControl(channelB: true, 0xA5);
        scc.WriteControl(channelB: false, 2);
        scc.ReadControl(channelB: false).Should().Be(0xA5);

        scc.WriteControl(channelB: false, 0x08 | 0x07);
        scc.WriteControl(channelB: false, 0xFF);
        scc.WriteControl(channelB: false, 0x08 | 0x07);
        scc.ReadControl(channelB: false).Should().Be(0xFA, "RR15's bits 0 and 2 read 0");
    }

    /// <summary>
    ///  With local loopback, a character the enabled transmitter sends arrives in the enabled receiver; reading it
    ///  clears receive character available. Without loopback, or with the transmitter off, nothing arrives.
    /// </summary>
    [TestMethod]
    public void LocalLoopback()
    {
        Scc8530 scc = new();
        List<(bool, byte)> sent = [];
        scc.Transmitted = (channelB, value) => sent.Add((channelB, value));

        scc.WriteData(channelB: true, 0x11);
        sent.Should().BeEmpty("the transmitter is off");

        Set(scc, 3, 0xC1);
        Set(scc, 5, 0x68);
        Set(scc, 14, 0x00);
        scc.WriteData(channelB: true, 0x22);
        scc.ReadControl(channelB: true).Should().Be(0x44, "nothing loops back without loopback");

        Set(scc, 14, 0x10);
        scc.WriteData(channelB: true, 0x33);
        scc.ReadControl(channelB: true).Should().Be(0x44 | Scc8530.ReceiveCharacterAvailable);
        scc.ReadData(channelB: true).Should().Be(0x33);
        scc.ReadControl(channelB: true).Should().Be(0x44);
        scc.ReadControl(channelB: false).Should().Be(0x44, "channel A got nothing");

        // WR8 and RR8 are the data port's buffers.
        scc.WriteControl(channelB: true, 0x08 | 0x00);
        scc.WriteControl(channelB: true, 0x44);
        scc.ReadControl(channelB: true).Should().Be(0x44 | Scc8530.ReceiveCharacterAvailable);
        scc.WriteControl(channelB: true, 0x08 | 0x00);
        scc.ReadControl(channelB: true).Should().Be(0x44);
        scc.ReadControl(channelB: true).Should().Be(0x44, "reading RR8 took the character");
        sent.Should().Equal((true, (byte)0x22), (true, (byte)0x33), (true, (byte)0x44));

        static void Set(Scc8530 scc, byte register, byte value)
        {
            scc.WriteControl(channelB: true, register);
            scc.WriteControl(channelB: true, value);
        }
    }

    /// <summary>
    ///  WR9's reset commands: 1 resets channel B, 2 channel A, 3 the chip. A reset disables the receiver and keeps
    ///  WR3's other bits, as the SCC user's manual's reset table gives them.
    /// </summary>
    [TestMethod]
    public void ResetCommands()
    {
        Scc8530 scc = new();
        foreach (bool channelB in (ReadOnlySpan<bool>)[false, true])
        {
            scc.WriteControl(channelB, 5);
            scc.WriteControl(channelB, 0xEA);
            // All but auto enables, which would wait for DCD.
            scc.WriteControl(channelB, 3);
            scc.WriteControl(channelB, 0xDF);
        }

        scc.CanReceive(channelB: true).Should().BeTrue();

        scc.WriteControl(channelB: false, 9);
        scc.WriteControl(channelB: false, 0x40);
        scc.WriteRegister(channelB: true, 5).Should().Be(0);
        scc.WriteRegister(channelB: true, 3).Should().Be(0xDE);
        scc.CanReceive(channelB: true).Should().BeFalse();
        scc.WriteRegister(channelB: false, 5).Should().Be(0xEA);
        scc.CanReceive(channelB: false).Should().BeTrue();

        scc.WriteControl(channelB: true, 9);
        scc.WriteControl(channelB: true, 0x80);
        scc.WriteRegister(channelB: false, 5).Should().Be(0);

        scc.WriteControl(channelB: true, 9);
        scc.WriteControl(channelB: true, 0xC0);
        scc.MasterInterruptControl.Should().Be(0xC0);

        // The command sets the bits it's written with but the unused bit 5, where the reset input clears
        // all but the low two.
        scc.WriteControl(channelB: true, 9);
        scc.WriteControl(channelB: true, 0xFD);
        scc.MasterInterruptControl.Should().Be(0xDD);
        scc.Reset();
        scc.MasterInterruptControl.Should().Be(0xC1);
    }

    /// <summary>
    ///  Set up as the Lisa boot ROM's loopback test sets channel B (16 clocks a bit, odd parity, two stop bits, the
    ///  baud rate generator from PCLK with time constant 0, local loopback, 8 bits), a character takes 12 bits of 64
    ///  PCLK clocks. The first moves straight to the shift register, leaving the buffer empty; a second waits in the
    ///  buffer until the first ends, and each arrives in the receiver as it ends.
    /// </summary>
    [TestMethod]
    public void CharacterTakesItsBitsTime()
    {
        Scc8530 scc = Timed();
        LoopbackSettings(scc);
        scc.CharacterTicks(channelB: true).Should().Be(768);

        scc.WriteData(channelB: true, 0x5A);
        scc.ReadControl(channelB: true).Should().Be(Scc8530.TransmitBufferEmpty | Scc8530.TransmitUnderrun);
        Read(scc, 1).Should().Be(0x06, "all sent is clear while the character is sent");
        scc.WriteData(channelB: true, 0xA5);
        scc.ReadControl(channelB: true).Should().Be(Scc8530.TransmitUnderrun, "the second waits in the buffer");

        scc.RunTo(767);
        (scc.ReadControl(channelB: true) & Scc8530.ReceiveCharacterAvailable).Should().Be(0);
        scc.RunTo(768);
        byte arrived = Scc8530.TransmitBufferEmpty | Scc8530.TransmitUnderrun | Scc8530.ReceiveCharacterAvailable;
        scc.ReadControl(channelB: true).Should().Be(arrived);
        scc.RunTo(2 * 768);
        Read(scc, 1).Should().Be(0x07, "both are sent");
        scc.ReadData(channelB: true).Should().Be(0x5A);
        scc.ReadData(channelB: true).Should().Be(0xA5);
        (scc.ReadControl(channelB: true) & Scc8530.ReceiveCharacterAvailable).Should().Be(0);
    }

    /// <summary>
    ///  The transmit interrupt is pending when the buffer empties, until command 5 or the next character, and requests
    ///  an interrupt only with WR9's master enable; channel B's shows in RR3's bit 1, read on channel A.
    /// </summary>
    [TestMethod]
    public void TransmitInterruptWhenTheBufferEmpties()
    {
        Scc8530 scc = Timed();
        LoopbackSettings(scc);
        Set(scc, 1, 0x02);
        scc.WriteData(channelB: true, 1);
        scc.InterruptRequest.Should().BeFalse("WR9 doesn't enable interrupts");
        Set(scc, 9, 0x08);
        scc.InterruptRequest.Should().BeTrue("the buffer emptied into the shift register");
        Read(scc, 3, channelB: false).Should().Be(0x02);
        Read(scc, 3).Should().Be(0, "RR3 reads 0 on channel B");

        scc.WriteControl(channelB: true, 0x28);
        scc.InterruptRequest.Should().BeFalse("command 5 resets it");
        scc.WriteData(channelB: true, 2);
        scc.InterruptRequest.Should().BeFalse("the buffer is full");
        scc.RunTo(768);
        scc.InterruptRequest.Should().BeTrue("the buffer emptied as the first character ended");
        scc.WriteData(channelB: true, 3);
        scc.InterruptRequest.Should().BeFalse("a character written resets it");
    }

    /// <summary>
    ///  The receive interrupt: on every character in mode 2 until the receiver is emptied, in mode 1 on the first after
    ///  entering it or after command 4, and on a fourth character, which overruns the receiver, until the receiver is
    ///  emptied; command 6 resets the overrun bit.
    /// </summary>
    [TestMethod]
    public void ReceiveInterruptModes()
    {
        Scc8530 scc = Timed();
        LoopbackSettings(scc);
        Set(scc, 9, 0x08);
        Set(scc, 1, 0x10);
        scc.WriteData(channelB: true, 1);
        scc.RunTo(768);
        scc.InterruptRequest.Should().BeTrue();
        Read(scc, 3, channelB: false).Should().Be(0x04);
        scc.ReadData(channelB: true).Should().Be(1);
        scc.InterruptRequest.Should().BeFalse("the receiver is empty");

        Set(scc, 1, 0x08);
        scc.WriteData(channelB: true, 2);
        scc.RunTo(2 * 768);
        scc.InterruptRequest.Should().BeTrue("the first character after entering mode 1");
        scc.ReadData(channelB: true);
        scc.WriteData(channelB: true, 0x12);
        scc.RunTo(2 * 768 + 768);
        scc.InterruptRequest.Should().BeFalse("mode 1 waits for command 4");
        scc.ReadData(channelB: true);
        scc.WriteControl(channelB: true, 0x20);
        scc.WriteData(channelB: true, 3);
        scc.RunTo(4 * 768);
        scc.InterruptRequest.Should().BeTrue("the first character after command 4");
        scc.ReadData(channelB: true).Should().Be(3);
        scc.WriteData(channelB: true, 4);
        scc.RunTo(5 * 768);
        scc.InterruptRequest.Should().BeFalse("only the first");

        for (int i = 5; i <= 8; i++)
        {
            scc.WriteData(channelB: true, (byte)i);
            scc.RunTo((ulong)(i + 1) * 768);
        }

        Read(scc, 1).Should().Be(0x07 | Scc8530.ReceiveOverrun);
        scc.InterruptRequest.Should().BeTrue("an overrun is a special condition");
        scc.ReadData(channelB: true).Should().Be(4);
        scc.ReadData(channelB: true).Should().Be(5);
        scc.ReadData(channelB: true).Should().Be(8, "the fourth replaced the last");
        scc.InterruptRequest.Should().BeFalse("the receiver is empty");
        scc.WriteControl(channelB: true, 0x30);
        Read(scc, 1).Should().Be(0x07, "command 6 resets the error");
    }

    /// <summary>
    ///  The baud rate generator's zero count, every <c>TC + 2</c> PCLK clocks, sets the external/status interrupt when
    ///  WR15 bit 1 and WR1 bit 0 enable it, and latches RR0's zero count bit until command 2.
    /// </summary>
    [TestMethod]
    public void ZeroCountInterrupts()
    {
        Scc8530 scc = Timed();
        Set(scc, 12, 0x0E);
        Set(scc, 13, 0x00);
        Set(scc, 15, 0x02);
        Set(scc, 1, 0x01);
        Set(scc, 9, 0x08);
        Set(scc, 14, 0x03);
        scc.RunTo(15);
        scc.InterruptRequest.Should().BeFalse();
        scc.RunTo(16);
        scc.InterruptRequest.Should().BeTrue();
        (scc.ReadControl(channelB: true) & Scc8530.ZeroCount).Should().Be(Scc8530.ZeroCount);
        Read(scc, 3, channelB: false).Should().Be(0x01);

        scc.RunTo(20);
        scc.WriteControl(channelB: true, 0x10);
        scc.InterruptRequest.Should().BeFalse("command 2 resets it");
        (scc.ReadControl(channelB: true) & Scc8530.ZeroCount).Should().Be(0);
        scc.RunTo(31);
        scc.InterruptRequest.Should().BeFalse();
        scc.RunTo(32);
        scc.InterruptRequest.Should().BeTrue("the next zero count");
    }

    /// <summary>
    ///  DCD and CTS read in RR0 bits 3 and 5 while asserted. A change WR15 enables sets the external/status interrupt,
    ///  only with WR1's enable, and latches that bit until command 2, the other following its pin; a change WR15
    ///  doesn't enable doesn't, and one that came while the interrupt was pending interrupts again at command 2. DTR
    ///  and RTS are WR5's bits 7 and 1.
    /// </summary>
    [TestMethod]
    public void ModemInputsReadInRr0AndInterrupt()
    {
        Scc8530 scc = new();
        Read(scc, 0).Should().Be(0x44);
        scc.SetModemInputs(channelB: true, carrierDetect: true, clearToSend: false);
        Read(scc, 0).Should().Be(0x44 | Scc8530.CarrierDetect);
        Read(scc, 0, channelB: false).Should().Be(0x44, "channel A's inputs are its own");

        Set(scc, 15, Scc8530.CarrierDetect);
        Set(scc, 9, 0x08);
        scc.SetModemInputs(channelB: true, carrierDetect: false, clearToSend: false);
        scc.InterruptRequest.Should().BeFalse("WR1 doesn't enable external/status interrupts");
        scc.SetModemInputs(channelB: true, carrierDetect: true, clearToSend: false);
        Set(scc, 1, 0x01);
        scc.SetModemInputs(channelB: true, carrierDetect: true, clearToSend: true);
        scc.InterruptRequest.Should().BeFalse("WR15 doesn't enable CTS's interrupt");
        Read(scc, 0).Should().Be(0x44 | Scc8530.CarrierDetect | Scc8530.ClearToSend);

        scc.SetModemInputs(channelB: true, carrierDetect: false, clearToSend: true);
        scc.InterruptRequest.Should().BeTrue();
        scc.SetModemInputs(channelB: true, carrierDetect: true, clearToSend: false);
        Read(scc, 0).Should().Be(0x44, "RR0 holds the DCD the interrupt latched, and CTS follows its pin");
        scc.WriteControl(channelB: true, 0x10);
        scc.InterruptRequest.Should().BeTrue("DCD changed while the interrupt was pending");
        Read(scc, 0).Should().Be(0x44 | Scc8530.CarrierDetect);
        scc.WriteControl(channelB: true, 0x10);
        scc.InterruptRequest.Should().BeFalse();
        scc.SetModemInputs(channelB: true, carrierDetect: true, clearToSend: true);
        Read(scc, 0).Should().Be(0x44 | Scc8530.CarrierDetect | Scc8530.ClearToSend, "RR0 follows the pins again");

        Set(scc, 5, 0x82);
        scc.DataTerminalReady(channelB: true).Should().BeTrue();
        scc.RequestToSend(channelB: true).Should().BeTrue();
        scc.DataTerminalReady(channelB: false).Should().BeFalse();
        Set(scc, 5, 0x00);
        scc.RequestToSend(channelB: true).Should().BeFalse();
    }

    /// <summary>
    ///  With auto enables (WR3 bit 5), the transmitter holds a character in its buffer until CTS is asserted, and the
    ///  receiver takes nothing from its line without DCD, all sent staying clear while it holds one; turning auto
    ///  enables off lets the held character go. A disabled transmitter holds a character until it is enabled again.
    /// </summary>
    [TestMethod]
    public void AutoEnablesWaitForTheModemInputs()
    {
        Scc8530 scc = new();
        List<byte> sent = [];
        scc.Transmitted = (channelB, value) => sent.Add(value);
        Set(scc, 3, 0x21);
        Set(scc, 5, 0x68);

        scc.WriteData(channelB: true, 0x41);
        sent.Should().BeEmpty("CTS isn't asserted");
        (Read(scc, 1) & Scc8530.AllSent).Should().Be(0, "a character waits");
        (Read(scc, 0) & Scc8530.TransmitBufferEmpty).Should().Be(0, "the character waits in the buffer");
        scc.CanReceive(channelB: true).Should().BeFalse("DCD isn't asserted");
        scc.ReceiveFromLine(channelB: true, 0x55);
        (Read(scc, 0) & Scc8530.ReceiveCharacterAvailable).Should().Be(0);

        scc.SetModemInputs(channelB: true, carrierDetect: true, clearToSend: true);
        sent.Should().Equal((byte)0x41);
        (Read(scc, 0) & Scc8530.TransmitBufferEmpty).Should().Be(Scc8530.TransmitBufferEmpty);
        scc.CanReceive(channelB: true).Should().BeTrue();

        scc.SetModemInputs(channelB: true, carrierDetect: true, clearToSend: false);
        scc.WriteData(channelB: true, 0x42);
        sent.Should().Equal((byte)0x41);
        Set(scc, 5, 0x60);
        Set(scc, 3, 0x01);
        sent.Should().Equal([(byte)0x41], "the transmitter is disabled");
        Set(scc, 5, 0x68);
        sent.Should().Equal((byte)0x41, (byte)0x42);
        (Read(scc, 1) & Scc8530.AllSent).Should().Be(Scc8530.AllSent);

        // Turning auto enables off, or local loopback on, lets a held character go.
        Set(scc, 3, 0x21);
        scc.WriteData(channelB: true, 0x43);
        Set(scc, 3, 0x01);
        Set(scc, 3, 0x21);
        scc.WriteData(channelB: true, 0x44);
        sent.Should().Equal((byte)0x41, (byte)0x42, (byte)0x43);
        Set(scc, 14, 0x10);
        sent.Should().Equal((byte)0x41, (byte)0x42, (byte)0x43, (byte)0x44);
    }

    /// <summary>
    ///  The generator's zero count latches RR0's DCD as it is then, and a DCD change during it interrupts again at
    ///  command 2; a zero count while a DCD interrupt is pending latches the zero count bit and leaves DCD's latch. A
    ///  change while external/status interrupts were off doesn't interrupt at command 2.
    /// </summary>
    [TestMethod]
    public void ZeroCountAndModemInputsShareTheLatch()
    {
        Scc8530 scc = Timed();
        scc.SetModemInputs(channelB: true, carrierDetect: true, clearToSend: false);
        Set(scc, 9, 0x08);
        Set(scc, 15, 0x0A);
        Set(scc, 1, 0x01);
        Set(scc, 14, 0x03);
        scc.RunTo(10);
        scc.InterruptRequest.Should().BeTrue();
        (Read(scc, 0) & Scc8530.ZeroCount).Should().Be(Scc8530.ZeroCount);
        scc.SetModemInputs(channelB: true, carrierDetect: false, clearToSend: false);
        (Read(scc, 0) & Scc8530.CarrierDetect).Should().Be(Scc8530.CarrierDetect, "latched at the zero count");

        scc.WriteControl(channelB: true, 0x10);
        scc.InterruptRequest.Should().BeTrue("DCD changed while the zero count was pending");
        (Read(scc, 0) & (Scc8530.CarrierDetect | Scc8530.ZeroCount)).Should().Be(0);
        scc.RunTo(20);
        (Read(scc, 0) & Scc8530.ZeroCount).Should().Be(Scc8530.ZeroCount, "a zero count comes while DCD's is pending");
        scc.SetModemInputs(channelB: true, carrierDetect: false, clearToSend: false);
        scc.WriteControl(channelB: true, 0x10);
        scc.InterruptRequest.Should().BeFalse();

        Set(scc, 1, 0x00);
        scc.SetModemInputs(channelB: true, carrierDetect: true, clearToSend: false);
        Set(scc, 1, 0x01);
        scc.WriteControl(channelB: true, 0x10);
        scc.InterruptRequest.Should().BeFalse("nothing was pending");
    }

    // An SCC whose ticks are PCLK's 4 MHz clocks, with the Lisa's 3.6864 MHz crystal on channel B's RTxC.
    private static Scc8530 Timed() => new(ticksPerSecond: 4_000_000, pclk: 4_000_000, rtxcA: 0, rtxcB: 3_686_400);

    /// <summary>
    ///  RR2 on channel B is WR2 with the interrupt of highest priority in bits 1-3, or with WR9's status high in bits
    ///  4-6 the other way about, whether or not WR9's bit 0 puts status in the vector acknowledged; on channel A it is
    ///  WR2 (Zilog's SCC Technical Manual, table 4-2).
    /// </summary>
    [TestMethod]
    public void VectorOnChannelBHasTheStatus()
    {
        Scc8530 scc = new();
        Set(scc, 2, 0xFF);
        Vector(scc).Should().Be(0b011, "nothing is pending");

        // Each channel interrupts on DCD, on its transmit buffer emptying and on receiving, with the lowest first.
        foreach (bool channelB in (ReadOnlySpan<bool>)[true, false])
        {
            Set(scc, 15, Scc8530.CarrierDetect, channelB);
            Set(scc, 3, 0xC1, channelB);
            Set(scc, 5, 0x68, channelB);
            Set(scc, 1, 0x13, channelB);
        }

        scc.SetModemInputs(channelB: true, carrierDetect: true, clearToSend: false);
        Vector(scc).Should().Be(0b001);
        scc.WriteData(channelB: true, 0);
        Vector(scc).Should().Be(0b000);
        scc.ReceiveFromLine(channelB: true, 0);
        Vector(scc).Should().Be(0b010);
        for (int i = 0; i < 3; i++) { scc.ReceiveFromLine(channelB: true, 0); }
        Vector(scc).Should().Be(0b011, "an overrun is a special receive condition");

        scc.SetModemInputs(channelB: false, carrierDetect: true, clearToSend: false);
        Vector(scc).Should().Be(0b101);
        scc.WriteData(channelB: false, 0);
        Vector(scc).Should().Be(0b100);
        scc.ReceiveFromLine(channelB: false, 0);
        Vector(scc).Should().Be(0b110);
        Read(scc, 2).Should().Be(0xFD);
        Read(scc, 2, channelB: false).Should().Be(0xFF);
        Set(scc, 9, 0x10);
        Read(scc, 2).Should().Be(0xBF, "V4 is the channel and V6 the low bit");
        for (int i = 0; i < 3; i++) { scc.ReceiveFromLine(channelB: false, 0); }
        Read(scc, 2).Should().Be(0xFF);

        static int Vector(Scc8530 scc) => (Read(scc, 2) >> 1) & 7;
    }

    // The Lisa boot ROM's loopback settings for channel B.
    private static void LoopbackSettings(Scc8530 scc)
    {
        ReadOnlySpan<(byte Register, byte Value)> settings =
        [
            (4, 0x4D), (11, 0x50), (12, 0), (13, 0), (14, 0x13), (3, 0xC1), (5, 0xEA)
        ];

        foreach ((byte register, byte value) in settings)
        {
            Set(scc, register, value);
        }
    }

    private static void Set(Scc8530 scc, byte register, byte value, bool channelB = true)
    {
        scc.WriteControl(channelB, register);
        scc.WriteControl(channelB, value);
    }

    private static byte Read(Scc8530 scc, byte register, bool channelB = true)
    {
        scc.WriteControl(channelB, register);
        return scc.ReadControl(channelB);
    }
}
