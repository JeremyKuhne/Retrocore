// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Altair's 88-C700 printer interface, from the <i>Altair C700 Printer User's Guide</i> and its schematic, and
///  MITS's Disk BASIC and CP/M printing through it.
/// </summary>
/// <remarks>
///  <para>
///   The software's tests need the external test data, as <see cref="AltairDiskTests"/> do, and are inconclusive
///   without it.
///  </para>
/// </remarks>
[TestClass]
public class AltairPrinterTests
{
    private const ushort Status = AltairBus.PrinterPort;
    private const ushort Control = AltairBus.PrinterPort;
    private const ushort Data = AltairBus.PrinterPort + 1;

    /// <summary>
    ///  Status bit 0 goes low with a character and high at the end of the printer's acknowledge pulse, and bit 1 is low
    ///  while the printer is busy. At power-on no character was acknowledged yet.
    /// </summary>
    [TestMethod]
    public void StatusFollowsTheHandshake()
    {
        (AltairMachine machine, SlowPrinter printer) = Machine(ticksPerCharacter: 100);
        machine.Bus.In(Status).Should().Be(AltairPrinterCard.NotBusy);
        machine.Bus.In(Data).Should().Be(0xFF, "nothing answers a read of the data port");

        machine.Bus.Out(Data, (byte)'A');
        machine.Bus.In(Status).Should().Be(0, "the printer is busy, and has not acknowledged");
        machine.Run(99);
        machine.Bus.In(Status).Should().Be(0);
        machine.Run(1);
        machine.Bus.In(Status).Should().Be(AltairPrinterCard.NotBusy, "the pulse has begun");
        machine.Run(1);
        machine.Bus.In(Status).Should().Be(AltairPrinterCard.Acknowledged | AltairPrinterCard.NotBusy);
        machine.Bus.PeekPort((byte)Status).Should().Be(machine.Bus.In(Status));

        machine.Bus.Out(Data, (byte)'B');
        machine.Bus.In(Status).Should().Be(0);
        printer.Characters.Should().Equal((byte)'A', (byte)'B');
    }

    /// <summary>
    ///  Bits 2, 3 and 4 show the printer's paper, that it is not selected, and a fault.
    /// </summary>
    [TestMethod]
    public void StatusShowsThePrintersTroubles()
    {
        (AltairMachine machine, SlowPrinter printer) = Machine(ticksPerCharacter: 1);
        printer.Lines = PrinterLines.None;
        machine.Bus.In(Status).Should().Be(AltairPrinterCard.NotBusy | AltairPrinterCard.NotSelected);
        printer.Lines = PrinterLines.Selected | PrinterLines.PaperOut | PrinterLines.Fault;
        machine.Bus.In(Status).Should()
            .Be(AltairPrinterCard.NotBusy | AltairPrinterCard.PaperEmpty | AltairPrinterCard.Fault);
    }

    /// <summary>
    ///  With control bit 1 set, each acknowledge requests an interrupt, which the next character clears and disabling
    ///  does not. RESET and CLR don't reach the board.
    /// </summary>
    [TestMethod]
    public void AcknowledgeInterrupts()
    {
        (AltairMachine machine, _) = Machine(ticksPerCharacter: 10);
        machine.Bus.Out(Data, (byte)'A');
        machine.Run(11);
        machine.Bus.Interrupt.Should().BeFalse("interrupts are disabled at power-on");

        machine.Bus.Out(Control, 0x03);
        machine.Bus.In(Status).Should()
            .Be(AltairPrinterCard.Acknowledged | AltairPrinterCard.NotBusy | AltairPrinterCard.InterruptEnabled);

        machine.Bus.Interrupt.Should().BeFalse("the latch was set before");

        machine.Bus.Out(Data, (byte)'B');
        machine.Run(11);
        machine.Bus.Interrupt.Should().BeTrue();
        machine.Reset();
        machine.ExternalClear();
        const byte Ready = AltairPrinterCard.Acknowledged | AltairPrinterCard.NotBusy;
        const byte Requesting = Ready | AltairPrinterCard.InterruptRequested;
        machine.Bus.In(Status).Should().Be(Requesting | AltairPrinterCard.InterruptEnabled);

        machine.Bus.Out(Control, 0x01);
        machine.Bus.In(Status).Should().Be(Requesting);
        machine.Bus.Interrupt.Should().BeTrue();
        machine.Bus.Out(Data, (byte)'C');
        machine.Bus.Interrupt.Should().BeFalse();
        machine.Run(11);
        machine.Bus.Interrupt.Should().BeFalse("interrupts are disabled");
    }

