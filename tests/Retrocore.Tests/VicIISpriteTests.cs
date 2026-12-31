// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The VIC-II's sprites, borders, per-cycle drawing and light pen, on a 6569 with a memory of its own: the video
///  matrix at <c>$0400</c> (sprite pointers at <c>$07F8</c>), blank characters at <c>$1000</c>, sprite 0's data at
///  <c>$2000</c> (pointer <c>$80</c>), sprite 1's at <c>$2040</c>.
/// </summary>
/// <remarks>
///  <para>
///   A dot at the chip's X is frame column X + 8, and line L frame row L - 16.
///  </para>
/// </remarks>
[TestClass]
public class VicIISpriteTests
{
    private const byte Border = 14;
    private const byte Background = 6;
    private const byte Red = 2;
    private const byte Cyan = 3;

    /// <summary>
    ///  A sprite shows from the line after its Y, for 21 lines, its 24 dots from its X, the first in bit 7 of its first
    ///  byte.
    /// </summary>
    [TestMethod]
    public void SpriteShowsWhereItsRegistersSay()
    {
        VicIITestMemory memory = Memory();
        for (int row = 0; row < 21; row++)
        {
            memory.Bytes[0x2000 + (row * 3)] = 0x80;
        }

        memory.Bytes[0x2000] = 0xFF;
        memory.Bytes[0x2002] = 0xAA;
        VicII vic = Chip(memory);
        Sprite(vic, 0, x: 100, y: 60, Red);
        Frames(vic, 2);

        int row61 = 61 - 16;
        vic.ScannedColour(108, row61).Should().Be(Red);
        vic.ScannedColour(115, row61).Should().Be(Red);
        vic.ScannedColour(116, row61).Should().Be(Background);
        vic.ScannedColour(124, row61).Should().Be(Red, "the third byte's first dot");
        vic.ScannedColour(125, row61).Should().Be(Background);
        vic.ScannedColour(107, row61).Should().Be(Background);
        vic.ScannedColour(108, row61 - 1).Should().Be(Background, "line 60 is the sprite's Y, not its first line");
        vic.ScannedColour(108, row61 + 20).Should().Be(Red, "the 21st line");
        vic.ScannedColour(108, row61 + 21).Should().Be(Background);
        vic.ScannedColour(109, row61 + 1).Should().Be(Background);
    }

    /// <summary>
    ///  X expansion doubles each dot, Y expansion each line, and a multicolour sprite takes its dots in pairs: 01 the
    ///  first shared colour, 10 its own, 11 the second shared colour.
    /// </summary>
    [TestMethod]
    public void SpritesExpandAndTakeMulticolour()
    {
        VicIITestMemory memory = Memory();
        memory.Bytes[0x2000] = 0b_01_10_11_00;
        VicII vic = Chip(memory);
        Sprite(vic, 0, x: 100, y: 60, Red);
        vic.Write(0x1C, 1);
        vic.Write(0x1D, 1);
        vic.Write(0x17, 1);
        vic.Write(0x25, 5);
        vic.Write(0x26, 7);
        Frames(vic, 2);

        int row61 = 61 - 16;
        int[] dots = [.. Enumerable.Range(108, 16).Select(x => vic.ScannedColour(x, row61))];
        dots.Should().Equal(5, 5, 5, 5, Red, Red, Red, Red, 7, 7, 7, 7, Background, Background, Background, Background);
        vic.ScannedColour(108, row61 + 1).Should().Be(5, "Y expansion repeats the line");
        vic.ScannedColour(108, row61 + 2).Should().Be(Background);
    }

