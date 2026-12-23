// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;

namespace Retrocore.Tests;

/// <summary>
///  Flash memory in Atari cartridges, by AMD's data sheets for the Am29F010B and Am29F040B. The last test
///  takes Winbond's chip too.
/// </summary>
[TestClass]
public class AtariFlashTests
{
    private const long Second = 1_789_773;

    private static void Command(AtariFlashChip chip, byte command, long cycle = 0)
    {
        chip.Write(0x5555, 0xAA, cycle);
        chip.Write(0x2AAA, 0x55, cycle);
        chip.Write(0x5555, command, cycle);
    }

    private static byte[] Filled(int size, byte value)
    {
        byte[] contents = new byte[size];
        contents.AsSpan().Fill(value);
        return contents;
    }

    /// <summary>
    ///  Each chip identifies itself until it is reset.
    /// </summary>
    /// <param name="size">The chip's size.</param>
    /// <param name="device">Its device code.</param>
    [TestMethod]
    [DataRow(0x20000, 0x20)]
    [DataRow(0x80000, 0xA4)]
    public void Identifies(int size, int device)
    {
        AtariFlashChip chip = new(Filled(size, 0x5A));
        Command(chip, 0x90);
        chip.Read(0x4000, 0).Should().Be(0x01);
        chip.Read(0x4001, 0).Should().Be((byte)device);
        chip.Read(0x4002, 0).Should().Be(0, "the sector isn't protected");
        chip.Write(0, 0xF0, 0);
        chip.Read(0, 0).Should().Be(0x5A);
    }

    /// <summary>
    ///  Writing a byte shows bit 7 inverted and bit 6 toggling, then the byte.
    /// </summary>
    [TestMethod]
    public void WritesAByte()
    {
        byte[] contents = Filled(0x20000, 0xFF);
        AtariFlashChip chip = new(contents);
        Command(chip, 0xA0, cycle: 100);
        chip.Write(0x12345, 0x3C, 100);
        chip.Read(0x12345, 104).Should().Be(0xC0);
        chip.Read(0x12345, 108).Should().Be(0x80);
        Command(chip, 0x90, cycle: 110);
        chip.Read(0x12345, 113).Should().Be(0x3C, "commands are ignored while it writes");
        contents[0x12345].Should().Be(0x3C);
        chip.Write(0x12346, 0x00, 120);
        contents[0x12346].Should().Be(0xFF, "each byte needs its command");
    }

    /// <summary>
    ///  Writing can't set a bit: the chip works on past its time limit, shows the failure, and waits for a reset.
    /// </summary>
    [TestMethod]
    public void WritingCannotSetBits()
    {
        byte[] contents = Filled(0x20000, 0x0F);
        AtariFlashChip chip = new(contents);
        Command(chip, 0xA0);
        chip.Write(0, 0xF1, 0);
        (chip.Read(0, 100) & 0xA0).Should().Be(0);
        chip.Write(0, 0xF0, 100);
        (chip.Read(0, 600) & 0xA0).Should().Be(0x20, "bit 5 shows the failure, and a reset before it is ignored");
        chip.Write(0, 0xF0, 600);
        chip.Read(0, 600).Should().Be(0x01);
    }

    /// <summary>
    ///  A sector erase takes more sectors for 50 microseconds after each, then a second for each.
    /// </summary>
    [TestMethod]
    public void ErasesSectors()
    {
        byte[] contents = Filled(0x80000, 0);
        AtariFlashChip chip = new(contents);
        Command(chip, 0x80);
        chip.Write(0x5555, 0xAA, 0);
        chip.Write(0x2AAA, 0x55, 0);
        chip.Write(0x15555, 0x30, 0);
        (chip.Read(0x10000, 50) & 0x88).Should().Be(0);
        chip.Write(0x70000, 0x30, 80);
        (chip.Read(0x10000, 160) & 0x88).Should().Be(0, "the time starts again");
        (chip.Read(0x10000, 200) & 0x88).Should().Be(0x08, "no more are taken");
        chip.Write(0x20000, 0x30, 200);
        (chip.Read(0x10000, 2 * Second) & 0x80).Should().Be(0);
        chip.Read(0x10000, (2 * Second) + 200).Should().Be(0xFF);
        for (int sector = 0; sector < 8; sector++)
        {
            byte expected = sector is 1 or 7 ? (byte)0xFF : (byte)0;
            contents.AsSpan(sector * 0x10000, 0x10000).IndexOfAnyExcept(expected).Should().Be(-1, $"sector {sector}");
        }
    }

