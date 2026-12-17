// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's ROM0 runs BITBLT (Alto Hardware Manual, May 1979, section 3.1) on the engine: each case's destination
///  matches a model built from the manual, with source type 2 as the November 1975 BitBLT memo gives it.
/// </summary>
/// <remarks>
///  <para>
///   What the ROM does that the manual leaves open, found by running it: a block goes bottom to top when DTY is at
///   least STY (the manual names only DTY &gt; STY), and each line takes gray word (lines left - 1) AND 3, counting
///   down, which the manual's phasing rule for the gray words assumes. Source type 2 is the memo's brush: the gray
///   where the source is 1, the destination where it is 0.
///  </para>
/// </remarks>
[TestClass]
public class AltoRom0BitBltTests
{
    private const int Pc = 0x400;
    private const int Table = 0x200;
    private const int Bitmaps = 0x1000;
    private const int BitmapsEnd = 0x1C00;

    private static readonly Lazy<AltoMicroassembly> s_assembly = new(AltoSdkMicrocode.AssembleRom0);

    /// <summary>
    ///  BITBLT gives the documented destination and returns past itself with AC1 0.
    /// </summary>
    /// <param name="operation">FUNCTION[14-15]: replace, paint, invert or erase.</param>
    /// <param name="sourceType">FUNCTION[12-13]: block, its complement, block and gray, or gray.</param>
    /// <param name="dlx">The destination's left X.</param>
    /// <param name="dty">The destination's top Y.</param>
    /// <param name="width">DW.</param>
    /// <param name="height">DH.</param>
    /// <param name="slx">The source's left X.</param>
    /// <param name="sty">The source's top Y.</param>
    /// <param name="sameBitmap">Whether the source block is in the destination's bit map.</param>
    /// <param name="interruptAfter">
    ///  Microinstructions before an interrupt is asked for in each of the first three runs, or 0 for none.
    /// </param>
    [TestMethod]
    [DataRow(0, 0, 3, 0, 20, 3, 7, 0, false, 0)]
    [DataRow(1, 0, 3, 2, 37, 4, 12, 1, false, 0)]
    [DataRow(2, 0, 5, 1, 30, 5, 3, 4, false, 0)]
    [DataRow(3, 1, 2, 2, 17, 3, 9, 0, false, 0)]
    [DataRow(0, 2, 4, 1, 40, 4, 4, 1, false, 0)]
    [DataRow(1, 3, 4, 1, 40, 4, 4, 1, false, 0)]
    [DataRow(2, 2, 7, 3, 25, 6, 1, 0, false, 0)]
    [DataRow(3, 2, 0, 0, 16, 2, 0, 5, false, 0)]
    [DataRow(2, 1, 15, 2, 1, 1, 0, 0, false, 0)]
    [DataRow(0, 0, 15, 2, 17, 2, 14, 0, false, 0)]
    [DataRow(0, 0, 9, 3, 33, 5, 2, 1, true, 0)]
    [DataRow(0, 0, 2, 1, 33, 5, 9, 3, true, 0)]
    [DataRow(1, 0, 9, 3, 33, 5, 2, 3, true, 0)]
    [DataRow(0, 0, 2, 3, 0, 5, 9, 1, false, 0)]
    [DataRow(2, 0, 5, 1, 30, 5, 3, 4, false, 420)]
    [DataRow(0, 2, 9, 3, 33, 6, 2, 1, true, 420)]
    [DataRow(1, 3, 4, 1, 40, 4, 4, 1, false, 250)]
    public void BitBltMatchesTheDocuments(
        int operation,
        int sourceType,
        int dlx,
        int dty,
        int width,
        int height,
        int slx,
        int sty,
        bool sameBitmap,
        int interruptAfter)
    {
        AltoTestHost host = new();
        AltoEngine<AltoTestHost> alto = new(
            AltoControlStoreConfiguration.OneKRam,
            AltoSdkMicrocode.RomImage(s_assembly.Value),
            [],
            AltoSdkMicrocode.ConstantImage(s_assembly.Value),
            host);

        ushort[] memory = host.Memory;
        Random random = new(operation * 1000 + sourceType * 100 + dlx * 10 + slx);
        for (int address = Bitmaps; address < BitmapsEnd; address++)
        {
            memory[address] = (ushort)random.Next(0x10000);
        }

        // MASKTAB (460B): word n holds 2^(n+1)-1, with 0 at 457B by convention (appendix B).
        memory[0x12F] = 0;
        for (int n = 0; n < 16; n++)
        {
            memory[0x130 + n] = (ushort)((1 << (n + 1)) - 1);
        }

        int dbca = Bitmaps;
        int dbmr = 5;
        int sbca = sameBitmap ? dbca : Bitmaps + 0x200;
        int sbmr = sameBitmap ? dbmr : 4;
        ushort[] gray = [.. Enumerable.Range(0, 4).Select(_ => (ushort)random.Next(0x10000))];
        ushort[] bbTable =
        [
            (ushort)(sourceType << 2 | operation), 0, (ushort)dbca, (ushort)dbmr, (ushort)dlx, (ushort)dty,
            (ushort)width, (ushort)height, (ushort)sbca, (ushort)sbmr, (ushort)slx, (ushort)sty,
            gray[0], gray[1], gray[2], gray[3]
        ];

        bbTable.CopyTo(memory, Table);

        ushort[] expected = Expected(
            memory, operation, sourceType, dbca, dbmr, dlx, dty, width, height, sbca, sbmr, slx, sty, gray);

        // BITBLT (61024B) at PC, AC1 0 and AC2 the table, from the emulator's main loop with no interrupts waiting.
        memory[Pc] = 0x6214;
        alto.R[2] = 0;
        alto.R[1] = Table;
        ICpuDebugView view = alto;
        int runs = 0;
        do
        {
            runs++;
            alto.R[4] = 0;
            alto.R[6] = Pc;
            view.TrySetRegister("BANK", (uint)AltoMicrocodeBank.Rom0);
            view.TrySetRegister("PC", 0x10);
            Run(alto, interruptAfter > 0 && runs <= 3 ? interruptAfter : 0);
            runs.Should().BeLessThan(50);
        }
        while (alto.R[6] == Pc);

        alto.R[6].Should().Be(Pc + 1, "BITBLT finished");
        alto.R[2].Should().Be(0, "AC1 is 0 when BITBLT finishes");
        memory.AsSpan(Bitmaps, BitmapsEnd - Bitmaps).ToArray().Should().Equal(
            expected.AsSpan(Bitmaps, BitmapsEnd - Bitmaps).ToArray());

        if (interruptAfter > 0)
        {
            runs.Should().Be(4, "each interrupt backs PC up and leaves AC1 the lines done");
        }
    }

