// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The 6551's registers, its baud rate timing and its interrupts, clocked and unclocked.
/// </summary>
[TestClass]
public class Acia6551Tests
{
    // DTR on, the receive interrupt enabled, the transmitter on without its interrupt.
    private const byte On = 0x09;

    // DTR on, the receive interrupt enabled, the transmitter on with its interrupt.
    private const byte OnWithTransmitInterrupt = 0x05;

    // The status after a character was received and another lost, before it is read.
    private const byte InterruptAndOverrun =
        Acia6551.InterruptRequest | Acia6551.TransmitEmpty | Acia6551.ReceiveFull | Acia6551.Overrun;

    // 1200 baud from the baud rate generator, 8 data bits, 1 stop bit.
    private const byte Baud1200 = 0x18;

    // Ticking at the crystal's rate, one bit at 1200 baud is 16 × 96 ticks.
    private static readonly ClockRate s_crystal = ClockRate.FromHertz(Acia6551.CrystalHertz);

    private static Acia6551 Ready(byte command = On, byte control = Baud1200, ClockRate? rate = null)
    {
        Acia6551 acia = new(rate ?? s_crystal);
        acia.Write(3, control);
        acia.Write(2, command);
        return acia;
    }

    /// <summary>
    ///  Both kinds reset to the values the Apple III's boot ROM checks: the transmitter empty, command and control
    ///  clear, no interrupt.
    /// </summary>
    [TestMethod]
    public void ResetsToItsDocumentedValues()
    {
        foreach (Acia6551 acia in new[] { new Acia6551(), new Acia6551(s_crystal) })
        {
            acia.Write(2, 0xFF);
            acia.Write(3, 0xFF);
            acia.Reset();
            acia.Read(1).Should().Be(Acia6551.TransmitEmpty);
            acia.Read(2).Should().Be(0);
            acia.Read(3).Should().Be(0);
            acia.Interrupt.Should().BeFalse();
        }
    }

    /// <summary>
    ///  Unclocked, a character leaves as it is written, once DTR and the transmitter are on, and TDRE never clears.
    /// </summary>
    [TestMethod]
    public void UnclockedSendsAtOnce()
    {
        Acia6551 acia = new();
        List<byte> sent = [];
        acia.Transmitted = sent.Add;
        acia.Write(0, 0x41);
        sent.Should().BeEmpty("DTR is off");
        acia.Write(2, On);
        acia.Write(0, 0x42);
        sent.Should().Equal(0x42);
        acia.Read(1).Should().Be(Acia6551.TransmitEmpty);
        acia.TransmitData.Should().Be(0x42);
    }

    /// <summary>
    ///  A character takes its start bit, data, parity and stop bits at the programmed baud rate.
    /// </summary>
    /// <param name="control">The control register.</param>
    /// <param name="command">The command register.</param>
    /// <param name="halfBits">The character's length in half bits.</param>
    /// <param name="divisor">The baud rate generator's divisor.</param>
    [TestMethod]
    [DataRow((byte)0x18, (byte)0x09, 20, 96, DisplayName = "1200 baud, 8N1")]
    [DataRow((byte)0x16, (byte)0x09, 20, 384, DisplayName = "300 baud, 8N1")]
    [DataRow((byte)0x1E, (byte)0x09, 20, 12, DisplayName = "9600 baud, 8N1")]
    [DataRow((byte)0xB7, (byte)0x69, 22, 192, DisplayName = "600 baud, 7E2")]
    [DataRow((byte)0x98, (byte)0x29, 22, 96, DisplayName = "1200 baud, 8O1: two stop bits are one with parity")]
    [DataRow((byte)0xF8, (byte)0x09, 15, 96, DisplayName = "1200 baud, 5N1½")]
    [DataRow((byte)0x10, (byte)0x09, 20, 1, DisplayName = "115,200 baud from the crystal")]
    public void CharacterTakesItsBitsAtTheBaudRate(byte control, byte command, int halfBits, int divisor)
    {
        Acia6551 acia = Ready(command, control);
        int ticks = halfBits * 8 * divisor;
        acia.CyclesPerCharacter.Should().Be(ticks);
        List<byte> sent = [];
        acia.Transmitted = sent.Add;
        acia.Write(0, 0xFF);
        acia.Read(1).Should().Be(0, "TDRE clears as the character is written");
        acia.Advance(1);
        acia.Shifting.Should().BeTrue();
        (acia.Read(1) & Acia6551.TransmitEmpty).Should().NotBe(0, "the shift register took it");
        acia.Advance(ticks - 1);
        sent.Should().BeEmpty();
        acia.Advance(1);
        sent.Should().Equal([(byte)(0xFF >> ((control >> 5) & 3))], "the word is masked to its length");
        acia.Shifting.Should().BeFalse();
    }

