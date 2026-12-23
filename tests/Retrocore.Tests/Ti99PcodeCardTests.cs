// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  TI's P-Code card (<see cref="Ti99PcodeCard"/>): its ROMs, its GROMs' addresses and its CRU bits at <c>&gt;1F00</c>
///  and <c>&gt;1F80</c> [4 §6-7], with made-up images as no dumps are in the repository.
/// </summary>
[TestClass]
public class Ti99PcodeCardTests
{
    // The first bit address (>1F00 / 2) and the ROM half's (>1F80 / 2).
    private const ushort Page = Ti99PcodeCard.CardCruBase >> 1;
    private const ushort Half = (Ti99PcodeCard.CardCruBase + 0x80) >> 1;

    private const ushort ReadData = 0x5BFC;
    private const ushort ReadAddress = 0x5BFE;
    private const ushort WriteData = 0x5FFC;
    private const ushort WriteAddress = 0x5FFE;

    // The ROM at >4000 holds >40, the paged ROM's halves >50 and >60, and each GROM its number and the offset's low bits.
    private static Ti99PcodeCard Card()
    {
        byte[] rom = Filled(Ti99PcodeCard.RomSize, 0x40);
        byte[] paged = [.. Filled(Ti99PcodeCard.PagedRomSize / 2, 0x50), .. Filled(Ti99PcodeCard.PagedRomSize / 2, 0x60)];
        return new(rom, paged, [.. Enumerable.Range(0, Ti99PcodeCard.GromCount).Select(Grom)]);
    }

    private static byte[] Filled(int size, byte value)
    {
        byte[] bytes = new byte[size];
        Array.Fill(bytes, value);
        return bytes;
    }

    private static byte[] Grom(int number) =>
        [.. Enumerable.Range(0, Tmc0430.Size).Select(offset => (byte)((number << 4) | (offset & 0xF)))];

    private static void SetAddress(Ti99PcodeCard card, ushort address)
    {
        card.WriteMemory(WriteAddress, (byte)(address >> 8));
        card.WriteMemory(WriteAddress, (byte)address);
    }

    /// <summary>
    ///  Nothing answers until the bit at <c>&gt;1F00</c> is set; then the 4 KB ROM is at <c>&gt;4000</c> and the half of
    ///  the 8 KB ROM the bit at <c>&gt;1F80</c> picks at <c>&gt;5000</c>, the lower after RESET [4 §7.2].
    /// </summary>
    [TestMethod]
    public void TheRomsArePagedInByTheirCruBits()
    {
        Ti99PcodeCard card = Card();
        card.ReadMemory(0x4000).Should().BeNull();
        card.ReadMemory(0x5000).Should().BeNull();
        card.ReadMemory(ReadData).Should().BeNull();

        card.WriteCru(Page, value: true);
        card.IsDsrSelected.Should().BeTrue();
        card.ReadMemory(0x4000).Should().Be(0x40);
        card.ReadMemory(0x4FFF).Should().Be(0x40);
        card.ReadMemory(0x5000).Should().Be(0x50);
        card.ReadMemory(0x5BFB).Should().Be(0x50, "the ROM goes up to the GROMs' addresses");
        card.ReadMemory(0x5C00).Should().Be(0x50, "and on from them");
        card.ReadMemory(0x3FFF).Should().BeNull();
        card.ReadMemory(0x6000).Should().BeNull();

        card.WriteCru(Half, value: true);
        card.IsUpperHalfSelected.Should().BeTrue();
        card.ReadMemory(0x5000).Should().Be(0x60);
        card.ReadMemory(0x4000).Should().Be(0x40, "the 4 KB ROM isn't paged");

        card.PowerOn();
        card.ReadMemory(0x4000).Should().BeNull("RESET clears the latch");
        card.WriteCru(Page, value: true);
        card.ReadMemory(0x5000).Should().Be(0x50, "the ROM's half with it");
        card.ReadCru(Page).Should().BeNull("the card has no CRU input [4 §6.10]");
    }

    /// <summary>
    ///  A CRU write doesn't decode A10-A12, so the card's bits repeat every four while A09 is low, and none answers
    ///  while it is high (drawing 1039317; the PAL's CRUWT).
    /// </summary>
    [TestMethod]
    public void TheCruBitsRepeatEveryFour()
    {
        Ti99PcodeCard card = Card();
        card.WriteCru(Page + 28, value: true);
        card.IsDsrSelected.Should().BeTrue();
        card.WriteCru(Half + 4, value: true);
        card.IsUpperHalfSelected.Should().BeTrue();

        card.WriteCru(Page + 32, value: false);
        card.WriteCru(Half + 32, value: false);
        card.WriteCru(Page + 1, value: false);
        card.WriteCru(Half + 3, value: false);
        card.IsDsrSelected.Should().BeTrue("A09 is high at >1F40, and >1F02 is a spare bit");
        card.IsUpperHalfSelected.Should().BeTrue("A09 is high at >1FC0, and >1F86 is the LED's bit");

        card.WriteCru(Page + 4, value: false);
        card.IsDsrSelected.Should().BeFalse();
    }

