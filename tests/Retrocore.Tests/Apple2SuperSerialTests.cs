// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Devices;
using System.Text;
using ImageWriter = Retrocore.Machines.Chips.ImageWriter;
using ImageWriterModel = Retrocore.Machines.Chips.ImageWriterModel;

namespace Retrocore.Tests;

/// <summary>
///  The Super Serial Card in an Apple II: its ports, and its firmware, built from the SDK's source, printing and reading
///  for BASIC, the Monitor and Pascal.
/// </summary>
[TestClass]
public sealed class Apple2SuperSerialTests
{
    private const ushort Caller = 0x0300;
    private const char ControlA = '\u0001';
    private const char ControlI = '\t';

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private static readonly Lazy<Apple2Roms> s_roms = new(() => SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
    private static readonly Lazy<Apple2Roms> s_plusRoms = new(() => SdkModules.BuildRoms(Apple2Model.IIPlus, s_inputs));
    private static readonly Lazy<byte[]> s_firmware = new(() => SdkModules.AssembleSuperSerial(s_inputs).Sections[0].Bytes.ToArray());

    /// <summary>
    ///  The switches read at the ports that the manual gives, a 0 for each that is on, and both blocks at once at the
    ///  first.
    /// </summary>
    [TestMethod]
    public void SwitchesReadAtTheirPorts()
    {
        Apple2Machine machine = Machine();
        Apple2SuperSerialCard card = Install(machine, slot: 1, Apple2SuperSerialCard.SwitchesFor(communications: false, baud: 1200));
        machine.Bus.Read(0xC091).Should().Be(0x8E, "1200 baud is number 8, and SW1-5 is off for a printer");
        machine.Bus.Read(0xC092).Should().Be(0x78, "SW2-1, SW2-4 and SW2-5 are on, and Clear To Send is true");
        machine.Bus.Read(0xC090).Should().Be(0x8E & 0x78);
        machine.Bus.Read(0xC093).Should().Be(0xFF);
        machine.Bus.Read(0xC095).Should().Be(0x8E);
        card.SwitchBaudRate.Should().Be(1200);

        card.Switches = SuperSerialSwitches.None;
        machine.Bus.Read(0xC091).Should().Be(0xFF);
        machine.Bus.Read(0xC092).Should().Be(0xFE);
        card.Acia.ClearToSend = true;
        machine.Bus.Read(0xC092).Should().Be(0xFF);
        Apple2SuperSerialCard.SwitchesFor(communications: true, baud: 110).Should().NotHaveFlag(SuperSerialSwitches.OneStopBit);
        Apple2SuperSerialCard.SwitchesFor(communications: true, baud: 135).Should().HaveFlag(SuperSerialSwitches.OneStopBit);
        ((Action)(() => Apple2SuperSerialCard.SwitchesFor(communications: true, baud: 38400))).Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  An access to the card's page gives it the space from $C800, and one anywhere in $CFxx takes it back.
    /// </summary>
    [TestMethod]
    public void AnyAccessToTheLastPageReleasesTheSharedPages()
    {
        Apple2Machine machine = Machine();
        Install(machine, slot: 1, Apple2SuperSerialCard.SwitchesFor(communications: false));
        machine.Bus.ReadArea(0xC800).Should().Be(Apple2MemoryArea.None);
        machine.Bus.PeekArea(Apple2MemoryArea.CardRom, 0xC800, out _).Should().BeFalse();
        machine.Bus.Read(0xC100).Should().Be(s_firmware.Value[0x700]);
        machine.Bus.ReadArea(0xC800).Should().Be(Apple2MemoryArea.CardRom);
        machine.Bus.WriteArea(0xC800).Should().Be(Apple2MemoryArea.None);
        machine.Bus.PeekArea(Apple2MemoryArea.CardRom, 0xCEFE, out byte value).Should().BeTrue();
        value.Should().Be(s_firmware.Value[0x6FE]);
        machine.Bus.Read(0xCEFE).Should().Be(value);
        machine.Bus.ReadArea(0xC800).Should().Be(Apple2MemoryArea.CardRom);
        machine.Bus.Read(0xCF12).Should().Be(0xFF);
        machine.Bus.ReadArea(0xC800).Should().Be(Apple2MemoryArea.None);
    }

    /// <summary>
    ///  PR#1 prints what BASIC does, each line ended by a carriage return and the line feed that SW2-5 adds, at the
    ///  switches' rate; PR#0 stops it.
    /// </summary>
    /// <param name="plus">Whether the machine is a II Plus, whose processor and Monitor differ.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void PrintsFromBasic(bool plus)
    {
        Apple2Machine machine = Machine(plus);
        Apple2SuperSerialCard card = Install(machine, slot: 1, Apple2SuperSerialCard.SwitchesFor(communications: false));
        Prompt(machine);
        Type(machine, "10 PRINT \"HELLO\":PRINT 6*7\r20 PR#0\rPR#1\rRUN\rPRINT \"SCREEN\"\r");
        Drain(machine, card);
        string printed = Text(card);
        printed.Should().Contain("HELLO\r\n42\r\n").And.NotContain("SCREEN");
        card.Acia.BaudRate.Should().Be(9600);
        card.Acia.Control.Should().Be(0x1E, "8 data bits, 1 stop bit, 9600 baud");
        card.Acia.CyclesPerCharacter.Should().BeInRange(1062, 1064, "ten bits at 9600 baud");
    }

    /// <summary>
    ///  Control-I commands go to the card: a new rate, a line's width, and no line feeds.
    /// </summary>
    [TestMethod]
    public void ObeysThePrintersCommands()
    {
        Apple2Machine machine = Machine();
        Apple2SuperSerialCard card = Install(machine, slot: 2, Apple2SuperSerialCard.SwitchesFor(communications: false));
        Prompt(machine);
        Type(
            machine,
            "10 D$=CHR$(9)\r20 PR#2\r30 PRINT D$;\"8B\"\r40 PRINT D$;\"L D\"\r50 PRINT D$;\"40N\":PRINT D$;\"C E\"\r"
                + "60 FOR I=1 TO 50:PRINT \"*\";:NEXT:PRINT\r70 PR#0\rRUN\r");

        Drain(machine, card);
        card.Acia.BaudRate.Should().Be(1200, "command 8B is 1200 baud");
        Text(card).Should().EndWith($"{new string('*', 40)}\r{new string('*', 10)}\r");
    }

    /// <summary>
    ///  In communications mode IN#2 takes what comes down the line as typed, and what BASIC prints goes back.
    /// </summary>
    [TestMethod]
    public void ReadsFromTheLine()
    {
        Apple2Machine machine = Machine();
        Apple2SuperSerialCard card = Install(machine, slot: 2, Apple2SuperSerialCard.SwitchesFor(communications: true));
        Prompt(machine);
        Type(machine, "IN#2\r");
        Run(machine, 200_000);
        ISerialInput line = card.Device.Input ?? throw new AssertFailedException("The line takes no characters.");
        line.Send("PR#2\r"u8);
        Run(machine, 200_000);

        // The card has room for one character while BASIC prints its prompt, so the other end waits for it.
        line.Send("PRINT 6*7\r"u8);
        for (int i = 0; i < 200 && !Text(card).Contains("42\r", StringComparison.Ordinal); i++)
        {
            Run(machine, 50_000);
        }

        Text(card).Should().Contain("PRINT 6*7\r").And.Contain("42\r");
        line.Pending.Should().Be(0);
    }

    /// <summary>
    ///  With the firmware's look for a Control-S turned off by Control-A X D at the keyboard, a program sent all at once arrives whole:
    ///  each character waits until BASIC reads the line.
    /// </summary>
    [TestMethod]
    public void AProgramArrivesWholeWithTheHandshakeOff()
    {
        Apple2Machine machine = Machine();
        Apple2SuperSerialCard card = Install(machine, slot: 2, Apple2SuperSerialCard.SwitchesFor(communications: true));
        Prompt(machine);
        Type(machine, $"IN#2\r{ControlA}X D\r");
        Run(machine, 400_000);
        ISerialInput line = card.Device.Input ?? throw new AssertFailedException("The line takes no characters.");
        line.Send("PR#2\r"u8);
        Run(machine, 200_000);
        line.Send("10 A=6\r20 PRINT A*7\r30 PRINT \"DONE\"\rRUN\r"u8);
        for (int i = 0; i < 200 && !Text(card).Contains("DONE\r", StringComparison.Ordinal); i++)
        {
            Run(machine, 50_000);
        }

        Text(card).Should().Contain("42\r").And.Contain("DONE\r").And.NotContain("ERROR");
    }

    /// <summary>
    ///  Terminal mode, Control-A T, sends each key to the line.
    /// </summary>
    [TestMethod]
    public void TerminalModeSendsTheKeyboard()
    {
        Apple2Machine machine = Machine();
        Apple2SuperSerialCard card = Install(machine, slot: 2, Apple2SuperSerialCard.SwitchesFor(communications: true));
        Prompt(machine);
        Type(machine, $"IN#2\r{ControlA}T\r");
        Run(machine, 400_000);
        int before = Text(card).Length;
        Type(machine, "ATDT 555\r");
        Run(machine, 400_000);
        Text(card)[before..].Should().Be("ATDT 555\r");
    }

    /// <summary>
    ///  Pascal 1.1's entries, found by their offsets in the card's page, set the card up, write and read.
    /// </summary>
    [TestMethod]
    public void AnswersPascalsEntries()
    {
        Apple2Machine machine = Machine();
        Apple2SuperSerialCard card = Install(machine, slot: 2, Apple2SuperSerialCard.SwitchesFor(communications: true));
        machine.Bus.Peek(0xC205).Should().Be(0x38);
        machine.Bus.Peek(0xC207).Should().Be(0x18);
        machine.Bus.Peek(0xC20B).Should().Be(0x01);
        machine.Bus.Peek(0xC20C).Should().Be(0x31, "a serial card");

        Pascal(machine, entry: 0x0D).X.Should().Be(0);
        Pascal(machine, entry: 0x0F, a: (byte)'Z').X.Should().Be(0);
        Run(machine, 5000);
        Text(card).Should().Be("Z");

        Pascal(machine, entry: 0x10, a: 1).Status.HasFlag(StatusRegister.Carry).Should().BeFalse("nothing has come");
        card.Device.Input?.Send("Q"u8);
        Run(machine, 5000);
        Pascal(machine, entry: 0x10, a: 1).Status.HasFlag(StatusRegister.Carry).Should().BeTrue();
        ProcessorRegisters read = Pascal(machine, entry: 0x0E);
        read.Accumulator.Should().Be((byte)'Q');
        read.X.Should().Be(0);
    }

    /// <summary>
    ///  A long listing fills the ImageWriter's buffer, whose handshake holds the firmware up, and every character still
    ///  prints: the pages are those of a printer given the same characters with nothing lost.
    /// </summary>
    [TestMethod]
    public void AnImageWriterHoldsTheFirmwareUpWhileItPrints()
    {
        Apple2Machine machine = Machine();
        Apple2SuperSerialCard card = machine.Bus.InstallSuperSerial(
            slot: 1,
            s_firmware.Value,
            Apple2SuperSerialCard.SwitchesFor(communications: false),
            ImageWriterModel.ImageWriter);

        ImageWriter printer = card.ImageWriter ?? throw new AssertFailedException("The card has no ImageWriter.");
        machine.Devices.Should().Contain(printer.Device);
        printer.Device.Id.Should().Be("slot1printer");
        List<byte> sent = [];
        Action<byte> toPrinter = card.Acia.Transmitted ?? throw new AssertFailedException("The card sends nowhere.");
        card.Acia.Transmitted = value =>
        {
            sent.Add(value);
            toPrinter(value);
        };

        Prompt(machine);
        Type(machine, "10 PR#1:FOR I=1 TO 40:PRINT I;\" THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG\":NEXT:PRINT CHR$(12)\r20 PR#0\rRUN\r");
        bool held = false;
        byte[] pages = [];
        for (int i = 0; i < 3000 && pages.Length == 0; i++)
        {
            Run(machine, 20_000);
            held |= !printer.IsReady;
            // Each second.
            if (i % 50 == 0) { pages = printer.Device.TakeContents("PDF"); }
        }

        held.Should().BeTrue("the buffer holds 1K, and the lines are twice that");
        sent.Count(value => (value & 0x7F) == '\r').Should().Be(41, "40 lines and the last");

        ImageWriter other = new(ticksPerSecond: 1000);
        foreach (byte value in sent)
        {
            while (!other.IsReady) { other.Advance(100); }
            other.Receive(value);
        }

        byte[] others = [];
        for (int i = 0; i < 1000 && others.Length == 0; i++)
        {
            other.Advance(1000);
            others = other.Device.TakeContents("PDF");
        }

        pages.Length.Should().BeGreaterThan(1000);
        pages.AsSpan().SequenceEqual(others).Should().BeTrue("nothing was lost");
    }

    /// <summary>
    ///  A text file has the Apple's characters with bit 7 clear, and any other has the bytes the card sent.
    /// </summary>
    [TestMethod]
    public void ATextFileHasPlainText()
    {
        OutputDevice device = Install(Machine(), slot: 1, SuperSerialSwitches.None).Device;
        byte[] sent = [.. "HI\r"u8.ToArray().Select(value => (byte)(value | 0x80))];
        foreach ((string format, byte[] expected) in ((string, byte[])[])[("TXT", "HI\r"u8.ToArray()), ("BIN", sent)])
        {
            using MemoryStream file = new();
            foreach (byte value in sent[..1]) { device.Send(value); }
            device.Attach(file, "file", format);
            foreach (byte value in sent[1..]) { device.Send(value); }
            device.Flush();
            file.ToArray().Should().Equal(expected);
            device.Detach();
        }

        device.Watched = true;
        device.Send(sent[0]);
        device.TakeWatched().Should().Equal((byte)'H');
    }

    /// <summary>
    ///  SW2-6 connects the 6551's interrupt to the processor's.
    /// </summary>
    /// <param name="connected">Whether the switch is on.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void InterruptsAreASwitch(bool connected)
    {
        Apple2Machine machine = Machine();
        SuperSerialSwitches switches = Apple2SuperSerialCard.SwitchesFor(communications: true);
        if (!connected) { switches &= ~SuperSerialSwitches.Interrupts; }
        Apple2SuperSerialCard card = Install(machine, slot: 2, switches);
        machine.Bus.Write(0xC0AB, 0x1E);
        machine.Bus.Write(0xC0AA, 0x09);
        card.Acia.Receive((byte)'A');
        machine.StepCycle();
        machine.Processor.Signals.HasFlag(ProcessorSignals.InterruptRequest).Should().Be(connected);

        // Reading the status ends it.
        (machine.Bus.Read(0xC0A9) & 0x88).Should().Be(0x88);
        machine.StepCycle();
        machine.Processor.Signals.HasFlag(ProcessorSignals.InterruptRequest).Should().BeFalse();
        machine.Bus.RemoveSuperSerial(2);
        machine.Bus.ReadArea(0xC200).Should().Be(Apple2MemoryArea.None);
        ((Action)(() => machine.Bus.RemoveSuperSerial(2))).Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  Two cards work side by side, each with its own ids and its own turn at the shared pages.
    /// </summary>
    [TestMethod]
    public void TwoCardsWorkTogether()
    {
        Apple2Machine machine = Machine();
        Apple2SuperSerialCard first = Install(machine, slot: 1, Apple2SuperSerialCard.SwitchesFor(communications: false));
        Apple2SuperSerialCard second = Install(machine, slot: 2, Apple2SuperSerialCard.SwitchesFor(communications: true));
        machine.Devices.Select(device => device.Id).Should().Contain(["slot1serial", "slot2serial"]);
        Prompt(machine);
        Type(machine, "10 PR#1:PRINT \"ONE\":PR#2:PRINT \"TWO\":PR#1:PRINT \"THREE\":PR#0\rRUN\r");
        Drain(machine, first);
        Drain(machine, second);
        Text(first).Should().Be("ONE\r\nTHREE\r\n");
        Text(second).Should().Be("TWO\r");
        ((Action)(() => Install(machine, slot: 2, SuperSerialSwitches.None))).Should().Throw<InvalidOperationException>();
        ((Action)(() => machine.Bus.InstallSuperSerial(4, new byte[256], SuperSerialSwitches.None))).Should().Throw<ArgumentException>();
    }

    private static Apple2Machine Machine(bool plus = false) => plus
        ? new(Apple2Model.IIPlus, s_plusRoms.Value)
        : new(Apple2Model.IIeEnhanced, s_roms.Value);

    private static Apple2SuperSerialCard Install(Apple2Machine machine, int slot, SuperSerialSwitches switches) =>
        machine.Bus.InstallSuperSerial(slot, s_firmware.Value, switches);

    // Resets into BASIC's prompt.
    private static void Prompt(Apple2Machine machine)
    {
        machine.Reset();
        machine.Processor.StepCycle();
        machine.Bus.SetRam(auxiliary: false, 0x03F2, 0);
        Run(machine, 3_000_000);
    }

    private static void Type(Apple2Machine machine, string text)
    {
        foreach (char key in text) { machine.Bus.QueueKey((byte)key); }
    }

    private static void Run(Apple2Machine machine, int cycles)
    {
        for (int i = 0; i < cycles; i++) { machine.StepCycle(); }
    }

    // Runs until the typed keys are taken and the card has sent all it was given for a tenth of a second.
    private static void Drain(Apple2Machine machine, Apple2SuperSerialCard card)
    {
        int quiet = 0;
        int length = -1;
        for (int i = 0; i < 1000 && quiet < 5; i++)
        {
            Run(machine, 20_000);
            bool same = machine.Bus.KeysWaiting == 0 && card.Device.Held.Length == length;
            quiet = same ? quiet + 1 : 0;
            length = card.Device.Held.Length;
        }

        quiet.Should().Be(5, "the program ends");
    }

    private static string Text(Apple2SuperSerialCard card) =>
        Encoding.ASCII.GetString([.. card.Device.Held.ToArray().Select(value => (byte)(value & 0x7F))]);

    // Calls a Pascal 1.1 entry of slot 2's card by its offset, with X and Y as Pascal passes them.
    private static ProcessorRegisters Pascal(Apple2Machine machine, int entry, byte a = 0)
    {
        ushort address = (ushort)(0xC200 | machine.Bus.Peek((ushort)(0xC200 + entry)));
        byte[] code = [0xA2, 0xC2, 0xA0, 0x20, 0xA9, a, 0x20, (byte)address, (byte)(address >> 8), 0x4C, 0x09, 0x03];
        for (int i = 0; i < code.Length; i++) { machine.Bus.SetRam(auxiliary: false, (ushort)(Caller + i), code[i]); }
        for (int i = 0; i < 20 && !machine.Processor.IsInstructionBoundary; i++) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = Caller, StackPointer = 0xFF };
        for (int i = 0; i < 1_000_000; i++)
        {
            if (machine.Processor.IsInstructionBoundary && machine.Processor.Registers.ProgramCounter == Caller + 9)
            {
                return machine.Processor.Registers;
            }

            machine.StepCycle();
        }

        throw new AssertFailedException("The entry does not return.");
    }
}