    /// <summary>
    ///  A lower-numbered sprite shows over a higher one, and a sprite with its priority bit set only over background
    ///  dots.
    /// </summary>
    [TestMethod]
    public void SpritesTakeTheirPriorities()
    {
        VicIITestMemory memory = Memory();
        memory.Bytes[0x2000] = 0xFF;
        memory.Bytes[0x2040] = 0xFF;
        memory.Bytes[0x07F9] = 0x81;

        // A character with its left four dots set, at row 1, column 0: line 59, the window's dot 0.
        memory.Bytes[0x0400 + 40] = 1;
        memory.Colours[40] = Cyan;
        for (int line = 0; line < 8; line++)
        {
            memory.Bytes[0x1008 + line] = 0xF0;
        }

        VicII vic = Chip(memory);
        Sprite(vic, 0, x: 24, y: 58, Red);
        Sprite(vic, 1, x: 28, y: 58, 5);
        Frames(vic, 2);
        int row59 = 59 - 16;
        // Sprite 0's eight dots are frame columns 32-39, sprite 1's 36-43, the character's set dots 32-35.
        vic.ScannedColour(32, row59).Should().Be(Red, "sprite 0 is over the character");
        vic.ScannedColour(36, row59).Should().Be(Red, "and over sprite 1");
        vic.ScannedColour(40, row59).Should().Be(5, "sprite 1 alone");
        vic.ScannedColour(44, row59).Should().Be(Background);

        vic.Peek(0x1E).Should().Be(3, "the sprites overlap at 36-39");
        vic.Peek(0x1F).Should().Be(1, "sprite 0 is on the character's set dots; sprite 1 only on its clear ones");

        vic.Write(0x1B, 1);
        Frames(vic, 1);
        vic.ScannedColour(32, row59).Should().Be(Cyan, "sprite 0 is behind the character's set dots");
        vic.ScannedColour(36, row59).Should().Be(Red, "but over its clear ones");
    }

    /// <summary>
    ///  Two sprites' dots on one dot set both their bits of <c>$D01E</c>, and a sprite's dot on a foreground dot its
    ///  bit of <c>$D01F</c>; each raises its interrupt, and a read clears it.
    /// </summary>
    [TestMethod]
    public void CollisionsAreLatchedAndInterrupt()
    {
        VicIITestMemory memory = Memory();
        memory.Bytes[0x2000] = 0x80;
        memory.Bytes[0x2040] = 0x80;
        memory.Bytes[0x07F9] = 0x81;
        VicII vic = Chip(memory);
        vic.Write(0x1A, 6);
        Sprite(vic, 0, x: 100, y: 100, Red);
        Sprite(vic, 1, x: 100, y: 100, 5);
        Frames(vic, 2);
        vic.Peek(0x1E).Should().Be(3);
        vic.Peek(0x1F).Should().Be(0);
        (vic.Peek(0x19) & 4).Should().Be(4);
        vic.InterruptRequested.Should().BeTrue();
        vic.Read(0x1E).Should().Be(3);
        vic.Peek(0x1E).Should().Be(0, "a read clears it");

        // Sprite 1 moves onto a character's dot at the window's first column.
        vic.Write(0x19, 0x0F);
        memory.Bytes[0x0400 + 40] = 1;
        memory.Colours[40] = Cyan;
        for (int line = 0; line < 8; line++)
        {
            memory.Bytes[0x1008 + line] = 0x80;
        }

        vic.Write(0x02, 24);
        vic.Write(0x03, 58);
        Frames(vic, 2);
        vic.Peek(0x1F).Should().Be(2);
        (vic.Peek(0x19) & 2).Should().Be(2);

        // While the register holds a bit, a new collision raises no interrupt; once a read clears it, one does.
        vic.Write(0x19, 0x0F);
        Frames(vic, 1);
        (vic.Peek(0x19) & 2).Should().Be(0);
        vic.Read(0x1F);
        Frames(vic, 1);
        (vic.Peek(0x19) & 2).Should().Be(2);
    }

