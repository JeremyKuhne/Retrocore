// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Atari;

namespace Retrocore.Tests;

/// <summary>
///  GTIA's players and missiles draw and collide as they did before the shifters skipped idle clocks: frames and
///  collision registers from seeded random register writes, DMA and playfields match hashes taken when the shifters
///  still ran every object on every clock. The hashes were retaken when a position or size written in a line's last
///  cycle came to take effect on the next line; with no write in that cycle, the hashes before and after match. They
///  were taken again, from shifters that ran every object on every clock, when positions, <c>PRIOR</c>'s mode bits and
///  reloads came to be timed as Acid800 has them.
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
    [DataRow(AtariGraphicsChip.Gtia, 1, 12393736949726183659UL)]
    [DataRow(AtariGraphicsChip.Gtia, 2, 13404703551360254366UL)]
    [DataRow(AtariGraphicsChip.Ctia, 3, 5996134308568742567UL)]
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
    ///  A position or size written in a line's last cycle, 113, takes effect early on the next line, as section 6.10 times
    ///  the delay from the write: the player moves on the next line.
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
            RunLine(gtia, line, writes);
        }
    }

    /// <summary>
    ///  A position must be written five colour clocks before the clock it moves a player from or to. A write on cycle 29
    ///  still stops a player at <c>$40</c> and one on 30 doesn't, and one on 89 still shows it at <c>$B8</c> and one on 90
    ///  doesn't. Acid800's test of retriggering has the last three, and one on 28 that stops the player.
    /// </summary>
    /// <param name="cycle">The cycle of the write.</param>
    /// <param name="old">Whether the player shows at the old position.</param>
    /// <param name="moved">Whether it shows at the new one.</param>
    [TestMethod]
    [DataRow(29, false, true)]
    [DataRow(30, true, true)]
    [DataRow(89, true, true)]
    [DataRow(90, true, false)]
    public void PositionTakesEffectFiveClocksAfterItsWrite(int cycle, bool old, bool moved)
    {
        const int Row = 50;
        Gtia gtia = Player(Row, 0x40, 0x80, size: 0);
        RunLine(gtia, Row, (0x00, 0xB8, cycle));

        (Pixel(gtia, Row, 0x40) == gtia.Rgba(0x46)).Should().Be(old);
        (Pixel(gtia, Row, 0xB8) == gtia.Rgba(0x46)).Should().Be(moved);
    }

    /// <summary>
    ///  A player or missile that starts again before its image has ended shows the rest of it with the new one. The start
    ///  sends the shifter's count to 0, which shifts the old image once more unless the count was there already (Altirra
    ///  6.5).
    /// </summary>
    /// <param name="position">Where a quadruple-width player of <c>$81</c>, at <c>$60</c>, starts again.</param>
    /// <param name="left">Where the old image's last bit shows.</param>
    [TestMethod]
    [DataRow(0x64, 0x7C)]
    [DataRow(0x65, 0x79)]
    [DataRow(0x66, 0x7A)]
    [DataRow(0x67, 0x7B)]
    [DataRow(0x68, 0x7C)]
    [DataRow(0x69, 0x79)]
    public void RestartedPlayerShiftsItsOldImage(int position, int left)
    {
        const int Row = 50;
        Gtia gtia = Player(Row, 0x60, 0x81, size: 3);
        RunLine(gtia, Row, (0x00, (byte)position, 47));

        for (int clock = 0x60; clock < 0xA0; clock++)
        {
            bool shows = clock < 0x64
                || (clock >= position && clock < position + 4)
                || (clock >= left && clock < left + 4)
                || (clock >= position + 28 && clock < position + 32);

            (Pixel(gtia, Row, clock) == gtia.Rgba(0x46)).Should().Be(shows, $"clock {clock:X2}");
        }
    }

    /// <summary>
    ///  A missile's old image shifts once more as it starts again, like a player's.
    /// </summary>
    [TestMethod]
    public void RestartedMissileShiftsItsOldImage()
    {
        // Missile 0 is 01, quadruple width, at $60: its lit bit would show at $64. Started again at $62, the bit moves up
        // to the first place, over the new image's clear one, and the new one's own follows.
        const int Row = 50;
        Gtia gtia = Player(Row, 0, 0, size: 0);
        gtia.Write(0x0C, 0x03, 0);
        gtia.Write(0x11, 0x01, 0);
        gtia.Write(0x04, 0x60, 0);
        RunLine(gtia, Row, (0x04, 0x62, 46));
        for (int clock = 0x60; clock < 0x70; clock++)
        {
            (Pixel(gtia, Row, clock) == gtia.Rgba(0x46)).Should().Be(clock is >= 0x62 and < 0x6A, $"clock {clock:X2}");
        }
    }

    /// <summary>
    ///  A GTIA mode written on cycle 65, clock <c>$82</c>, shows from <c>$84</c>, and mode 10 from <c>$83</c>, where section
    ///  6.10 has them. Mode 9's pixel is its luminance, mode 11's its hue, and mode 10's 1 is player 1's colour.
    /// </summary>
    /// <param name="priority"><c>PRIOR</c>.</param>
    /// <param name="first">The first clock in the mode.</param>
    /// <param name="color">The colour of a pixel of 1 in the mode.</param>
    [TestMethod]
    [DataRow(0x40, 0x84, 0x01)]
    [DataRow(0xC0, 0x84, 0x10)]
    [DataRow(0x80, 0x83, 0x58)]
    public void GtiaModeShowsAfterItsWrite(int priority, int first, int color)
    {
        const int Row = 50;
        Gtia gtia = Player(Row, 0, 0, size: 0);
        gtia.Write(0x13, 0x58, 0);
        gtia.Write(0x18, 0x94, 0);
        gtia.Hires = true;
        for (int clock = 0x30; clock < 0xD0; clock++) { gtia.Playfield[clock] = (byte)(Gtia.HiresFlag | (clock & 1)); }
        RunLine(gtia, Row, (0x1B, (byte)priority, 65));
        for (int clock = 0x7C; clock < 0x8C; clock++)
        {
            (Pixel(gtia, Row, clock) == gtia.Rgba((byte)color)).Should().Be(clock >= first, $"clock {clock:X2}");
        }
    }

    /// <summary>
    ///  A GTIA mode resets the high-resolution flip-flop, which only horizontal blank sets again, so once the
    ///  mode is turned off, the rest of the line shows its high-resolution pairs as <c>PF0</c>-<c>PF3</c>, and collides as
    ///  them (Altirra 6.8).
    ///  Leaving the mode by cycle 15, still in horizontal blank, is in time for the line, as Acid800's pseudo mode E test
    ///  has it.
    /// </summary>
    /// <param name="cycle">The cycle <c>PRIOR</c> goes back to 0.</param>
    /// <param name="collisions">The player's playfield collisions on that line.</param>
    [TestMethod]
    [DataRow(15, 0x04)]
    [DataRow(16, 0x0F)]
    [DataRow(40, 0x0F)]
    public void HighResolutionStaysOffAfterGtiaMode(int cycle, int collisions)
    {
        const int Row = 50;
        Gtia gtia = Player(Row, 0x80, 0xFF, size: 0);
        for (int color = 0; color < 5; color++) { gtia.Write(0x16 + color, (byte)(0x20 + (color * 0x22)), 0); }
        gtia.Write(0x1B, 0x80, 0);
        Hires(gtia);
        RunLine(gtia, Row, (0x1B, 0x00, cycle));
        gtia.Read(0x04).Should().Be((byte)collisions);
        if (collisions == 0x0F)
        {
            // $E4: PF3, PF2, PF1, PF0.
            for (int pixel = 0; pixel < 4; pixel++)
            {
                Pixel(gtia, Row, 0x90 + pixel).Should().Be(gtia.Rgba(gtia.Color(7 - pixel)), $"pixel {pixel}");
            }
        }

        gtia.Write(0x1E, 0, 0);
        gtia.StartLine(Row + 1);
        Hires(gtia);
        RunLine(gtia, Row + 1);
        gtia.Read(0x04).Should().Be(0x04, "the next line is in high resolution");

        static void Hires(Gtia gtia)
        {
            gtia.Hires = true;
            for (int clock = 0x30; clock < 0xD0; clock++)
            {
                gtia.Playfield[clock] = (byte)(Gtia.HiresFlag | (3 - (clock & 3)));
            }
        }
    }

    // A GTIA at the start of a line, with player 0 in colour $46.
    private static Gtia Player(int line, byte position, byte graphics, byte size)
    {
        Gtia gtia = new(AtariGraphicsChip.Gtia, AtariVideoStandard.Ntsc);
        gtia.StartLine(line - 1);
        RunLine(gtia, line - 1, (0x12, 0x46, 0), (0x00, position, 0), (0x08, size, 0));
        gtia.Write(0x1E, 0, 0);
        gtia.StartLine(line);
        gtia.Write(0x0D, graphics, 0);
        return gtia;
    }

    private static void RunLine(Gtia gtia, int line, params (byte Register, byte Value, int Cycle)[] writes)
    {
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

    private static uint Pixel(Gtia gtia, int line, int clock) => BitConverter.ToUInt32(
        gtia.Frame[((((line - AtariTiming.FirstDisplayLine) * Gtia.FrameWidth) + ((clock - AtariTiming.FirstVisibleClock) * 2)) * 4)..]);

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