    /// <summary>
    ///  Without a printer on its cable, the board takes every character for the device's file and acknowledges each.
    ///  Without the board, its ports are the bus's pull-ups.
    /// </summary>
    [TestMethod]
    public void BoardAloneWritesTheFile()
    {
        AltairMachine machine = new(new AltairConfiguration { LinePrinter = true });
        machine.Bus.Out(Data, (byte)'A');
        machine.Run(1);
        machine.Bus.In(Status).Should().Be(AltairPrinterCard.Acknowledged | AltairPrinterCard.NotBusy);
        machine.Bus.Printer?.Device.Held.ToArray().Should().Equal((byte)'A');
        machine.Devices.Select(device => device.Id).Should().Equal("cassette", "printer");

        machine = new(new AltairConfiguration());
        machine.Bus.Printer.Should().BeNull();
        machine.Bus.In(Status).Should().Be(0xFF);
        machine.Bus.PeekPort((byte)Data).Should().Be(0xFF);
    }

    /// <summary>
    ///  Disk BASIC 5.0's LPRINT and LLIST, with its line printer C, print on the 88-C700. It ends a line with a
    ///  carriage return alone, and leaves an empty one with a line feed, as the C700 feeds the paper by itself.
    /// </summary>
    [TestMethod]
    public void BasicPrints()
    {
        (AltairMachine machine, SlowPrinter printer) = Booted("disk-basic-5.0.dsk", ticksPerCharacter: 2_000);
        foreach (string answer in (string[])["", "C", "0", "", ""]) { AltairDiskTests.Type(machine, answer); }
        AltairDiskTests.Screen(machine).Should().Contain("LINEPRINTER? C").And.Contain("BYTES FREE");
        printer.Characters.Should().Contain(0x11, "BASIC selects the printer as it starts");

        int before = printer.Characters.Count;
        AltairDiskTests.Type(machine, "10 LPRINT \"HELLO\"");
        AltairDiskTests.Type(machine, "20 LPRINT");
        AltairDiskTests.Type(machine, "RUN");
        Text(printer.Characters.Skip(before)).Should().Be("HELLO\r\n");
        before = printer.Characters.Count;
        AltairDiskTests.Type(machine, "LLIST");
        Text(printer.Characters.Skip(before)).Should().Be("\n10 LPRINT \"HELLO\"\r20 LPRINT\r");
        printer.Lost.Should().Be(0);
    }

    /// <summary>
    ///  CP/M 2.2b prints on the 88-C700 when STAT makes its list device LPT:, waiting while the printer is busy.
    /// </summary>
    [TestMethod]
    public void CpmPrints()
    {
        (AltairMachine machine, SlowPrinter printer) = Booted("cpm22b-56k.dsk", ticksPerCharacter: 20_000);
        AltairDiskTests.Type(machine, "STAT LST:=LPT:");
        printer.Characters.Should().BeEmpty();
        machine.Terminal.Type(0x10);
        AltairDiskTests.Type(machine, "DIR STAT.COM");
        Text(printer.Characters).Should().Be("DIR STAT.COM\r\r\nA: STAT     COM\r\nA>");
        printer.Lost.Should().Be(0);
    }

    /// <summary>
    ///  A launch's printer brings the board, and feeds the paper after a carriage return unless the computer does.
    /// </summary>
    [TestMethod]
    public void LaunchConnectsAPrinter()
    {
        Feeds([]).Should().BeTrue();
        Feeds(new() { ["printerLineFeeds"] = "printer" }).Should().BeTrue();
        Feeds(new() { ["printerLineFeeds"] = "computer" }).Should().BeFalse();

        using AltairDebugTarget bare = AltairDebugTarget.Launch(new() { ["linePrinter"] = true });
        bare.Hardware().Single(row => row.Id == "printer").Value.Should().Be("Line printer at ports $02 and $03");

        static bool Feeds(JsonObject args)
        {
            args["printer"] = "mx80";
            using AltairDebugTarget target = AltairDebugTarget.Launch(args);
            return Card(target.Machine).Cable.Printer.Should().BeOfType<Mx80Printer>().Which.FeedsAfterReturn;
        }
    }

    private static (AltairMachine Machine, SlowPrinter Printer) Machine(long ticksPerCharacter)
    {
        AltairMachine machine = new(new AltairConfiguration { LinePrinter = true });
        SlowPrinter printer = new(ticksPerCharacter);
        Card(machine).Cable.Connect(printer);
        return (machine, printer);
    }

    private static (AltairMachine Machine, SlowPrinter Printer) Booted(string image, long ticksPerCharacter)
    {
        AltairMachine machine = AltairDiskTests.Booted(AltairDiskTests.Fixture(image), image, linePrinter: true);
        SlowPrinter printer = new(ticksPerCharacter);
        Card(machine).Cable.Connect(printer);
        return (machine, printer);
    }

    private static AltairPrinterCard Card(AltairMachine machine) =>
        machine.Bus.Printer ?? throw new InvalidOperationException("The 88-C700 is missing.");

    private static string Text(IEnumerable<byte> characters) => Encoding.ASCII.GetString([.. characters]);
}
