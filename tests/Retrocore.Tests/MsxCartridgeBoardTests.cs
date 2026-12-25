// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  The MSX's cartridge boards: their banks, RAM and sound chip, and telling them from an image.
/// </summary>
[TestClass]
public class MsxCartridgeBoardTests
{
    /// <summary>
    ///  Konami's board keeps bank 0 at $4000 and changes its other three windows by a write anywhere in them.
    /// </summary>
    [TestMethod]
    public void KonamiSwitches()
    {
        MsxCartridge cartridge = new(Rom(16), MsxCartridgeBoard.Konami);
        Windows(cartridge).Should().Equal(0, 1, 2, 3);
        cartridge.Write(0x4000, 9);
        cartridge.Write(0x6000, 5);
        cartridge.Write(0x9FFF, 6);
        cartridge.Write(0xA000, 0x17);
        Windows(cartridge).Should().Equal([0, 5, 6, 7], "bank $17 of 16 is bank 7");
        cartridge.Read(0x3FFF).Should().Be(0xFF);
        cartridge.Read(0xC000).Should().Be(0xFF);
        cartridge.Answers(0x4000).Should().BeTrue();
        cartridge.Answers(0xC000).Should().BeFalse();
    }

    /// <summary>
    ///  The SCC's board switches all four windows by the third 2K of each, and bank $3F at $9000 shows the sound chip.
    /// </summary>
    [TestMethod]
    public void KonamiSccSwitches()
    {
        MsxCartridge cartridge = new(Rom(64), MsxCartridgeBoard.KonamiScc);
        Windows(cartridge).Should().Equal(0, 1, 2, 3);
        cartridge.Write(0x4000, 9);
        cartridge.Write(0x5800, 9);
        cartridge.Write(0x5000, 4);
        cartridge.Write(0x77FF, 5);
        cartridge.Write(0x9000, 6);
        cartridge.Write(0xB000, 7);
        Windows(cartridge).Should().Equal(4, 5, 6, 7);
        cartridge.Write(0x9800, 0x55);
        cartridge.Read(0x9800).Should().Be(6, "the sound chip isn't shown");
        cartridge.Write(0x9000, 0x3F);
        cartridge.Write(0x9800, 0x55);
        cartridge.Read(0x9800).Should().Be(0x55);
        cartridge.Read(0x9900).Should().Be(0x55, "its 256 bytes repeat");
        cartridge.Read(0x97FF).Should().Be(0x3F, "the ROM's bank is below it");
    }

    /// <summary>
    ///  ASCII's 8K board starts with bank 0 everywhere and has its four registers at $6000-$7FFF.
    /// </summary>
    [TestMethod]
    public void Ascii8Switches()
    {
        MsxCartridge cartridge = new(Rom(16), MsxCartridgeBoard.Ascii8);
        Windows(cartridge).Should().Equal(0, 0, 0, 0);
        cartridge.Write(0x6000, 1);
        cartridge.Write(0x6FFF, 2);
        cartridge.Write(0x7000, 3);
        cartridge.Write(0x7FFF, 0x14);
        cartridge.Write(0x8000, 9);
        Windows(cartridge).Should().Equal(1, 2, 3, 4);
    }

    /// <summary>
    ///  ASCII's 16K board has two registers.
    /// </summary>
    [TestMethod]
    public void Ascii16Switches()
    {
        MsxCartridge cartridge = new(Rom(16), MsxCartridgeBoard.Ascii16);
        Windows(cartridge).Should().Equal(0, 1, 0, 1);
        cartridge.Write(0x67F8, 3);
        cartridge.Write(0x77FF, 7);
        cartridge.Write(0x6800, 1);
        cartridge.Write(0x7800, 1);
        Windows(cartridge).Should().Equal(6, 7, 14, 15);
    }

    /// <summary>
    ///  R-Type's last 16K stays at $4000.
    /// </summary>
    [TestMethod]
    public void RTypeSwitches()
    {
        MsxCartridge cartridge = new(Rom(48), MsxCartridgeBoard.RType);
        Windows(cartridge).Should().Equal(46, 47, 0, 1);
        cartridge.Write(0x7000, 0x0F);
        Windows(cartridge).Should().Equal(46, 47, 30, 31);
        cartridge.Write(0x7FFF, 0x12);
        Windows(cartridge).Should().Equal(46, 47, 36, 37);
        cartridge.Write(0x6000, 0);
        Windows(cartridge).Should().Equal(46, 47, 36, 37);
    }

