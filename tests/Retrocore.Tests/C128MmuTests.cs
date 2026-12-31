// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Tests;

/// <summary>
///  The 128's MMU and C128-mode banking against the <em>Commodore 128 Programmer's Reference Guide</em> (chapters 13
///  and 16) and <em>Mapping the Commodore 128</em> (chapter 8's MMU entries).
/// </summary>
[TestClass]
public class C128MmuTests
{
    /// <summary>
    ///  At reset the registers are as the books give them: the CR, the PCRs (guide, "Preconfiguring Commodore 128
    ///  memory": "all initialized to zero") and the RCR 0, the Z80 running in C128 mode with GAME, EXROM and 40/80 as
    ///  inputs, the version <c>$20</c>, the unused bits 1, and nothing above <c>$D50B</c>.
    /// </summary>
    [TestMethod]
    public void ResetsAsTheBooksSay()
    {
        C128Mmu mmu = new();
        Assert.AreEqual(0, mmu.ReadIo(0x00));
        Assert.AreEqual(0, mmu.ReadHigh(0));
        for (int offset = 1; offset <= 4; offset++)
        {
            Assert.AreEqual(0, mmu.ReadIo(offset));
            Assert.AreEqual(0, mmu.ReadHigh(offset));
        }

        // Z80 (bit 0 low), bits 1-2 read 1, FSDIR in, GAME and EXROM high, C128 mode, 40/80 key up.
        Assert.AreEqual(0xB6, mmu.ReadIo(0x05));
        Assert.IsTrue(mmu.Z80Enabled);
        Assert.IsFalse(mmu.C64Mode);
        Assert.AreEqual(0, mmu.ReadIo(0x06));
        Assert.AreEqual(0x00, mmu.ReadIo(0x07));
        Assert.AreEqual(0xF0, mmu.ReadIo(0x08));
        Assert.AreEqual(0x01, mmu.ReadIo(0x09));
        Assert.AreEqual(0xF0, mmu.ReadIo(0x0A));
        Assert.AreEqual(C128Mmu.Version, mmu.ReadIo(0x0B));
        Assert.AreEqual(0x20, mmu.ReadIo(0x0B));
        for (int offset = 0x0C; offset <= 0xFF; offset++)
        {
            mmu.WriteIo(offset, 0x12);
            Assert.AreEqual(0xFF, mmu.ReadIo(offset), $"$D5{offset:X2}");
        }
    }

    /// <summary>
    ///  The CR is one register at <c>$D500</c> and <c>$FF00</c>, all eight bits kept.
    /// </summary>
    [TestMethod]
    public void TheConfigurationRegisterIsAtBothAddresses()
    {
        C128Mmu mmu = new();
        mmu.WriteHigh(0, 0x8F);
        Assert.AreEqual(0x8F, mmu.ReadIo(0));
        mmu.WriteIo(0, 0x3E);
        Assert.AreEqual(0x3E, mmu.ReadHigh(0));
        Assert.AreEqual(0x3E, mmu.Configuration);
    }

    /// <summary>
    ///  The guide's example (chapter 13, "Preconfiguring Commodore 128 memory"): <c>LDA #$0E</c>, <c>STA $D501</c>
    ///  changes nothing, then <c>STA $FF01</c> loads PCR A into the CR. Any value loads it, and reading an LCR returns
    ///  its PCR.
    /// </summary>
    [TestMethod]
    public void ALoadConfigurationRegisterLoadsItsPreconfiguration()
    {
        C128Mmu mmu = new();
        mmu.WriteIo(1, 0x0E);
        Assert.AreEqual(0, mmu.Configuration);
        mmu.WriteHigh(1, 0x0E);
        Assert.AreEqual(0x0E, mmu.Configuration);

        // BASIC's PCRs (Mapping, $D501-$D504): banks 0, 1, 14 and its own.
        byte[] basic = [0x3F, 0x7F, 0x01, 0x41];
        for (int i = 0; i < 4; i++)
        {
            mmu.WriteIo(i + 1, basic[i]);
        }

        for (int i = 0; i < 4; i++)
        {
            Assert.AreEqual(basic[i], mmu.ReadHigh(i + 1));
            mmu.WriteHigh(i + 1, 0xA5);
            Assert.AreEqual(basic[i], mmu.Configuration);
        }

        Assert.AreEqual(0x41, mmu.ReadIo(0));
    }

