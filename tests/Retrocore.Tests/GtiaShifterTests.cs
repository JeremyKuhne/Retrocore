// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;

namespace Retrocore.Tests;

/// <summary>
///  GTIA's players and missiles draw and collide as they did before the shifters skipped idle clocks: frames and
///  collision registers from seeded random register writes, DMA and playfields match hashes taken when the shifters
///  still ran every object on every clock.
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
    [DataRow(AtariGraphicsChip.Gtia, 1, 5857981627018357105UL)]
    [DataRow(AtariGraphicsChip.Gtia, 2, 14782153708508282012UL)]
    [DataRow(AtariGraphicsChip.Ctia, 3, 3948258520859132637UL)]
    public void ObjectsDrawAndCollideAsBefore(AtariGraphicsChip chip, int seed, ulong expected)
    {
        Run(chip, seed).Should().Be(expected);
    }

    private static ulong Run(AtariGraphicsChip chip, int seed)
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
                    while (next < writes && cycles[next] == cycle)
                    {
                        Write(gtia, random, cycle);
                        next++;
                    }

                    gtia.RenderCycle(line, cycle);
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
