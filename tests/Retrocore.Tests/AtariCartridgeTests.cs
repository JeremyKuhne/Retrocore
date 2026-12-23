// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Machines;
using Retrocore.Machines.Atari;

namespace Retrocore.Tests;

/// <summary>
///  Cartridges and binary load files: the banking schemes, and real cartridges from MAME's <c>a800</c> list
///  (<c>%USERPROFILE%\Retrocore\atari8-media\extract\a800</c>).
/// </summary>
[TestClass]
public class AtariCartridgeTests
{
    // A ROM whose every 8 KB bank is filled with its number.
    private static byte[] Banks(int size)
    {
        byte[] rom = new byte[size];
        for (int i = 0; i < size; i++) { rom[i] = (byte)(i >> 13); }
        return rom;
    }

    // A cartridge's ROM from MAME's list, or inconclusive.
    // The zip has the set's clones too, each in a folder of its name.
    private static byte[] FromList(string set, string clone = "")
    {
        string zip = Path.Join(ExternalTestData.Root, "atari8-media", "extract", "a800", "a800", set + ".zip");
        if (!File.Exists(zip)) { Assert.Inconclusive($"MAME's {set} isn't at {zip}."); }
        using ZipArchive archive = ZipFile.OpenRead(zip);
        ZipArchiveEntry entry = archive.Entries.First(e => e.Length != 0
            && (Path.GetDirectoryName(e.FullName) ?? "") == clone);

        using Stream stream = entry.Open();
        using MemoryStream memory = new();
        stream.CopyTo(memory);
        return memory.ToArray();
    }

    /// <summary>
    ///  XEGS: the bank written to the control page shows at <c>$8000</c>, the last bank stays at <c>$A000</c>.
    /// </summary>
    [TestMethod]
    public void XegsBanksOnWrite()
    {
        AtariCartridge cartridge = new(Banks(0x8000), AtariCartridgeType.Xegs32);
        cartridge.Rd4.Should().BeTrue();
        cartridge.Rd5.Should().BeTrue();
        cartridge.Read(0xA123).Should().Be(3);
        cartridge.Read(0x8123).Should().Be(0);
        cartridge.Control(0xD500, 2);
        cartridge.Read(0x8123).Should().Be(2);
        cartridge.Control(0xD5FF, value: null);
        cartridge.Read(0x8123).Should().Be(2, "reads of the control page don't switch an XEGS cartridge");
    }

    /// <summary>
    ///  Williams: an access to <c>$D500-$D507</c> picks the bank, <c>$D508-$D50F</c> turns the cartridge off, and the
    ///  RAM under it shows.
    /// </summary>
    [TestMethod]
    public void WilliamsBanksAndTurnsOff()
    {
        AtariMachine machine = AtariMachineTests.Machine();
        AtariCartridge cartridge = new(Banks(0x10000), AtariCartridgeType.Williams64);
        machine = new(AtariMachineTests.Roms(), left: cartridge);
        AtariBus bus = machine.Bus;
        bus.Read(0xA000).Should().Be(0);
        bus.Read(0xD505);
        bus.Read(0xA000).Should().Be(5);
        bus.Read(0xD513);
        bus.Read(0xA000).Should().Be(3, "the cartridge doesn't decode A4 to A7");
        bus.Write(0xD508, 0);
        cartridge.Rd5.Should().BeFalse();
        bus.Area(0xA000).Should().Be(AtariMemoryArea.Ram);
        bus.Write(0xA000, 0x42);
        bus.Read(0xA000).Should().Be(0x42);
        bus.Read(0xD502);
        bus.Read(0xA000).Should().Be(2, "the cartridge covers the RAM again");
    }

    /// <summary>
    ///  Atarimax 128 KB, Express and OSS: their control page schemes.
    /// </summary>
    [TestMethod]
    public void OtherSchemesSwitch()
    {
        AtariCartridge atarimax = new(Banks(0x20000), AtariCartridgeType.Atarimax128);
        atarimax.Control(0xD50C, value: null);
        atarimax.Read(0xA000).Should().Be(12);
        atarimax.Control(0xD510, value: null);
        atarimax.Rd5.Should().BeFalse();

        AtariCartridge express = new(Banks(0x10000), AtariCartridgeType.Express64);
        express.Control(0xD571, value: null);
        express.Read(0xA000).Should().Be(6, "Express inverts the bank number");
        express.Control(0xD500, value: null);
        express.Read(0xA000).Should().Be(6, "Express answers only at $D570-$D57F");

        byte[] oss = new byte[0x4000];
        for (int i = 0; i < oss.Length; i++) { oss[i] = (byte)(i >> 12); }
        AtariCartridge oss091 = new(oss, AtariCartridgeType.Oss091);
        oss091.Read(0xB000).Should().Be(0, "the first 4 KB is fixed at $B000");
        oss091.Control(0xD501, value: null);
        oss091.Read(0xA000).Should().Be(3);
        oss091.Control(0xD509, value: null);
        oss091.Read(0xA000).Should().Be(2);
        oss091.Control(0xD508, value: null);
        oss091.Rd5.Should().BeFalse();
    }