    /// <summary>
    ///  The Am29F040B's bit 2 toggles at reads of a sector it is erasing, and only there; the Am29F010B has no such bit.
    /// </summary>
    /// <param name="size">The chip's size.</param>
    /// <param name="toggled">What reading the sector twice changes.</param>
    [TestMethod]
    [DataRow(0x20000, 0x40)]
    [DataRow(0x80000, 0x44)]
    public void ShowsTheSectorBeingErased(int size, int toggled)
    {
        AtariFlashChip chip = new(Filled(size, 0));
        Command(chip, 0x80);
        chip.Write(0x5555, 0xAA, 0);
        chip.Write(0x2AAA, 0x55, 0);
        chip.Write(0, 0x30, 0);
        (chip.Read(0, 10) ^ chip.Read(0, 20)).Should().Be(toggled);
        (chip.Read(0, 1000) ^ chip.Read(0, 1010)).Should().Be(toggled);
        (chip.Read(size - 1, 1020) ^ chip.Read(size - 1, 1030)).Should().Be(0x40);
    }

    /// <summary>
    ///  A sector erase needs no reads of the chip to take effect: the contents after a power-on show it.
    /// </summary>
    [TestMethod]
    public void AnEraseNeedsNoPolling()
    {
        byte[] contents = Filled(0x20000, 0);
        AtariFlashChip chip = new(contents);
        Command(chip, 0x80);
        chip.Write(0x5555, 0xAA, 0);
        chip.Write(0x2AAA, 0x55, 0);
        chip.Write(0, 0x30, 0);
        chip.Reset();
        contents[0].Should().Be(0xFF);
        contents[0x4000].Should().Be(0);
    }

    /// <summary>
    ///  Another command before a sector erase starts calls it off.
    /// </summary>
    [TestMethod]
    public void AnotherCommandCallsOffASectorErase()
    {
        byte[] contents = Filled(0x20000, 0);
        AtariFlashChip chip = new(contents);
        Command(chip, 0x80);
        chip.Write(0x5555, 0xAA, 0);
        chip.Write(0x2AAA, 0x55, 0);
        chip.Write(0, 0x30, 0);
        chip.Write(0x4000, 0x30, 10);
        chip.Write(0, 0xF0, 50);
        chip.Read(0, 50).Should().Be(0);
        contents.Should().AllBeEquivalentTo((byte)0);
    }

    /// <summary>
    ///  A chip erase takes a second on the Am29F010B, and eight on the Am29F040B.
    /// </summary>
    /// <param name="size">The chip's size.</param>
    /// <param name="seconds">The time.</param>
    [TestMethod]
    [DataRow(0x20000, 1)]
    [DataRow(0x80000, 8)]
    public void ErasesTheChip(int size, int seconds)
    {
        AtariFlashChip chip = new(Filled(size, 0));
        Command(chip, 0x80);
        Command(chip, 0x10);
        (chip.Read(0, (seconds * Second) - 1) & 0x88).Should().Be(0x08);
        chip.Read(size - 1, seconds * Second).Should().Be(0xFF);
    }