    /// <summary>
    ///  Runs the emulator from EmuStart (20B) until it comes back there, asking for an interrupt (NWW 1) after
    ///  <paramref name="interruptAfter"/> microinstructions when it isn't 0.
    /// </summary>
    private static void Run(AltoEngine<AltoTestHost> alto, int interruptAfter)
    {
        const int start = 0x10;
        bool left = false;
        for (int step = 0; step < 100_000; step++)
        {
            int address = alto.InstructionAddress;
            if (address != start && address != 0x155)
            {
                left = true;
            }

            if (left && address == start)
            {
                return;
            }

            if (step + 1 == interruptAfter)
            {
                alto.R[4] = 1;
            }

            alto.Step();
        }

        Assert.Fail("BITBLT didn't return to the main loop.");
    }

    /// <summary>
    ///  The destination as section 3.1 describes BITBLT, with source type 2 as the 1975 memo's brush.
    /// </summary>
    private static ushort[] Expected(
        ushort[] memory,
        int operation,
        int sourceType,
        int dbca,
        int dbmr,
        int dlx,
        int dty,
        int width,
        int height,
        int sbca,
        int sbmr,
        int slx,
        int sty,
        ushort[] gray)
    {
        ushort[] result = (ushort[])memory.Clone();
        bool bottomToTop = dty >= sty;
        for (int done = 0; done < height; done++)
        {
            int y = bottomToTop ? height - 1 - done : done;
            ushort grayWord = gray[(height - 1 - done) & 3];
            for (int x = 0; x < width; x++)
            {
                int sourceBit = Bit(memory, sbca, sbmr, slx + x, sty + y);
                int destinationBit = Bit(memory, dbca, dbmr, dlx + x, dty + y);
                int grayBit = (grayWord >> (15 - ((dlx + x) & 15))) & 1;
                int source = sourceType switch
                {
                    0 => sourceBit,
                    1 => sourceBit ^ 1,
                    2 => sourceBit == 1 ? grayBit : destinationBit,
                    _ => grayBit,
                };

                int value = operation switch
                {
                    0 => source,
                    1 => source | destinationBit,
                    2 => source ^ destinationBit,
                    _ => (source ^ 1) & destinationBit,
                };

                int address = dbca + (dty + y) * dbmr + ((dlx + x) >> 4);
                int shift = 15 - ((dlx + x) & 15);
                result[address] = (ushort)((result[address] & ~(1 << shift)) | (value << shift));
            }
        }

        return result;
    }

    private static int Bit(ushort[] memory, int bca, int bmr, int x, int y) =>
        (memory[bca + y * bmr + (x >> 4)] >> (15 - (x & 15))) & 1;
}
