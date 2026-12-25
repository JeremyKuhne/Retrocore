// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The INS8250's registers, its times and its interrupts, against IBM's description of it.
/// </summary>
[TestClass]
public sealed class Ins8250Tests
{
    private const int Data = 0;
    private const int InterruptEnable = 1;
    private const int Identification = 2;
    private const int LineControl = 3;
    private const int ModemControl = 4;
    private const int LineStatus = 5;
    private const int ModemStatus = 6;

    /// <summary>
    ///  A master reset leaves the states of the manual's table, and the divisor.
    /// </summary>
    [TestMethod]
    public void ResetLeavesTheManualsStates()
    {
        Ins8250 uart = Ready();
        uart.SetModemLines(clearToSend: true, dataSetReady: true, ring: false, carrier: true);
        uart.Write(InterruptEnable, 0xFF);
        uart.Write(ModemControl, 0xFF);
        uart.Read(InterruptEnable).Should().Be(0x0F, "bits 4 to 7 are always 0");
        uart.Read(ModemControl).Should().Be(0x1F, "bits 5 to 7 are always 0");
        uart.Reset();
        uart.Read(InterruptEnable).Should().Be(0);
        uart.Read(Identification).Should().Be(0x01);
        uart.Read(LineControl).Should().Be(0);
        uart.Read(ModemControl).Should().Be(0);
        uart.Read(LineStatus).Should().Be(0x60);
        uart.Read(ModemStatus).Should().Be(0xB0);
        uart.Divisor.Should().Be(12);
        uart.Interrupt.Should().BeFalse();
    }

    /// <summary>
    ///  The divisor is behind the line control register's bit 7, in place of the data and the interrupt enable register.
    /// </summary>
    [TestMethod]
    public void TheDivisorIsBehindItsBit()
    {
        Ins8250 uart = new();
        uart.Write(LineControl, 0x80);
        uart.Write(Data, 0x17);
        uart.Write(InterruptEnable, 0x04);
        uart.Divisor.Should().Be(1047);
        uart.Read(Data).Should().Be(0x17);
        uart.Read(InterruptEnable).Should().Be(0x04);
        uart.Write(LineControl, 0x03);
        uart.Read(InterruptEnable).Should().Be(0);
        uart.Divisor.Should().Be(1047);
    }

    /// <summary>
    ///  A character leaves after all of its bits, of 16 times the divisor each, and only the bits that its length has.
    /// </summary>
    /// <param name="format">The line control register.</param>
    /// <param name="halfBits">The bits, in halves.</param>
    /// <param name="sent">What FFh leaves as.</param>
    [TestMethod]
    [DataRow(0x03, 20, 0xFF)]
    [DataRow(0x07, 22, 0xFF)]
    [DataRow(0x1A, 20, 0x7F)]
    [DataRow(0x0F, 24, 0xFF)]
    [DataRow(0x04, 15, 0x1F)]
    [DataRow(0x01, 16, 0x3F)]
    public void ACharacterTakesItsBits(int format, int halfBits, int sent)
    {
        List<byte> line = [];
        Ins8250 uart = Ready((byte)format);
        uart.Transmitted = line.Add;
        uart.Write(Data, 0xFF);
        uart.Read(LineStatus).Should().Be(0x40, "the holding register is full");
        uart.Clock();
        uart.Read(LineStatus).Should().Be(0x20, "the shift register has the character");
        int cycles = halfBits * 8 * 12;
        uart.CyclesPerCharacter.Should().Be(cycles);
        Clock(uart, cycles - 1);
        line.Should().BeEmpty();
        uart.Clock();
        line.Should().Equal((byte)sent);
        uart.Read(LineStatus).Should().Be(0x60);
    }