    /// <summary>
    ///  ASCII's boards show their RAM as a bank, which a program writes from $8000 on.
    /// </summary>
    /// <param name="board">The board.</param>
    /// <param name="bank">The RAM's bank.</param>
    /// <param name="size">The RAM's size.</param>
    [TestMethod]
    [DataRow(MsxCartridgeBoard.Ascii8Ram, 16, 0x2000)]
    [DataRow(MsxCartridgeBoard.Ascii16Ram, 16, 0x800)]
    public void AsciiRam(MsxCartridgeBoard board, int bank, int size)
    {
        MsxCartridge cartridge = new(Rom(16), board);
        cartridge.Ram.Length.Should().Be(size);
        cartridge.Write(0x8000, 0x55);
        cartridge.Read(0x8000).Should().Be(0, "the window shows ROM");
        cartridge.Write(0x7000, (byte)bank);
        cartridge.Write(0x8001, 0x55);
        cartridge.Ram[1].Should().Be(0x55);
        cartridge.Read(0x8001).Should().Be(0x55);
        cartridge.Read((ushort)(0x8001 + (size % 0x2000))).Should().Be(0x55, "it repeats");
        cartridge.Write(0x6000, (byte)bank);
        cartridge.Read(0x4001).Should().Be(0x55, "the RAM can be read there");
        cartridge.Reset();
        cartridge.Ram[1].Should().Be(0x55, "the battery keeps it");
        Windows(cartridge)[0].Should().Be(0);
    }

    /// <summary>
    ///  Game Master 2 shows half of its RAM in a window's both halves, and writes it only at $B000.
    /// </summary>
    [TestMethod]
    public void GameMaster2Ram()
    {
        MsxCartridge cartridge = new(Rom(16), MsxCartridgeBoard.GameMaster2);
        Windows(cartridge).Should().Equal(0, 1, 2, 3);
        cartridge.Write(0x8000, 0x10);
        cartridge.Write(0x9000, 0x44);
        cartridge.Ram[0].Should().Be(0);
        cartridge.Write(0xA000, 0x10);
        cartridge.Write(0xB000, 0x55);
        cartridge.Write(0xA000, 0x30);
        cartridge.Write(0xB000, 0x66);
        cartridge.Ram[0].Should().Be(0x55);
        cartridge.Ram[0x1000].Should().Be(0x66);
        cartridge.Read(0x8000).Should().Be(0x55);
        cartridge.Read(0x9000).Should().Be(0x55);
        cartridge.Read(0xA000).Should().Be(0x66);
        cartridge.Write(0xA000, 5);
        cartridge.Write(0xB000, 1);
        Windows(cartridge)[3].Should().Be(5);
    }

    /// <summary>
    ///  A program's writes tell its board.
    /// </summary>
    /// <param name="value">The value it writes.</param>
    /// <param name="address">Where.</param>
    /// <param name="board">The board.</param>
    [TestMethod]
    [DataRow(1, 0xA000, MsxCartridgeBoard.Konami)]
    [DataRow(0x10, 0xA000, MsxCartridgeBoard.GameMaster2)]
    [DataRow(1, 0xB000, MsxCartridgeBoard.KonamiScc)]
    [DataRow(1, 0x7800, MsxCartridgeBoard.Ascii8)]
    [DataRow(0x10, 0x7800, MsxCartridgeBoard.Ascii8Ram)]
    [DataRow(1, 0x77FF, MsxCartridgeBoard.Ascii16)]
    [DataRow(0x10, 0x77FF, MsxCartridgeBoard.Ascii16Ram)]
    [DataRow(1, 0x6000, MsxCartridgeBoard.Ascii16)]
    public void ProgramsTellTheirBoard(int value, int address, MsxCartridgeBoard board)
    {
        byte[] image = new byte[0x20000];
        byte[] code = [0x3E, (byte)value, 0x32, (byte)address, (byte)(address >> 8)];
        code.CopyTo(image, 0x100);
        MsxCartridgeBoards.Guess(image).Should().Be(board);
        MsxCartridgeBoards.Guess(image.AsSpan(0, 0x10000)).Should().Be(MsxCartridgeBoard.Standard);
    }

    /// <summary>
    ///  R-Type's image starts in its last bank, whether it ends there or goes on, and the slot names its board.
    /// </summary>
    /// <param name="size">The image's size.</param>
    [TestMethod]
    [DataRow(0x60000)]
    [DataRow(0x80000)]
    public void LastBankTellsRType(int size)
    {
        byte[] image = new byte[size];
        "AB"u8.CopyTo(image.AsSpan(0x5C000));
        MsxBus bus = new MsxMachine(new MsxRoms(new byte[0x8000])).Bus;
        bus.Cartridge = new(image);
        bus.CartridgeSlot.Board.Should().Be("r-type");
        bus.Cartridge.Read(0x4000).Should().Be((byte)'A');
        "AB"u8.CopyTo(image);
        MsxCartridgeBoards.Guess(image).Should().NotBe(MsxCartridgeBoard.RType);
    }

