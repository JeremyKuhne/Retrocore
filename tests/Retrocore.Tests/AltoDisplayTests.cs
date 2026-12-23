// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoDisplayProms"/> against the display board's dumps, and <see cref="AltoDisplay"/> run by the SDK's
///  ROM0 on <see cref="AltoMachine"/> against the <i>Alto Hardware Manual</i>'s chapter 4: the field and line timing,
///  display control blocks, resolution, polarity, the cursor and the field interrupt.
/// </summary>
[TestClass]
public class AltoDisplayTests
{
    // The SHA-256s of the Alto II XM dump's files.
    private const string HorizontalSha256 = "627229e05bdf5106dd52099cc01f9f1a5004e422464e9778df5cfaea862a8570";
    private const string VerticalSha256 = "8165f7a29c703e0e472d80edc20cff02ddecce632656201594d4f0c874a58054";
    private const string BufferControlSha256 = "565a542533230234ceb34731ee17e074d6ae9a108a967889d24929c53035ad50";

    // Page 1's display words (4.1, 4.4).
    private const int DisplayStart = 0x110;
    private const int CursorLocation = 0x116;
    private const int CursorMap = 0x119;
    private const int WaitingInterrupts = 0x12A;

    /// <summary>
    ///  Where <see cref="StartIdle"/>'s machine waits, 1000B.
    /// </summary>
    internal const int Idle = 0x200;
    private const int Dcb = 0x400;
    private const int Bitmap = 0x1000;

    private static readonly Lazy<int> s_emuStart = new(() => AltoSdkMicrocode.AssembleRom0().Labels["EmuStart"]);

    /// <summary>
    ///  The built PROMs are the dumps, bit for bit.
    /// </summary>
    [TestMethod]
    public void BuildsMatchTheDumpsHashes()
    {
        Sha256(AltoDisplayProms.BuildHorizontal()).Should().Be(HorizontalSha256);
        Sha256(AltoDisplayProms.BuildVertical()).Should().Be(VerticalSha256);
        Sha256(AltoDisplayProms.BuildBufferControl()).Should().Be(BufferControlSha256);
    }

    /// <summary>
    ///  The built PROMs are the dumped files.
    /// </summary>
    [TestMethod]
    public void BuildsMatchTheDumps()
    {
        string directory = AltoPromsTests.RomDirectory();
        AltoDisplayProms.BuildHorizontal().Should().Equal(Read(AltoDisplayProms.HorizontalFile));
        AltoDisplayProms.BuildVertical().Should().Equal(Read(AltoDisplayProms.VerticalFile));
        AltoDisplayProms.BuildBufferControl().Should().Equal(Read(AltoDisplayProms.BufferControlFile));

        byte[] Read(string file) => File.ReadAllBytes(Path.Join(directory, file));
    }

    /// <summary>
    ///  Fields alternate 874 and 876 half lines, 875 lines a frame, and the memory refresh task is woken every 224
    ///  cycles, 38.08 microseconds (4.1, appendix D).
    /// </summary>
    [TestMethod]
    public void FieldsAndLines()
    {
        AltoMachine alto = StartIdle();
        List<ulong> fields = [];
        List<ulong> refreshes = [];
        bool refreshWake = false;
        while (fields.Count < 5)
        {
            long before = alto.Display.Fields;
            alto.Step();
            if (alto.Display.Fields != before)
            {
                fields.Add(alto.Engine.Cycles);
                alto.Display.EvenField.Should().Be(fields.Count % 2 == 1, "the even field comes first");
            }

            bool wake = (alto.Display.Wakeups & (1 << AltoTasks.MemoryRefresh)) != 0;
            if (wake && !refreshWake)
            {
                refreshes.Add(alto.Engine.Cycles);
            }

            refreshWake = wake;
        }

        Differences(fields).Should().Equal(874 * 112, 876 * 112, 874 * 112, 876 * 112);
        refreshes.Count.Should().BeGreaterThan(4 * 437, "four fields of about 437 lines have passed");
        Differences(refreshes).Should().AllBeEquivalentTo(AltoDisplay.CyclesPerLine, "MRT blocks each wakeup");
    }