    /// <summary>
    ///  The 16 standard banks (guide, figure 13-3), with the CR values the kernal's GETCFG table holds (318020-05 at
    ///  <c>$F7F0</c>), select what the figure says.
    /// </summary>
    /// <param name="bank">The bank's number, for the test's name.</param>
    /// <param name="configuration">The CR value.</param>
    /// <param name="pages">
    ///  What each 4K page shows: RAM, BASIC low or high, kernal, character ROM, internal or external function ROM, or
    ///  I/O (O).
    /// </param>
    /// <param name="ramBank">The RAM bank.</param>
    [TestMethod]
    [DataRow(0, 0x3F, "RRRRRRRRRRRRRRRR", 0)]
    [DataRow(1, 0x7F, "RRRRRRRRRRRRRRRR", 1)]
    [DataRow(2, 0xBF, "RRRRRRRRRRRRRRRR", 0)]
    [DataRow(3, 0xFF, "RRRRRRRRRRRRRRRR", 1)]
    [DataRow(4, 0x16, "RRRRRRRRIIIIIOII", 0)]
    [DataRow(5, 0x56, "RRRRRRRRIIIIIOII", 1)]
    [DataRow(6, 0x96, "RRRRRRRRIIIIIOII", 0)]
    [DataRow(7, 0xD6, "RRRRRRRRIIIIIOII", 1)]
    [DataRow(8, 0x2A, "RRRRRRRREEEEEOEE", 0)]
    [DataRow(9, 0x6A, "RRRRRRRREEEEEOEE", 1)]
    [DataRow(10, 0xAA, "RRRRRRRREEEEEOEE", 0)]
    [DataRow(11, 0xEA, "RRRRRRRREEEEEOEE", 1)]
    [DataRow(12, 0x06, "RRRRRRRRIIIIKOKK", 0)]
    [DataRow(13, 0x0A, "RRRRRRRREEEEKOKK", 0)]
    [DataRow(14, 0x01, "RRRRLLLLHHHHKCKK", 0)]
    [DataRow(15, 0x00, "RRRRLLLLHHHHKOKK", 0)]
    public void TheStandardBanksSelectWhatTheGuideSays(int bank, int configuration, string pages, int ramBank)
    {
        _ = bank;
        for (int page = 0; page < 16; page++)
        {
            C128Bank expected = pages[page] switch
            {
                'R' => C128Bank.Ram,
                'L' => C128Bank.BasicLow,
                'H' => C128Bank.BasicHigh,
                'K' => C128Bank.Kernal,
                'C' => C128Bank.CharacterRom,
                'I' => C128Bank.InternalFunctionRom,
                'E' => C128Bank.ExternalFunctionRom,
                _ => C128Bank.Io
            };

            Assert.AreEqual(expected, C128Pla.Processor(page << 12, configuration, write: false), $"${page:X}000");
        }

        C128Mmu mmu = new();
        mmu.WriteHigh(0, (byte)configuration);
        Assert.AreEqual(ramBank, mmu.ProcessorBank);
        Assert.AreEqual((ramBank << 16) | 0x2000, mmu.Translate(0x2000));
    }

    /// <summary>
    ///  <c>$FF00-$FF04</c> are the MMU's in every configuration, for reads and writes, and <c>$FF05</c> is not.
    /// </summary>
    [TestMethod]
    public void TheHighRegistersAreAlwaysThere()
    {
        for (int configuration = 0; configuration < 256; configuration++)
        {
            for (int address = 0xFF00; address <= 0xFF04; address++)
            {
                Assert.AreEqual(C128Bank.Mmu, C128Pla.Processor(address, configuration, write: false));
                Assert.AreEqual(C128Bank.Mmu, C128Pla.Processor(address, configuration, write: true));
            }

            Assert.AreNotEqual(C128Bank.Mmu, C128Pla.Processor(0xFF05, configuration, write: false));
            Assert.AreNotEqual(C128Bank.Mmu, C128Pla.Processor(0xFEFF, configuration, write: false));
        }
    }

    /// <summary>
    ///  A write to any ROM bleeds through to the RAM under it (guide, chapter 16, "System architecture"); a write to
    ///  the I/O goes to the I/O.
    /// </summary>
    [TestMethod]
    public void WritesToRomReachTheRam()
    {
        for (int configuration = 0; configuration < 64; configuration++)
        {
            for (int address = 0; address < 0xFF00; address += 0x400)
            {
                C128Bank write = C128Pla.Processor(address, configuration, write: true);
                C128Bank read = C128Pla.Processor(address, configuration, write: false);
                C128Bank expected = read == C128Bank.Io ? C128Bank.Io : C128Bank.Ram;
                Assert.AreEqual(expected, write, $"CR ${configuration:X2} ${address:X4}");
            }
        }
    }