    /// <summary>
    ///  A read of a collision register sees the collisions of its cycle's first four dots, not the last four, and the
    ///  read that clears it loses the next cycle's too, as VICE's spritevssprite program measures. Cycle c draws X
    ///  8 × c - 116 on, so X 128 is cycle 30's fifth dot and X 132 cycle 31's first.
    /// </summary>
    [TestMethod]
    public void CollisionReadsTakeHalfACycleAndClearTheNext()
    {
        VicIITestMemory memory = Memory();
        memory.Bytes[0x2000] = 0x80;
        memory.Bytes[0x2040] = 0x80;
        memory.Bytes[0x07F9] = 0x81;
        VicII vic = Chip(memory);
        vic.Write(0x1A, 4);
        Sprite(vic, 0, x: 128, y: 100, Red);
        Sprite(vic, 1, x: 128, y: 100, 5);
        AdvanceTo(vic, 101, 28);
        vic.Read(0x1E);
        AdvanceTo(vic, 101, 30);
        vic.Peek(0x1E).Should().Be(0, "the collision is at the fifth dot of the read's cycle");
        vic.Tick();
        vic.Peek(0x1E).Should().Be(3, "the next cycle's read sees it");

        // An AdvanceTo to a point already passed runs on to that point in the next frame.
        Sprite(vic, 0, x: 132, y: 100, Red);
        Sprite(vic, 1, x: 132, y: 100, 5);
        AdvanceTo(vic, 101, 30);
        vic.Read(0x1E);
        vic.Write(0x19, 0x0F);
        AdvanceTo(vic, 101, 40);
        vic.Peek(0x1E).Should().Be(0, "the read in cycle 30 lost cycle 31's collision");
        (vic.Peek(0x19) & 4).Should().Be(0, "and its interrupt");

        AdvanceTo(vic, 101, 29);
        vic.Read(0x1E);
        AdvanceTo(vic, 101, 40);
        vic.Peek(0x1E).Should().Be(3, "a read a cycle earlier loses nothing of cycle 31");

        // A collision in the last four dots of the read's own cycle is lost with its interrupt.
        Sprite(vic, 0, x: 128, y: 100, Red);
        Sprite(vic, 1, x: 128, y: 100, 5);
        AdvanceTo(vic, 101, 28);
        vic.Read(0x1E);
        vic.Write(0x19, 0x0F);
        AdvanceTo(vic, 101, 30);
        vic.Read(0x1E).Should().Be(0);
        AdvanceTo(vic, 101, 40);
        vic.Peek(0x1E).Should().Be(0);
        (vic.Peek(0x19) & 4).Should().Be(0);

        // A collision in the first four dots is read, and keeps its interrupt.
        Sprite(vic, 0, x: 124, y: 100, Red);
        Sprite(vic, 1, x: 124, y: 100, 5);
        AdvanceTo(vic, 101, 28);
        vic.Read(0x1E);
        vic.Write(0x19, 0x0F);
        AdvanceTo(vic, 101, 30);
        vic.Read(0x1E).Should().Be(3);
        (vic.Peek(0x19) & 4).Should().Be(4);
    }

    /// <summary>
    ///  A collision in a cycle's first four dots interrupts in that cycle, and one in its last four in the next, so a
    ///  write that clears the flag in the collision's own cycle comes too early for it: as VICE's irq-ack-vicii program
    ///  has it. X 124 is cycle 30's first dot and X 128 its fifth.
    /// </summary>
    /// <param name="x">Where the sprites meet.</param>
    /// <param name="late">Whether the interrupt comes in cycle 31.</param>
    [TestMethod]
    [DataRow(124, false)]
    [DataRow(127, false)]
    [DataRow(128, true)]
    [DataRow(131, true)]
    public void LateCollisionsInterruptInTheNextCycle(int x, bool late)
    {
        VicIITestMemory memory = Memory();
        memory.Bytes[0x2000] = 0x80;
        memory.Bytes[0x2040] = 0x80;
        memory.Bytes[0x07F9] = 0x81;
        VicII vic = Chip(memory);
        vic.Write(0x1A, 4);
        Sprite(vic, 0, x, y: 100, Red);
        Sprite(vic, 1, x, y: 100, 5);
        AdvanceTo(vic, 101, 28);
        vic.Read(0x1E);
        vic.Write(0x19, 0x0F);
        AdvanceTo(vic, 101, 29);
        vic.InterruptRequested.Should().BeFalse();
        vic.Tick();
        vic.InterruptRequested.Should().Be(!late);
        (vic.Peek(0x19) & 4).Should().Be(late ? 0 : 4);
        vic.Write(0x19, 0x0F);
        vic.Tick();
        vic.InterruptRequested.Should().Be(late, "the write in cycle 30 clears only what was raised by then");

        // So too if an earlier collision's flag is still set until that write. An AdvanceTo to a point already passed
        // runs on to it in the next frame, whose collision here leaves its flag set as its register is read.
        AdvanceTo(vic, 101, 40);
        vic.InterruptRequested.Should().Be(late);
        vic.Write(0x19, 0x0F);
        vic.Read(0x1E);
        vic.Tick();
        vic.Tick();
        AdvanceTo(vic, 101, 40);
        vic.InterruptRequested.Should().BeTrue();
        vic.Read(0x1E);
        AdvanceTo(vic, 101, 30);
        vic.Write(0x19, 0x0F);
        vic.Tick();
        vic.InterruptRequested.Should().Be(late, "the new collision's own interrupt is not lost with the earlier one's");
    }