    /// <summary>
    ///  A rate whose ticks do not divide a bit evenly keeps the remainder from one character to the next, so a stream
    ///  of them keeps the baud rate: the CoCo's time units are not a multiple of the crystal.
    /// </summary>
    [TestMethod]
    public void BackToBackCharactersKeepTheBaudRate()
    {
        ClockRate coco = new(143_181_818, 80);
        Acia6551 acia = Ready(rate: coco);
        List<(byte Value, long Tick)> sent = [];
        long tick = 0;
        acia.Transmitted = value => sent.Add((value, tick));
        byte next = 0;
        while (sent.Count < 100)
        {
            if ((acia.Read(1) & Acia6551.TransmitEmpty) != 0 && next < 100) { acia.Write(0, next++); }
            acia.Advance(1);
            tick++;
        }

        sent.Select(item => item.Value).Should().Equal(Enumerable.Range(0, 100).Select(value => (byte)value));

        // 99 characters of 10 bits at 1200 baud between the first and the last.
        double seconds = (sent[^1].Tick - sent[0].Tick) / coco.Hertz;
        seconds.Should().BeApproximately(99 * 10 / 1200.0, 2 / coco.Hertz);
    }

    /// <summary>
    ///  A received character sets RDRF and interrupts; reading the status clears the interrupt and reading the data
    ///  RDRF. One that arrives before the last was read is lost, with the overrun bit, until the data is read.
    /// </summary>
    [TestMethod]
    public void ReceivesWithInterruptAndOverrun()
    {
        Acia6551 acia = Ready();
        acia.CanReceive.Should().BeTrue();
        acia.Receive(0x41);
        acia.Interrupt.Should().BeTrue();
        acia.CanReceive.Should().BeFalse();
        acia.Receive(0x42);
        acia.Read(1).Should().Be(InterruptAndOverrun);
        acia.Interrupt.Should().BeFalse();
        acia.Peek(0).Should().Be(0x41, "the new character was lost");
        acia.Read(0).Should().Be(0x41);
        acia.Read(1).Should().Be(Acia6551.TransmitEmpty);
    }

    /// <summary>
    ///  Command bit 1 masks the receive interrupt, DTR off holds the receiver and every interrupt, and the receiver
    ///  needs the baud rate generator's clock.
    /// </summary>
    [TestMethod]
    public void ReceiverNeedsDtrAndItsClock()
    {
        Acia6551 acia = Ready(command: 0x0B);
        acia.Receive(0x41);
        acia.Interrupt.Should().BeFalse("the receive interrupt is disabled");
        (acia.Read(1) & Acia6551.ReceiveFull).Should().NotBe(0);
        acia.Read(0);

        acia.Write(2, 0x00);
        acia.CanReceive.Should().BeFalse();
        acia.Receive(0x42);
        (acia.Read(1) & Acia6551.ReceiveFull).Should().Be(0, "DTR is off");

        acia.Write(2, On);
        acia.Write(3, 0x08);
        acia.CanReceive.Should().BeFalse("nothing drives RxC");
    }

    /// <summary>
    ///  Received characters are masked to the word length, and with echo on and the transmitter off they go back out.
    /// </summary>
    [TestMethod]
    public void ReceivesTheWordLengthAndEchoes()
    {
        Acia6551 acia = Ready(command: 0x13, control: 0x38);
        List<byte> sent = [];
        acia.Transmitted = sent.Add;
        acia.Receive(0xC1);
        acia.Read(0).Should().Be(0x41);
        sent.Should().Equal(0x41);
        acia.RequestToSend.Should().BeTrue("echo turns RTS on");
    }