    /// <summary>
    ///  A full-screen high-resolution bitmap shows as stored: line y is the bitmap's line y, the even field's lines
    ///  from SA and the odd field's from SA + NWRDS (4.1).
    /// </summary>
    [TestMethod]
    public void ShowsAHighResolutionBitmap()
    {
        Random random = new(1973);
        ushort[] bitmap = RandomBitmap(random, 38 * AltoDisplay.Height);
        AltoMachine alto = StartIdle();
        Span<ushort> memory = alto.Memory.Bank(0);
        bitmap.CopyTo(memory[Bitmap..]);
        SetDcb(memory, Dcb, link: 0, mode: 38, Bitmap, AltoDisplay.LinesPerField);
        memory[DisplayStart] = Dcb;

        RunFields(alto, 3);

        for (int y = 0; y < AltoDisplay.Height; y++)
        {
            for (int x = 0; x < AltoDisplay.Width; x++)
            {
                bool black = Bit(bitmap, 38, x, y);
                if (alto.Display.IsBlack(x, y) != black)
                {
                    Assert.Fail($"Point {x},{y} is {(black ? "white" : "black")}.");
                }
            }
        }
    }

    /// <summary>
    ///  Three blocks: a low-resolution one, white on black, each line shown in both fields at twice the size; then a
    ///  tabbed high-resolution one; then a block of no words; and below the list, the last block's background.
    /// </summary>
    [TestMethod]
    public void ShowsBlocksResolutionTabsAndPolarity()
    {
        Random random = new(1974);
        const int LowWords = 10;
        const int LowLines = 20;
        const int HighWords = 8;
        const int HighLines = 30;
        const int Tab = 3;
        ushort[] low = RandomBitmap(random, LowWords * LowLines);
        ushort[] high = RandomBitmap(random, HighWords * HighLines * 2);

        AltoMachine alto = StartIdle();
        Span<ushort> memory = alto.Memory.Bank(0);
        low.CopyTo(memory[Bitmap..]);
        high.CopyTo(memory[0x2000..]);
        SetDcb(memory, Dcb, link: Dcb + 4, mode: 0xC000 | LowWords, Bitmap, LowLines);
        SetDcb(memory, Dcb + 4, link: Dcb + 8, mode: (Tab << 8) | HighWords, 0x2000, HighLines);
        SetDcb(memory, Dcb + 8, link: 0, mode: 0x4000, 0, 5);
        memory[DisplayStart] = Dcb;

        RunFields(alto, 3);

        // Low resolution, white on black: every point doubled both ways.
        for (int y = 0; y < 2 * LowLines; y++)
        {
            for (int x = 0; x < AltoDisplay.Width; x++)
            {
                bool white = x < LowWords * 32 && Bit(low, LowWords, x / 2, y / 2);
                alto.Display.IsBlack(x, y).Should().Be(!white, $"low resolution point {x},{y}");
            }
        }

        // High resolution, black on white, after 3 tab words.
        for (int line = 0; line < 2 * HighLines; line++)
        {
            int y = (2 * LowLines) + line;
            for (int x = 0; x < AltoDisplay.Width; x++)
            {
                int bit = x - (16 * Tab);
                bool black = bit >= 0 && bit < HighWords * 16 && Bit(high, HighWords, bit, line);
                alto.Display.IsBlack(x, y).Should().Be(black, $"high resolution point {x},{y}");
            }
        }

        // No words, white on black; then the rest of the screen, still white on black.
        for (int y = (2 * (LowLines + HighLines)); y < AltoDisplay.Height; y++)
        {
            alto.Display.IsBlack(0, y).Should().BeTrue($"line {y}");
            alto.Display.IsBlack(AltoDisplay.Width - 1, y).Should().BeTrue($"line {y}");
        }
    }