    /// <summary>
    ///  <c>$D01F</c> is read and cleared as <c>$D01E</c> is: a sprite's dot on a character's at X 24, the fifth dot of
    ///  cycle 17, is not seen by a read in cycle 17, which loses it and its interrupt, but is by one in cycle 18.
    /// </summary>
    [TestMethod]
    public void DataCollisionReadsTakeHalfACycle()
    {
        VicIITestMemory memory = Memory();
        memory.Bytes[0x2000] = 0x80;
        memory.Bytes[0x0400 + 40] = 1;
        memory.Colours[40] = Cyan;
        for (int line = 0; line < 8; line++)
        {
            memory.Bytes[0x1008 + line] = 0x80;
        }

        VicII vic = Chip(memory);
        vic.Write(0x1A, 2);
        Sprite(vic, 0, x: 24, y: 58, Red);
        AdvanceTo(vic, 59, 15);
        vic.Read(0x1F);
        vic.Write(0x19, 0x0F);
        AdvanceTo(vic, 59, 17);
        vic.Read(0x1F).Should().Be(0, "the collision is at the fifth dot of the read's cycle");
        AdvanceTo(vic, 59, 40);
        vic.Peek(0x1F).Should().Be(0, "the read lost it");
        (vic.Peek(0x19) & 2).Should().Be(0, "and its interrupt");

        AdvanceTo(vic, 59, 15);
        vic.Read(0x1F);
        AdvanceTo(vic, 59, 18);
        vic.Read(0x1F).Should().Be(1, "the next cycle's read sees it");
        (vic.Peek(0x19) & 2).Should().Be(2);
    }

    /// <summary>
    ///  <c>$D010</c> gives the X's ninth bit, and a sprite's dots run on across the line's wrap, where it still
    ///  collides, under the border; a sprite at X 504 or more never shows on the 6569.
    /// </summary>
    [TestMethod]
    public void SpritesReachPastX255AndWrap()
    {
        VicIITestMemory memory = Memory();
        memory.Bytes[0x2000] = 0x80;
        memory.Bytes[0x2040] = 0xFF;
        memory.Bytes[0x2041] = 0xFF;
        memory.Bytes[0x2042] = 0xFF;
        memory.Bytes[0x07F9] = 0x81;
        memory.Bytes[0x07FA] = 0x81;
        VicII vic = Chip(memory);
        Sprite(vic, 0, x: 300, y: 100, Red);
        Frames(vic, 2);
        vic.ScannedColour(308, 101 - 16).Should().Be(Red);
        vic.ScannedColour(52, 101 - 16).Should().Be(Background, "X 300 is not X 44");

        // Sprite 1's 24 dots from X 490 run to 503 and on through X 0-9, where sprite 0 at X 5 meets them.
        Sprite(vic, 0, x: 5, y: 100, Red);
        Sprite(vic, 1, x: 490, y: 100, 5);
        Frames(vic, 2);
        vic.Peek(0x1E).Should().Be(3);
        vic.ScannedColour(4, 101 - 16).Should().Be(Border);

        vic.Read(0x1E);
        Sprite(vic, 1, x: 505, y: 100, 5);
        Sprite(vic, 2, x: 0, y: 100, 7);
        Frames(vic, 2);
        vic.Peek(0x1E).Should().Be(5, "sprite 2 at X 0 meets sprite 0; sprite 1 at X 505 never shows");
    }

