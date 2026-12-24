// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  The serial interface board in a printer.
/// </summary>
[TestClass]
public class SerialPrinterInterfaceTests
{
    /// <summary>
    ///  Characters wait for the printer, in their order.
    /// </summary>
    [TestMethod]
    public void CharactersWaitForThePrinter()
    {
        SerialPrinterInterface board = new(1000, "a test");
        SlowPrinter printer = new(10);
        board.Port.Connect(printer);
        foreach (byte character in "ABC"u8) { board.Receive(character); }
        board.Advance(1);
        printer.Characters.Should().Equal("A"u8.ToArray());
        for (int tick = 0; tick < 40; tick++) { board.Advance(1); }
        printer.Characters.Should().Equal("ABC"u8.ToArray());
        printer.Lost.Should().Be(0);
        board.IsReady.Should().BeTrue();
    }

    /// <summary>
    ///  The board is busy before it is full, until it is half empty, and loses only what doesn't fit.
    /// </summary>
    [TestMethod]
    public void BoardIsBusyBeforeItIsFull()
    {
        SerialPrinterInterface board = new(1000, "a test");
        SlowPrinter printer = new(1);
        board.Port.Connect(printer);
        List<bool> changes = [];
        board.ReadyChanged = () => changes.Add(board.IsReady);
        for (int index = 0; index < 2048 - 256; index++) { board.Receive((byte)index); }
        board.IsReady.Should().BeTrue();
        board.Receive(0);
        board.IsReady.Should().BeFalse();
        for (int index = 0; index < 300; index++) { board.Receive(1); }
        while (!board.IsReady) { board.Advance(1); }
        printer.Characters.Should().HaveCount(1024);
        for (int tick = 0; tick < 5000; tick++) { board.Advance(1); }
        printer.Characters.Should().HaveCount(2048);
        changes.Should().Equal(false, true);
    }
}
