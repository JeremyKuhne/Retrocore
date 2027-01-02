// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  Videx's Videoterm in slot 3 of a II Plus, running its own firmware.
/// </summary>
[TestClass]
public sealed class Apple2VideotermTests
{
    private const char ControlA = '\x01';
    private const int Dots = 9;
    private const int CharacterLines = 9;

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private static readonly Lazy<Apple2Roms> s_roms = new(() => SdkModules.BuildRoms(Apple2Model.IIPlus, s_inputs));
    private static readonly Lazy<(byte[] Firmware, byte[] Characters)> s_card = new(() =>
    {
        var (firmware, characters) = SdkModules.AssembleVideoterm(s_inputs);
        return (firmware.Sections[0].Bytes.ToArray(), characters.Sections[0].Bytes.ToArray());
    });

    /// <summary>
    ///  <c>PR#3</c> turns the card and its picture on, BASIC prints across its 80 columns, and Control-Z 1 goes back to
    ///  the Apple's own screen.
    /// </summary>
    [TestMethod]
    public void BasicPrintsInEightyColumns()
    {
        var (machine, card) = Start();
        machine.Bus.ShowsVideoterm.Should().BeFalse("nothing has turned it on");
        Type(machine, "PR#3\r");
        machine.Bus.ShowsVideoterm.Should().BeTrue();
        (card.Columns, card.Rows).Should().Be((80, 24));

        string line = new([.. Enumerable.Range(0, 70).Select(column => (char)('A' + (column % 26)))]);
        Type(machine, $"PRINT \"{line}\"\r");
        Screen(card).Should().Contain(line);
        Type(machine, "PRINT CHR$(26);1\r");
        machine.Bus.ShowsVideoterm.Should().BeFalse();
    }

    /// <summary>
    ///  Letters are capitals until Control-A, and then the shift wire tells which they are.
    /// </summary>
    [TestMethod]
    public void ControlATurnsLowercaseOn()
    {
        var (machine, card) = Start();
        Type(machine, "PR#3\r");
        Type(machine, "REM Hello\r");
        Screen(card).Should().Contain("REM HELLO");
        Type(machine, $"{ControlA}REM Mixed Case, No Pain\r");
        Screen(card).Should().Contain("REM Mixed Case, No Pain");
        Type(machine, "REM x^@]}\r");
        Screen(card).Should().Contain("REM xNPM}", "the carets and such are shifted letters, as on the real keyboard");
        Type(machine, $"{ControlA}PRINT 2^3\r");
        Screen(card).Should().Contain("PRINT 2^3");
    }

    /// <summary>
    ///  The screen scrolls by moving the 6845's start address, and the memory wraps.
    /// </summary>
    [TestMethod]
    public void TheScreenScrolls()
    {
        var (machine, card) = Start();
        Type(machine, "PR#3\r");
        Type(machine, "FOR I=1 TO 60:PRINT \"LINE \";I:NEXT\r");
        string[] rows = Rows(card);
        int last = Array.FindIndex(rows, row => row.StartsWith("LINE 60", StringComparison.Ordinal));
        last.Should().BeGreaterThan(15);
        for (int row = 0; row <= last; row++)
        {
            rows[row].TrimEnd().Should().Be($"LINE {60 - last + row}");
        }

        card.Crtc.StartAddress.Should().NotBe(0);
    }

    /// <summary>
    ///  The picture changes to the Apple's while the Apple shows graphics, mixed text too, and when annunciator 0 is off.
    /// </summary>
    [TestMethod]
    public void TheSoftSwitchFollowsTheModeAndTheAnnunciator()
    {
        Apple2Bus bus = Start().Machine.Bus;
        bus.Write(0xC051, value: 0);
        bus.ShowsVideoterm.Should().BeFalse();
        bus.Read(0xC059);
        bus.ShowsVideoterm.Should().BeTrue();
        bus.Write(0xC050, value: 0);
        bus.ShowsVideoterm.Should().BeFalse("graphics have the color burst");
        bus.Write(0xC053, value: 0);
        bus.ShowsVideoterm.Should().BeFalse("so does mixed text");
        bus.Write(0xC051, value: 0);
        bus.ShowsVideoterm.Should().BeTrue();
        bus.Write(0xC058, value: 0);
        bus.ShowsVideoterm.Should().BeFalse();

        bus.Write(0xC059, value: 0);
        bus.RemoveVideoterm();
        bus.ShowsVideoterm.Should().BeFalse("the card is out");
        bus.IsSlotFree(3).Should().BeTrue();
    }

    /// <summary>
    ///  Bits 2 and 3 of an access to the card's ports choose the 512 bytes at <c>$CC00</c>, and the 6845's two registers
    ///  are at every pair of them.
    /// </summary>
    [TestMethod]
    public void ThePortsChooseTheMemorysBank()
    {
        var (machine, card) = Start();
        Apple2Bus bus = machine.Bus;
        bus.Read(0xCFFF);
        bus.Read(0xC300);
        for (int bank = 0; bank < 4; bank++)
        {
            bus.Read((ushort)(0xC0B0 + (bank * 4)));
            bus.Write(0xCC00, (byte)(0x10 + bank));
            bus.Write(0xCDFF, (byte)(0x20 + bank));
        }

        for (int bank = 0; bank < 4; bank++)
        {
            card.Memory[bank * 0x200].Should().Be((byte)(0x10 + bank));
            card.Memory[(bank * 0x200) + 0x1FF].Should().Be((byte)(0x20 + bank));
            bus.Write((ushort)(0xC0B2 + (bank * 4)), value: 15);
            bus.Write((ushort)(0xC0B3 + (bank * 4)), (byte)(0x30 + bank));
            bus.Read(0xC0B1).Should().Be((byte)(0x30 + bank), "register 15 can be read");
            bus.Peek(0xCC00).Should().Be((byte)0x10, "the read before chose the first bank");
        }

        bus.Read(0xCFFF);
        bus.Peek(0xC800).Should().NotBe(s_card.Value.Firmware[0], "$CFFF turns the shared space off");
    }