    /// <summary>
    ///  A character waits in the holding register while another is on the line, and follows it at once.
    /// </summary>
    [TestMethod]
    public void TwoCharactersFollowEachOther()
    {
        List<byte> line = [];
        Ins8250 uart = Ready();
        uart.Transmitted = line.Add;
        uart.Write(Data, (byte)'A');
        uart.Clock();
        uart.Write(Data, (byte)'B');
        Clock(uart, uart.CyclesPerCharacter);
        line.Should().Equal((byte)'A');
        uart.Read(LineStatus).Should().Be(0x20);
        Clock(uart, uart.CyclesPerCharacter);
        line.Should().Equal((byte)'A', (byte)'B');
    }

    /// <summary>
    ///  With no divisor there is no clock, so nothing leaves, not even a character on its way, and nothing can come.
    /// </summary>
    [TestMethod]
    public void NothingMovesWithoutADivisor()
    {
        Ins8250 uart = new();
        uart.CanReceive.Should().BeFalse();
        uart.Write(Data, 1);
        Clock(uart, 100);
        uart.Read(LineStatus).Should().Be(0x40);

        List<byte> line = [];
        uart = Ready();
        uart.Transmitted = line.Add;
        uart.Write(Data, 1);
        uart.Clock();
        uart.Write(LineControl, 0x80);
        uart.Write(Data, 0);
        Clock(uart, 5000);
        line.Should().BeEmpty("the character on the line stops too");
    }

    /// <summary>
    ///  A character that comes before the last one is read replaces it, which is an overrun until the status is read.
    /// </summary>
    [TestMethod]
    public void ALateReadIsAnOverrun()
    {
        Ins8250 uart = Ready(0x02);
        uart.Receive(0xC1);
        uart.CanReceive.Should().BeFalse();
        uart.Read(LineStatus).Should().Be(0x61);
        uart.Receive((byte)'B');
        uart.Read(LineStatus).Should().Be(0x63);
        uart.Read(LineStatus).Should().Be(0x61);
        uart.Read(Data).Should().Be((byte)'B');
        uart.Read(LineStatus).Should().Be(0x60);
        uart.Receive(0xC1);
        uart.Read(Data).Should().Be(0x41, "the character has seven bits");
    }

    /// <summary>
    ///  The four interrupts are named by their priority, each goes with the read that the manual gives for it, and only
    ///  those enabled count.
    /// </summary>
    [TestMethod]
    public void InterruptsHaveTheirOrder()
    {
        Ins8250 uart = Ready();
        uart.Write(InterruptEnable, 0x0F);
        uart.Receive(1);
        uart.Receive(2);
        uart.SetModemLines(clearToSend: true, dataSetReady: false, ring: false, carrier: false);
        uart.Interrupt.Should().BeTrue();
        uart.Read(Identification).Should().Be(0x06);
        uart.Read(Identification).Should().Be(0x06, "only the line status ends it");
        uart.Read(LineStatus).Should().Be(0x63);
        uart.Read(Identification).Should().Be(0x04);
        uart.Read(Data).Should().Be(2);
        uart.Read(Identification).Should().Be(0x02);
        uart.Read(Identification).Should().Be(0x00, "reading its name ends the transmitter's");
        uart.Read(ModemStatus).Should().Be(0x11);
        uart.Read(Identification).Should().Be(0x01);
        uart.Interrupt.Should().BeFalse();

        uart.Write(InterruptEnable, 0x00);
        uart.Receive(3);
        uart.Interrupt.Should().BeFalse();
        uart.Read(Identification).Should().Be(0x01);
        uart.Write(InterruptEnable, 0x01);
        uart.Interrupt.Should().BeTrue();
    }

    /// <summary>
    ///  The transmitter asks for a character each time that its holding register empties, and not while it is full.
    /// </summary>
    [TestMethod]
    public void TheTransmitterAsksWhenItIsEmpty()
    {
        Ins8250 uart = Ready();
        uart.Write(InterruptEnable, 0x02);
        uart.Interrupt.Should().BeTrue("it is empty as its interrupt is enabled");
        uart.Write(Data, 1);
        uart.Interrupt.Should().BeFalse();
        uart.Clock();
        uart.Interrupt.Should().BeTrue();
        uart.Write(Data, 2);
        Clock(uart, uart.CyclesPerCharacter - 1);
        uart.Interrupt.Should().BeFalse();
        uart.Clock();
        uart.Read(Identification).Should().Be(0x02);
    }