    /// <summary>
    ///  The I/O overrides whatever bits 4-5 put at <c>$D000</c>; with it off the range shows the character ROM, a
    ///  function ROM or RAM as bits 4-5 say.
    /// </summary>
    [TestMethod]
    public void TheIoBitOverridesTheHighSpace()
    {
        Assert.AreEqual(C128Bank.Io, C128Pla.Processor(0xD000, 0x30, write: false));
        Assert.AreEqual(C128Bank.Ram, C128Pla.Processor(0xD000, 0x31, write: false));
        Assert.AreEqual(C128Bank.CharacterRom, C128Pla.Processor(0xDFFF, 0x01, write: false));
        Assert.AreEqual(C128Bank.InternalFunctionRom, C128Pla.Processor(0xD000, 0x11, write: false));
        Assert.AreEqual(C128Bank.ExternalFunctionRom, C128Pla.Processor(0xD000, 0x21, write: false));
        Assert.AreEqual(C128Bank.Kernal, C128Pla.Processor(0xCFFF, 0x01, write: false));
        Assert.AreEqual(C128Bank.Kernal, C128Pla.Processor(0xE000, 0x01, write: false));
    }

    /// <summary>
    ///  The MCR: bit 0 picks the processor, bits 1-2 read 1, and GAME, EXROM and 40/80 read their lines, which the
    ///  latch or the outside can pull low (guide, figure 13-7; Mapping, <c>$D505</c>). The CP/M BIOS's values switch
    ///  the 8502 on (<c>%10110001</c>) and the Z80 back (<c>%10110000</c>).
    /// </summary>
    [TestMethod]
    public void TheModeRegisterReadsItsLines()
    {
        C128Mmu mmu = new();
        mmu.WriteIo(5, 0b1011_0001);
        Assert.IsFalse(mmu.Z80Enabled);
        Assert.AreEqual(0b1011_0111, mmu.ReadIo(5));
        mmu.WriteIo(5, 0b1011_0000);
        Assert.IsTrue(mmu.Z80Enabled);

        mmu.Key4080Down = true;
        Assert.AreEqual(0, mmu.ReadIo(5) & C128Mmu.Mcr4080);
        mmu.Key4080Down = false;
        mmu.GameLow = true;
        Assert.AreEqual(0, mmu.ReadIo(5) & C128Mmu.McrGame);
        Assert.IsFalse(mmu.GameLine);
        mmu.GameLow = false;
        mmu.ExRomLow = true;
        Assert.AreEqual(0, mmu.ReadIo(5) & C128Mmu.McrExRom);
        mmu.ExRomLow = false;

        // A latch written low holds its line low, so the key or cartridge can't be read.
        mmu.WriteIo(5, 0b0000_1001);
        Assert.AreEqual(0b0000_1111, mmu.ReadIo(5));
        Assert.IsTrue(mmu.FastSerialOut);
        Assert.IsFalse(mmu.GameLine);
        Assert.IsFalse(mmu.ExRomLine);

        mmu.WriteIo(5, 0b1111_0001);
        Assert.IsTrue(mmu.C64Mode);
        mmu.Reset();
        Assert.IsFalse(mmu.C64Mode);
        Assert.IsTrue(mmu.Z80Enabled);
    }

    /// <summary>
    ///  Common RAM (guide, figures 13-8 and 13-9): 1K, 4K, 8K or 16K, at the bottom, the top or both, always bank 0's.
    /// </summary>
    /// <param name="ramConfiguration">The RCR value.</param>
    /// <param name="common">The common area's edge address.</param>
    /// <param name="banked">The address just outside it.</param>
    [TestMethod]
    [DataRow(0x04, 0x03FF, 0x0400)]
    [DataRow(0x05, 0x0FFF, 0x1000)]
    [DataRow(0x06, 0x1FFF, 0x2000)]
    [DataRow(0x07, 0x3FFF, 0x4000)]
    [DataRow(0x08, 0xFC00, 0xFBFF)]
    [DataRow(0x09, 0xF000, 0xEFFF)]
    [DataRow(0x0A, 0xE000, 0xDFFF)]
    [DataRow(0x0B, 0xC000, 0xBFFF)]
    public void CommonRamIsBankZeros(int ramConfiguration, int common, int banked)
    {
        C128Mmu mmu = new();
        mmu.WriteIo(6, (byte)ramConfiguration);
        mmu.WriteHigh(0, 0x7F);
        Assert.AreEqual(common, mmu.Translate(common));
        Assert.AreEqual(0x10000 | banked, mmu.Translate(banked));
        Assert.AreEqual(0x18000, mmu.Translate(0x8000));

        // Bits 2-3 clear: no common RAM, whatever the size.
        mmu.WriteIo(6, (byte)(ramConfiguration & 3));
        Assert.AreEqual(0x10000 | common, mmu.Translate(common));
    }