    /// <summary>
    ///  The beam reaching a sprite's X starts its shift register, which runs out its 24 dots whatever X becomes; X
    ///  written later on the line takes effect only for the next line.
    /// </summary>
    [TestMethod]
    public void StartedSpriteKeepsGoingWhenItsXMoves()
    {
        VicIITestMemory memory = Memory();
        Array.Fill(memory.Bytes, (byte)0xFF, 0x2000, 63);
        VicII vic = Chip(memory);
        Sprite(vic, 0, x: 100, y: 100, Red);
        AdvanceTo(vic, 101, 28);
        vic.Write(0x00, 200);
        AdvanceTo(vic, 102, 1);

        int row101 = 101 - 16;
        vic.ScannedColour(100 + 8, row101).Should().Be(Red);
        vic.ScannedColour(123 + 8, row101).Should().Be(Red, "the 24th dot, though X moved after the first");
        vic.ScannedColour(124 + 8, row101).Should().Be(Background);
        vic.ScannedColour(200 + 8, row101).Should().Be(Background, "the emptied register shows nothing more");
        AdvanceTo(vic, 103, 1);
        vic.ScannedColour(200 + 8, row101 + 1).Should().Be(Red, "the next line starts at the new X");
    }

    /// <summary>
    ///  A sprite is halted from its p-access to its s-access cycle as the chip counts cycles, here from the eighth dot
    ///  of its p-access cycle to the fourth after its s-access cycle, so one whose X falls there (355-366 for sprite 0
    ///  on the 6569) never starts; and one moved on after its dots went out shows again only once its fetch has
    ///  reloaded it with the next line's bytes, as Krestage's ninth sprite does (VICE's spritegap and spritex
    ///  programs).
    /// </summary>
    [TestMethod]
    public void SpriteFetchesHaltAndReload()
    {
        VicIITestMemory memory = Memory();
        Array.Fill(memory.Bytes, (byte)0xFF, 0x2000, 64 * 8);
        for (int pointer = 1; pointer < 8; pointer++)
        {
            memory.Bytes[0x07F8 + pointer] = (byte)(0x80 + pointer);
        }

        VicII vic = Chip(memory);
        foreach ((int x, byte expected) in ((int, byte)[])[(354, 0x81), (355, 0), (360, 0), (366, 0), (367, 0x81)])
        {
            Sprite(vic, 0, x, y: 100, Red);
            Sprite(vic, 7, x, y: 100, 5);
            Frames(vic, 1);
            vic.Read(0x1E);
            Frames(vic, 1);
            vic.Peek(0x1E).Should().Be(expected, $"sprite 0 at X {x}, halted for X 355-366, starts only outside them");
        }

        Sprite(vic, 0, x: 100, y: 100, Red);
        Sprite(vic, 6, x: 200, y: 100, 5);
        Sprite(vic, 7, x: 370, y: 100, 5);
        AdvanceTo(vic, 101, 30);
        vic.Read(0x1E);
        vic.Write(0x00, 200);
        AdvanceTo(vic, 101, 45);
        vic.Peek(0x1E).Should().Be(0, "sprite 0, its dots gone at X 100, shows nothing at X 200");
        vic.Write(0x00, 370 - 256);
        vic.Write(0x10, (byte)(vic.Peek(0x10) | 1));
        AdvanceTo(vic, 101, 63);
        vic.Peek(0x1E).Should().Be(0x81, "after its fetch has reloaded it, sprite 0 shows again at X 370");
    }

    /// <summary>
    ///  Sprites collide on the dots of the cycles only partly in the frame: X 376-379, the last four of cycle 61, and
    ///  X 492-495, the first four of cycle 13.
    /// </summary>
    /// <param name="first">The first sprite's X, whose dots 20-23 are set.</param>
    [TestMethod]
    [DataRow(356)]
    [DataRow(472)]
    public void SpritesCollideOnTheFramesEdgeCycles(int first)
    {
        // Rows 1-20 of both, not row 0. Sprites 2 and 3, as sprite 0 at X 356, or sprite 1 at X 376, would wait out
        // its own fetch there and never start.
        VicIITestMemory memory = Memory();
        for (int row = 1; row < 21; row++)
        {
            memory.Bytes[0x2002 + (row * 3)] = 0x0F;
            memory.Bytes[0x2040 + (row * 3)] = 0xF0;
        }

        memory.Bytes[0x07FA] = 0x80;
        memory.Bytes[0x07FB] = 0x81;
        VicII vic = Chip(memory);
        Sprite(vic, 2, x: first, y: 100, Red);
        Sprite(vic, 3, x: first + 20, y: 100, 5);
        Frames(vic, 2);
        vic.Peek(0x1E).Should().Be(0x0C);
    }

