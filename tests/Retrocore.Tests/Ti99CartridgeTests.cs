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

        cartridge.IsPaged.Should().BeTrue();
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
        standard.IsPaged.Should().BeFalse();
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
