// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's serial firmware in slots 1 and 2, called from AppleSoft and from machine code: its commands,
///  Pascal's entries and the extended interface.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsSerialFirmwareTests
{
    // The places of the entries' offsets in a slot's page.
    private const int PascalInitialize = 0x0D, PascalRead = 0x0E, PascalWrite = 0x0F, PascalStatus = 0x10,
        ExtendedInterface = 0x12;

    // The extended interface's codes.
    private const byte GetModeBits = 0x00, SetModeBits = 0x01, GetPortStatus = 0x06, GetInputBuffer = 0x10,
        GetOutputBuffer = 0x11, SetInputBuffer = 0x12, SetOutputBuffer = 0x13, FlushInput = 0x14,
        InputStatus = 0x16, OutputStatus = 0x17,
        SendQueue = 0x18;

    // Where the tests put a call's list and a program.
    private const uint List = 0x380, Program = 0x300;

    private static Apple2gsMachine Applesoft(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.RunUntil("Check startup device!");
        machine.Reset();
        machine.RunUntil("\n]");
        return machine;
    }

    private static string Sent(SccSerialPort port) =>
        Encoding.ASCII.GetString([.. port.Device.Held.ToArray().Select(value => (byte)(value & 0x7F))]);

    /// <summary>
    ///  A printer's commands, after Control-I: K sends no line feeds, 15B is 19,200 bits a second, C ends full lines, a
    ///  new command character, and Z ends the commands.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void BasicGivesThePrinterCommands(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        SccSerialPort printer = machine.Bus.MegaII.PrinterPort;
        machine.Type("10 PR#1:I$=CHR$(9):PRINT \"A\"\r");
        machine.Type("20 PRINT I$\"K\";:PRINT \"B\"\r");
        machine.Type("30 PRINT I$\"L\";I$\"15B\";I$\"10N\";I$\"CE\";:PRINT \"ABCDEFGHIJKLMNOPQRSTUVW\"\r");
        machine.Type("40 PRINT I$;CHR$(1);CHR$(1)\"CD\";I$\"C\"\r");
        machine.Type("50 PRINT CHR$(1)\"Z\";CHR$(1)\"D\"\r60 PR#0:PRINT \"DO\"\"NE\"\rRUN\r");
        machine.RunUntil("DONE", seconds: 20);
        Sent(printer).Should().Be("A\r\nB\rABCDEFGHIJ\r\nKLMNOPQRST\r\nUVW\r\n\tC\r\n\u0001D\r\n");
        printer.CyclesPerCharacter.Should().BeInRange(7_400, 7_500);
    }

    /// <summary>
    ///  The modem port's terminal mode: T sends the keys and shows what comes, and Q ends it.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void TerminalModeSendsKeysAndShowsWhatComes(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        SccSerialPort modem = machine.Bus.MegaII.ModemPort;
        machine.Type("IN#2\r");
        machine.Run(seconds: 0.5);
        machine.Type("\u0001T");
        machine.Run(seconds: 0.2);
        machine.Type("ATDT");
        machine.Run(seconds: 0.5);
        Sent(modem).Should().Be("ATDT");
        modem.Sender.Send("CONNECT"u8);
        machine.RunUntil("CONNECT");
        machine.Type("\u0001Q");
        machine.Run(seconds: 0.2);
        machine.Type("PRINT 22/7\r");
        machine.RunUntil("3.14285714");
        Sent(modem).Should().Be("ATDT");
    }

    /// <summary>
    ///  Pascal's entries start the port, send a character with no line feed of the port's, say what has come and read
    ///  it, and give $40 in X for a status that does not exist.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void PascalSendsAndReads(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        SccSerialPort printer = machine.Bus.MegaII.PrinterPort;
        Call(machine, PascalInitialize).X.Should().Be(0);
        Call(machine, PascalWrite, (byte)'X').X.Should().Be(0);
        Call(machine, PascalWrite, 0x0D);
        machine.Run(seconds: 0.05);
        Sent(printer).Should().Be("X\r");

        Call(machine, PascalStatus, 0).Carry.Should().BeTrue();
        Call(machine, PascalStatus, 1).Carry.Should().BeFalse();
        printer.Sender.Send("Y"u8);
        machine.Run(seconds: 0.05);
        Call(machine, PascalStatus, 1).Carry.Should().BeTrue();
        (Call(machine, PascalRead).A & 0x7F).Should().Be('Y');
        Call(machine, PascalStatus, 2).X.Should().Be(0x40);
    }

    /// <summary>
    ///  A return after a letter that needs E or D becomes the command character, so Control-I is sent as it is.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void ReturnInACommandBecomesTheCommandCharacter(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        Call(machine, PascalInitialize);
        foreach (char key in "\tX\r\tA") { Call(machine, PascalWrite, (byte)key); }
        machine.Run(seconds: 0.05);
        Sent(machine.Bus.MegaII.PrinterPort).Should().Be("\tA");
    }

    /// <summary>
    ///  The extended interface's results: 1 for a wrong count of parameters and 2 for a call that does not exist, the
    ///  other way round from the Firmware Reference. Only ROM 03 sets the carry for them too.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void ExtendedCallsReportErrors(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        Call(machine, PascalInitialize);
        Extended(machine, 3, GetModeBits, new byte[4]).Result.Should().Be(0);
        Extended(machine, 2, GetModeBits, new byte[4]).Result.Should().Be(1);
        Extended(machine, 3, 0x7F, new byte[4]).Result.Should().Be(2);
        Extended(machine, 3, GetPortStatus + 1, new byte[2]).Result.Should().Be(2);
    }

    /// <summary>
    ///  With buffers, a program's output buffer holds one character less than its length, and keeps what is written
    ///  after an XOFF until an XON; the input buffer has what came, and a flush empties it.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void BuffersQueueBothWays(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        SccSerialPort printer = machine.Bus.MegaII.PrinterPort;
        Call(machine, PascalInitialize);
        foreach (char key in "\tXE\tBE") { Call(machine, PascalWrite, (byte)key); }
        ReadOnlySpan<byte> output = [0x00, 0x20, 0, 0, 0x10, 0];
        ReadOnlySpan<byte> input = [0x00, 0x21, 0, 0, 0x20, 0];
        Extended(machine, 4, SetOutputBuffer, output).Result.Should().Be(0);
        Extended(machine, 4, SetInputBuffer, input).Result.Should().Be(0);
        Extended(machine, 4, GetInputBuffer, new byte[6]).Values.Should().Equal(input.ToArray());
        Extended(machine, 4, GetOutputBuffer, new byte[6]).Values.Should().Equal(output.ToArray());
        Extended(machine, 4, OutputStatus, new byte[4]).Values[..2].Should().Equal(15, 0);

        printer.Sender.Send([0x13]);
        machine.Run(seconds: 0.05);
        foreach (char key in "HELLO") { Call(machine, PascalWrite, (byte)key); }
        machine.Run(seconds: 0.05);
        Sent(printer).Should().BeEmpty();
        Extended(machine, 4, OutputStatus, new byte[4]).Values[..2].Should().Equal(10, 0);
        printer.Sender.Send([0x11]);
        machine.Run(seconds: 0.05);
        Sent(printer).Should().Be("HELLO");
        Extended(machine, 4, OutputStatus, new byte[4]).Values[..2].Should().Equal(15, 0);

        printer.Sender.Send("ABC"u8);
        machine.Run(seconds: 0.05);
        Extended(machine, 4, InputStatus, new byte[4]).Values[..2].Should().Equal(3, 0);
        machine.Bus.Peek(0x2100).Should().Be((byte)'A');
        (Call(machine, PascalRead).A & 0x7F).Should().Be('A');
        Extended(machine, 4, InputStatus, new byte[4]).Values[..2].Should().Equal(2, 0);
        Extended(machine, 2, FlushInput, []).Result.Should().Be(0);
        Extended(machine, 4, InputStatus, new byte[4]).Values[..2].Should().Equal(0, 0);
    }

    /// <summary>
    ///  Background printing sends a buffer and calls the program's routine for more, whose address the ROM reads with
    ///  its first and last bytes exchanged: a routine at the start of a page of bank $00 is called all the same.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void BackgroundPrintingAsksForMore(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        SccSerialPort printer = machine.Bus.MegaII.PrinterPort;
        Call(machine, PascalInitialize);
        Extended(machine, 4, SetOutputBuffer, [0x00, 0x20, 0, 0, 0x10, 0]).Result.Should().Be(0);
        Poke(machine, 0x2000, "ONE,"u8);

        // LDA $002100; BEQ to the end; DEC through A; LDX #4; LDY #0; RTL, and LDX #0; LDY #0; RTL.
        Poke(machine, 0x2100, [2]);
        Poke(machine, 0x2200, [0xAF, 0x00, 0x21, 0x00, 0xF0, 0x0A, 0x3A, 0x8F, 0x00, 0x21, 0x00]);
        Poke(machine, 0x220B, [0xA2, 0x04, 0xA0, 0x00, 0x6B, 0xA2, 0x00, 0xA0, 0x00, 0x6B]);
        Extended(machine, 4, SendQueue, [4, 0, 0x00, 0x22, 0, 0]).Result.Should().Be(0);
        machine.Run(seconds: 0.5);
        Sent(printer).Should().Be("ONE,ONE,ONE,");
        machine.Bus.Peek(0x2100).Should().Be(0);
    }

    private static void Poke(Apple2gsMachine machine, uint address, ReadOnlySpan<byte> values)
    {
        for (int i = 0; i < values.Length; i++) { machine.Bus.Poke(address + (uint)i, values[i]).Should().BeTrue(); }
    }

    // Does a call of slot 1's extended interface, and gives its result word and the list after it.
    private static (int Result, byte[] Values) Extended(
        Apple2gsMachine machine,
        byte count,
        byte code,
        ReadOnlySpan<byte> values)
    {
        Poke(machine, List, [count, code, 0xFF, 0xFF, .. values]);
        (_, _, bool carry) = Call(machine, ExtendedInterface, (byte)(List & 0xFF), (byte)(List >> 8), 0);
        int result = machine.Bus.Peek(List + 2) | machine.Bus.Peek(List + 3) << 8;
        carry.Should().Be(result != 0 && machine.Bus.Version == Apple2gsRomVersion.Rom03);
        byte[] after = new byte[values.Length];
        for (int i = 0; i < after.Length; i++) { after[i] = machine.Bus.Peek(List + 4 + (uint)i); }
        return (result, after);
    }

    // Runs LDA #a, LDX #x, LDY #y, JSR to slot 1's entry and a JMP to itself.
    private static (byte A, byte X, bool Carry) Call(
        Apple2gsMachine machine,
        int entry,
        byte a = 0,
        byte x = 0xC1,
        byte y = 0x10)
    {
        byte low = machine.Bus.Peek(0xC100 + (uint)entry);
        Poke(machine, Program, [0xA9, a, 0xA2, x, 0xA0, y, 0x20, low, 0xC1, 0x4C, 0x09, 0x03]);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = new(
            Accumulator: 0,
            X: 0,
            Y: 0,
            StackPointer: 0x01FF,
            DirectPage: 0,
            DataBank: 0,
            ProgramBank: 0,
            ProgramCounter: 0x0300,
            Status: 0x30,
            Emulation: true);

        for (int i = 0; i < 100_000 && machine.Cpu.ProgramCounter != 0x309; i++) { machine.StepInstruction(); }
        machine.Cpu.ProgramCounter.Should().Be(0x309);
        return (
            (byte)machine.Processor.Registers.Accumulator,
            (byte)machine.Processor.Registers.X,
            (machine.Processor.Registers.Status & 1) != 0);
    }
}