    /// <summary>
    ///  With Y expansion each of a sprite's 21 lines shows twice, 42 in all, and its fetches take the bus on 42
    ///  lines.
    /// </summary>
    [TestMethod]
    public void YExpansionDoublesEveryLine()
    {
        VicIITestMemory memory = Memory();
        for (int row = 0; row < 21; row++)
        {
            memory.Bytes[0x2000 + (row * 3)] = (row & 1) == 0 ? (byte)0x80 : (byte)0x40;
        }

        VicII vic = Chip(memory);
        Sprite(vic, 0, x: 100, y: 60, Red);
        vic.Write(0x17, 1);
        Frames(vic, 2);
        int first = 61 - 16;
        for (int line = 0; line < 42; line++)
        {
            int row = line / 2;
            vic.ScannedColour(108, first + line).Should().Be((row & 1) == 0 ? Red : Background, $"line {line}");
            vic.ScannedColour(109, first + line).Should().Be((row & 1) == 0 ? Background : Red, $"line {line}");
        }

        vic.ScannedColour(108, first + 42).Should().Be(Background);
        vic.ScannedColour(109, first + 42).Should().Be(Background);
    }

    /// <summary>
    ///  Sprite 3, whose fetches fall at the start of the next line, shows its own data on the 21 lines after its Y.
    /// </summary>
    [TestMethod]
    public void SpriteThreeShowsItsData()
    {
        VicIITestMemory memory = Memory();
        memory.Bytes[0x07FB] = 0x80;
        for (int row = 0; row < 21; row++)
        {
            memory.Bytes[0x2000 + (row * 3)] = 0xC0;
        }

        VicII vic = Chip(memory);
        Sprite(vic, 3, x: 100, y: 60, Red);
        Frames(vic, 2);
        int first = 61 - 16;
        vic.ScannedColour(108, first - 1).Should().Be(Background);
        vic.ScannedColour(108, first).Should().Be(Red);
        vic.ScannedColour(109, first + 20).Should().Be(Red);
        vic.ScannedColour(110, first + 20).Should().Be(Background);
        vic.ScannedColour(108, first + 21).Should().Be(Background);
    }

    /// <summary>
    ///  The 6567s fetch the sprites a cycle later than the 6569, so the 6567R56A's 64-cycle line puts sprite 3's
    ///  p-access in the next line's first cycle and its BA from cycle 62 (VICE's spritesteal_ntscold program).
    /// </summary>
    [TestMethod]
    public void SixtyFourCycleLinesWrapSpriteFetches()
    {
        VicIITestMemory memory = Memory();
        VicII vic = new(memory, VicIIModel.Mos6567R56A);
        vic.Write(0x11, 0x0B);
        Sprite(vic, 3, x: 100, y: 100, Red);
        AdvanceTo(vic, 99, 64);
        (List<(int, int)> held, List<(int, int)> off) = Watch(vic, lines: 2);
        (int, int)[] heldThere = [.. held.Where(at => at.Item1 == 100 || at.Item2 < 10)];
        heldThere.Should().Equal((100, 62), (100, 63), (100, 64), (101, 1), (101, 2));
        off.Where(at => at.Item1 == 100 || at.Item2 < 10).Should().Equal((101, 1), (101, 2));
    }

