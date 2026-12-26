// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;

namespace Retrocore.Tests;

/// <summary>
///  GTIA's players and missiles draw and collide as they did before the shifters skipped idle clocks: frames and
///  collision registers from seeded random register writes, DMA and playfields match hashes taken when the shifters
///  still ran every object on every clock. The hashes were retaken when a position or size written in a line's last
///  cycle came to take effect on the next line; with no write in that cycle, the hashes before and after match.
/// </summary>
[TestClass]
public sealed class GtiaShifterTests
{
    /// <summary>
    ///  Random writes, at random cycles, of every position, size, graphics, colour, priority and collision-clear
    ///  register, with player and missile DMA, draw the same frames and collisions.
    /// </summary>
    /// <param name="chip">GTIA or CTIA.</param>
    /// <param name="seed">The random sequence.</param>
    /// <param name="expected">The hash of every frame and every line's collision registers.</param>
    [TestMethod]
    [DataRow(AtariGraphicsChip.Gtia, 1, 15033052921568125928UL)]
    [DataRow(AtariGraphicsChip.Gtia, 2, 17753869138607452153UL)]
    [DataRow(AtariGraphicsChip.Ctia, 3, 556715036612845UL)]
    public void ObjectsDrawAndCollideAsBefore(AtariGraphicsChip chip, int seed, ulong expected)
    {
        Run(chip, seed).Should().Be(expected);
    }

    /// <summary>
    ///  Drawing in runs gives the same mid-line and completed frame observations as drawing every cycle.
    /// </summary>
    [TestMethod]
    public void MidLineRasterMatchesEagerRendering()
    {
        Run(AtariGraphicsChip.Gtia, 15, observeMidLine: true)
            .Should().Be(Run(AtariGraphicsChip.Gtia, 15, observeMidLine: true, eager: true));
    }

    /// <summary>
    ///  With transparent players and missiles, GTIA draws the background and playfield, including the two
    ///  independently lit half-clocks in high resolution.
    /// </summary>
    [TestMethod]
    public void PlayfieldColorsWithoutObjects()
    {
        const int Clock = AtariTiming.FirstVisibleClock;
        const int Row = AtariTiming.FirstDisplayLine;
        Gtia gtia = new(AtariGraphicsChip.Gtia, AtariVideoStandard.Ntsc);
        gtia.StartLine(Row);
        gtia.Write(0x16, 0x24, 0);
        gtia.Write(0x17, 0x38, 0);
        gtia.Write(0x18, 0x46, 0);
        gtia.Write(0x19, 0x5C, 0);
        gtia.Write(0x1A, 0x12, 0);
        gtia.Write(0x1B, 0x3F, 0);
        for (byte code = 0; code <= 4; code++) { gtia.Playfield[Clock + code] = code; }
        gtia.AdvanceBeam((Clock / 2) + 2);

        gtia.Hires = true;
        gtia.Playfield[Clock + 6] = Gtia.HiresFlag | 2;
        gtia.Playfield[Clock + 7] = Gtia.HiresFlag | 1;
        gtia.AdvanceBeam((Clock / 2) + 3);

        byte[] expected = [0x12, 0x12, 0x24, 0x24, 0x38, 0x38, 0x46, 0x46, 0x5C, 0x5C, 0x12, 0x12, 0x48, 0x46, 0x46, 0x48];
        for (int pixel = 0; pixel < expected.Length; pixel++)
        {
            BitConverter.ToUInt32(gtia.Frame[(pixel * 4)..]).Should().Be(gtia.Rgba(expected[pixel]), $"pixel {pixel}");
        }
    }

    /// <summary>
    ///  A position written in a line's last cycle, 113, takes effect three colour clocks later, at clock 1 of the
    ///  next line, as section 6.10 times the delay from the write: the player moves on the next line.
    /// </summary>
    /// <param name="register">HPOSP0, or SIZEP0 with HPOSP0 set first.</param>
    [TestMethod]
    [DataRow(0x00)]
    [DataRow(0x08)]
    public void LastCycleWriteTakesEffectOnTheNextLine(int register)
    {
        const int Row = 50;
        const byte Position = 0x60;
        const byte Color = 0x46;
        Gtia gtia = new(AtariGraphicsChip.Gtia, AtariVideoStandard.Ntsc);
        gtia.Write(0x1D, 0x02, 0);
        gtia.Write(0x12, Color, 0);

        // Player 0 is $FF at $60. For the size, it is single width until the write makes it quadruple.
        if (register == 0x08) { Line(gtia, Row - 1, (0x00, Position, 0)); }
        Line(gtia, Row, ((byte)register, register == 0x00 ? Position : (byte)3, AtariTiming.CyclesPerLine - 1));
        Line(gtia, Row + 1);

        uint player = gtia.Rgba(Color);
        uint background = gtia.Rgba(0);
        if (register == 0x00)
        {
            Pixel(gtia, Row, Position).Should().Be(background, "the write has not taken effect on its own line");
            Pixel(gtia, Row + 1, Position).Should().Be(player, "the player is at $60 on the next line");
        }
        else
        {
            Pixel(gtia, Row, Position + 8).Should().Be(background, "single width ends at $67");
            Pixel(gtia, Row + 1, Position + 8).Should().Be(player, "quadruple width reaches $7F on the next line");
            Pixel(gtia, Row + 1, Position + 31).Should().Be(player);
        }

        static void Line(Gtia gtia, int line, params (byte Register, byte Value, int Cycle)[] writes)
        {
            gtia.StartLine(line);
            gtia.LoadPlayer(0, 0xFF, line);
            for (int cycle = 0; cycle < AtariTiming.CyclesPerLine; cycle++)
            {
                foreach ((byte register, byte value, int at) in writes)
                {
                    if (at == cycle) { gtia.Write(register, value, cycle); }
                }

                gtia.AdvanceBeam(cycle);
            }

            gtia.EndLine(line);
        }

        static uint Pixel(Gtia gtia, int line, int clock) => BitConverter.ToUInt32(
            gtia.Frame[((((line - AtariTiming.FirstDisplayLine) * Gtia.FrameWidth) + ((clock - AtariTiming.FirstVisibleClock) * 2)) * 4)..]);
    }