    /// <summary>
    ///  <em>Mapping</em>'s example: page pointer <c>$13</c> sends <c>$02-$FF</c> to <c>$1302-$13FF</c> and
    ///  <c>$1300-$13FF</c> to page 0; page 1 to <c>$15</c> likewise. A ROM there is not swapped back.
    /// </summary>
    [TestMethod]
    public void ThePagePointersSwapPages()
    {
        C128Mmu mmu = new();
        mmu.WriteIo(6, 0x04);
        mmu.WriteIo(7, 0x13);
        Assert.AreEqual(0x1302, mmu.Translate(0x0002));
        Assert.AreEqual(0x13FF, mmu.Translate(0x00FF));
        Assert.AreEqual(0x0000, mmu.Translate(0x1300));
        Assert.AreEqual(0x00FF, mmu.Translate(0x13FF));
        Assert.AreEqual(0x1300, mmu.Translate(0x1300, ram: false));
        Assert.AreEqual(0x1400, mmu.Translate(0x1400));

        mmu.WriteIo(9, 0x15);
        Assert.AreEqual(0x15FF, mmu.Translate(0x01FF));
        Assert.AreEqual(0x0100, mmu.Translate(0x1500));

        // Bank 1's page $13 is not the page the pointer names (the comparator matching the bank is inferred from
        // Mapping's $D508 entry).
        mmu.WriteHigh(0, 0x40);
        Assert.AreEqual(0x11300, mmu.Translate(0x1300));
    }

    /// <summary>
    ///  A page pointer's bank byte waits until its page byte is written (guide, "The Page Pointers"; chapter 16), and
    ///  is overridden while the bottom of memory is common (<em>Mapping</em>, <c>$D508</c>), though the page it names
    ///  still comes back, as VICE's <c>mmuswap-16</c> measured.
    /// </summary>
    [TestMethod]
    public void TheBankByteWaitsForThePageByte()
    {
        C128Mmu mmu = new();
        mmu.WriteIo(8, 0x01);
        Assert.AreEqual(0xF0, mmu.ReadIo(8));
        Assert.AreEqual(0x0010, mmu.Translate(0x0010));
        mmu.WriteIo(7, 0x20);
        Assert.AreEqual(0xF1, mmu.ReadIo(8));
        Assert.AreEqual(0x12010, mmu.Translate(0x0010));
        Assert.AreEqual(0x02000, mmu.Translate(0x2000));
        mmu.WriteHigh(0, 0x40);
        Assert.AreEqual(0x10000, mmu.Translate(0x2000));

        // With the bottom common, page 0 moves within bank 0, and the page named, bank 1's $20, still comes back.
        mmu.WriteIo(6, 0x04);
        mmu.WriteHigh(0, 0x00);
        Assert.AreEqual(0x2010, mmu.Translate(0x0010));
        Assert.AreEqual(0x2010, mmu.Translate(0x2010));
        mmu.WriteHigh(0, 0x40);
        Assert.AreEqual(0x2010, mmu.Translate(0x0010));
        Assert.AreEqual(0x10010, mmu.Translate(0x2010));

        mmu.WriteIo(10, 0x0F);
        Assert.AreEqual(0xF0, mmu.ReadIo(10));
        mmu.WriteIo(9, 0x01);
        Assert.AreEqual(0xFF, mmu.ReadIo(10));
    }

    /// <summary>
    ///  A page both pointers name comes back to page 1, as on most of the machines VICE's <c>mmuswap-06</c> lists.
    /// </summary>
    [TestMethod]
    public void APageBothPointersNameComesBackToPageOne()
    {
        C128Mmu mmu = new();
        mmu.WriteIo(7, 0x02);
        mmu.WriteIo(9, 0x02);
        Assert.AreEqual(0x0280, mmu.Translate(0x0080));
        Assert.AreEqual(0x0280, mmu.Translate(0x0180));
        Assert.AreEqual(0x0180, mmu.Translate(0x0280));
    }

    /// <summary>
    ///  The VIC-IIe's bank is the RCR's bit 6, apart from the processor's (guide, figure 13-9).
    /// </summary>
    [TestMethod]
    public void TheVideoBankIsTheRamConfigurationsBitSix()
    {
        C128Mmu mmu = new();
        Assert.AreEqual(0, mmu.VideoBank);
        mmu.WriteIo(6, 0x40);
        Assert.AreEqual(1, mmu.VideoBank);
        Assert.AreEqual(0, mmu.ProcessorBank);
        mmu.WriteIo(6, 0x80);
        Assert.AreEqual(0, mmu.VideoBank);
        Assert.AreEqual(0x80, mmu.ReadIo(6));
    }
}