    /// <summary>
    ///  OSS's two-chip cartridges: an access chooses one of three 4 KB banks at <c>$A000</c> or two, which AND, and the
    ///  034M's and 043M's differ only in the order of two of them.
    /// </summary>
    /// <param name="type">The hardware.</param>
    /// <param name="second">The second 4 KB's place in the ROM.</param>
    /// <param name="third">The third's.</param>
    [TestMethod]
    [DataRow(AtariCartridgeType.Oss043, 1, 2)]
    [DataRow(AtariCartridgeType.Oss034, 2, 1)]
    public void OssTwoChips(AtariCartridgeType type, int second, int third)
    {
        byte[] contents = [0xF0, 0x3C, 0x55, 0xC7];
        byte[] rom = new byte[0x4000];
        for (int i = 0; i < rom.Length; i++) { rom[i] = contents[i >> 12]; }
        AtariCartridge cartridge = new(rom, type);
        byte[] expected =
        [
            contents[0],
            (byte)(contents[0] & contents[third]),
            0xFF,
            contents[third],
            contents[second],
            (byte)(contents[second] & contents[third]),
            0xFF,
            contents[third]
        ];

        cartridge.Read(0xA123).Should().Be(contents[0]);
        for (int access = 0; access < 8; access++)
        {
            cartridge.Control((ushort)(0xD500 | access), value: null);
            cartridge.Read(0xA123).Should().Be(expected[access], $"$D50{access} chooses it");
            cartridge.Read(0xB123).Should().Be(contents[3], "the last 4 KB is fixed");
            cartridge.Control((ushort)(0xD508 | access), value: null);
            cartridge.Rd5.Should().BeFalse();
        }
    }

    /// <summary>
    ///  The types that choose 8 KB at <c>$A000</c> by the address accessed, or by the byte written.
    /// </summary>
    /// <param name="type">The hardware.</param>
    /// <param name="size">The ROM's size.</param>
    /// <param name="start">The bank at power-on.</param>
    /// <param name="address">A control page address.</param>
    /// <param name="value">The byte written there, or -1 for a read.</param>
    /// <param name="bank">The bank it chooses, or -1 when it turns the cartridge off.</param>
    [TestMethod]
    [DataRow(AtariCartridgeType.SpartaDos64, 0x10000, 7, 0xD5E0, -1, 7)]
    [DataRow(AtariCartridgeType.SpartaDos64, 0x10000, 7, 0xD5E5, 0, 2)]
    [DataRow(AtariCartridgeType.SpartaDos64, 0x10000, 7, 0xD5E8, -1, -1)]
    [DataRow(AtariCartridgeType.SpartaDos64, 0x10000, 7, 0xD5F1, -1, 7)]
    [DataRow(AtariCartridgeType.SpartaDos128, 0x20000, 7, 0xD5E1, -1, 14)]
    [DataRow(AtariCartridgeType.SpartaDos128, 0x20000, 7, 0xD5F1, 0, 6)]
    [DataRow(AtariCartridgeType.SpartaDos128, 0x20000, 7, 0xD5FC, -1, -1)]
    [DataRow(AtariCartridgeType.SpartaDos128, 0x20000, 7, 0xD501, -1, 7)]
    [DataRow(AtariCartridgeType.Turbosoft64, 0x10000, 0, 0xD50D, -1, 5)]
    [DataRow(AtariCartridgeType.Turbosoft128, 0x20000, 0, 0xD50D, 0, 13)]
    [DataRow(AtariCartridgeType.Turbosoft128, 0x20000, 0, 0xD510, -1, -1)]
    [DataRow(AtariCartridgeType.Atrax128, 0x20000, 0, 0xD533, 0x4D, 13)]
    [DataRow(AtariCartridgeType.Atrax128, 0x20000, 0, 0xD50D, -1, 0)]
    [DataRow(AtariCartridgeType.Atrax128, 0x20000, 0, 0xD500, 0x80, -1)]
    [DataRow(AtariCartridgeType.ADawliah32, 0x8000, 0, 0xD5C7, -1, 1)]
    [DataRow(AtariCartridgeType.OldAtarimax1024, 0x100000, 127, 0xD503, 0, 3)]
    [DataRow(AtariCartridgeType.Atarimax1024, 0x100000, 0, 0xD57E, -1, 126)]
    [DataRow(AtariCartridgeType.Atarimax1024, 0x100000, 0, 0xD580, -1, -1)]
    public void ControlPageChoosesTheBank(AtariCartridgeType type, int size, int start, int address, int value, int bank)
    {
        AtariCartridge cartridge = new(Banks(size), type);
        cartridge.Rd4.Should().BeFalse();
        cartridge.Rd5.Should().BeTrue();
        cartridge.Read(0xA000).Should().Be((byte)start);
        bool changed = cartridge.Control((ushort)address, value < 0 ? null : (byte)value);
        changed.Should().Be(bank < 0);
        cartridge.Rd5.Should().Be(bank >= 0);
        if (bank >= 0) { cartridge.Read(0xBFFF).Should().Be((byte)bank); }
    }

