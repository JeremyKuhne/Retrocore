// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The YM2148's registers as the CX5M's FM unit's program uses them.
/// </summary>
[TestClass]
public class Ym2148Tests
{
    private const int Vector = 3;
    private const int OtherVector = 4;
    private const int Data = 5;
    private const int Command = 6;

    // What the program writes: both directions on, and interrupts for either.
    private const byte On = 0x65;
    private const byte InterruptToSend = 0x02;
    private const byte InterruptToReceive = 0x08;

    /// <summary>
    ///  Bytes to send leave one after another, each after a character's time, with room for one to wait.
    /// </summary>
    [TestMethod]
    public void SendsBytes()
    {
        List<byte> sent = [];
        Ym2148 chip = Chip(sent);
        chip.Write(Command, On);
        chip.Status.Should().Be(Ym2148.TransmitReady);
        chip.Write(Data, 0x90);
        chip.Status.Should().Be(0);
        chip.Tick();
        chip.Status.Should().Be(Ym2148.TransmitReady, "it is on its way");
        chip.Write(Data, 0x3C);
        Tick(chip, 99);
        sent.Should().BeEmpty();
        chip.Status.Should().Be(0);
        chip.Tick();
        sent.Should().Equal(0x90);
        chip.Status.Should().Be(Ym2148.TransmitReady);
        Tick(chip, 100);
        sent.Should().Equal(0x90, 0x3C);
        Tick(chip, 1000);
        sent.Should().HaveCount(2);
    }

    /// <summary>
    ///  A byte to send waits until the command lets it go.
    /// </summary>
    [TestMethod]
    public void SendsOnlyWhenItMay()
    {
        List<byte> sent = [];
        Ym2148 chip = Chip(sent);
        chip.Write(Data, 0x55);
        Tick(chip, 1000);
        sent.Should().BeEmpty();
        chip.Write(Command, On);
        Tick(chip, 101);
        sent.Should().Equal(0x55);
    }

    /// <summary>
    ///  A byte received is there until it is read. One that comes before that takes its place and is an overrun, which
    ///  the command's bit 4 clears.
    /// </summary>
    [TestMethod]
    public void ReceivesBytes()
    {
        Ym2148 chip = Chip([]);
        chip.CanReceive.Should().BeFalse();
        chip.Receive(0x11);
        chip.Read(Command).Should().Be(Ym2148.TransmitReady, "it may not receive");
        chip.Write(Command, On);
        chip.CanReceive.Should().BeTrue();
        chip.Receive(0x22);
        chip.CanReceive.Should().BeFalse();
        chip.Read(Command).Should().Be(Ym2148.TransmitReady | Ym2148.ReceiveFull);
        chip.Peek(Data).Should().Be(0x22);
        chip.Status.Should().Be(Ym2148.TransmitReady | Ym2148.ReceiveFull, "a debugger's read changes nothing");
        chip.Read(Data).Should().Be(0x22);
        chip.Status.Should().Be(Ym2148.TransmitReady);

        chip.Receive(0x33);
        chip.Receive(0x44);
        chip.Read(Data).Should().Be(0x44);
        chip.Status.Should().Be(Ym2148.TransmitReady | Ym2148.Overrun);
        chip.Write(Command, On | 0x10);
        chip.Status.Should().Be(Ym2148.TransmitReady);
    }

    /// <summary>
    ///  Each direction asks for an interrupt when its command bit says so, and the vector tells the chip's own
    ///  interrupts from others.
    /// </summary>
    [TestMethod]
    public void InterruptsHaveVectors()
    {
        Ym2148 chip = Chip([]);
        chip.Write(Vector, 0x75);
        chip.Write(OtherVector, 0x77);
        chip.Write(Command, On);
        chip.Interrupt.Should().BeFalse();
        chip.InterruptData.Should().Be(0x77);

        chip.Write(Command, On | InterruptToSend);
        chip.Interrupt.Should().BeTrue("there is room for a byte");
        chip.InterruptData.Should().Be(0x75);
        chip.Write(Data, 0);
        chip.Interrupt.Should().BeFalse();

        chip.Write(Command, On);
        chip.Receive(0x90);
        chip.Interrupt.Should().BeFalse();
        chip.Write(Command, On | InterruptToReceive);
        chip.Interrupt.Should().BeTrue();
        chip.InterruptData.Should().Be(0x75);
        chip.Read(Data);
        chip.Interrupt.Should().BeFalse();
        chip.InterruptData.Should().Be(0x77);
    }

    /// <summary>
    ///  The command's bit 7 empties the serial port and leaves the vectors, which a reset clears.
    /// </summary>
    [TestMethod]
    public void Resets()
    {
        List<byte> sent = [];
        Ym2148 chip = Chip(sent);
        chip.Write(OtherVector, 0x77);
        chip.Write(Command, On);
        chip.Receive(1);
        chip.Receive(2);
        chip.Write(Data, 3);
        chip.Tick();
        chip.Write(Data, 4);
        chip.Write(Command, 0x80);
        chip.Status.Should().Be(Ym2148.TransmitReady);
        chip.Write(Command, On);
        Tick(chip, 1000);
        sent.Should().BeEmpty();
        chip.InterruptData.Should().Be(0x77);

        chip.Write(2, 0x40);
        chip.KeyboardSelect.Should().Be(0x40);
        chip.Reset();
        chip.InterruptData.Should().Be(0xFF);
        chip.KeyboardSelect.Should().Be(0);
        chip.CanReceive.Should().BeFalse();
    }

    private static Ym2148 Chip(List<byte> sent) => new() { CyclesPerCharacter = 100, Transmitted = sent.Add };

    private static void Tick(Ym2148 chip, int count)
    {
        for (int i = 0; i < count; i++) { chip.Tick(); }
    }
}