    /// <summary>
    ///  The cursor's 16 x 16 bits show at CURLOC's x and y, merged with the picture; x = -1 removes it (4.4).
    /// </summary>
    [TestMethod]
    public void ShowsTheCursor()
    {
        ushort[] cursor = [.. Enumerable.Range(0, 16).Select(i => (ushort)(0x8001 | (1 << i)))];
        AltoMachine alto = StartIdle();
        Span<ushort> memory = alto.Memory.Bank(0);
        cursor.CopyTo(memory[CursorMap..]);
        memory[CursorLocation] = 101;
        memory[CursorLocation + 1] = 51;

        // The display is off (DASTART 0), so all is background: white.
        RunFields(alto, 3);

        for (int y = 40; y < 80; y++)
        {
            for (int x = 90; x < 130; x++)
            {
                int row = y - 51;
                int column = x - 101;
                bool inside = row is >= 0 and < 16 && column is >= 0 and < 16;
                bool black = inside && (cursor[row] & (0x8000 >> column)) != 0;
                alto.Display.IsBlack(x, y).Should().Be(black, $"point {x},{y}");
            }
        }

        memory[CursorLocation] = 0xFFFF;
        RunFields(alto, 2);
        alto.Display.Frame.ToArray().Should().AllBeEquivalentTo((byte)0, "x = -1 removes the cursor");
    }

    /// <summary>
    ///  A field ORs DASTART+1 into NWW, the interrupts waiting, even with the display off (4.1); with interrupts on
    ///  and no channel active, the emulator moves them to WW (452B, 3.2).
    /// </summary>
    [TestMethod]
    public void InterruptsEachField()
    {
        AltoMachine alto = StartIdle();
        Span<ushort> memory = alto.Memory.Bank(0);
        memory[DisplayStart + 1] = 0x0024;

        RunFields(alto, 1);
        RunFor(alto, 1000);

        memory[WaitingInterrupts].Should().Be(0x0024);
        alto.Engine.R[4].Should().Be(0, "NWW, R4, is moved to WW");
    }

    /// <summary>
    ///  Creates a machine whose emulator is about to run <c>JMP .</c> at 1000B, PC in R6, from ROM0's main loop.
    /// </summary>
    /// <param name="diskModel">
    ///  The disk drives' model, or <see langword="null"/> for the packs', Model 31s until one goes in.
    /// </param>
    /// <param name="hostAddress">The Ethernet board's address, or <see langword="null"/> for no board.</param>
    /// <returns>The machine, not yet stepped.</returns>
    internal static AltoMachine StartIdle(DiabloModel? diskModel = null, int? hostAddress = null)
    {
        AltoMachine alto = new(diskModel: diskModel, hostAddress: hostAddress);

        // JMP . at Idle, PC is R6, NWW is R4.
        alto.Memory.Bank(0)[Idle] = 0x0100;
        alto.Engine.R[6] = Idle;
        alto.Engine.R[4] = 0;
        ICpuDebugView view = alto.Engine;
        view.TrySetRegister("BANK", (uint)AltoMicrocodeBank.Rom0);
        view.TrySetRegister("PC", (uint)s_emuStart.Value);
        return alto;
    }

    private static void RunFields(AltoMachine alto, int fields)
    {
        long target = alto.Display.Fields + fields;
        for (int step = 0; step < 100_000 * (fields + 1) && alto.Display.Fields < target; step++)
        {
            alto.Step();
        }

        alto.Display.Fields.Should().Be(target);
    }

    /// <summary>
    ///  Runs a machine for a number of cycles.
    /// </summary>
    /// <param name="alto">The machine.</param>
    /// <param name="cycles">The cycles.</param>
    internal static void RunFor(AltoMachine alto, int cycles)
    {
        for (int i = 0; i < cycles; i++)
        {
            alto.Step();
        }
    }

    private static void SetDcb(Span<ushort> memory, int dcb, int link, int mode, int bitmap, int lines)
    {
        memory[dcb] = (ushort)link;
        memory[dcb + 1] = (ushort)mode;
        memory[dcb + 2] = (ushort)bitmap;
        memory[dcb + 3] = (ushort)lines;
    }

    private static ushort[] RandomBitmap(Random random, int words) =>
        [.. Enumerable.Range(0, words).Select(_ => (ushort)random.Next(0x10000))];

    private static bool Bit(ushort[] bitmap, int words, int x, int y) =>
        (bitmap[(y * words) + (x >> 4)] & (0x8000 >> (x & 0xF))) != 0;

    private static IEnumerable<ulong> Differences(List<ulong> values) =>
        values.Zip(values.Skip(1), (a, b) => b - a);

    private static string Sha256(byte[] data) => Convert.ToHexStringLower(SHA256.HashData(data));
}
