// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh printing to the ImageWriter on its printer port, with Apple's own software and driver.
/// </summary>
[TestClass]
public class MacPrintingTests
{
    // The mouse's globals, and the one by which the cursor follows them.
    private const int MouseTemporary = 0x828;
    private const int RawMouse = 0x82C;
    private const int CursorNew = 0x8CE;
    private const int CursorCouple = 0x8CF;

    /// <summary>
    ///  The printer's DTR holds the port's output when its buffer is full, and lets it go again.
    /// </summary>
    [TestMethod]
    public void HandshakeReachesThePort()
    {
        MacBus bus = new(MacModel.Mac128K, new byte[MacModel.Mac128K.RomSize]);
        bus.ConnectPrinter(Printer());
        Action again = () => bus.ConnectPrinter(Printer());
        again.Should().Throw<InvalidOperationException>();
        bus.PrinterPort.Send((byte)'!');
        for (int count = 0; count < ImageWriter.BufferSize; count++)
        {
            bus.PrinterPort.Send((byte)'\n');
        }

        bus.PrinterPort.FarEndReady.Should().BeFalse();
        for (ulong tenths = 1; tenths <= 200; tenths++)
        {
            bus.RunTo(tenths * MacintoshMachine.ClocksPerSecond / 10);
        }

        bus.PrinterPort.FarEndReady.Should().BeTrue();
        bus.ModemPort.FarEndReady.Should().BeTrue();
    }

    /// <summary>
    ///  System 4.1's TeachText prints its Read Me with the ImageWriter driver, version 2.6, in Draft quality: the
    ///  printer's own characters, at the places of the screen's words. Both printers put them there.
    /// </summary>
    /// <param name="model">The printer.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(ImageWriterModel.ImageWriter)]
    [DataRow(ImageWriterModel.ImageWriter2)]
    public void TeachTextPrintsItsReadMe(ImageWriterModel model)
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacPlus);
        ImageWriter printer = Printer(model);
        machine.Bus.ConnectPrinter(printer);
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip("system-tools-2.0.img"));
        RunFor(machine, 35);

        // The disk, its Update Folder and the document in it.
        DoubleClick(machine, 472, 45);
        RunFor(machine, 4);
        DoubleClick(machine, 114, 172);
        RunFor(machine, 4);
        DoubleClick(machine, 274, 228);
        RunFor(machine, 10);

        // Print, from the File menu, then Draft and OK.
        MoveTo(machine, 54, 10);
        machine.Bus.Mouse.ButtonPressed = true;
        RunFor(machine, 0.5);
        MoveTo(machine, 60, 140);
        RunFor(machine, 0.3);
        machine.Bus.Mouse.ButtonPressed = false;
        RunFor(machine, 5);
        Click(machine, 328, 82);
        RunFor(machine, 0.5);
        Click(machine, 450, 64);

        for (int second = 0; second < 90 && printer.Device.TakeContents("PDF").Length == 0; second++)
        {
            RunFor(machine, 1);
        }

        // The document's first line of text, "When you find", is a line of 34/144 inch and two of 32 down. Each word
        // starts at a place at 10 to the inch, in characters at 15: here the W and the h.
        ImageWriterPage page = ImageWriterPage.Read(printer, 0);
        if (model == ImageWriterModel.ImageWriter2)
        {
            // The driver knows the printer by its answer, and first rolls the paper back by 76/144 inch and on by 18. The
            // characters are the draft's, with 12 columns in the width of 8 dots.
            const int SecondLine = 34 + 32 + 32 - 76 + 18;
            const int HalfColumns = 2880;
            page.Starts(SecondLine, 0, HalfColumns).Should().StartWith([27, 27 + 16, 27 + 24]);
            page.Starts(SecondLine, 6, HalfColumns).Should().StartWith([27 + 2, 27 + 14, 27 + 24, 27 + 38]);
            return;
        }

        const int Line = 34 + 32 + 32;
        const int Condensed = 960;
        List<int> top = page.Starts(Line, 0, Condensed);
        top.Should().StartWith([9, 15, 18], "the W has a dot on each side, and the h one");
        page.Starts(Line, 6, Condensed).Should().StartWith([10, 14, 18, 22]);
    }

    private static ImageWriter Printer(ImageWriterModel model = ImageWriterModel.ImageWriter) =>
        new((long)MacintoshMachine.ClocksPerSecond, model);

    private static void RunFor(MacintoshMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * MacintoshMachine.ClocksPerSecond));

    // Has the mouse at a place on the screen, and moves it by a little: until it has gone up or down, the ROM's driver
    // for the printer port misses the first change of the handshake (docs/MacintoshHardware.md).
    private static void MoveTo(MacintoshMachine machine, short x, short y)
    {
        Span<byte> memory = machine.Bus.Ram;
        foreach (int place in (ReadOnlySpan<int>)[MouseTemporary, RawMouse])
        {
            BinaryPrimitives.WriteInt16BigEndian(memory[place..], y);
            BinaryPrimitives.WriteInt16BigEndian(memory[(place + 2)..], x);
        }

        memory[CursorNew] = memory[CursorCouple];
        machine.Bus.Mouse.Move(right: 1, down: 1);
        RunFor(machine, 0.05);
        machine.Bus.Mouse.Move(right: -1, down: -1);
        RunFor(machine, 0.1);
    }

    private static void Click(MacintoshMachine machine, short x, short y)
    {
        MoveTo(machine, x, y);
        Press(machine);
    }

    private static void DoubleClick(MacintoshMachine machine, short x, short y)
    {
        Click(machine, x, y);
        Press(machine);
    }

    private static void Press(MacintoshMachine machine)
    {
        machine.Bus.Mouse.ButtonPressed = true;
        RunFor(machine, 0.07);
        machine.Bus.Mouse.ButtonPressed = false;
        RunFor(machine, 0.07);
    }
}