    /// <summary>
    ///  Sold cartridges' boards are told as MAME's list has them, but for Hydlide II's.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The list has Hydlide II on ASCII's board with 8K banks and doesn't call it working. Its RAM is an HM6116, by
    ///   the same list, whose 2K is what the board with 16K banks has, and only on that one does the game show its
    ///   title and story.
    ///  </para>
    /// </remarks>
    /// <param name="name">The game's name in the list.</param>
    /// <param name="board">The board.</param>
    [TestMethod]
    [DataRow("gradius", MsxCartridgeBoard.Konami)]
    [DataRow("a1spirit", MsxCartridgeBoard.KonamiScc)]
    [DataRow("f1spirit", MsxCartridgeBoard.KonamiScc)]
    [DataRow("1942", MsxCartridgeBoard.Ascii8)]
    [DataRow("dquest", MsxCartridgeBoard.Ascii8)]
    [DataRow("megamit", MsxCartridgeBoard.Ascii8)]
    [DataRow("blckony2", MsxCartridgeBoard.Ascii16)]
    [DataRow("galforce", MsxCartridgeBoard.Ascii16)]
    [DataRow("xanadu", MsxCartridgeBoard.Ascii8Ram)]
    [DataRow("hydlide2", MsxCartridgeBoard.Ascii16Ram)]
    [DataRow("gmaster2", MsxCartridgeBoard.GameMaster2)]
    [DataRow("rtype", MsxCartridgeBoard.RType)]
    [DataRow("goonies", MsxCartridgeBoard.Standard)]
    public void SoldCartridgesTellTheirBoard(string name, MsxCartridgeBoard board) =>
        MsxCartridgeBoards.Guess(MsxMameTraces.LoadMediaOrSkip("msx1_cart", name)).Should().Be(board);

    /// <summary>
    ///  Every board has a name, and an image that isn't whole banks has no board that switches them.
    /// </summary>
    [TestMethod]
    public void NamesAndSizes()
    {
        foreach (MsxCartridgeBoard board in Enum.GetValues<MsxCartridgeBoard>())
        {
            MsxCartridgeBoards.Find(MsxCartridgeBoards.NameOf(board)).Should().Be(board);
        }

        MsxCartridgeBoards.Names.Should().OnlyHaveUniqueItems();
        MsxCartridgeBoards.Find("other").Should().BeNull();
        Action uneven = () => _ = new MsxCartridge(new byte[0x10001]);
        uneven.Should().Throw<ArgumentException>().WithMessage("*whole 8K banks*");
        Action large = () => _ = new MsxCartridge(new byte[0x202000]);
        large.Should().Throw<ArgumentException>();
        Action standard = () => _ = new MsxCartridge(new byte[0x20000], MsxCartridgeBoard.Standard);
        standard.Should().Throw<ArgumentException>().WithMessage("*1 byte to 64K*");
    }

    /// <summary>
    ///  A channel of the SCC takes its next sample every period + 1 clocks, at its volume, and the fifth plays the
    ///  fourth's samples.
    /// </summary>
    [TestMethod]
    public void SccPlays()
    {
        K051649 chip = new();
        chip.Write(0x61, 100);
        chip.Read(0x61).Should().Be(100);
        chip.Write(0x88, 9);
        chip.Read(0x88).Should().Be(0xFF);
        chip.Write(0x8E, 15);
        chip.Write(0x8F, 0x10);
        chip.Output.Should().Be(0);
        chip.Tick();
        float full = 100f / (5 * 128);
        chip.Output.Should().BeApproximately(full, 1e-6f);
        int held = 1;
        for (chip.Tick(); chip.Output > 0; chip.Tick()) { held++; }
        held.Should().Be(10);
        for (int clock = 1; clock < 310; clock++) { chip.Tick(); }
        chip.Output.Should().Be(0);
        chip.Tick();
        chip.Output.Should().BeApproximately(full, 1e-6f, "32 samples of 10 clocks later");
        chip.Write(0x9E, 3);
        chip.Output.Should().BeApproximately(full / 5, 1e-6f, "the volume's register repeats");
        chip.Write(0x8F, 0);
        chip.Output.Should().Be(0);
    }

    // A ROM whose every byte is its 8K bank's number.
    private static byte[] Rom(int banks)
    {
        byte[] rom = new byte[banks * 0x2000];
        for (int offset = 0; offset < rom.Length; offset++) { rom[offset] = (byte)(offset / 0x2000); }
        return rom;
    }

    private static int[] Windows(MsxCartridge cartridge) =>
        [cartridge.Read(0x4000), cartridge.Read(0x6000), cartridge.Read(0x8000), cartridge.Read(0xBFFF)];
}