    /// <summary>
    ///  Phoenix and Blizzard cartridges turn off at any access to the control page, and stay off until power-on.
    /// </summary>
    [TestMethod]
    public void PhoenixAndBlizzardTurnOffForGood()
    {
        AtariCartridge blizzard = new(Banks(0x4000), AtariCartridgeType.Blizzard16);
        blizzard.Read(0x8000).Should().Be(0);
        blizzard.Read(0xA000).Should().Be(1);
        foreach (AtariCartridge cartridge in new[] { blizzard, new(Banks(0x2000), AtariCartridgeType.Phoenix8) })
        {
            cartridge.Rd4.Should().Be(cartridge == blizzard);
            cartridge.Rd5.Should().BeTrue();
            cartridge.Control(0xD5C3, value: null).Should().BeTrue();
            cartridge.Rd4.Should().BeFalse();
            cartridge.Rd5.Should().BeFalse();
            cartridge.Control(0xD500, 0).Should().BeFalse("nothing turns it on again");
            cartridge.Reset();
            cartridge.Rd5.Should().BeTrue();
        }
    }

    /// <summary>
    ///  Ultracart counts through its four banks, off, and the first again.
    /// </summary>
    [TestMethod]
    public void UltracartCounts()
    {
        AtariCartridge cartridge = new(Banks(0x8000), AtariCartridgeType.Ultracart32);
        for (int access = 0; access < 10; access++)
        {
            cartridge.Rd5.Should().Be(access % 5 != 4);
            if (cartridge.Rd5) { cartridge.Read(0xA000).Should().Be((byte)(access % 5)); }
            cartridge.Control(0xD500, value: null);
        }
    }

    /// <summary>
    ///  aDawliah counts through its four banks without turning off.
    /// </summary>
    [TestMethod]
    public void ADawliahCountsWithoutTurningOff()
    {
        AtariCartridge cartridge = new(Banks(0x8000), AtariCartridgeType.ADawliah32);
        for (int access = 0; access < 9; access++)
        {
            cartridge.Rd5.Should().BeTrue();
            cartridge.Read(0xA000).Should().Be((byte)(access % 4));
            cartridge.Control(0xD5FF, value: null).Should().BeFalse();
        }
    }

