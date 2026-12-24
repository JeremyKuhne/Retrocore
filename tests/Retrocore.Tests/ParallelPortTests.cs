// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Tests;

/// <summary>
///  The Centronics port with and without a printer, and the machines whose programs wait for one.
/// </summary>
[TestClass]
public class ParallelPortTests
{
    /// <summary>
    ///  Without a printer the port is ready, sends what comes to its own device, and acknowledges it until time passes.
    /// </summary>
    [TestMethod]
    public void PortWithoutAPrinterIsAlwaysReady()
    {
        ParallelPort port = new(1000, "a test");
        List<PrinterLines> changes = [];
        port.LinesChanged = () => changes.Add(port.Lines);
        port.Lines.Should().Be(PrinterLines.Selected);
        port.Advance(1);
        port.Strobe((byte)'A');
        port.Strobe((byte)'B');
        port.Advance(1);
        port.Lines.Should().Be(PrinterLines.Selected);
        changes.Should().Equal(PrinterLines.Selected | PrinterLines.Acknowledge, PrinterLines.Selected);
        port.Device.Held.ToArray().Should().Equal("AB"u8.ToArray());
    }

    /// <summary>
    ///  A printer takes the characters and the device's place, and answers for the port. There is only one.
    /// </summary>
    [TestMethod]
    public void ConnectedPrinterAnswers()
    {
        ParallelPort port = new(1000, "a test");
        SlowPrinter printer = new(10);
        port.Connect(printer);
        port.Printer.Should().BeSameAs(printer);
        port.Device.Should().BeSameAs(printer.Device);
        List<PrinterLines> changes = [];
        port.LinesChanged = () => changes.Add(port.Lines);
        port.Strobe((byte)'A');
        port.Strobe((byte)'B');
        port.Advance(9);
        port.Advance(1);
        port.Advance(1);
        printer.Characters.Should().Equal((byte)'A');
        printer.Lost.Should().Be(1);
        changes.Should().Equal(
            PrinterLines.Selected | PrinterLines.Busy,
            PrinterLines.Selected | PrinterLines.Acknowledge,
            PrinterLines.Selected);

        Action again = () => port.Connect(new SlowPrinter(1));
        again.Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  The Model I's status has a bit for each of the printer's lines but the acknowledge, and its machine has the
    ///  printer for its device and refuses to capture its state.
    /// </summary>
    [TestMethod]
    public void ModelOneReadsThePrintersLines()
    {
        Trs80Machine machine = Trs80MachineTests.Create(new());
        machine.Bus.Read(0x37E8).Should().Be(0x30);
        machine.Capture().Should().NotBeNull();
        SlowPrinter printer = new(10);
        machine.Bus.PrinterPort.Connect(printer);
        machine.Devices.Should().Contain(printer.Device);
        machine.Invoking(target => target.Capture()).Should().Throw<NotSupportedException>();

        machine.Bus.Write(0x37E8, (byte)'A');
        machine.Bus.Read(0x37E8).Should().Be(0xB0);
        machine.Bus.Peek(0x37E8).Should().Be(0xB0);
        machine.Run(10);
        machine.Bus.Read(0x37E8).Should().Be(0x30);
        printer.Lines = PrinterLines.Busy | PrinterLines.PaperOut | PrinterLines.Selected | PrinterLines.Fault;
        machine.Bus.Read(0x37E8).Should().Be(0xE0);
        printer.Lines = PrinterLines.None;
        machine.Bus.Read(0x37E8).Should().Be(0x10);
    }

    /// <summary>
    ///  The Model II reads the printer's lines on its PIO's port A, a fault as 1, as its operating systems take it.
    /// </summary>
    [TestMethod]
    public void ModelTwoReadsThePrintersLines()
    {
        Trs80Model2Bus bus = Trs80Model2RomTests.Create().Bus;
        SlowPrinter printer = new(10);
        bus.PrinterPort.Connect(printer);
        bus.Printer.Should().BeSameAs(printer.Device);
        bus.In(0xE2);
        bus.Out(0xE2, 0xFF);
        bus.Out(0xE2, 0xF7);
        Status().Should().Be(0);
        printer.Lines = PrinterLines.Busy | PrinterLines.Selected;
        Status().Should().Be(0x80);
        printer.Lines = PrinterLines.PaperOut | PrinterLines.Fault;
        Status().Should().Be(0x70);

        int Status() => bus.In(0xE0) & 0xF0;
    }

    /// <summary>
    ///  A Model 100's printer is on its 81C55's port C: bit 1 for selected and bit 2 for busy. With it
    ///  the machine refuses to capture its state.
    /// </summary>
    [TestMethod]
    public void ModelOneHundredReadsThePrintersLines()
    {
        Trs80Model100Machine machine = Trs80Model100DebugTarget.Launch([]).Machine;
        Trs80Model100Bus bus = machine.Bus;
        machine.Capture().Should().NotBeNull();
        SlowPrinter printer = new(10);
        bus.PrinterPort.Connect(printer);
        machine.Invoking(target => target.Capture()).Should().Throw<NotSupportedException>();
        Status().Should().Be(0x02);
        printer.Lines = PrinterLines.Busy | PrinterLines.Selected;
        Status().Should().Be(0x06);
        printer.Lines = PrinterLines.None;
        Status().Should().Be(0);

        int Status() => bus.In(0xB3) & 0x06;
    }

    /// <summary>
    ///  The Kaypro's ROM waits while the printer is busy, so a slow one gets every character.
    /// </summary>
    [TestMethod]
    public void KayproWaitsForThePrinter()
    {
        const int Busy = KayproTiming.ClockHertz / 80;
        const ushort Code = 0x8000;
        KayproMachine machine = KayproTests.Create();
        machine.Reset();
        SlowPrinter printer = new(Busy);
        machine.Bus.PrinterPort.Connect(printer);
        machine.Devices.Should().Contain(printer.Device);

        // Runs the ROM until it has set the PIOs up and asks for a disk.
        KayproTests.RunUntil(machine, "KAYPRO II", seconds: 5);

        // As the ROM sets the system port up, its strobe sends a character that nobody asked for.
        int first = printer.Characters.Count;

        // LD C,character and CALL PRINTER_OUT_ENTRY for each, then JR *.
        List<byte> program = [];
        foreach (byte character in "KAYPRO"u8) { program.AddRange([0x0E, character, 0xCD, 0x3F, 0x00]); }
        program.AddRange([0x18, 0xFE]);
        for (int index = 0; index < program.Count; index++)
        {
            machine.Bus.PokeRam((ushort)(Code + index), program[index]);
        }

        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { PC = Code, SP = 0xF000 };
        ulong start = Ticks(machine);
        ulong limit = start + KayproTiming.ClockHertz;
        while (machine.Processor.Registers.PC != Code + program.Count - 2 && Ticks(machine) < limit)
        {
            machine.StepInstruction();
        }

        printer.Characters.Skip(first).Should().Equal("KAYPRO"u8.ToArray());
        printer.Lost.Should().Be(0);
        (Ticks(machine) - start).Should().BeGreaterThan(5 * Busy, "it waited for five of them");

        static ulong Ticks(KayproMachine machine) => ((IMachineClock)machine).Ticks;
    }

    /// <summary>
    ///  TOS's picture of the screen comes out whole on a printer that is busy after each character.
    /// </summary>
    [TestMethod]
    public void TosWaitsForThePrinter()
    {
        // The variable whose 0 asks the next vertical blank for the picture, and how much of it to print.
        const int PrintCount = 0x4EE;
        const int Length = 2000;
        byte[] expected = Print(printer: null).Printer.Held[..Length].ToArray();
        expected.Distinct().Count().Should().BeGreaterThan(5);
        SlowPrinter slow = new((long)StMachine.ClocksPerSecond / 5000);
        Print(slow);
        slow.Lost.Should().Be(0);
        slow.Characters.Take(Length).Should().Equal(expected);

        static StPorts Print(SlowPrinter? printer)
        {
            StMachine machine = StRoms.LoadMachineOrSkip("tos104.bin", StMonitor.Monochrome);
            StPorts ports = machine.Bus.Ports;
            if (printer is not null) { ports.PrinterPort.Connect(printer); }
            machine.Drives[0].Insert(StBoard.Disk(StBoard.FormattedImage()), "Test", "ST");
            ulong time = 6 * StMachine.ClocksPerSecond;
            machine.RunTo(time);
            machine.Bus.MemoryController.Ram.Slice(PrintCount, 2).Clear();
            while ((printer?.Characters.Count ?? ports.Printer.Held.Length) < Length)
            {
                time += StMachine.ClocksPerSecond / 20;
                time.Should().BeLessThan(10 * StMachine.ClocksPerSecond);
                machine.RunTo(time);
            }

            return ports;
        }
    }
}
