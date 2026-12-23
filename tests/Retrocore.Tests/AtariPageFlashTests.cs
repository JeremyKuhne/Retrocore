// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;

namespace Retrocore.Tests;

/// <summary>
///  The 256 KB SIC! cartridge's flash memory, by Winbond's data sheets for the W29C020 and W29C020C.
/// </summary>
[TestClass]
public class AtariPageFlashTests
{
    // Microseconds and milliseconds in the machine's cycles.
    private const long Microseconds200 = 358;
    private const long Milliseconds10 = 17_898;

    private static (AtariPageFlashChip Chip, byte[] Contents) Chip(byte fill)
    {
        byte[] contents = new byte[AtariPageFlashChip.Size];
        contents.AsSpan().Fill(fill);
        return (new(contents), contents);
    }

    private static void Command(AtariPageFlashChip chip, byte command, long cycle = 0, bool second = false)
    {
        if (second) { Command(chip, 0x80, cycle); }
        chip.Write(0x5555, 0xAA, cycle);
        chip.Write(0x2AAA, 0x55, cycle);
        chip.Write(0x5555, command, cycle);
    }

    /// <summary>
    ///  The chip identifies itself after either command, says that its boot blocks aren't locked, and stops by another.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <param name="second">Whether it is the six-byte one.</param>
    [TestMethod]
    [DataRow((byte)0x90, false)]
    [DataRow((byte)0x60, true)]
    public void Identifies(byte command, bool second)
    {
        (AtariPageFlashChip chip, _) = Chip(0x5A);
        Command(chip, command, second: second);
        (chip.Read(0, 0), chip.Read(1, 0), chip.Read(2, 0), chip.Read(0x3FFF2, 0)).Should().Be((0xDA, 0x45, 0xFE, 0xFE));
        Command(chip, 0xF0);
        chip.Read(0, 0).Should().Be(0x5A);
    }

    /// <summary>
    ///  A page is written as one, with $FF for the bytes not loaded and no erase first. Its status shows until then.
    /// </summary>
    [TestMethod]
    public void WritesAPage()
    {
        (AtariPageFlashChip chip, byte[] contents) = Chip(0x00);
        Command(chip, 0xA0);
        chip.Read(0x12380, 1).Should().Be(0, "no byte is loaded yet");
        chip.Write(0x12385, 0x7F, 100);
        chip.Write(0x12381, 0x3C, 100 + Microseconds200 - 1);
        long last = 100 + Microseconds200 - 1;
        chip.Read(0x12381, last + 4).Should().Be(0xC0);
        chip.Read(0x12381, last + 8).Should().Be(0x80);

        // Its time for another byte is over, so this one is not taken.
        chip.Write(0x12382, 0x11, last + Microseconds200);
        (chip.Read(0x12381, last + Microseconds200 + 4) & 0x80).Should().Be(0x80);
        chip.Read(0x12381, last + Microseconds200 + Milliseconds10).Should().Be(0x3C);
        byte[] page = new byte[128];
        page.AsSpan().Fill(0xFF);
        page[1] = 0x3C;
        page[5] = 0x7F;
        contents[0x12380..0x12400].Should().Equal(page);
        (contents[0x1237F], contents[0x12400]).Should().Be((0, 0));
    }

    /// <summary>
    ///  Protected, as it leaves the factory, the chip takes no byte without the command. Unprotected, a write starts a
    ///  page, even one like a command's first; and the command protects it again.
    /// </summary>
    [TestMethod]
    public void ProtectionTurnsOffAndOn()
    {
        (AtariPageFlashChip chip, byte[] contents) = Chip(0x00);
        chip.Write(0x100, 0x12, 0);
        chip.Read(0x100, Milliseconds10).Should().Be(0);

        long cycle = 2 * Milliseconds10;
        Command(chip, 0x20, cycle, second: true);
        cycle += Milliseconds10;
        chip.Write(0x100, 0x12, cycle);
        chip.Write(0x101, 0x34, cycle + 10);
        cycle += 2 * Milliseconds10;
        (chip.Read(0x100, cycle), chip.Read(0x101, cycle), chip.Read(0x102, cycle)).Should().Be((0x12, 0x34, 0xFF));

        chip.Write(0x15555, 0xAA, cycle);
        (chip.Read(0x15555, cycle + 4), chip.Read(0x15555, cycle + 8)).Should().Be((0x40, 0x00));
        cycle += 2 * Milliseconds10;
        chip.Read(0x15555, cycle).Should().Be(0xAA);
        chip.Write(0x5555, 0xAA, cycle);
        chip.Write(0x5556, 0xBB, cycle + 10);
        cycle += 2 * Milliseconds10;
        (chip.Read(0x5555, cycle), chip.Read(0x5556, cycle)).Should().Be((0xAA, 0xBB));

        Command(chip, 0xA0, cycle);
        cycle += Milliseconds10;
        chip.Write(0x100, 0x56, cycle);
        chip.Read(0x100, cycle + Milliseconds10).Should().Be(0x12);
        contents[0x100].Should().Be(0x12);
    }