    /// <summary>
    ///  The MegaCart chooses all 16 KB by the byte written, and the switchable XEGS boards the lower 8 KB; both turn off
    ///  with its high bit, and on again without it.
    /// </summary>
    /// <param name="first">The type of the smallest size.</param>
    /// <param name="number">Its number in a <c>.car</c> header.</param>
    /// <param name="size">The smallest size.</param>
    /// <param name="sizes">How many sizes there are, each twice the one before.</param>
    [TestMethod]
    [DataRow(AtariCartridgeType.MegaCart16, 26, 0x4000, 7)]
    [DataRow(AtariCartridgeType.SwitchableXegs32, 33, 0x8000, 6)]
    public void SwitchableCartridgesTurnOff(AtariCartridgeType first, int number, int size, int sizes)
    {
        for (int i = 0; i < sizes; i++, size *= 2)
        {
            byte[] car = [.. "CART"u8, 0, 0, 0, (byte)(number + i), .. new byte[8], .. Banks(size)];
            AtariCartridge cartridge = AtariCartridge.Load(car);
            cartridge.Type.Should().Be(first + i);
            bool mega = first == AtariCartridgeType.MegaCart16;
            int banks = size / 0x2000;
            int bank = (mega ? banks / 2 : banks) - 1;
            (cartridge.Rd4, cartridge.Rd5, cartridge.Read(0x8000)).Should().Be((true, true, (byte)0));
            cartridge.Control(0xD5A5, (byte)bank).Should().BeFalse();
            cartridge.Read(0x9FFF).Should().Be((byte)(mega ? banks - 2 : banks - 1));
            cartridge.Read(0xA000).Should().Be((byte)(banks - 1));
            cartridge.Control(0xD500, value: null).Should().BeFalse("only writes count");
            cartridge.Control(0xD500, 0x80).Should().BeTrue();
            (cartridge.Rd4, cartridge.Rd5).Should().Be((false, false));
            cartridge.Control(0xD500, 0).Should().BeTrue();
            (cartridge.Rd4, cartridge.Rd5, cartridge.Read(0x8000)).Should().Be((true, true, (byte)0));
        }
    }

    /// <summary>
    ///  Corina's window shows either half of its memory, whose second half is RAM on one board, or its EEPROM, and a raw
    ///  image's size tells which board it is.
    /// </summary>
    /// <param name="type">The hardware.</param>
    /// <param name="size">The image's size.</param>
    [TestMethod]
    [DataRow(AtariCartridgeType.Corina, 0x102000)]
    [DataRow(AtariCartridgeType.CorinaRam, 0x82000)]
    public void CorinaWindows(AtariCartridgeType type, int size)
    {
        AtariCartridge cartridge = AtariCartridge.Load(Banks(size));
        cartridge.Type.Should().Be(type);
        byte[] car = [.. "CART"u8, 0, 0, 0, (byte)type, .. new byte[8], .. Banks(size)];
        AtariCartridge.Load(car).Type.Should().Be(type);
        AtariBus bus = new AtariMachine(AtariMachineTests.Roms(), left: cartridge).Bus;
        (bus.Read(0x8000), bus.Read(0xBFFF)).Should().Be(((byte)0, (byte)1));
        bus.Write(0xD501, 0x05);
        bus.Read(0x8000).Should().Be(0, "it answers only at $D500");
        bus.Write(0xD500, 0x1F);
        (bus.Read(0x8000), bus.Read(0xA000)).Should().Be(((byte)62, (byte)63));
        bus.Write(0x8000, 0x42);
        bus.Read(0x8000).Should().Be(62, "the first half is flash memory");

        bus.Write(0xD500, 0x23);
        bus.Write(0x8123, 0x42);
        bus.Read(0x8123).Should().Be((byte)(type == AtariCartridgeType.CorinaRam ? 0x42 : 70));
        bus.Write(0xD500, 0x24);
        bus.Read(0x8123).Should().Be((byte)(type == AtariCartridgeType.CorinaRam ? 0xFF : 72), "another bank");

        bus.Write(0xD500, 0x40);
        bus.Read(0x8000).Should().Be((byte)((size >> 13) - 1), "the image ends with the EEPROM's contents");
        bus.Write(0xA456, 0x99);
        bus.Read(0x8456).Should().Be(0x99, "its 8 KB shows twice");
        cartridge.Reset();
        bus.Write(0xD500, 0x40);
        bus.Read(0x8456).Should().Be(0x99, "it keeps its contents with the power off");

        bus.Write(0xD500, 0x80);
        bus.Area(0x8000).Should().Be(AtariMemoryArea.Ram);
        bus.Area(0xA000).Should().Be(AtariMemoryArea.Ram);
    }

    /// <summary>
    ///  Telelink II is known by its contents, and keeps its numbers in an X2212: it finds a new one erased, and what it
    ///  stores there survives the power going off.
    /// </summary>
    [TestMethod]
    public void TelelinkKeepsItsNumbers()
    {
        AtariCartridge cartridge = AtariCartridge.Load(FromList("telelnk2"));
        cartridge.Type.Should().Be(AtariCartridgeType.Telelink2);
        AtariBus bus = new AtariMachine(AtariMachineTests.Roms(), left: cartridge).Bus;
        bus.Read(0xD501);
        bus.Read(0x9000).Should().Be(0xFF);
        bus.Write(0x9012, 0x35);
        bus.Read(0x9012).Should().Be(0xF5, "it is four bits wide");
        bus.Read(0x9F12).Should().Be(0xF5, "it repeats every 256 bytes");
        bus.Read(0xD501);
        bus.Read(0x9012).Should().Be(0xFF, "a recall brings back what was stored");
        bus.Write(0x9012, 0x35);
        bus.Write(0xD502, 0);
        bus.Write(0x9012, 0x03);
        cartridge.Reset();
        bus.Read(0xD501);
        bus.Read(0x9012).Should().Be(0xF5);
    }

