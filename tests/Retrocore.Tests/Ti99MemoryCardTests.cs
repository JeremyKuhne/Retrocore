// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  The TI-99/4A's memory cards other than TI's, as their documents give them, numbered as in
///  <c>docs/backlog/Ti99.md</c>: the Super AMS card [48] [49], Foundation's [50] and Myarc's [51].
/// </summary>
[TestClass]
public class Ti99MemoryCardTests
{
    private const ushort AmsBase = 0x1E00;

    private static Ti99Machine Machine(Ti99MemoryCard card)
    {
        Ti99Machine machine = new(new Ti99Roms(new byte[Ti99Bus.RomSize], new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size]));
        machine.Attach(new Ti99ExpansionBox(card));
        return machine;
    }

    private static ushort Read(Ti99Machine machine, ushort address)
    {
        machine.Console.Bus.Read(address, Tms9900BusAccess.None, out ushort value);
        return value;
    }

    private static void Write(Ti99Machine machine, ushort address, ushort value) =>
        machine.Console.Bus.Write(address, Tms9900BusAccess.None, value);

    // SBO or SBZ with the base in R12.
    private static void Cru(Ti99Machine machine, ushort cruBase, int bit, bool value) =>
        machine.Console.Bus.WriteCru((ushort)((cruBase >> 1) + bit), value);

    // AMSINI of [49]'s sidebar: the registers on, and each one's own number in both bytes of its word.
    private static void Initialize(Ti99Machine machine)
    {
        Cru(machine, AmsBase, 0, value: true);
        for (int register = 0; register < 16; register++)
        {
            Write(machine, (ushort)(0x4000 + (register * 2)), (ushort)(register * 0x0101));
        }
    }

    /// <summary>
    ///  The test program of [49]'s sidebar finds the card and counts its pages above 15: 48 with 256K, as the article
    ///  gives it, 16 and 112 with 128K and 512K, whose 9 and 41 frames of three pages it gives too, and 240 with
    ///  1 MB.
    /// </summary>
    /// <param name="kilobytes">The card's RAM.</param>
    /// <param name="expected">The pages above 15.</param>
    [TestMethod]
    [DataRow(128, 16)]
    [DataRow(256, 48)]
    [DataRow(512, 112)]
    [DataRow(1024, 240)]
    public void TheAmsArticlesTestCountsTheCardsPages(int kilobytes, int expected)
    {
        Ti99Machine machine = Machine(new Ti99AmsCard(kilobytes));
        Initialize(machine);
        Read(machine, 0x401E).Should().Be(0x0F0F, "the card is there");
        Cru(machine, AmsBase, 1, value: true);
        Write(machine, 0x401E, 0);
        Write(machine, 0xF000, 0);
        Write(machine, 0x401A, 0x8000);
        ushort page = 0x0F00;
        int found = 0;
        while (true)
        {
            page += 0x100;
            found++;
            Write(machine, 0x401C, page);
            Write(machine, 0xE000, page);
            if (Read(machine, 0xE000) != page) { break; }
            if (Read(machine, 0xF000) == Read(machine, 0xE000)) { break; }
            if (page >= 0x9000 && Read(machine, 0xD000) == Read(machine, 0xE000)) { break; }
        }

        (found - 1).Should().Be(expected);
    }

    /// <summary>
    ///  With the mapper off, the areas are pages 2, 3 and <c>&gt;A</c>-<c>&gt;F</c> whatever the registers hold; with
    ///  it on, each area is its register's page [48] [49]. The registers answer the DSR space only with bit 0 on, a
    ///  word's left byte staying, and RESET turns both bits off and leaves the RAM.
    /// </summary>
    [TestMethod]
    public void TheAmsCardMapsPages()
    {
        Ti99AmsCard card = new(256);
        Ti99Machine machine = Machine(card);
        IMemoryInspection inspection = machine;
        Read(machine, 0x4000).Should().Be(0xFFFF);
        inspection.KindAt(0x4000).Should().Be(MemoryKind.None);
        Write(machine, 0x3000, 0x1234);
        Write(machine, 0xA000, 0x5678);
        card.Ram.Span[0x3000].Should().Be(0x12);
        card.Ram.Span[0xA001].Should().Be(0x78);

        Initialize(machine);
        inspection.KindAt(0x4000).Should().Be(MemoryKind.Io);
        inspection.CanPoke(0x4000).Should().BeFalse();
        Write(machine, 0x4014, 0x0499);
        card.Pages[0xA].Should().Be(4, "the odd byte is written first");
        Read(machine, 0x5FF4).Should().Be(0x0404, "the registers repeat");
        Read(machine, 0xA000).Should().Be(0x5678, "the mapper is off");
        card.Description.Should().Be("the 256K Super AMS card (mapper off)");

        Cru(machine, AmsBase, 1, value: true);
        Cru(machine, AmsBase, 0, value: false);
        Read(machine, 0x4014).Should().Be(0xFFFF);
        Write(machine, 0x4014, 0x0700);
        Write(machine, 0xA000, 0xBEEF);
        card.Ram.Span[0x4000].Should().Be(0xBE);
        inspection.Poke(0xA001, 0x5A);
        card.Ram.Span[0x4001].Should().Be(0x5A);
        inspection.KindAt(0xA000).Should().Be(MemoryKind.Ram);
        card.Description.Should().Be("the 256K Super AMS card (pages >02 >03 and >04 >0B >0C >0D >0E >0F)");

        machine.PowerOn();
        card.IsMapping.Should().BeFalse();
        card.IsDsrSelected.Should().BeFalse();
        Read(machine, 0xA000).Should().Be(0x5678);
        card.Ram.Span[0x4000].Should().Be(0xBE);

        // The 74LS259 sees only A12-A14 of the block's bits.
        Cru(machine, AmsBase, 8, value: true);
        Read(machine, 0x4014).Should().Be(0x0404);
        Cru(machine, AmsBase, 2, value: false);
        card.IsDsrSelected.Should().BeTrue();

        Action size = () => _ = new Ti99AmsCard(64);
        size.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  A page the card has no RAM for reads as nothing and takes no poke: with 128K, <c>&gt;20</c>-<c>&gt;3F</c>, and
    ///  the pages repeat every <c>&gt;40</c>.
    /// </summary>
    [TestMethod]
    public void AnAmsPageWithoutRamIsNoMemory()
    {
        Ti99AmsCard card = new(128);
        Ti99Machine machine = Machine(card);
        IMemoryInspection inspection = machine;
        Initialize(machine);
        Cru(machine, AmsBase, 1, value: true);
        Write(machine, 0x4014, 0x2000);
        Write(machine, 0x4016, 0x5F00);
        Write(machine, 0xA000, 0x1234);
        Read(machine, 0xA000).Should().Be(0xFFFF);
        inspection.KindAt(0xA000).Should().Be(MemoryKind.None);
        inspection.CanPoke(0xA000).Should().BeFalse();
        Action poke = () => inspection.Poke(0xA000, 1);
        poke.Should().Throw<ArgumentException>();

        inspection.KindAt(0xB000).Should().Be(MemoryKind.Ram);
        inspection.Poke(0xB000, 0x5A);
        card.Ram.Span[0x1F000].Should().Be(0x5A);
    }

    /// <summary>
    ///  Bits 1 and 2 of a banked card's block are its bank's number, the first the least significant, and bits 3 and 4
    ///  too on Myarc's 512K [49] [50] [51]: every bank is its own 32K, and RESET selects the first.
    /// </summary>
    /// <param name="name">The card.</param>
    /// <param name="cruBase">Its CRU base.</param>
    /// <param name="banks">Its banks.</param>
    [TestMethod]
    [DataRow("foundation", 0x1E00, 4)]
    [DataRow("myarc", 0x1000, 4)]
    [DataRow("myarc", 0x1000, 16)]
    public void TheBankedCardsSwitchTheir32K(string name, int cruBase, int banks)
    {
        Ti99BankedMemoryCard card = name == "myarc"
            ? Ti99BankedMemoryCard.Myarc(large: banks == 16)
            : Ti99BankedMemoryCard.Foundation();

        Ti99Machine machine = Machine(card);
        card.CruBase.Should().Be((ushort)cruBase);
        for (int bank = 0; bank < banks; bank++)
        {
            Select(bank);
            card.Bank.Should().Be(bank);
            Write(machine, 0x2000, (ushort)(0x1000 + bank));
            Write(machine, 0xFFFE, (ushort)(0x2000 + bank));
        }

        for (int bank = 0; bank < banks; bank++)
        {
            Select(bank);
            Read(machine, 0x2000).Should().Be((ushort)(0x1000 + bank));
            Read(machine, 0xFFFE).Should().Be((ushort)(0x2000 + bank));
        }

        card.Description.Should().EndWith($"(bank {banks - 1} of 0-{banks - 1})");
        Cru(machine, (ushort)cruBase, 0, value: true);
        Read(machine, 0x4000).Should().Be(0xFFFF);
        ((IMemoryInspection)machine).KindAt(0x4000).Should().Be(MemoryKind.None);
        machine.PowerOn();
        Read(machine, 0x2000).Should().Be(0x1000);

        // LDCR with four bits from the block's second.
        void Select(int bank)
        {
            for (int bit = 0; bit < 4; bit++)
            {
                Cru(machine, (ushort)cruBase, bit + 1, (bank & (1 << bit)) != 0);
            }
        }
    }
}
