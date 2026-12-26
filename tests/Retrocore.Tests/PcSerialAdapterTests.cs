// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  IBM's Asynchronous Communications Adapter: its ports, its crystal and its interrupt line.
/// </summary>
[TestClass]
public sealed class PcSerialAdapterTests
{
    private const int Data = 0x3F8;
    private const int InterruptEnable = 0x3F9;
    private const int ModemControl = 0x3FC;
    private const int Irq4 = 0x10;

    /// <summary>
    ///  The card answers at 3F8h to 3FFh.
    /// </summary>
    [TestMethod]
    public void ItsPortsAreCom1s()
    {
        PcSerialAdapter card = new();
        Enumerable.Range(0, 0x400).Where(card.HasPort).Should().Equal(Enumerable.Range(0x3F8, 8));
    }

    /// <summary>
    ///  A character of ten bits at 9600 baud takes 1920 cycles of the 1.8432 MHz crystal, which are 4971.6 of the
    ///  channel's clocks, and one more cycle to reach the shift register.
    /// </summary>
    [TestMethod]
    public void TheCrystalSetsTheRate()
    {
        PcSerialAdapter card = Ready();
        card.WritePort(Data, 0x55);
        Clock(card, 4974);
        card.Device.Held.ToArray().Should().BeEmpty();
        Clock(card, 1);
        card.Device.Held.ToArray().Should().Equal((byte)0x55);
    }

    /// <summary>
    ///  An idle transmitter still sees its free-running crystal phase when it next gets a byte.
    /// </summary>
    [TestMethod]
    public void ATransmissionStartsOnTheNextCrystalEdgeAfterIdle()
    {
        PcSerialAdapter card = Ready();
        Clock(card, 1000);
        card.WritePort(Data, 0x55);
        const int CrystalStep = 8448;
        const int ClockStep = 21_875;
        int phase = 1000 * CrystalStep % ClockStep;
        int end = ((1921 * ClockStep) - phase + CrystalStep - 1) / CrystalStep;
        Clock(card, end - 1);
        card.Device.Held.Length.Should().Be(0);
        card.Clock();
        card.Device.Held.ToArray().Should().Equal((byte)0x55);
    }

    /// <summary>
    ///  OUT 2 lets the interrupt onto the channel.
    /// </summary>
    [TestMethod]
    public void Out2GatesTheInterrupt()
    {
        PcSerialAdapter card = Ready();
        card.WritePort(InterruptEnable, 0x02);
        Clock(card, 2);
        card.InterruptRequests.Should().Be(0);
        card.WritePort(ModemControl, 0x08);
        Clock(card, 2);
        card.InterruptRequests.Should().Be(Irq4);
    }

    /// <summary>
    ///  Clocking the channel keeps the printer's timed IRQ 7 and the UART's IRQ 4 independent.
    /// </summary>
    [TestMethod]
    public void ChannelSamplesBothInterruptsAfterClocking()
    {
        PcPrinterAdapter printer = new();
        PcSerialAdapter serial = Ready();
        PcCards channel = new(new Cga(new byte[PcRoms.CharacterSize]), printer, game: null, serial);
        serial.WritePort(InterruptEnable, 0x02);
        serial.WritePort(ModemControl, 0x08);
        printer.WritePort(0x37A, 0x11);

        const int Irq7 = 0x80;
        const int AcknowledgeClocks = PcTiming.ClockHertz / 200_000;
        for (int clock = 1; clock < AcknowledgeClocks; clock++)
        {
            (channel.Clock() & Irq7).Should().Be(Irq7);
        }

        channel.Clock().Should().Be(Irq4);
        serial.WritePort(ModemControl, 0);
        channel.Clock().Should().Be(0);
    }

    /// <summary>
    ///  IRQ 4 goes low after the access that ends an interrupt, even when the next one is due at once, as the 8259 takes
    ///  only a rising line.
    /// </summary>
    [TestMethod]
    public void EachInterruptHasItsEdge()
    {
        PcSerialAdapter card = Ready();
        card.WritePort(ModemControl, 0x08);
        card.WritePort(InterruptEnable, 0x02);
        for (int start = 0; start < 10; start++)
        {
            // The shift register is idle, so the holding register empties at the crystal's next cycle.
            Clock(card, 6000 + start);
            card.InterruptRequests.Should().Be(Irq4);
            card.WritePort(Data, 1);
            card.Clock();
            card.InterruptRequests.Should().Be(0);
            Clock(card, 4);
            card.InterruptRequests.Should().Be(Irq4);
        }

        card.WritePort(InterruptEnable, 0x01);
        card.Sender.Send([1, 2, 3, 4, 5, 6, 7, 8, 9]);
        for (int next = 1; next < 9; next++)
        {
            // Read late, so that the next character already waits, at several places in the crystal's cycle.
            Clock(card, 12_000 + (5 * next));
            card.InterruptRequests.Should().Be(Irq4);
            card.ReadPort(Data).Should().Be((byte)next);
            card.Clock();
            card.InterruptRequests.Should().Be(0);
            Clock(card, 4);
            card.InterruptRequests.Should().Be(Irq4);
        }
    }

    // 9600 baud, eight bits.
    private static PcSerialAdapter Ready()
    {
        PcSerialAdapter card = new();
        card.WritePort(0x3FB, 0x83);
        card.WritePort(Data, 12);
        card.WritePort(InterruptEnable, 0);
        card.WritePort(0x3FB, 0x03);
        return card;
    }

    private static void Clock(PcSerialAdapter card, int clocks)
    {
        for (int clock = 0; clock < clocks; clock++) { card.Clock(); }
    }
}
