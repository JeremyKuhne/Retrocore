// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The PLA's banking against its fuse map: MAME's dump of the 906114-01, <c>906114-01.u17</c> in its <c>c64</c> set.
/// </summary>
/// <remarks>
///  <para>
///   The dump is a binary JEDEC map: the fuse count, 1,928, in four bytes high first, then the fuses, low bit first.
///   The PLA is an 82S100: each of 48 product terms has two fuses for each of 16 inputs, the complement's then the
///   true one's, an intact fuse (0) requiring that level, and a fuse for each of 8 outputs, intact where the term
///   drives it; 8 last fuses invert the outputs. The 906114-01's inputs are CAS, LORAM, HIRAM, CHAREN, VA14,
///   A15-A12, BA, AEC inverted (high while the VIC-II has the bus), R/W, EXROM, GAME, VA13 and VA12 (I0-I15), as its
///   terms show: BASIC's needs I10 low and the VIC-II's character ROM I10 high. Its outputs, all active low, are
///   CASRAM, BASIC, KERNAL, CHAROM, GR/W, I/O, ROML and ROMH (F0-F7); CASRAM is the terms that select anything else,
///   uninverted.
///  </para>
/// </remarks>
[TestClass]
public class C64PlaTests
{
    private const int Terms = 48;
    private const int Inputs = 16;

    /// <summary>
    ///  Every configuration of the five lines, every 4K page, for reads and writes, selects what the fuse map does.
    /// </summary>
    [TestMethod]
    public void ProcessorBankingMatchesTheFuses()
    {
        bool[] fuses = Fuses();
        List<string> differences = [];
        for (int lines = 0; lines < 32; lines++)
        {
            for (int page = 0; page < 16; page++)
            {
                foreach ((bool write, int video) in Combinations())
                {
                    // CAS low for an access and I10 low for the processor; VA14, VA13, VA12 and BA take every level,
                    // which must not matter.
                    int input = ((lines & (C64Pla.LoRam | C64Pla.HiRam | C64Pla.CharEn)) << 1) | (Bit(video, 0) << 4);
                    input |= Bit(page, 3) << 5 | Bit(page, 2) << 6 | Bit(page, 1) << 7 | Bit(page, 0) << 8;
                    input |= (Bit(video, 1) << 9) | ((write ? 0 : 1) << 11) | (Bit(video, 2) << 14) | (Bit(video, 3) << 15);
                    input |= Bit(lines, 4) << 12 | Bit(lines, 3) << 13;
                    C64Bank expected = Decode(Evaluate(fuses, input));

                    // A read with BA low is held, and the bus gives it the RAM under the I/O.
                    C64Bank actual = C64Pla.Processor(page << 12, lines, write);
                    if (!write && Bit(video, 1) == 0 && actual == C64Bank.Io)
                    {
                        actual = C64Bank.Ram;
                    }

                    if (expected != actual)
                    {
                        differences.Add($"lines {lines:B5} page ${page:X}000 {(write ? "write" : "read")} VA12/VA13/BA/VA14 {video:B4}: fuses {expected}, ours {actual}");
                    }
                }
            }
        }

        differences.Should().BeEmpty(string.Join("; ", differences));
    }

    /// <summary>
    ///  The VIC-II's reads, with GAME and EXROM in each state, in each bank and 4K of it, select what the fuse map
    ///  does. The processor's address lines float high while the VIC-II has the bus.
    /// </summary>
    [TestMethod]
    public void VideoBankingMatchesTheFuses()
    {
        bool[] fuses = Fuses();
        List<string> differences = [];
        foreach (int cartridge in (int[])[0, C64Pla.Game, C64Pla.ExRom, C64Pla.Game | C64Pla.ExRom])
        {
            foreach (bool bankBit0 in (bool[])[false, true])
            {
                // The quarter of the bank, and LORAM, HIRAM, CHAREN and R/W at every level, which must not matter.
                foreach ((int quarter, int port) in from quarter in Enumerable.Range(0, 4)
                                                    from port in Enumerable.Range(0, 16)
                                                    select (quarter, port))
                {
                    int input = ((port & 7) << 1) | ((bankBit0 ? 1 : 0) << 4) | (0xF << 5) | (1 << 9) | (1 << 10);
                    input |= Bit(port, 3) << 11 | Bit(cartridge, 4) << 12 | Bit(cartridge, 3) << 13;
                    input |= Bit(quarter, 1) << 14 | Bit(quarter, 0) << 15;
                    C64Bank expected = Decode(Evaluate(fuses, input));
                    C64Bank actual = C64Pla.Video(quarter << 12, bankBit0, cartridge | (port & 7));
                    if (expected != actual)
                    {
                        differences.Add(
                            $"cartridge {cartridge:B5} PA0 {bankBit0} ${quarter:X}000 port {port:B4}: fuses {expected}, ours {actual}");
                    }
                }
            }
        }

        differences.Should().BeEmpty(string.Join("; ", differences));
    }