    /// <summary>
    ///  The modem's lines are in the upper half of their register and what has changed since the last read in the lower;
    ///  the ring's counts as it ends.
    /// </summary>
    [TestMethod]
    public void TheModemsChangesAreNoted()
    {
        Ins8250 uart = Ready();
        uart.SetModemLines(clearToSend: true, dataSetReady: true, ring: true, carrier: true);
        uart.Read(ModemStatus).Should().Be(0xFB);
        uart.Read(ModemStatus).Should().Be(0xF0);
        uart.SetModemLines(clearToSend: true, dataSetReady: false, ring: false, carrier: true);
        uart.Read(ModemStatus).Should().Be(0x96);
        uart.Read(ModemStatus).Should().Be(0x90);
    }

    /// <summary>
    ///  The loopback mode sends what leaves to the receiver, and the modem's outputs to its inputs, with the line cut.
    /// </summary>
    [TestMethod]
    public void LoopbackTurnsTheChipOnItself()
    {
        List<byte> line = [];
        Ins8250 uart = Ready();
        uart.Transmitted = line.Add;
        uart.Write(ModemControl, 0x10);
        uart.Read(ModemStatus).Should().Be(0x00);
        uart.Write(ModemControl, 0x11);
        uart.Read(ModemStatus).Should().Be(0x22, "DTR is DSR");
        uart.Write(ModemControl, 0x12);
        uart.Read(ModemStatus).Should().Be(0x13, "RTS is CTS");
        uart.Write(ModemControl, 0x14);
        uart.Read(ModemStatus).Should().Be(0x41, "OUT 1 is RI");
        uart.Write(ModemControl, 0x18);
        uart.Read(ModemStatus).Should().Be(0x8C, "OUT 2 is the carrier");

        uart.CanReceive.Should().BeFalse();
        uart.Receive(7);
        uart.Read(LineStatus).Should().Be(0x60);
        uart.Write(Data, 0xA5);
        Clock(uart, uart.CyclesPerCharacter + 1);
        uart.Read(LineStatus).Should().Be(0x61);
        uart.Read(Data).Should().Be(0xA5);
        line.Should().BeEmpty();
    }

    /// <summary>
    ///  A program tests the interrupts by writing the two status registers.
    /// </summary>
    /// <param name="register">The status register.</param>
    /// <param name="value">What is written.</param>
    /// <param name="identification">The interrupt.</param>
    [TestMethod]
    [DataRow(LineStatus, 0x01, 0x04)]
    [DataRow(LineStatus, 0x02, 0x06)]
    [DataRow(LineStatus, 0x04, 0x06)]
    [DataRow(LineStatus, 0x08, 0x06)]
    [DataRow(LineStatus, 0x10, 0x06)]
    [DataRow(LineStatus, 0x20, 0x02)]
    [DataRow(ModemStatus, 0x01, 0x00)]
    [DataRow(ModemStatus, 0x08, 0x00)]
    public void AWriteTestsAnInterrupt(int register, int value, int identification)
    {
        Ins8250 uart = Ready();
        uart.Write(InterruptEnable, 0x0F);
        uart.Read(Identification).Should().Be(0x02);
        uart.Interrupt.Should().BeFalse();
        uart.Write(register, (byte)value);
        uart.Interrupt.Should().BeTrue();
        uart.Read(Identification).Should().Be((byte)identification);
    }

    // 9600 baud, with a format.
    private static Ins8250 Ready(byte format = 0x03)
    {
        Ins8250 uart = new();
        uart.Write(LineControl, 0x80);
        uart.Write(Data, 12);
        uart.Write(InterruptEnable, 0);
        uart.Write(LineControl, format);
        return uart;
    }

    private static void Clock(Ins8250 uart, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++) { uart.Clock(); }
    }
}
