// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  A cartridge on the standard board: ROM at <c>&gt;6000</c>-<c>&gt;7FFF</c> [3 A.3] and GROMs 3-7 on the GROM lines
///  [5 §24.2.1.3] [10], from images of the address space.
/// </summary>
[TestClass]
public class Ti99CartridgeTests
{
    /// <summary>
    ///  The ROM answers its image's bytes from <c>&gt;6000</c> to a read and a peek, and nothing past them; writes
    ///  change nothing. The GROMs' image is cut into 8 KB of space per GROM, numbered from 3, each holding its first
    ///  6 KB. Images too large are refused.
    /// </summary>
    [TestMethod]
    public void HoldsItsImages()
    {
        byte[] rom = [0xAA, 0x01, 0x02, 0x03];
        byte[] groms = new byte[Tmc0430.Space + 10];
        groms[0] = 0x31;
        groms[Tmc0430.Size] = 0x99;
        groms[Tmc0430.Space] = 0x41;
        Ti99Cartridge cartridge = new(rom, groms);

        cartridge.Read(0x6000).Should().Be(0xAA);
        cartridge.Peek(0x6003).Should().Be(0x03);
        cartridge.Read(0x6004).Should().BeNull("past the ROM's image nothing drives the bus");
        cartridge.Write(0x6000, 0x55);
        cartridge.Read(0x6000).Should().Be(0xAA, "ROM ignores writes");

        cartridge.Groms.Select(grom => grom.Number).Should().Equal(3, 4);
        GromByte(cartridge.Groms, 0x6000).Should().Be(0x31);
        GromByte(cartridge.Groms, 0x7800).Should().Be(0xFF, "this model's GROM 3 drives nothing past its 6 KB");
        GromByte(cartridge.Groms, 0x8000).Should().Be(0x41, "GROM 4 starts 8 KB on");

        Action bigRom = () => _ = new Ti99Cartridge(new byte[Ti99Cartridge.RomSpace + 1], []);
        bigRom.Should().Throw<ArgumentException>().WithMessage("*8 KB*");
        Action bigGroms = () => _ = new Ti99Cartridge([], new byte[(5 * Tmc0430.Space) + 1]);
        bigGroms.Should().Throw<ArgumentException>().WithMessage("*at most 5 GROMs*");
    }

    /// <summary>
    ///  The paged board starts in its first bank; writing to <c>&gt;6002</c> selects the second and writing to
    ///  <c>&gt;6000</c> the first again (the Tech Pages, "Cartridge ROM"), any byte of the space by its A14 in this
    ///  model. A bank is the whole 8 KB. The standard board has only bank 0.
    /// </summary>
    [TestMethod]
    public void PagesItsBanks()
    {
        byte[] first = new byte[Ti99Cartridge.RomSpace];
        byte[] second = new byte[Ti99Cartridge.RomSpace];
        first[0] = 0x10;
        first[0x1000] = 0x11;
        second[0] = 0x20;
        second[0x1000] = 0x21;
        Ti99Cartridge cartridge = new(first, second, []);

        cartridge.Board.Should().Be(Ti99CartridgeBoard.Paged);
        cartridge.Bank.Should().Be(0);
        cartridge.Read(0x7000).Should().Be(0x11);
        cartridge.Write(0x6002, 0);
        cartridge.Bank.Should().Be(1);
        cartridge.Read(0x6000).Should().Be(0x20, "the whole 8 KB is the bank's");
        cartridge.Read(0x7000).Should().Be(0x21);
        cartridge.Write(0x6000, 0);
        cartridge.Peek(0x7000).Should().Be(0x11);
        cartridge.Write(0x7FFF, 0);
        cartridge.Bank.Should().Be(1, "A14 is set at >7FFF");
        cartridge.Write(0x7FFC, 0);
        cartridge.Bank.Should().Be(0);

        Ti99Cartridge standard = new(first, []);
        standard.Board.Should().Be(Ti99CartridgeBoard.Standard);
        standard.Write(0x6002, 0);
        standard.Bank.Should().Be(0, "the standard board doesn't page");
        Action bank = () => standard.Bank = 1;
        bank.Should().Throw<ArgumentOutOfRangeException>();
        Action big = () => _ = new Ti99Cartridge(first, new byte[Ti99Cartridge.RomSpace + 1], []);
        big.Should().Throw<ArgumentException>().WithMessage("*8 KB*");
    }