    /// <summary>
    ///  A SpartaDOS X cartridge shows the cartridge on top at <c>$D5E8-$D5EB</c>, with its lines and banks, and nothing at
    ///  <c>$D5EC-$D5EF</c>.
    /// </summary>
    [TestMethod]
    public void SpartaDosShowsTheCartridgeOnTop()
    {
        byte[] top = new byte[0x8000];
        for (int i = 0; i < top.Length; i++) { top[i] = (byte)(0x80 | (i >> 13)); }
        AtariCartridge plugged = new(top, AtariCartridgeType.Xegs32);
        AtariCartridge cartridge = new(Banks(0x10000), AtariCartridgeType.SpartaDos64, plugged);
        AtariBus bus = new AtariMachine(AtariMachineTests.Roms(), left: cartridge).Bus;
        bus.Area(0x8000).Should().Be(AtariMemoryArea.Ram);
        bus.Read(0xA000).Should().Be(7);
        bus.Write(0xD5E9, 2);
        (bus.Read(0x8000), bus.Read(0xA000)).Should().Be(((byte)0x82, (byte)0x83), "it sees the control page too");
        bus.Read(0xD5EC);
        bus.Area(0x8000).Should().Be(AtariMemoryArea.Ram);
        bus.Area(0xA000).Should().Be(AtariMemoryArea.Ram);
        bus.Read(0xD5E0);
        bus.Area(0x8000).Should().Be(AtariMemoryArea.Ram);
        bus.Read(0xA000).Should().Be(7);

        Action other = () => _ = new AtariCartridge(Banks(0x8000), AtariCartridgeType.Xegs32, plugged);
        other.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  SpartaDOS X's <c>CAR</c> starts the BASIC cartridge on top of it.
    /// </summary>
    /// <param name="set">MAME's set name.</param>
    /// <param name="type">The cartridge's hardware.</param>
    [TestMethod]
    [DataRow("spart422", AtariCartridgeType.SpartaDos64)]
    [DataRow("spart447", AtariCartridgeType.SpartaDos128)]
    public void SpartaDosStartsBasicOnTop(string set, AtariCartridgeType type)
    {
        AtariCartridge basic = AtariMachineTests.Basic('C');
        AtariCartridge cartridge = new(FromList(set), type, basic);
        AtariMachine machine = new(AtariMachineTests.Roms(), left: cartridge);
        machine.RunFor(TimeSpan.FromSeconds(12));
        AtariMachineTests.Type(machine, "CAR\r");
        machine.RunFor(TimeSpan.FromSeconds(5));
        AtariMachineTests.Type(machine, "PRINT 6*7\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        string text = string.Join('\n', machine.ReadTextScreen());
        text.Should().Contain("READY").And.Contain("42");
        cartridge.ShowsPlugged.Should().BeTrue();
    }

    /// <summary>
    ///  SIC! chooses 16 KB and maps each half by the byte written.
    /// </summary>
    /// <param name="type">The hardware.</param>
    /// <param name="size">The ROM's size.</param>
    /// <param name="bank">The bank chosen.</param>
    [TestMethod]
    [DataRow(AtariCartridgeType.Sic128, 0x20000, 5)]
    [DataRow(AtariCartridgeType.Sic256, 0x40000, 13)]
    [DataRow(AtariCartridgeType.Sic512, 0x80000, 29)]
    public void SicMapsEachHalf(AtariCartridgeType type, int size, int bank)
    {
        AtariCartridge cartridge = new(Banks(size), type);
        cartridge.Rd4.Should().BeFalse();
        cartridge.Read(0xA000).Should().Be(1);
        cartridge.Control(0xD520, 0x3D);
        cartridge.Rd4.Should().BeFalse("it answers only at $D500-$D51F");
        cartridge.Control(0xD51F, 0x3D);
        cartridge.Rd4.Should().BeTrue();
        cartridge.Rd5.Should().BeTrue();
        cartridge.Read(0x8000).Should().Be((byte)(bank * 2));
        cartridge.Read(0xA000).Should().Be((byte)((bank * 2) + 1));
        cartridge.Control(0xD500, 0x40);
        cartridge.Rd4.Should().BeFalse();
        cartridge.Rd5.Should().BeFalse();
    }

    /// <summary>
    ///  SIC!'s control register reads back what was written, and no other cartridge drives the control page.
    /// </summary>
    [TestMethod]
    public void SicControlReadsBack()
    {
        AtariBus bus = new AtariMachine(AtariMachineTests.Roms(), left: new(Banks(0x20000), AtariCartridgeType.Sic128)).Bus;
        bus.Read(0xD500).Should().Be(0);
        bus.Write(0xD51F, 0xB9);
        bus.Read(0xD500).Should().Be(0xB9);
        bus.Peek(0xD507).Should().Be(0xB9);
        bus.Read(0xD520).Should().Be(0xFF);

        bus = new AtariMachine(AtariMachineTests.Roms(), left: new(Banks(0x20000), AtariCartridgeType.Atarimax128)).Bus;
        bus.Read(0xD500).Should().Be(0xFF);
    }

    /// <summary>
    ///  A program in the machine writes a byte to SIC!'s flash memory, and waits while the chip's bit 6 toggles.
    /// </summary>
    [TestMethod]
    public void AProgramWritesFlashMemory()
    {
        byte[] erased = new byte[0x20000];
        erased.AsSpan().Fill(0xFF);
        AtariCartridge cartridge = new(erased, AtariCartridgeType.Sic128);
        AtariMachine machine = new(AtariMachineTests.Roms(), left: cartridge);
        machine.RunFor(TimeSpan.FromSeconds(2));
        byte[] program =
        [
            0xA9, 0xA1, 0x8D, 0x00, 0xD5,           // LDA #$A1; STA $D500: writes on, bank 1 at $8000
            0xA9, 0xAA, 0x8D, 0x55, 0x95,           // LDA #$AA; STA $9555
            0xA9, 0xA0, 0x8D, 0x00, 0xD5,           // LDA #$A0; STA $D500: bank 0
            0xA9, 0x55, 0x8D, 0xAA, 0xAA,           // LDA #$55; STA $AAAA
            0xA9, 0xA1, 0x8D, 0x00, 0xD5,           // LDA #$A1; STA $D500: bank 1
            0xA9, 0xA0, 0x8D, 0x55, 0x95,           // LDA #$A0; STA $9555
            0x8D, 0x00, 0xD5,                       // STA $D500: bank 0
            0xA9, 0x42, 0x8D, 0x34, 0x92,           // LDA #$42; STA $9234
            0xEE, 0x01, 0x06,                       // INC $0601, counting the polls
            0xAD, 0x34, 0x92, 0xCD, 0x34, 0x92,     // LDA $9234; CMP $9234
            0xD0, 0xF5,                             // BNE the INC
            0x8D, 0x00, 0x06,                       // STA $0600
            0x4C, 0x34, 0x40                        // JMP here
        ];

        for (int i = 0; i < program.Length; i++) { machine.Bus.Poke((ushort)(0x4000 + i), program[i]); }
        machine.Bus.Poke(0x0600, 0);
        machine.Bus.Poke(0x0601, 0);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        var registers = machine.Processor.Registers;
        registers.ProgramCounter = 0x4000;
        machine.Processor.Registers = registers;
        machine.RunFrame();
        machine.Bus.Peek(0x0600).Should().Be(0x42);
        machine.Bus.Peek(0x0601).Should().BeGreaterThan(1, "the chip was busy at first");
        cartridge.Rom[0x1234].Should().Be(0x42);
        erased[0x1234].Should().Be(0xFF, "the image isn't changed");
    }

    /// <summary>
    ///  Bounty Bob's banks follow the CPU's accesses in the cartridge itself, and not the debugger's reads.
    /// </summary>
    [TestMethod]
    public void BountyBobSwitchesInsideTheCartridge()
    {
        byte[] rom = new byte[0xA000];
        for (int i = 0; i < rom.Length; i++) { rom[i] = (byte)(i >> 12); }
        AtariBus bus = new AtariMachine(AtariMachineTests.Roms(), left: new(rom, AtariCartridgeType.BountyBob)).Bus;
        (bus.Peek(0x8000), bus.Peek(0x9000), bus.Peek(0xA000), bus.Peek(0xBFFF)).Should().Be((0, 4, 8, 9));
        _ = bus.Peek(0x8FF8);
        bus.Peek(0x8000).Should().Be(0);
        bus.Read(0x8FF8).Should().Be(2);
        bus.Write(0x9FF9, 0);
        _ = bus.Read(0x8FF5);
        _ = bus.Read(0xAFF6);
        (bus.Peek(0x8000), bus.Peek(0x9000), bus.Peek(0xA000), bus.Peek(0xBFFF)).Should().Be((2, 7, 8, 9));
    }

    /// <summary>
    ///  A <c>.car</c> file names its type in its header.
    /// </summary>
    [TestMethod]
    public void CarHeaderGivesTheType()
    {
        byte[] car = new byte[16 + 0x8000];
        "CART"u8.CopyTo(car);
        car[7] = 12;
        AtariCartridge.Load(car).Type.Should().Be(AtariCartridgeType.Xegs32);

        car.AsSpan(4, 4).Fill(0xFF);
        Action load = () => AtariCartridge.Load(car);
        load.Should().Throw<NotSupportedException>();
    }

    /// <summary>
    ///  Real cartridges start: Star Raiders (8 KB) and Dropzone (Williams 64 KB) take over from the OS and draw their
    ///  screens, and Dropzone switches its banks (it ends with the cartridge turned off, running from RAM).
    /// </summary>
    /// <param name="set">MAME's set name.</param>
    /// <param name="type">The cartridge's hardware.</param>
    [TestMethod]
    [DataRow("starraid", AtariCartridgeType.Standard8)]
    [DataRow("dropzone", AtariCartridgeType.Williams64)]
    public void CartridgesStart(string set, AtariCartridgeType type)
    {
        AtariCartridge cartridge = new(FromList(set), type);
        AtariMachine machine = new(AtariMachineTests.Roms(), left: cartridge);
        machine.RunFor(TimeSpan.FromSeconds(5));
        machine.RunFrame();
        machine.Bus.Peek(0x0244).Should().Be(0, "COLDST is clear once the OS hands over");
        machine.ReadTextScreen().Should().NotContain(line => line.Contains("MEMO PAD", StringComparison.Ordinal));
        if (type == AtariCartridgeType.Williams64)
        {
            (cartridge.Bank != 0 || !cartridge.Rd5).Should().BeTrue("Dropzone switched banks");
        }

        HashSet<uint> colors = [];
        byte[] frame = machine.RenderBitmap();
        for (int i = 0; i < frame.Length; i += 4) { colors.Add(BitConverter.ToUInt32(frame, i)); }
        colors.Count.Should().BeGreaterThan(2, "the game draws its screen");
    }

    /// <summary>
    ///  Programs on the types that switch banks start: each has written its title in screen codes to the RAM below <c>$C000</c>.
    /// </summary>
    /// <param name="set">MAME's set name.</param>
    /// <param name="clone">The name of the clone in the set's zip, or empty for the set itself.</param>
    /// <param name="type">The cartridge's hardware.</param>
    /// <param name="text">What it shows.</param>
    [TestMethod]
    [DataRow("action36", "", AtariCartridgeType.Oss091, "ACTION! (c)1983 ACS")]
    [DataRow("action36", "action36a", AtariCartridgeType.Oss034, "ACTION! (c)1983 ACS")]
    [DataRow("action36", "action35", AtariCartridgeType.Oss043, "ACTION! (c)1983 ACS")]
    [DataRow("bxl103", "bxl102", AtariCartridgeType.Oss034, "Version 1.02")]
    [DataRow("bxl103", "bxl102a", AtariCartridgeType.Oss043, "Version 1.02")]
    [DataRow("mac65102", "", AtariCartridgeType.Oss034, "Version 1.02")]
    [DataRow("mac65102", "mac65100", AtariCartridgeType.Oss043, "Version 1.00")]
    [DataRow("spart422", "", AtariCartridgeType.SpartaDos64, "SpartaDOS X 4.22")]
    [DataRow("spart447", "", AtariCartridgeType.SpartaDos128, "SpartaDOS X 4.47")]
    [DataRow("microcal", "", AtariCartridgeType.Ultracart32, "MICROCALC")]
    [DataRow("turbod1", "", AtariCartridgeType.Turbosoft128, "VAQUERO")]
    [DataRow("bbsb", "", AtariCartridgeType.BountyBob, "1984 BY BIG FIVE")]
    [DataRow("sprcart", "", AtariCartridgeType.Blizzard16, "CARTRIDGE OFF")]
    [DataRow("telelnk2", "", AtariCartridgeType.Telelink2, "STORED INFORMATION HAS BEEN LOST")]
    public void ProgramsStart(string set, string clone, AtariCartridgeType type, string text)
    {
        AtariMachine machine = new(AtariMachineTests.Roms(), left: new(FromList(set, clone), type));
        machine.RunFor(TimeSpan.FromSeconds(12));

        // A character's screen code puts the control characters after the capitals; its high bits are color or inverse.
        char[] ram = new char[0xC000];
        for (int address = 0; address < ram.Length; address++)
        {
            int code = machine.Bus.Peek((ushort)address) & 0x7F;
            if (code < 0x40) { code += 0x20; }
            else if (code < 0x60) { code -= 0x40; }

            ram[address] = (char)code;
        }

        new string(ram).Should().Contain(text);
    }

    /// <summary>
    ///  The two games on Corina cartridges start on an XL: each shows its publisher's logo, in many colors.
    /// </summary>
    /// <param name="set">MAME's set name.</param>
    /// <param name="type">The cartridge's hardware.</param>
    [TestMethod]
    [DataRow("yakungfu", AtariCartridgeType.Corina)]
    [DataRow("bombjake", AtariCartridgeType.CorinaRam)]
    public void CorinaGamesStart(string set, AtariCartridgeType type)
    {
        AtariCartridge cartridge = AtariCartridge.Load(FromList(set));
        cartridge.Type.Should().Be(type);
        AtariRoms roms = AtariXlTests.Machine(AtariModel.Atari800XL).Bus.Roms;
        AtariMachine machine = new(roms, AtariModel.Atari800XL, left: cartridge, standard: AtariVideoStandard.Pal);
        machine.RunFor(TimeSpan.FromSeconds(4));
        machine.RunFrame();
        HashSet<uint> colors = [];
        byte[] frame = machine.RenderBitmap();
        for (int i = 0; i < frame.Length; i += 4) { colors.Add(BitConverter.ToUInt32(frame, i)); }
        colors.Count.Should().BeGreaterThan(8);
    }

    /// <summary>
    ///  A binary load file boots from a disk of our loader: its segments load, past <c>$FFFF</c> headers, the
    ///  segment that sets <c>INITAD</c> is called, and <c>RUNAD</c> runs.
    /// </summary>
    [TestMethod]
    public void ExecutableLoadsAndRuns()
    {
        byte[] file =
        [
            0xFF, 0xFF,
            0x00, 0x30, 0x07, 0x30,                         // $3000: LDA #$46; STA COLOR4; JMP $3005
            0xA9, 0x46, 0x8D, 0xC8, 0x02, 0x4C, 0x05, 0x30,
            0x00, 0x31, 0x05, 0x31,                         // $3100: LDA #$55; STA $0600; RTS
            0xA9, 0x55, 0x8D, 0x00, 0x06, 0x60,
            0xE2, 0x02, 0xE3, 0x02, 0x00, 0x31,             // INITAD = $3100
            0xFF, 0xFF,
            0xE0, 0x02, 0xE1, 0x02, 0x00, 0x30              // RUNAD = $3000
        ];

        // And a 600-byte segment at $4000, across five sectors.
        byte[] pattern = new byte[600];
        for (int i = 0; i < pattern.Length; i++) { pattern[i] = (byte)(i * 7); }
        file = [.. file, 0x00, 0x40, 0x57, 0x42, .. pattern];

        AtariRoms roms = AtariMachineTests.Roms();
        AtariMachine machine = new(roms, diskDrives: 1);
        machine.Drives[0].Insert(AtariExecutable.BootDisk(file), "test.xex", "XEX");
        for (int second = 0; second < 30 && machine.Bus.Peek(0x02C8) != 0x46; second++)
        {
            machine.RunFor(TimeSpan.FromSeconds(1));
        }

        for (int i = 0; i < pattern.Length; i++) { machine.Bus.Peek((ushort)(0x4000 + i)).Should().Be(pattern[i]); }
        machine.Bus.Peek(0x0600).Should().Be(0x55, "INITAD ran");
        machine.Bus.Peek(0x02C8).Should().Be(0x46, "RUNAD ran");
        machine.Processor.Registers.ProgramCounter.Should().BeInRange((ushort)0x3005, (ushort)0x3007);
    }
}