    /// <summary>
    ///  The GROMs answer their four even addresses, 48 KB in parallel with an address that goes on by itself; the odd
    ///  bytes' cycles and a read at an address for writing don't move them [4 §7.3].
    /// </summary>
    [TestMethod]
    public void TheGromsReadThroughTheirAddresses()
    {
        Ti99PcodeCard card = Card();
        card.WriteCru(Page, value: true);
        SetAddress(card, 0xE003);
        card.PeekMemory(ReadData).Should().BeNull("a peek doesn't move the GROMs");
        card.ReadMemory(ReadData).Should().Be(0x73);
        card.ReadMemory(ReadData + 1).Should().Be(0xFF, "A15 keeps the odd byte's cycle from the GROMs");
        card.ReadMemory(ReadData).Should().Be(0x74);
        card.ReadMemory(WriteAddress).Should().Be(0xFF, "the read before a write selects neither ROM nor GROM");
        card.ReadMemory(WriteData).Should().Be(0xFF);
        card.WriteMemory(WriteAddress + 1, 0x12);
        card.ReadMemory(ReadData).Should().Be(0x75);

        card.WriteMemory(ReadData, 0x12);
        card.WriteMemory(ReadAddress, 0x12);
        card.ReadMemory(ReadData).Should().Be(0x76, "nor a write at an address for reading");
        card.WriteMemory(WriteData, 0x12);
        card.ReadMemory(ReadData).Should().Be(0x78, "a data write moves the address, and changes nothing");

        card.ReadMemory(ReadAddress).Should().Be(0xE0);
        card.ReadMemory(ReadAddress).Should().Be(0x0A, "the address reads back one on");

        SetAddress(card, 0x0000);
        card.ReadMemory(ReadData).Should().Be(0x00);
        SetAddress(card, 0x1800);
        card.ReadMemory(ReadData).Should().Be(0xFF, "nothing is above a GROM's 6 KB");

        SetAddress(card, 0x2001);
        card.WriteCru(Page, value: false);
        card.WriteMemory(WriteAddress, 0x40);
        card.ReadMemory(ReadData).Should().BeNull();
        card.WriteCru(Page, value: true);
        card.ReadMemory(ReadData).Should().Be(0x11, "the GROMs see nothing while the card is paged out");
    }

    /// <summary>
    ///  Images of another size are refused.
    /// </summary>
    [TestMethod]
    public void ImagesOfTheWrongSizeAreRefused()
    {
        byte[][] groms = [.. Enumerable.Range(0, Ti99PcodeCard.GromCount).Select(Grom)];
        Action shortRom = () => _ = new Ti99PcodeCard(new byte[0x800], new byte[Ti99PcodeCard.PagedRomSize], groms);
        shortRom.Should().Throw<ArgumentException>().WithMessage("*2048 bytes*");
        Action shortPaged = () => _ = new Ti99PcodeCard(new byte[Ti99PcodeCard.RomSize], new byte[0x1000], groms);
        shortPaged.Should().Throw<ArgumentException>().WithMessage("*4096 bytes*");
        Action fewGroms = () => _ = new Ti99PcodeCard(
            new byte[Ti99PcodeCard.RomSize],
            new byte[Ti99PcodeCard.PagedRomSize],
            groms[..7]);

        fewGroms.Should().Throw<ArgumentException>().WithMessage("*8 GROMs*");
    }

    /// <summary>
    ///  In the machine the card's ROMs are a memory area of their own while it is paged in, and its GROMs' addresses
    ///  have no memory to show.
    /// </summary>
    [TestMethod]
    public void TheRomsAreAMemoryAreaOfTheirOwn()
    {
        Ti99PcodeCard card = Card();
        Ti99Machine machine = new(new Ti99Roms(new byte[0x2000], new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size]));
        machine.Attach(new Ti99ExpansionBox(card));
        IMemoryInspection memory = machine;
        memory.KindOf(Ti99MemoryArea.PcodeDsr).Should().Be(MemoryKind.None);
        card.WriteCru(Page, value: true);
        memory.KindOf(Ti99MemoryArea.PcodeDsr).Should().Be(MemoryKind.Rom);
        memory.ReadArea(0x5000).Should().Be(Ti99MemoryArea.PcodeDsr);
        memory.KindAt(0x5000).Should().Be(MemoryKind.Rom);
        memory.KindAt(ReadData).Should().Be(MemoryKind.None);
    }
}