    /// <summary>
    ///  The transmit interrupt comes as it is enabled with the register empty, as a character moves to the shift
    ///  register, as the last one ends with nothing waiting, and after each character's time from then on; disabling it
    ///  drops it.
    /// </summary>
    [TestMethod]
    public void TransmitInterruptFollowsTheRegister()
    {
        Acia6551 acia = Ready(command: OnWithTransmitInterrupt);
        acia.Interrupt.Should().BeTrue("the register is empty as the interrupt is enabled");
        acia.Read(1);
        acia.Interrupt.Should().BeFalse();

        acia.Write(0, 0x41);
        acia.Advance(1);
        acia.Interrupt.Should().BeTrue("the character moved to the shift register");
        acia.Read(1);
        acia.Write(0, 0x42);
        acia.Advance(1);
        acia.Interrupt.Should().BeFalse("the shift register is busy");
        acia.Advance(acia.CyclesPerCharacter);
        acia.Interrupt.Should().BeTrue("the second character moved in");
        acia.Read(1);
        acia.Advance(acia.CyclesPerCharacter);
        acia.Interrupt.Should().BeTrue("the line went idle with nothing waiting");
        acia.Read(1);
        acia.Advance(acia.CyclesPerCharacter - 1);
        acia.Interrupt.Should().BeFalse();
        acia.Advance(1);
        acia.Interrupt.Should().BeTrue("another character's time went by");

        acia.Write(2, On);
        acia.Interrupt.Should().BeFalse("disabling the interrupt drops it");
    }

    /// <summary>
    ///  CTS high holds a waiting character and reads as TDRE clear; one already shifting finishes.
    /// </summary>
    [TestMethod]
    public void ClearToSendHoldsTheTransmitter()
    {
        Acia6551 acia = Ready();
        List<byte> sent = [];
        acia.Transmitted = sent.Add;
        acia.Write(0, 0x41);
        acia.Advance(1);
        acia.Write(0, 0x42);
        acia.ClearToSend = true;
        (acia.Read(1) & Acia6551.TransmitEmpty).Should().Be(0);
        acia.Advance(3 * acia.CyclesPerCharacter);
        sent.Should().Equal(0x41);
        acia.ClearToSend = false;
        acia.Advance(1);
        acia.Advance(acia.CyclesPerCharacter);
        sent.Should().Equal(0x41, 0x42);
    }

    /// <summary>
    ///  With DTR off Rockwell's transmitter holds its character, and Synertek's sends it, without its interrupt.
    /// </summary>
    /// <param name="needsDtr">Whether the transmitter needs DTR.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void DtrHoldsOnlyRockwellsTransmitter(bool needsDtr)
    {
        Acia6551 acia = new(new(1_000_000, 1)) { TransmitterNeedsDtr = needsDtr };
        List<byte> sent = [];
        acia.Transmitted = sent.Add;
        acia.Write(3, 0x1F);
        acia.Write(2, 0x04);
        acia.Write(0, 0x41);
        acia.Advance(1);
        acia.Advance(acia.CyclesPerCharacter);
        sent.Should().HaveCount(needsDtr ? 0 : 1);
        acia.Interrupt.Should().BeFalse("DTR is off");
        acia.CanReceive.Should().BeFalse();
        acia.Write(2, 0x05);
        acia.Advance(1);
        acia.Advance(acia.CyclesPerCharacter);
        sent.Should().Equal(0x41);
        acia.Interrupt.Should().BeTrue("the transmit data register is empty");
    }

    /// <summary>
    ///  The transmitter stays off, holding its character, while command bits 2-3 are clear (RTS high).
    /// </summary>
    [TestMethod]
    public void TransmitterOffHoldsTheCharacter()
    {
        Acia6551 acia = Ready(command: 0x01);
        List<byte> sent = [];
        acia.Transmitted = sent.Add;
        acia.Write(0, 0x41);
        acia.Advance(2 * acia.CyclesPerCharacter);
        sent.Should().BeEmpty();
        acia.RequestToSend.Should().BeFalse();
        acia.Write(2, On);
        acia.Advance(1);
        acia.Advance(acia.CyclesPerCharacter);
        sent.Should().Equal(0x41);
    }

