// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  A Microsoft mouse on the IBM PC's serial port.
/// </summary>
[TestClass]
public sealed class PcSerialMouseTests
{
    private const int Data = 0x3F8;
    private const int LineControl = 0x3FB;
    private const int ModemControl = 0x3FC;
    private const int LineStatus = 0x3FD;
    private const int ModemStatus = 0x3FE;

    /// <summary>
    ///  RTS or DTR powers the mouse, which returns them as CTS and DSR and says M each time RTS comes on.
    /// </summary>
    [TestMethod]
    public void ItSaysMWhenRtsComesOn()
    {
        PcSerialMouse mouse = new();
        PcSerialAdapter card = Ready(mouse);
        (card.ReadPort(ModemStatus) & 0xF0).Should().Be(0x00);
        card.WritePort(ModemControl, 0x01);
        (card.ReadPort(ModemStatus) & 0xF0).Should().Be(0x20);
        Characters(card, 200_000).Should().BeEmpty();
        mouse.IsPowered.Should().BeTrue();
        for (int time = 0; time < 2; time++)
        {
            card.WritePort(ModemControl, 0x03);
            (card.ReadPort(ModemStatus) & 0xF0).Should().Be(0x30);
            Characters(card, 200_000).Should().Equal((byte)'M');
            card.WritePort(ModemControl, 0x01);
        }

        card.WritePort(ModemControl, 0x03);
        mouse.IsPowered.Should().BeTrue();
        card.Reset();
        mouse.IsPowered.Should().BeFalse("a reset drops the lines");
    }

    /// <summary>
    ///  A report has the buttons and the movement, right and down positive, in three characters of seven bits.
    /// </summary>
    /// <param name="right">The steps right.</param>
    /// <param name="down">The steps down.</param>
    /// <param name="buttons">The buttons: 1 the left, 2 the right.</param>
    /// <param name="report">The report.</param>
    [TestMethod]
    [DataRow(1, 0, 0, new byte[] { 0x40, 0x01, 0x00 })]
    [DataRow(0, 1, 1, new byte[] { 0x60, 0x00, 0x01 })]
    [DataRow(-1, -2, 2, new byte[] { 0x5F, 0x3F, 0x3E })]
    [DataRow(100, -100, 3, new byte[] { 0x79, 0x24, 0x1C })]
    [DataRow(0, 0, 2, new byte[] { 0x50, 0x00, 0x00 })]
    public void AReportHasTheMovement(int right, int down, int buttons, byte[] report)
    {
        PcSerialMouse mouse = new();
        PcSerialAdapter card = Powered(mouse);
        Characters(card, 500_000).Should().BeEmpty("a mouse at rest is silent");
        mouse.Move(right, down);
        mouse.SetButtons((buttons & 1) != 0, (buttons & 2) != 0);
        Characters(card, 500_000).Should().Equal(report);
    }

    /// <summary>
    ///  What a report has no room for goes in the next ones, and a character takes a hundred and twentieth of a second.
    /// </summary>
    [TestMethod]
    public void ALeapTakesMoreReports()
    {
        PcSerialMouse mouse = new();
        PcSerialAdapter card = Powered(mouse);
        mouse.Move(300, 0);
        Characters(card, PcTiming.ClockHertz / 41).Should().HaveCount(2);
        Characters(card, 500_000).Should().Equal(0x00, 0x41, 0x3F, 0x00, 0x40, 0x2E, 0x00);
    }

    /// <summary>
    ///  A click during a report still has reports of its own, and the last state always comes.
    /// </summary>
    [TestMethod]
    public void AQuickClickIsNotLost()
    {
        PcSerialMouse mouse = new();
        PcSerialAdapter card = Powered(mouse);
        mouse.Move(1, 0);
        Characters(card, 100).Should().BeEmpty();
        mouse.SetButtons(left: true, right: false);
        mouse.SetButtons(left: false, right: false);
        Characters(card, 500_000).Should().Equal(0x40, 0x01, 0x00, 0x60, 0x00, 0x00, 0x40, 0x00, 0x00);
        for (int click = 0; click < 50; click++)
        {
            mouse.SetButtons(left: true, right: false);
            mouse.SetButtons(left: false, right: false);
        }

        mouse.SetButtons(left: false, right: true);
        Characters(card, 3_000_000).TakeLast(3).Should().Equal(0x50, 0x00, 0x00);
    }

    /// <summary>
    ///  Without a mouse the far end is ready from the start, so no line has changed when a program first looks.
    /// </summary>
    [TestMethod]
    public void WithoutAMouseTheLinesAreOn()
    {
        PcSerialAdapter card = new();
        card.ReadPort(ModemStatus).Should().Be(0xB0);
    }

    /// <summary>
    ///  A port at another rate hears nothing, one that takes eight bits finds the stop bit in the eighth, and one that
    ///  isn't read loses characters.
    /// </summary>
    [TestMethod]
    public void ThePortMustMatch()
    {
        PcSerialMouse mouse = new();
        PcSerialAdapter card = Powered(mouse);
        card.WritePort(LineControl, 0x03);
        mouse.Move(1, 0);
        Characters(card, 500_000).Should().Equal(0xC0, 0x81, 0x80);
        SetRate(card, 48, 0x02);
        mouse.Move(1, 0);
        Characters(card, 500_000).Should().BeEmpty();
        SetRate(card, PcSerialMouse.BaudDivisor, 0x02);
        mouse.Move(1, 0);
        for (int clock = 0; clock < 500_000; clock++) { card.Clock(); }
        (card.ReadPort(LineStatus) & 0x03).Should().Be(0x03, "an overrun");
    }

    private static PcSerialAdapter Ready(PcSerialMouse mouse)
    {
        PcSerialAdapter card = new(mouse);
        SetRate(card, PcSerialMouse.BaudDivisor, 0x02);
        return card;
    }

    private static PcSerialAdapter Powered(PcSerialMouse mouse)
    {
        PcSerialAdapter card = Ready(mouse);
        card.WritePort(ModemControl, 0x03);
        Characters(card, 200_000).Should().Equal((byte)'M');
        return card;
    }

    private static void SetRate(PcSerialAdapter card, int divisor, byte format)
    {
        card.WritePort(LineControl, (byte)(0x80 | format));
        card.WritePort(Data, (byte)divisor);
        card.WritePort(Data + 1, (byte)(divisor >> 8));
        card.WritePort(LineControl, format);
    }

    // What a program that polls the port reads in a number of the processor's clocks.
    private static byte[] Characters(PcSerialAdapter card, int clocks)
    {
        List<byte> characters = [];
        for (int clock = 0; clock < clocks; clock++)
        {
            card.Clock();
            if (card.Uart.HasData) { characters.Add(card.ReadPort(Data)); }
        }

        return [.. characters];
    }
}