    /// <summary>
    ///  Characters are 9 dots wide, the ninth as the eighth, bit 7 shows them in inverse, and the cursor inverts one.
    /// </summary>
    [TestMethod]
    public void CharactersAreDrawnNineDotsWide()
    {
        var (machine, card) = Start();
        Type(machine, "PR#3\r");
        Type(machine, "PRINT \"A\";CHR$(15);\"A\";CHR$(14);\"A\"\r");
        string[] rows = Rows(card);
        int row = Array.FindIndex(rows, text => text.StartsWith("AAA", StringComparison.Ordinal));
        row.Should().BePositive();

        uint[] pixels = Render(card);
        uint[] normal = Cell(pixels, row, column: 0);
        uint[] inverse = Cell(pixels, row, column: 1);
        Cell(pixels, row, column: 2).Should().Equal(normal);
        normal.Distinct().Should().HaveCount(2);
        for (int dot = 0; dot < normal.Length; dot++) { inverse[dot].Should().NotBe(normal[dot]); }

        byte[] glyph = s_card.Value.Characters[('A' * 16)..(('A' * 16) + CharacterLines)];
        uint lit = pixels.Max();
        for (int line = 0; line < CharacterLines; line++)
        {
            for (int dot = 0; dot < Dots; dot++)
            {
                bool on = (glyph[line] & (0x80 >> Math.Min(dot, 7))) != 0;
                (normal[(line * Dots) + dot] == lit).Should().Be(on, $"line {line}, dot {dot}");
            }
        }
    }

    /// <summary>
    ///  The card doesn't go in a IIe, whose slot 3 is its own, nor in with ROMs of the wrong size.
    /// </summary>
    [TestMethod]
    public void TheCardNeedsAFreeSlotThree()
    {
        Apple2Machine iie = new(Apple2Model.IIeEnhanced, SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
        ((Action)(() => Install(iie))).Should().Throw<InvalidOperationException>();
        Apple2Bus bus = new Apple2Machine(Apple2Model.IIPlus, s_roms.Value).Bus;
        ((Action)(() => bus.InstallVideoterm(new byte[10], new byte[2048]))).Should().Throw<ArgumentException>();
        ((Action)(() => bus.InstallVideoterm(new byte[1024], new byte[10]))).Should().Throw<ArgumentException>();
        bus.InstallVideoterm(new byte[1024], new byte[2048]);
        ((Action)(() => bus.InstallVideoterm(new byte[1024], new byte[2048]))).Should().Throw<InvalidOperationException>();
    }

    private static (Apple2Machine Machine, Apple2VideotermCard Card) Start()
    {
        Apple2Machine machine = new(Apple2Model.IIPlus, s_roms.Value);
        Apple2VideotermCard card = Install(machine);
        machine.Reset();
        Run(machine, 1_000_000);
        return (machine, card);
    }

    private static Apple2VideotermCard Install(Apple2Machine machine) =>
        machine.Bus.InstallVideoterm(s_card.Value.Firmware, s_card.Value.Characters);

    private static void Type(Apple2Machine machine, string text)
    {
        foreach (char character in text) { machine.Bus.QueueKey((byte)character); }
        for (int i = 0; i < 400 && machine.Bus.KeysWaiting > 0; i++) { Run(machine, 20_000); }
        machine.Bus.KeysWaiting.Should().Be(0);
        Run(machine, 1_500_000);
    }

    private static void Run(Apple2Machine machine, ulong cycles)
    {
        ulong end = machine.Bus.CycleCount + cycles;
        while (machine.Bus.CycleCount < end) { machine.StepCycle(); }
    }

    private static uint[] Render(Apple2VideotermCard card)
    {
        byte[] pixels = new byte[card.Width * card.Height * 4];
        card.Render(pixels, scanned: true);
        return MemoryMarshal.Cast<byte, uint>(pixels).ToArray();
    }

    // The dots of a character's cell, by lines.
    private static uint[] Cell(uint[] pixels, int row, int column) =>
    [
        .. Enumerable.Range(0, CharacterLines).SelectMany(line =>
            pixels.AsSpan((((row * CharacterLines) + line) * 720) + (column * Dots), Dots).ToArray())
    ];

    private static string[] Rows(Apple2VideotermCard card) =>
    [
        .. Enumerable.Range(0, card.Rows).Select(row => new string(
            [.. Enumerable.Range(0, card.Columns).Select(column => (char)(card.CodeAt(row, column) & 0x7F))]))
    ];

    private static string Screen(Apple2VideotermCard card) => string.Join('\n', Rows(card));
}