    /// <summary>
    ///  A wrong write in a command ends it.
    /// </summary>
    [TestMethod]
    public void AWrongWriteEndsACommand()
    {
        byte[] contents = Filled(0x20000, 0xFF);
        AtariFlashChip chip = new(contents);
        chip.Write(0x5555, 0xAA, 0);
        chip.Write(0x2AAB, 0x55, 0);
        chip.Write(0x5555, 0xA0, 0);
        chip.Write(0, 0, 0);
        contents[0].Should().Be(0xFF);

        // An erase's second half can't be another command.
        Command(chip, 0x80);
        Command(chip, 0xA0);
        chip.Write(0, 0, 0);
        contents[0].Should().Be(0xFF);
    }

    /// <summary>
    ///  Atarimax's banks reach both 512 KB chips, each with its own command, and power-on keeps what was written.
    /// </summary>
    [TestMethod]
    public void AtarimaxHasTwoChips()
    {
        AtariCartridge cartridge = new(Filled(0x100000, 0xFF), AtariCartridgeType.Atarimax1024);

        // The second chip's $5555 is in bank $42, and its $2AAA in $41.
        Write(0x42, 0xB555, 0xAA);
        Write(0x41, 0xAAAA, 0x55);
        Write(0x42, 0xB555, 0xA0);
        cartridge.Control(0xD500, value: null);
        cartridge.Read(0xA000, 0).Should().Be(0xFF);
        Write(0x7F, 0xBFFF, 0x12);
        cartridge.Read(0xBFFF, 1).Should().Be(0xC0);
        cartridge.Read(0xBFFF).Should().Be(0x12, "the debugger sees the contents");
        cartridge.Reset();
        cartridge.Rom[^1].Should().Be(0x12);
        cartridge.Rom[0x7FFFF].Should().Be(0xFF);

        // The first chip's $5555 is in bank 2, and its $2AAA in bank 1.
        Write(2, 0xB555, 0xAA);
        Write(1, 0xAAAA, 0x55);
        Write(2, 0xB555, 0xA0);
        Write(0x3F, 0xBFFF, 0x34);
        cartridge.Rom[0x7FFFF].Should().Be(0x34);
        cartridge.Rom[^1].Should().Be(0x12);

        void Write(int bank, ushort address, byte value)
        {
            cartridge.Control((ushort)(0xD500 | bank), value: null);
            cartridge.Write(address, value, 0);
        }
    }

    /// <summary>
    ///  SIC!'s flash memory takes commands only while bit 7 of its control register is set, on every board.
    /// </summary>
    /// <param name="type">The hardware.</param>
    /// <param name="size">Its size.</param>
    /// <param name="enable">Bit 7 of the control register.</param>
    /// <param name="expected">What the byte written then holds.</param>
    [TestMethod]
    [DataRow(AtariCartridgeType.Sic128, 0x20000, 0x80, 0x12)]
    [DataRow(AtariCartridgeType.Sic128, 0x20000, 0x00, 0xFF)]
    [DataRow(AtariCartridgeType.Sic256, 0x40000, 0x80, 0x12)]
    [DataRow(AtariCartridgeType.Sic256, 0x40000, 0x00, 0xFF)]
    [DataRow(AtariCartridgeType.Sic512, 0x80000, 0x80, 0x12)]
    public void SicProtectsItsFlashMemory(AtariCartridgeType type, int size, int enable, int expected)
    {
        AtariCartridge cartridge = new(Filled(size, 0xFF), type);
        Write(1, 0x9555, 0xAA);
        Write(0, 0xAAAA, 0x55);
        Write(1, 0x9555, 0xA0);
        Write(7, 0xBFFF, 0x12);
        cartridge.Read(0xBFFF, Second).Should().Be((byte)expected);
        cartridge.Rom[0x1FFFF].Should().Be((byte)expected);

        void Write(int bank, ushort address, byte value)
        {
            cartridge.Control(0xD500, (byte)(enable | 0x20 | bank));
            cartridge.Write(address, value, 0);
        }
    }
}