    private static ulong Run(AtariGraphicsChip chip, int seed, bool observeMidLine = false, bool eager = false)
    {
        Random random = new(seed);
        Gtia gtia = new(chip, AtariVideoStandard.Ntsc);
        ulong hash = 14695981039346656037UL;
        void Mix(byte value) => hash = (hash ^ value) * 1099511628211UL;

        int lines = AtariTiming.LinesPerFrame(AtariVideoStandard.Ntsc);
        for (int frame = 0; frame < 6; frame++)
        {
            // Some frames leave the objects mostly empty, as most programs do, so the idle clocks are skipped.
            bool sparse = frame % 2 == 0;
            gtia.Write(0x1D, 3, 0);
            for (int line = 0; line < lines; line++)
            {
                gtia.StartLine(line);
                Span<byte> playfield = gtia.Playfield;
                gtia.Hires = random.Next(4) == 0;
                for (int clock = 0; clock < AtariTiming.ColorClocksPerLine; clock++)
                {
                    playfield[clock] = gtia.Hires
                        ? (byte)(random.Next(2) == 0 ? 0 : Gtia.HiresFlag | random.Next(4))
                        : (byte)random.Next(5);
                }

                gtia.LoadMissiles(sparse && random.Next(8) != 0 ? (byte)0 : (byte)random.Next(256), line);
                for (int player = 0; player < 4; player++)
                {
                    gtia.LoadPlayer(player, sparse && random.Next(8) != 0 ? (byte)0 : (byte)random.Next(256), line);
                }

                // The writes of the line, in cycle order.
                int writes = random.Next(sparse ? 3 : 12);
                int[] cycles = new int[writes];
                for (int index = 0; index < writes; index++) { cycles[index] = random.Next(AtariTiming.CyclesPerLine); }
                Array.Sort(cycles);
                int next = 0;
                for (int cycle = 0; cycle < AtariTiming.CyclesPerLine; cycle++)
                {
                    if (observeMidLine && cycle == 47)
                    {
                        gtia.Hires = !gtia.Hires;
                        gtia.BlankingOpen = !gtia.BlankingOpen;
                    }

                    while (next < writes && cycles[next] == cycle)
                    {
                        Write(gtia, random, cycle);
                        next++;
                    }

                    gtia.AdvanceBeam(cycle);
                    if (eager) { _ = gtia.Frame; }
                    if (!observeMidLine) { continue; }
                    if ((cycle + line) % 23 == 0)
                    {
                        for (int register = 0; register < 0x10; register++) { Mix(gtia.Read(register)); }
                    }

                    if (cycle == 66 && line is >= AtariTiming.FirstDisplayLine and < AtariTiming.VerticalBlankLine)
                    {
                        int offset = (line - AtariTiming.FirstDisplayLine) * Gtia.FrameWidth * 4;
                        foreach (byte value in gtia.Frame.Slice(offset, Gtia.FrameWidth * 4)) { Mix(value); }
                    }
                }

                gtia.EndLine(line);
                for (int register = 0; register < 0x10; register++) { Mix(gtia.Read(register)); }
            }

            foreach (byte value in gtia.Frame) { Mix(value); }
        }

        return hash;
    }

    // One register write: mostly positions and graphics, which move and start the objects.
    private static void Write(Gtia gtia, Random random, int cycle)
    {
        int register = random.Next(10) switch
        {
            < 4 => random.Next(8),
            4 => 0x08 + random.Next(5),
            5 => 0x0D + random.Next(5),
            6 => 0x12 + random.Next(9),
            7 => 0x1B,
            8 => 0x1C,
            _ => 0x1E
        };

        // Positions mostly in the visible clocks, some past the line's end, where they never start.
        byte value = register <= 0x07 && random.Next(4) != 0
            ? (byte)random.Next(AtariTiming.FirstVisibleClock - 8, AtariTiming.EndVisibleClock + 8)
            : (byte)random.Next(256);

        gtia.Write(register, value, cycle);
    }
}