    private static int Bit(int value, int bit) => (value >> bit) & 1;

    // A read or write with each level of VA14, BA, VA13 and VA12. A read with BA low, which the processor holds, gets
    // RAM where the I/O would answer, as C64Bus gives it (C64MachineTests.BusKeepsHeldReadsOffTheIo).
    private static IEnumerable<(bool Write, int Video)> Combinations() =>
        from write in (bool[])[false, true]
        from video in Enumerable.Range(0, 16)
        select (write, video);

    /// <summary>
    ///  A read the held processor makes while BA is low gets RAM where the I/O would answer, so it clears no flags; the
    ///  read it makes once BA is high gets the I/O.
    /// </summary>
    [TestMethod]
    public void ReadsWithBaLowSelectRam()
    {
        bool[] fuses = Fuses();
        // The standard configuration, a read of $D000 (A15, A14 and A12 high), VA14 high, no cartridge.
        int read = (7 << 1) | (1 << 4) | (1 << 5) | (1 << 6) | (1 << 8) | (1 << 11) | (3 << 12);
        Decode(Evaluate(fuses, read)).Should().Be(C64Bank.Ram);
        Decode(Evaluate(fuses, read | (1 << 9))).Should().Be(C64Bank.Io);
    }

    // What the active outputs select: CASRAM, BASIC, KERNAL, CHAROM, I/O, ROML or ROMH, or nothing.
    private static C64Bank Decode(int outputs)
    {
        (int Bit, C64Bank Bank)[] selects =
        [
            (0, C64Bank.Ram), (1, C64Bank.Basic), (2, C64Bank.Kernal), (3, C64Bank.CharacterRom), (5, C64Bank.Io),
            (6, C64Bank.RomL), (7, C64Bank.RomH)
        ];

        C64Bank[] active = [.. selects.Where(select => (outputs & (1 << select.Bit)) == 0).Select(select => select.Bank)];
        active.Length.Should().BeLessThan(2, $"at most one chip answers, not {string.Join(", ", active)}");
        return active.Length == 0 ? C64Bank.None : active[0];
    }

    private static int Evaluate(bool[] fuses, int input)
    {
        int sum = 0;
        int fuse = 0;
        for (int term = 0; term < Terms; term++)
        {
            bool active = true;
            for (int line = 0; line < Inputs; line++)
            {
                bool high = (input & (1 << line)) != 0;
                bool needsLow = !fuses[fuse++];
                bool needsHigh = !fuses[fuse++];
                active &= !(needsLow && high) && !(needsHigh && !high);
            }

            for (int output = 0; output < 8; output++)
            {
                if (active && !fuses[fuse])
                {
                    sum |= 1 << output;
                }

                fuse++;
            }
        }

        for (int output = 0; output < 8; output++)
        {
            if (fuses[fuse++])
            {
                sum ^= 1 << output;
            }
        }

        return sum;
    }

    /// <summary>
    ///  The precomputed bank maps give, at every address in every configuration, for reads and writes, what decoding
    ///  the lines gives.
    /// </summary>
    [TestMethod]
    public void BankMapsMatchTheDecodedLines()
    {
        for (int lines = 0; lines < 32; lines++)
        {
            foreach (bool write in (bool[])[false, true])
            {
                C64Bank[] map = C64Pla.ProcessorMap(lines, write);
                map.Should().HaveCount(16);
                for (int address = 0; address <= 0xFFFF; address++)
                {
                    C64Bank expected = C64Pla.Decode(address, lines, write);
                    if (C64Pla.Processor(address, lines, write) != expected || map[address >> 12] != expected)
                    {
                        Assert.Fail($"${address:X4} with lines {lines}, write {write}: expected {expected}.");
                    }
                }
            }
        }
    }

    private static bool[] Fuses()
    {
        string path = Path.Join(C64MachineTests.RomDirectory, "906114-01.u17");
        if (!File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_C64_ROMS to a folder with MAME's c64 set unzipped as c64.");
        }

        byte[] map = File.ReadAllBytes(path);
        int count = (map[0] << 24) | (map[1] << 16) | (map[2] << 8) | map[3];
        count.Should().Be((Terms * ((Inputs * 2) + 8)) + 8);
        return [.. Enumerable.Range(0, count).Select(index => (map[4 + (index >> 3)] & (1 << (index & 7))) != 0)];
    }
}