    /// <summary>
    ///  The chip erases whole in 50 ms.
    /// </summary>
    [TestMethod]
    public void ErasesTheChip()
    {
        (AtariPageFlashChip chip, byte[] contents) = Chip(0x00);
        Command(chip, 0x10, second: true);
        chip.Read(0, 4).Should().Be(0x40);
        chip.Read(0, 4 * Milliseconds10).Should().Be(0x00);
        chip.Read(0, 5 * Milliseconds10).Should().Be(0xFF);
        contents.Should().OnlyContain(value => value == 0xFF);
    }

    /// <summary>
    ///  A locked boot block doesn't change, nor does the chip erase; the rest is still written.
    /// </summary>
    /// <param name="last">Whether to lock the last 8 KB, and not the first.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void LocksABootBlock(bool last)
    {
        (AtariPageFlashChip chip, byte[] contents) = Chip(0x00);
        Command(chip, 0x40, second: true);
        chip.Write(last ? 0x3FFFF : 0, last ? (byte)0xFF : (byte)0, 0);
        Write(0x1F80, 1);
        Write(0x2000, 2);
        Write(0x3DF80, 3);
        Write(0x3E000, 4);
        (contents[0x1F80] == 0x99).Should().Be(last);
        (contents[0x3E000] == 0x99).Should().Be(!last);
        (contents[0x2000], contents[0x3DF80]).Should().Be((0x99, 0x99));

        chip.Reset();
        Command(chip, 0x10, 10 * Milliseconds10, second: true);
        contents[0x8000].Should().Be(0);
        Command(chip, 0x90, 20 * Milliseconds10);
        chip.Read(2, 20 * Milliseconds10).Should().Be(last ? (byte)0xFE : (byte)0xFF);
        chip.Read(0x3FFF2, 20 * Milliseconds10).Should().Be(last ? (byte)0xFF : (byte)0xFE);

        void Write(int offset, int number)
        {
            long cycle = number * 2 * Milliseconds10;
            Command(chip, 0xA0, cycle);
            chip.Write(offset, 0x99, cycle);
            chip.Read(offset, cycle + Milliseconds10);
        }
    }

    /// <summary>
    ///  A page being loaded counts as written after a reset, even one that began like a command.
    /// </summary>
    [TestMethod]
    public void ResetFinishesThePage()
    {
        (AtariPageFlashChip chip, byte[] contents) = Chip(0x00);
        Command(chip, 0xA0);
        chip.Write(0x200, 0x42, 0);
        chip.Reset();
        chip.Read(0x200, 0).Should().Be(0x42);
        contents[0x201].Should().Be(0xFF);

        Command(chip, 0x20, second: true);
        chip.Write(0x5555, 0xAA, Milliseconds10);
        chip.Reset();
        chip.Read(0x5555, 0).Should().Be(0xAA);
    }

    /// <summary>
    ///  A command without protection leaves the page alone that its first write would begin, and the one after a
    ///  command that stopped isn't lost.
    /// </summary>
    /// <param name="unprotect">Whether to turn the protection off first.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ACommandThatStoppedIsDropped(bool unprotect)
    {
        (AtariPageFlashChip chip, byte[] contents) = Chip(0x00);
        if (unprotect) { Command(chip, 0x20, second: true); }
        long cycle = Milliseconds10;

        Command(chip, 0x80, cycle);
        WritePage(0x200);
        chip.Write(0x5555, 0xAA, cycle);
        chip.Write(0x2AAA, 0x55, cycle);
        WritePage(0x280);
        Command(chip, 0x40, cycle, second: true);
        WritePage(0x300);
        contents.AsSpan(0x5500, 0x100).IndexOfAnyExcept((byte)0).Should().Be(-1);
        contents.AsSpan(0x2A80, 0x80).IndexOfAnyExcept((byte)0).Should().Be(-1);

        void WritePage(int offset)
        {
            cycle += Microseconds200;
            Command(chip, 0xA0, cycle);
            chip.Write(offset, 0x42, cycle);
            contents[offset].Should().Be(0x42);
            cycle += Milliseconds10;
        }
    }
}
