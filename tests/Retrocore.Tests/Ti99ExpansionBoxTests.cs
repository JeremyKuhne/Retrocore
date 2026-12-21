// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The Peripheral Expansion System (<see cref="Ti99ExpansionBox"/>) on the I/O port: a card's DSR ROM paged in at
///  <c>&gt;4000</c> by its CRU block's first bit [3 B.1.6, D.3], and the 32K memory expansion's four segments
///  [4 §8.3, §10.7-10.9], with a made-up console ROM as no dumps are in the repository.
/// </summary>
[TestClass]
public class Ti99ExpansionBoxTests
{
    private const ushort Program = 0x0100;

    // RESET's vector (WP >8300, PC >0100), then the words of a program at >0100.
    private static Ti99Machine Machine(params ushort[] program)
    {
        byte[] rom = new byte[Ti99Bus.RomSize];
        rom[0] = 0x83;
        rom[2] = Program >> 8;
        rom[3] = Program & 0xFF;
        for (int i = 0; i < program.Length; i++)
        {
            rom[Program + (2 * i)] = (byte)(program[i] >> 8);
            rom[Program + (2 * i) + 1] = (byte)program[i];
        }

        return new(new Ti99Roms(rom, new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size]));
    }

    private static ushort Register(Ti99Machine machine, int register) =>
        (ushort)((machine.Console.Bus.Ram[2 * register] << 8) | machine.Console.Bus.Ram[(2 * register) + 1]);

    /// <summary>
    ///  A program selects the card at <c>&gt;1100</c> with <c>SBO 0</c>, reads its DSR ROM at <c>&gt;4000</c>,
    ///  deselects it and reads nothing there, then writes and reads the memory expansion at <c>&gt;A000</c>.
    /// </summary>
    [TestMethod]
    public void AProgramPagesInADsrAndUsesTheMemoryExpansion()
    {
        Ti99Machine machine = Machine(
            0x020C, 0x1100, // LI   R12,>1100
            0x1D00,         // SBO  0
            0xC060, 0x4000, // MOV  @>4000,R1
            0x1E00,         // SBZ  0
            0xC0A0, 0x4000, // MOV  @>4000,R2
            0x0203, 0x1234, // LI   R3,>1234
            0xC803, 0xA000, // MOV  R3,@>A000
            0xC120, 0xA000, // MOV  @>A000,R4
            0x10FF);        // JMP  $

        Ti99DsrTestCard card = new(0x1100, [0xAA, 0x55]);
        Ti99MemoryExpansion memory = new();
        machine.Attach(new Ti99ExpansionBox(card, memory));

        for (int i = 0; i < 10; i++)
        {
            machine.StepInstruction();
        }

        Register(machine, 1).Should().Be(0xAA55);
        Register(machine, 2).Should().Be(0xFFFF, "nothing answers >4000 with the DSR off");
        Register(machine, 4).Should().Be(0x1234);
        card.Outputs.Should().Equal((0, true), (0, false));
        card.IsDsrSelected.Should().BeFalse();
        memory.Ram.Span[0x2000].Should().Be(0x12, ">A000 follows >2000-3FFF's 8 KB");
        memory.Ram.Span[0x2001].Should().Be(0x34);
    }

    /// <summary>
    ///  The DSR ROM answers <c>&gt;4000</c>-<c>&gt;5FFF</c>, as far as its image reaches, only while the block's
    ///  first bit is on; the block is the 128 bits from its base, and a power-on turns the bit off.
    /// </summary>
    [TestMethod]
    public void ACardsDsrAnswersWhileItsBitIsOn()
    {
        Ti99Machine machine = Machine(0x10FF);
        byte[] rom = new byte[0x1000];
        rom[0] = 0xAA;
        rom[^1] = 0x77;
        Ti99DsrTestCard first = new(0x1100, rom);
        Ti99DsrTestCard second = new(0x1F00, [0x01]);
        Ti99ExpansionBox box = new(first, second);
        machine.Attach(box);
        IMachine host = machine;
        IMemoryInspection inspection = machine;

        box.ReadMemory(0x4000).Should().BeNull();
        inspection.KindAt(0x4000).Should().Be(MemoryKind.None);
        machine.Console.Bus.WriteCru(0x0880, value: true);
        box.ReadMemory(0x4000).Should().Be(0xAA);
        box.ReadMemory(0x4FFF).Should().Be(0x77);
        box.ReadMemory(0x5000).Should().BeNull(because: "the image is 4 KB");
        host.Peek(0x4000).Should().Be(0xAA);
        inspection.KindAt(0x4000).Should().Be(MemoryKind.Rom);
        inspection.KindAt(0x5000).Should().Be(MemoryKind.None, "past the image");

        machine.Console.Bus.ReadCru(0x0885).Should().BeTrue("the card's bit 5");
        box.ReadCru(0x0884).Should().BeNull();
        box.ReadCru(0x0905).Should().BeNull(because: "the block is 128 bits, >880->8FF");
        box.ReadCru(0x0F85).Should().BeTrue("the second card's bit 5");
        machine.Console.Bus.WriteCru(0x08FF, value: true);
        machine.Console.Bus.WriteCru(0x0900, value: true);
        first.Outputs.Should().Equal((0, true), (127, true));
        second.Outputs.Should().BeEmpty();

        machine.PowerOn();
        first.IsDsrSelected.Should().BeFalse();
        box.ReadMemory(0x4000).Should().BeNull();
    }

    /// <summary>
    ///  The memory expansion answers <c>&gt;2000</c>-<c>&gt;3FFF</c> and <c>&gt;A000</c>-<c>&gt;FFFF</c> and nothing
    ///  else; a debugger peeks and pokes it, and the console's power-on leaves it as it was.
    /// </summary>
    [TestMethod]
    public void TheMemoryExpansionIs8KAnd24K()
    {
        Ti99Machine machine = Machine(0x10FF);
        Ti99MemoryExpansion memory = new();
        machine.Attach(new Ti99ExpansionBox(memory));
        IMachine host = machine;
        IMemoryInspection inspection = machine;

        Ti99MemoryExpansion.OffsetOf(0x2000).Should().Be(0);
        Ti99MemoryExpansion.OffsetOf(0x3FFF).Should().Be(0x1FFF);
        Ti99MemoryExpansion.OffsetOf(0xA000).Should().Be(0x2000);
        Ti99MemoryExpansion.OffsetOf(0xFFFF).Should().Be(0x7FFF);
        Ti99MemoryExpansion.OffsetOf(0x1FFF).Should().Be(-1);
        Ti99MemoryExpansion.OffsetOf(0x4000).Should().Be(-1);
        Ti99MemoryExpansion.OffsetOf(0x9FFF).Should().Be(-1);

        machine.Console.Bus.Write(0x3FFE, Tms9900BusAccess.None, 0xBEEF);
        machine.Console.Bus.Write(0xFFFE, Tms9900BusAccess.None, 0xCAFE);
        machine.Console.Bus.Read(0x3FFE, Tms9900BusAccess.None, out ushort low);
        machine.Console.Bus.Read(0xFFFE, Tms9900BusAccess.None, out ushort high);
        low.Should().Be(0xBEEF);
        high.Should().Be(0xCAFE);
        memory.Ram.Span[0x1FFE].Should().Be(0xBE);
        memory.Ram.Span[0x7FFF].Should().Be(0xFE);
        memory.ReadMemory(0x5000).Should().BeNull();

        host.Peek(0xA000).Should().Be(0x00);
        host.Peek(0xFFFF).Should().Be(0xFE);
        inspection.KindAt(0x2000).Should().Be(MemoryKind.Ram);
        inspection.KindAt(0xC000).Should().Be(MemoryKind.Ram);
        inspection.KindAt(0x4000).Should().Be(MemoryKind.None);
        inspection.CanPoke(0xA000).Should().BeTrue();
        inspection.CanPoke(0x4000).Should().BeFalse();
        inspection.Poke(0xA000, 0x5A);
        memory.Ram.Span[0x2000].Should().Be(0x5A);

        machine.PowerOn();
        memory.Ram.Span[0x2000].Should().Be(0x5A, "the card takes no RESET");

        machine.Attach(box: null);
        inspection.CanPoke(0xA000).Should().BeFalse();
        inspection.KindAt(0xA000).Should().Be(MemoryKind.None);
        host.Peek(0xA000).Should().Be(0xFF);
    }

    /// <summary>
    ///  A card's CRU base is <c>&gt;1000</c> to <c>&gt;1F00</c> by <c>&gt;100</c> and its DSR ROM up to 8 KB, and two
    ///  cards in a box don't share a base or a card.
    /// </summary>
    [TestMethod]
    public void TheBoxRefusesCardsThatClash()
    {
        Action low = () => _ = new Ti99DsrTestCard(0x0F00, []);
        Action odd = () => _ = new Ti99DsrTestCard(0x1180, []);
        Action big = () => _ = new Ti99DsrTestCard(0x1100, new byte[0x2001]);
        low.Should().Throw<ArgumentOutOfRangeException>();
        odd.Should().Throw<ArgumentOutOfRangeException>();
        big.Should().Throw<ArgumentException>();

        Ti99DsrTestCard card = new(0x1100, []);
        Action same = () => _ = new Ti99ExpansionBox(card, new Ti99DsrTestCard(0x1100, []));
        Action twice = () => _ = new Ti99ExpansionBox(card, card);
        same.Should().Throw<ArgumentException>().WithMessage("*>1100*");
        twice.Should().Throw<ArgumentException>().WithMessage("*two slots*");

        Ti99ExpansionBox box = new(new Ti99MemoryExpansion(), card);
        box.Cards.Should().HaveCount(2);
        box.MemoryExpansion.Should().NotBeNull();
        box.ReadSpeech().Should().BeNull();
    }
}