    /// <summary>
    ///  A sprite's DMA holds BA low from three cycles before its p-access to the end of its s-accesses, and the chip
    ///  takes the bus for the s-accesses' second halves, on the lines its data is fetched: from its Y to 20 lines on.
    ///  Sprite 3's fetches wrap into the next line.
    /// </summary>
    [TestMethod]
    public void SpriteDmaTakesTheBus()
    {
        VicII vic = Chip(Memory(), displayOn: false);
        Sprite(vic, 0, x: 100, y: 100, Red);
        Sprite(vic, 3, x: 100, y: 100, Red);
        AdvanceTo(vic, 99, 63);
        (List<(int, int)> held, List<(int, int)> off) = Watch(vic, lines: 23);

        held.Where(at => at.Item1 == 100).Select(at => at.Item2).Should().Equal(55, 56, 57, 58, 59, 61, 62, 63);
        off.Where(at => at.Item1 == 100).Select(at => at.Item2).Should().Equal(58, 59);
        held.Where(at => at.Item1 == 101).Select(at => at.Item2).Should().Equal(1, 2, 55, 56, 57, 58, 59, 61, 62, 63);
        off.Where(at => at.Item1 == 101).Select(at => at.Item2).Should().Equal(1, 2, 58, 59);
        held.Where(at => at.Item1 == 120).Select(at => at.Item2).Should().Equal(1, 2, 55, 56, 57, 58, 59, 61, 62, 63);
        held.Where(at => at.Item1 == 121).Select(at => at.Item2).Should().Equal(1, 2);
        held.Where(at => at.Item1 == 122).Should().BeEmpty("the 21st line's data has been read");
    }

    /// <summary>
    ///  A colour written mid-line splits the line three dots before the cycle that sees the write: the last three dots
    ///  of the write's own cycle take their colour registers after it.
    /// </summary>
    [TestMethod]
    public void ColourWrittenMidLineSplitsIt()
    {
        VicII vic = Chip(Memory());
        Frames(vic, 1);
        AdvanceTo(vic, 100, 30);
        vic.Write(0x21, Red);
        AdvanceTo(vic, 100, 63);

        // Cycle 30's dots start at frame column 8 × 30 - 108 = 132, so its last three at 137.
        int row = 100 - 16;
        vic.ScannedColour(136, row).Should().Be(Background);
        vic.ScannedColour(137, row).Should().Be(Red);
        vic.ScannedColour(300, row).Should().Be(Red);
    }

    /// <summary>
    ///  Switching to 38 columns between X 335 and 344, after the narrow window's right edge and before the wide
    ///  one's, misses the right edge, so the main border flip-flop stays clear and the side borders open.
    /// </summary>
    [TestMethod]
    public void SideBordersOpen()
    {
        VicII vic = Chip(Memory());
        Frames(vic, 1);
        AdvanceTo(vic, 100, 56);
        vic.Write(0x16, 0x00);
        AdvanceTo(vic, 100, 63);
        vic.Write(0x16, 0x08);
        AdvanceTo(vic, 101, 63);

        int row = 100 - 16;
        vic.ScannedColour(360, row).Should().Be(Background, "the right border is open");
        vic.ScannedColour(4, row + 1).Should().Be(Background, "and the left one on the next line");
        vic.ScannedColour(360, row + 1).Should().Be(Border, "the next line's right edge sets the border again");
        vic.ScannedColour(360, row - 1).Should().Be(Border);
    }

    /// <summary>
    ///  Switching to 24 rows between lines 247 and 251 misses the bottom line, so the vertical border flip-flop stays
    ///  clear and the bottom border opens, showing the idle graphics and the background.
    /// </summary>
    [TestMethod]
    public void BottomBorderOpens()
    {
        VicII vic = Chip(Memory());
        Frames(vic, 1);
        AdvanceTo(vic, 249, 10);
        vic.Write(0x11, 0x13);
        AdvanceTo(vic, 270, 10);
        vic.Write(0x11, 0x1B);
        AdvanceTo(vic, 287, 63);

        vic.ScannedColour(100, 260 - 16).Should().Be(Background);
        vic.ScannedColour(10, 260 - 16).Should().Be(Border, "the side borders still close");

        // The vertical flip-flop stays clear into the next frame's top border, until its bottom line.
        AdvanceTo(vic, 45, 63);
        vic.ScannedColour(100, 45 - 16).Should().Be(Background, "the top border is open too");
        Frames(vic, 1);
        vic.ScannedColour(100, 260 - 16).Should().Be(Border, "an undisturbed frame closes it");
        vic.ScannedColour(100, 45 - 16).Should().Be(Border);
    }