    /// <summary>
    ///  Mini Memory's board answers its ROM at <c>&gt;6000</c>-<c>&gt;6FFF</c> and its RAM at
    ///  <c>&gt;7000</c>-<c>&gt;7FFF</c>, which keeps what is written to it; the ROM ignores writes, and a RAM image is
    ///  4 KB or none (zeros). In the console the RAM is RAM in the memory view, the debugger can poke it, and a power
    ///  cycle keeps it, as the battery does.
    /// </summary>
    [TestMethod]
    public void HoldsMiniMemorysRam()
    {
        byte[] ram = new byte[Ti99Cartridge.MiniMemoryRamSize];
        ram[0xFFF] = 0x5A;
        Ti99Cartridge cartridge = Ti99Cartridge.MiniMemory([0xAB, 0xCD], [], ram);

        cartridge.Read(0x6001).Should().Be(0xCD);
        cartridge.Read(0x7FFF).Should().Be(0x5A);
        cartridge.Write(0x7000, 0x12);
        cartridge.Read(0x7000).Should().Be(0x12);
        cartridge.Ram.Span[0].Should().Be(0x12);
        cartridge.Write(0x6000, 0x99);
        cartridge.Read(0x6000).Should().Be(0xAB, "the ROM ignores writes");
        cartridge.Read(0x6002).Should().BeNull("past the ROM's image");
        Ti99Cartridge.MiniMemory([], [], []).Read(0x7123).Should().Be(0, "a RAM with no image is zeros");

        Action bigRom = () => Ti99Cartridge.MiniMemory(new byte[Ti99Cartridge.MiniMemoryRomSize + 1], [], []);
        bigRom.Should().Throw<ArgumentException>().WithMessage("*4 KB*");
        Action shortRam = () => Ti99Cartridge.MiniMemory([], [], new byte[10]);
        shortRam.Should().Throw<ArgumentException>().WithMessage("*RAM is 4 KB*");

        byte[] consoleGroms = new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size];
        Ti99Machine machine = new(new Ti99Roms(new byte[Ti99Bus.RomSize], consoleGroms));
        machine.Insert(cartridge);
        machine.PowerOn();
        IMemoryInspection memory = machine;
        memory.KindAt(0x7800).Should().Be(MemoryKind.Ram);
        memory.KindAt(0x6000).Should().Be(MemoryKind.Rom);
        memory.CanPoke(0x7800).Should().BeTrue();
        memory.CanPoke(0x6000).Should().BeFalse();
        memory.Poke(0x7800, 0x77);
        machine.Console.Bus.Read(0x7800, Tms9900BusAccess.None, out ushort word);
        word.Should().Be(0x7700);
        machine.PowerOn();
        machine.Console.Bus.Peek(0x7800).Should().Be(0x77, "the battery keeps the RAM over a power cycle");
    }

    /// <summary>
    ///  Plugged into the console, the cartridge's ROM answers bus cycles and peeks at <c>&gt;6000</c>, as ROM in the
    ///  memory view (on the paged board, the selected bank's), and its GROMs answer beside the console's; taken out,
    ///  the space is open again.
    /// </summary>
    [TestMethod]
    public void PlugsIntoTheConsole()
    {
        byte[] consoleGroms = new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size];
        Ti99Machine machine = new(new Ti99Roms(new byte[Ti99Bus.RomSize], consoleGroms));
        byte[] groms = new byte[Tmc0430.Size];
        groms[5] = 0x77;
        machine.Insert(new Ti99Cartridge([0x12, 0x34], groms));
        machine.PowerOn();

        Ti99Bus bus = machine.Console.Bus;
        bus.Read(0x6000, Tms9900BusAccess.None, out ushort word);
        word.Should().Be(0x1234, "the even byte is the most significant");
        bus.Peek(0x6001).Should().Be(0x34);
        bus.Groms.Should().HaveCount(4);
        GromByte(bus.Groms, 0x6005).Should().Be(0x77);
        ((IMemoryInspection)machine).KindAt(0x6000).Should().Be(MemoryKind.Rom);
        ((IMemoryInspection)machine).KindAt(0x6002).Should().Be(MemoryKind.None, "past the ROM's image");

        machine.Insert(new Ti99Cartridge([], [0x56], []));
        ((IMemoryInspection)machine).KindAt(0x6000).Should().Be(MemoryKind.None, "the first bank is empty");
        bus.Write(0x6002, Tms9900BusAccess.None, 0);
        ((IMemoryInspection)machine).KindAt(0x6000).Should().Be(MemoryKind.Rom, "the second bank answers");
        machine.PowerOn();
        machine.Cartridge?.Bank.Should().Be(0, "the board comes up in its first bank at power-on");

        machine.Insert(cartridge: null);
        bus.Peek(0x6000).Should().Be(0xFF);
        bus.Groms.Should().HaveCount(Ti99Roms.ConsoleGroms);
        ((IMemoryInspection)machine).KindAt(0x6000).Should().Be(MemoryKind.None);
    }

    /// <summary>
    ///  SUPER SPACE II's board starts in bank 0 of its RAM, and the manual's values written to CRU <c>&gt;0800</c>,
    ///  16 bits lowest first, select the four banks: <c>&gt;0002</c>, <c>&gt;0008</c>, <c>&gt;0020</c> and
    ///  <c>&gt;0080</c>. A power cycle selects bank 0 and keeps the RAM. The console sends the CRU's writes to the
    ///  cartridge, whose space is RAM in the memory view.
    /// </summary>
    [TestMethod]
    public void SuperSpaceBanksItsRamOnTheCru()
    {
        Ti99Machine machine = Console();
        Ti99Cartridge cartridge = Ti99Cartridge.SuperSpace(new byte[Tmc0430.Size], []);
        machine.Insert(cartridge);
        machine.PowerOn();
        Ti99Bus bus = machine.Console.Bus;
        cartridge.BankCount.Should().Be(4);
        cartridge.Ram.Length.Should().Be(0x8000);
        cartridge.Rom.IsEmpty.Should().BeTrue();

        ushort[] values = [0x0002, 0x0008, 0x0020, 0x0080];
        for (int bank = 0; bank < values.Length; bank++)
        {
            Load(bus, values[bank]);
            cartridge.Bank.Should().Be(bank);
            bus.Write(0x6000, Tms9900BusAccess.None, (ushort)(0x1100 * (bank + 1)));
            bus.Write(0x7FFE, Tms9900BusAccess.None, (ushort)(0x0011 * (bank + 1)));
        }

        cartridge.Ram.Span[0x2000].Should().Be(0x22);
        cartridge.Ram.Span[0x7FFF].Should().Be(0x44);
        Load(bus, 0);
        cartridge.Bank.Should().Be(3, "zeros select nothing in this model");
        bus.WriteCru(0x0400, value: true);
        bus.WriteCru(0x0409, value: true);
        cartridge.Bank.Should().Be(3, "an even bit and a bank past the fourth select nothing");
        bus.ReadCru(0x0401).Should().BeFalse("the board drives no CRUIN");

        machine.PowerOn();
        cartridge.Bank.Should().Be(0);
        bus.Peek(0x6000).Should().Be(0x11, "the battery keeps the RAM");
        IMemoryInspection memory = machine;
        memory.KindAt(0x6000).Should().Be(MemoryKind.Ram);
        memory.CanPoke(0x7FFF).Should().BeTrue();
        memory.CanPoke(0x8000 - 0x2001).Should().BeFalse();

        Action small = () => Ti99Cartridge.SuperSpace([], new byte[0x2000]);
        small.Should().Throw<ArgumentException>().WithMessage("*RAM is 32 KB*");
    }

    /// <summary>
    ///  The CRU-banked ROM board has up to eight 8 KB banks, bank n on bit 2n + 1 from CRU <c>&gt;0800</c>, and ignores
    ///  writes to its space.
    /// </summary>
    [TestMethod]
    public void TheCruBoardBanksItsRom()
    {
        Ti99Machine machine = Console();
        Ti99Cartridge cartridge = Ti99Cartridge.Banked(Ti99CartridgeBoard.PagedCru, Banks(8), []);
        machine.Insert(cartridge);
        for (int bank = 7; bank >= 0; bank--)
        {
            Load(machine.Console.Bus, (ushort)(2 << (2 * bank)));
            cartridge.Read(0x6000).Should().Be((byte)bank);
        }

        cartridge.Write(0x6002, 0);
        cartridge.Bank.Should().Be(0);
        ((IMemoryInspection)machine).KindAt(0x6000).Should().Be(MemoryKind.Rom);
    }

    /// <summary>
    ///  The latched boards select the bank whose number is written at <c>&gt;6000</c> plus twice it, as many bits of
    ///  it as the image needs: in the image's order on the 74LS378's and 74LS377's, and in the opposite order on the
    ///  74LS379's, so power-on is there the last bank. Past the banks of an image that isn't a power of two, nothing
    ///  answers.
    /// </summary>
    /// <param name="board">The board.</param>
    /// <param name="banks">The image's banks.</param>
    /// <param name="address">The address written.</param>
    /// <param name="expected">The bank selected.</param>
    [TestMethod]
    [DataRow(Ti99CartridgeBoard.Paged378, 64, 0x6000, 0)]
    [DataRow(Ti99CartridgeBoard.Paged378, 64, 0x6004, 2)]
    [DataRow(Ti99CartridgeBoard.Paged378, 64, 0x607F, 63)]
    [DataRow(Ti99CartridgeBoard.Paged378, 4, 0x600A, 1)]
    [DataRow(Ti99CartridgeBoard.Paged378, 1, 0x6002, 0)]
    [DataRow(Ti99CartridgeBoard.Paged377, 256, 0x61FE, 255)]
    [DataRow(Ti99CartridgeBoard.Paged379, 16, 0x6000, 15)]
    [DataRow(Ti99CartridgeBoard.Paged379, 16, 0x6002, 14)]
    [DataRow(Ti99CartridgeBoard.Paged379, 16, 0x601E, 0)]
    [DataRow(Ti99CartridgeBoard.Paged379, 2, 0x6002, 0)]
    public void TheLatchedBoardsSelectBanksByAddress(Ti99CartridgeBoard board, int banks, int address, int expected)
    {
        Ti99Cartridge cartridge = Ti99Cartridge.Banked(board, Banks(banks), []);
        int first = board is Ti99CartridgeBoard.Paged379 ? banks - 1 : 0;
        cartridge.Bank.Should().Be(first);
        cartridge.Bank = 0;
        cartridge.Write((ushort)address, 0xFF);
        cartridge.Bank.Should().Be(expected);
        cartridge.Read(0x7FFF).Should().Be((byte)expected);
        cartridge.PowerOn();
        cartridge.Bank.Should().Be(first);
    }

    /// <summary>
    ///  A latched image of three banks has a fourth number with nothing behind it; a board refuses more ROM than its
    ///  latch reaches, and only the boards with more than two banks are made this way.
    /// </summary>
    [TestMethod]
    public void TheLatchedBoardsCheckTheirSize()
    {
        Ti99Cartridge three = Ti99Cartridge.Banked(Ti99CartridgeBoard.Paged378, Banks(3), []);
        three.BankCount.Should().Be(3);
        three.Write(0x6006, 0);
        three.Read(0x6000).Should().BeNull();
        three.Write(0x6004, 0);
        three.Read(0x6000).Should().Be(2);

        (Ti99CartridgeBoard Board, int Kilobytes)[] sizes =
        [
            (Ti99CartridgeBoard.Paged379, 128),
            (Ti99CartridgeBoard.Paged378, 512),
            (Ti99CartridgeBoard.Paged377, 2048),
            (Ti99CartridgeBoard.PagedCru, 64)
        ];

        foreach ((Ti99CartridgeBoard board, int kilobytes) in sizes)
        {
            Ti99Cartridge.MaximumRom(board).Should().Be(kilobytes * 1024);
            Ti99Cartridge.Banked(board, new byte[kilobytes * 1024], []).BankCount.Should().Be(kilobytes / 8);
            Action big = () => Ti99Cartridge.Banked(board, new byte[(kilobytes * 1024) + 1], []);
            big.Should().Throw<ArgumentException>().WithMessage($"*at most {kilobytes:N0} KB*");
        }

        Action uneven = () => Ti99Cartridge.Banked(Ti99CartridgeBoard.Paged379, Banks(3), []);
        uneven.Should().Throw<ArgumentException>().WithMessage("*1, 2, 4, 8 or 16*");
        Action standard = () => Ti99Cartridge.Banked(Ti99CartridgeBoard.Standard, [], []);
        standard.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  An MBX cartridge keeps its first 4 KB at <c>&gt;6000</c>, under its RAM at <c>&gt;6C00</c>, and puts the bank
    ///  whose number is written to <c>&gt;6FFE</c> at <c>&gt;7000</c>; the number reads back from the RAM. The word
    ///  write a byte instruction makes writes <c>&gt;6FFF</c> too, which selects nothing.
    /// </summary>
    [TestMethod]
    public void AnMbxCartridgeBanksItsUpperHalf()
    {
        byte[] rom = new byte[Ti99Cartridge.MbxRomSize];
        for (int index = 0; index < rom.Length; index++) { rom[index] = (byte)(0xA0 + (index >> 12)); }
        Ti99Machine machine = Console();
        Ti99Cartridge cartridge = Ti99Cartridge.Mbx(rom, [], []);
        machine.Insert(cartridge);
        machine.PowerOn();
        Ti99Bus bus = machine.Console.Bus;
        bus.Peek(0x6BFF).Should().Be(0xA0);
        bus.Peek(0x6C00).Should().Be(0, "the RAM is over the ROM");
        bus.Peek(0x7C00).Should().Be(0xA0, "the first bank is there again at power-on");

        bus.Write(0x6FFE, Tms9900BusAccess.None, 0x0301);
        cartridge.Bank.Should().Be(3);
        bus.Peek(0x7000).Should().Be(0xA3);
        bus.Peek(0x6000).Should().Be(0xA0, "the first 4 KB stay");
        bus.Peek(0x6FFE).Should().Be(3, "the number reads back");
        bus.Write(0x6FF0, Tms9900BusAccess.None, 0x0101);
        cartridge.Bank.Should().Be(3);

        IMemoryInspection memory = machine;
        memory.KindAt(0x6C00).Should().Be(MemoryKind.Ram);
        memory.KindAt(0x6BFF).Should().Be(MemoryKind.Rom);
        memory.KindAt(0x7000).Should().Be(MemoryKind.Rom);
        memory.Poke(0x6FFE, 1);
        cartridge.Bank.Should().Be(3, "the debugger's change of the RAM isn't a write to the register");
        bus.Peek(0x6FFE).Should().Be(1);
        machine.PowerOn();
        cartridge.Bank.Should().Be(0);

        Ti99Cartridge ramAlone = Ti99Cartridge.Mbx([], [], new byte[Ti99Cartridge.MbxRamSize]);
        ramAlone.Read(0x6000).Should().BeNull();
        ramAlone.Read(0x6C00).Should().Be(0);
        Action big = () => Ti99Cartridge.Mbx(new byte[0x4001], [], []);
        big.Should().Throw<ArgumentException>().WithMessage("*at most 16 KB*");
    }

    /// <summary>
    ///  Emulated GROMs answer the 2 KB a TMC0430 leaves open, and their ROM is the paged board's when it has a second
    ///  bank.
    /// </summary>
    [TestMethod]
    public void EmulatedGromsFillTheirSpace()
    {
        byte[] groms = new byte[2 * Tmc0430.Space];
        groms[0x1FFF] = 0x5A;
        groms[0x3FFF] = 0xA5;
        Ti99Cartridge cartridge = Ti99Cartridge.EmulatedGroms([1], [2], groms);
        GromByte(cartridge.Groms, 0x7FFF).Should().Be(0x5A);
        GromByte(cartridge.Groms, 0x9FFF).Should().Be(0xA5);
        cartridge.Board.Should().Be(Ti99CartridgeBoard.Paged);
        cartridge.Write(0x6002, 0);
        cartridge.Read(0x6000).Should().Be(2);
        Ti99Cartridge.EmulatedGroms([1], [], groms).Board.Should().Be(Ti99CartridgeBoard.Standard);
        GromByte(new Ti99Cartridge([], groms).Groms, 0x7FFF).Should().Be(0xFF, "a TMC0430 holds 6 KB");
    }

    // A console with no code, for its bus.
    private static Ti99Machine Console() =>
        new(new Ti99Roms(new byte[Ti99Bus.RomSize], new byte[Ti99Roms.ConsoleGroms * Tmc0430.Size]));

    // A ROM of 8 KB banks, each full of its number.
    private static byte[] Banks(int count)
    {
        byte[] rom = new byte[count * Ti99Cartridge.RomSpace];
        for (int index = 0; index < rom.Length; index++) { rom[index] = (byte)(index / Ti99Cartridge.RomSpace); }
        return rom;
    }

    // Writes 16 bits at software's CRU address >0800, as LDCR does.
    private static void Load(Ti99Bus bus, ushort value)
    {
        for (int bit = 0; bit < 16; bit++) { bus.WriteCru((ushort)(0x0400 + bit), ((value >> bit) & 1) != 0); }
    }

    // Reads a byte of GROM space as the console does: the address high byte first, then the data, all the GROMs
    // seeing every access.
    private static byte GromByte(IReadOnlyList<Tmc0430> groms, ushort address)
    {
        foreach (Tmc0430 grom in groms)
        {
            grom.WriteAddress((byte)(address >> 8));
            grom.WriteAddress((byte)address);
        }

        byte? value = null;
        foreach (Tmc0430 grom in groms) { value = grom.ReadData() ?? value; }
        return value ?? 0xFF;
    }
}