    /// <summary>
    ///  A change of DCD or DSR shows in the status and interrupts while DTR is on; a programmed reset clears that
    ///  interrupt, the overrun and the command's low five bits.
    /// </summary>
    [TestMethod]
    public void ModemLinesInterruptAndProgrammedResetClears()
    {
        Acia6551 acia = Ready(command: 0xEB);
        acia.DataCarrierDetect = true;
        acia.Interrupt.Should().BeTrue();
        (acia.Peek(1) & Acia6551.NoCarrier).Should().NotBe(0);
        acia.Receive(0x41);
        acia.Receive(0x42);
        acia.Write(1, 0);
        acia.Interrupt.Should().BeFalse();
        acia.Command.Should().Be(0xE0);
        (acia.Peek(1) & Acia6551.Overrun).Should().Be(0);
        acia.DataSetReady = true;
        acia.Interrupt.Should().BeFalse("DTR is off");
        (acia.Peek(1) & Acia6551.DataSetNotReady).Should().NotBe(0);
    }

    /// <summary>
    ///  A DCD change holds in the status until the status is read; a change while the first waits shows, and
    ///  interrupts again, once it has been.
    /// </summary>
    [TestMethod]
    public void ModemStatusHoldsUntilRead()
    {
        Acia6551 acia = Ready();
        acia.DataCarrierDetect = true;
        acia.DataCarrierDetect = false;
        (acia.Peek(1) & Acia6551.NoCarrier).Should().NotBe(0, "the first change holds");
        (acia.Read(1) & Acia6551.NoCarrier).Should().NotBe(0);
        acia.Interrupt.Should().BeTrue("the second change shows once the first was read");
        (acia.Read(1) & Acia6551.NoCarrier).Should().Be(0);
        acia.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  Turning DTR off lets the DCD and DSR status bits follow the inputs again, even with a change held.
    /// </summary>
    [TestMethod]
    public void DtrOffReleasesTheHeldModemStatus()
    {
        Acia6551 acia = Ready();
        acia.DataCarrierDetect = true;
        acia.DataCarrierDetect = false;
        acia.DataSetReady = true;
        acia.Write(2, 0x00);
        acia.Write(2, On);
        (acia.Peek(1) & Acia6551.NoCarrier).Should().Be(0);
        (acia.Peek(1) & Acia6551.DataSetNotReady).Should().NotBe(0);
        acia.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  Unclocked, as the Apple III has it, the transmitter never interrupts, even with its interrupt enabled, so its
    ///  status reads as it did with nothing attached.
    /// </summary>
    [TestMethod]
    public void UnclockedNeverInterruptsToTransmit()
    {
        Acia6551 acia = new();
        acia.Write(2, OnWithTransmitInterrupt);
        acia.Write(0, 0x41);
        acia.Interrupt.Should().BeFalse();
        acia.Read(1).Should().Be(Acia6551.TransmitEmpty);
    }

    /// <summary>
    ///  With echo on, a character lost to an overrun is not echoed.
    /// </summary>
    [TestMethod]
    public void EchoStopsDuringOverrun()
    {
        Acia6551 acia = Ready(command: 0x13);
        List<byte> sent = [];
        acia.Transmitted = sent.Add;
        acia.Receive(0x41);
        acia.Receive(0x42);
        sent.Should().Equal(0x41);
    }

    /// <summary>
    ///  The programmed baud rates follow the crystal's divisors.
    /// </summary>
    [TestMethod]
    public void BaudRatesFollowTheCrystal()
    {
        Acia6551 acia = new();
        double[] slow = [115_200, 50, 75, 109.92, 134.58, 150, 300, 600];
        double[] expected = [.. slow, 1200, 1800, 2400, 3600, 4800, 7200, 9600, 19_200];
        for (int select = 0; select < 16; select++)
        {
            acia.Write(3, (byte)select);
            acia.BaudRate.Should().BeApproximately(expected[select], 0.01);
        }
    }
}