    /// <summary>
    ///  The light pen's falling edge latches in the next cycle, once a frame: the chip's cycle's first X plus four,
    ///  halved, and the line, raising its interrupt.
    /// </summary>
    [TestMethod]
    public void LightPenLatchesOncePerFrame()
    {
        VicII vic = Chip(Memory());
        vic.Write(0x1A, 8);
        Frames(vic, 1);
        AdvanceTo(vic, 100, 20);
        vic.LightPen = false;
        vic.InterruptRequested.Should().BeFalse("the latch waits for the next cycle");
        vic.Tick();

        // Cycle 21's X starts at 8 × 21 - 112 = 56, our cycle's fifth dot: (56 + 4) / 2.
        vic.Peek(0x13).Should().Be(30);
        vic.Peek(0x14).Should().Be(100);
        vic.InterruptRequested.Should().BeTrue();
        vic.LightPen = true;
        AdvanceTo(vic, 150, 20);
        vic.LightPen = false;
        vic.Tick();
        vic.Peek(0x14).Should().Be(100, "once a frame");
        vic.LightPen = true;
        AdvanceTo(vic, 50, 5);
        vic.LightPen = false;
        vic.Tick();
        vic.Peek(0x14).Should().Be(50, "a new frame latches again");

        // Cycle 6's X is 8 × 6 - 112 = -64, which is X 440 on the 6569's 504-dot line.
        vic.Peek(0x13).Should().Be(222);
    }

    /// <summary>
    ///  A fall in the frame's last line, latching after the line's first cycle, is lost, and a pin held low into the
    ///  next frame latches X $D1 and line 0 in the frame's second cycle.
    /// </summary>
    [TestMethod]
    public void LightPenHeldLowLatchesAtTheFrameStart()
    {
        VicII vic = Chip(Memory());
        Frames(vic, 1);
        AdvanceTo(vic, vic.LinesPerFrame - 1, 10);
        vic.Write(0x19, 0x0F);
        vic.LightPen = false;
        vic.Tick();
        vic.Peek(0x14).Should().Be(0, "a fall in the last line latches nothing");
        AdvanceTo(vic, 0, 1);
        vic.Peek(0x19).Should().Be(0x70, "nor raises the interrupt");
        vic.Tick();
        vic.Peek(0x13).Should().Be(0xD1);
        vic.Peek(0x14).Should().Be(0);
        (vic.Peek(0x19) & 8).Should().Be(8);
    }

    private static VicIITestMemory Memory()
    {
        VicIITestMemory memory = new();
        memory.Bytes[0x07F8] = 0x80;
        return memory;
    }

    private static VicII Chip(VicIITestMemory memory, bool displayOn = true)
    {
        VicII vic = new(memory, VicIIModel.Mos6569);
        vic.Write(0x11, displayOn ? (byte)0x1B : (byte)0x0B);
        vic.Write(0x16, 0x08);
        vic.Write(0x18, 0x14);
        vic.Write(0x20, Border);
        vic.Write(0x21, Background);
        return vic;
    }

    private static void Sprite(VicII vic, int sprite, int x, int y, byte colour)
    {
        vic.Write(2 * sprite, (byte)x);
        int high = x >= 256 ? vic.Peek(0x10) | (1 << sprite) : vic.Peek(0x10) & ~(1 << sprite);
        vic.Write(0x10, (byte)high);
        vic.Write((2 * sprite) + 1, (byte)y);
        vic.Write(0x27 + sprite, colour);
        vic.Write(0x15, (byte)(vic.Peek(0x15) | (1 << sprite)));
    }

    private static void Frames(VicII vic, int frames)
    {
        for (int cycle = 0; cycle < frames * vic.CyclesPerFrame; cycle++)
        {
            vic.Tick();
        }
    }

    private static void AdvanceTo(VicII vic, int line, int cycle)
    {
        do
        {
            vic.Tick();
        }
        while (vic.Line != line || vic.Cycle != cycle);
    }

    private static (List<(int, int)> Held, List<(int, int)> Off) Watch(VicII vic, int lines)
    {
        List<(int, int)> held = [];
        List<(int, int)> off = [];
        for (int cycle = 0; cycle < lines * vic.CyclesPerLine; cycle++)
        {
            vic.Tick();
            if (vic.BusUnavailable)
            {
                held.Add((vic.Line, vic.Cycle));
            }

            if (vic.ProcessorOffBus)
            {
                off.Add((vic.Line, vic.Cycle));
            }
        }

        return (held, off);
    }
}
