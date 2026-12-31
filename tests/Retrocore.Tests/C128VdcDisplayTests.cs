// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Tests;

/// <summary>
///  The 8563 VDC's display against the guide's chapter 10: pointers from R12/R13, attributes from R20/R21, the
///  character set at R28(7-5), the attribute bits and the cursor.
/// </summary>
[TestClass]
public class C128VdcDisplayTests
{
    private const int Foreground = 0x0F;
    private const int Background = 0x01;

    /// <summary>
    ///  A character's scan lines come from its 16 bytes in the set, in the attribute's foreground over R26's
    ///  background.
    /// </summary>
    [TestMethod]
    public void ACharacterDrawsFromTheSet()
    {
        C128Vdc vdc = TwoByOne();
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b1010_0001), pixels[0..8]);
        CollectionAssert.AreEqual(Row(0b0000_0000), pixels[(1 * 16)..((1 * 16) + 8)]);
    }

    /// <summary>
    ///  Bit 6 reverses a character; bit 5 underlines it on R29's scan line; bit 7 takes the alternate 256 characters.
    /// </summary>
    [TestMethod]
    public void AttributesReverseUnderlineAndSwitchSets()
    {
        C128Vdc vdc = TwoByOne();
        SetRegister(vdc, 29, 1);
        vdc.Ram[0x0800] = 0x40 | Foreground;
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b0101_1110), pixels[0..8]);

        vdc.Ram[0x0800] = 0x20 | Foreground;
        pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b1111_1111), pixels[16..24]);

        vdc.Ram[0x0800] = 0x80 | Foreground;
        vdc.Ram[0x2000 + ((256 + 1) * 16)] = 0b0011_0000;
        pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b0011_0000), pixels[0..8]);
    }

    /// <summary>
    ///  A solid cursor (R10 bits 6-5 = 00) at R14/R15 reverses scan lines R10(4-0) up to R11(4-0).
    /// </summary>
    [TestMethod]
    public void TheCursorReversesItsScanLines()
    {
        C128Vdc vdc = TwoByOne();
        SetRegister(vdc, 10, 0x00);
        SetRegister(vdc, 11, 1);
        SetRegister(vdc, 14, 0x00);
        SetRegister(vdc, 15, 0x00);
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b0101_1110), pixels[0..8]);
        CollectionAssert.AreEqual(Row(0b0000_0000), pixels[16..24]);
    }

    /// <summary>
    ///  The screen as text reads the pointers as screen codes.
    /// </summary>
    [TestMethod]
    public void TheTextIsThePointers()
    {
        C128Vdc vdc = TwoByOne();
        vdc.Ram[0x0001] = 0x20;
        CollectionAssert.AreEqual(new[] { "A " }, vdc.ReadTextScreen());
    }

    /// <summary>
    ///  Knowing the character ROM's glyphs, the text reads each cell by the glyph it draws: a pointer in ASCII order
    ///  in the alternate set (as CP/M's BIOS loads it) reads as its letter, in either case.
    /// </summary>
    [TestMethod]
    public void TheTextIsTheGlyphsDrawn()
    {
        // Sets of 512 glyphs, each glyph's first scan line its number's low byte and its second its high byte.
        byte[] sets = new byte[0x1000];
        for (int glyph = 0; glyph < 512; glyph++)
        {
            sets[glyph * 8] = (byte)glyph;
            sets[(glyph * 8) + 1] = (byte)(glyph >> 8);
        }

        C128Vdc vdc = TwoByOne();
        vdc.KnowGlyphs(sets);

        // Upper-case A (screen code 1) and lower-case a (screen code 1 of the lower-case set, glyph 257), drawn by
        // pointers $41 and $61 of the alternate set at $3000.
        vdc.Ram[0x0000] = 0x41;
        vdc.Ram[0x0001] = 0x61;
        vdc.Ram[0x0800] = 0x80 | Foreground;
        vdc.Ram[0x0801] = 0x80 | Foreground;
        vdc.Ram.Slice(0x3000 + (0x41 * 16), 16).Clear();
        vdc.Ram[0x3000 + (0x41 * 16)] = 1;
        vdc.Ram.Slice(0x3000 + (0x61 * 16), 16).Clear();
        vdc.Ram[0x3000 + (0x61 * 16)] = 1;
        vdc.Ram[0x3000 + (0x61 * 16) + 1] = 1;
        CollectionAssert.AreEqual(new[] { "Aa" }, vdc.ReadTextScreen());

        // A glyph the ROM doesn't have reads as a space.
        vdc.Ram[0x3000 + (0x61 * 16) + 2] = 0xFF;
        CollectionAssert.AreEqual(new[] { "A " }, vdc.ReadTextScreen());
    }

    /// <summary>
    ///  In bitmap mode each scan line's bytes are dots, in the cell attribute's foreground (bits 0-3) and background
    ///  (bits 4-7), with no reverse (the guide's bitmap R12/R13 entry).
    /// </summary>
    [TestMethod]
    public void BitmapCellsTakeBothColoursFromTheAttribute()
    {
        C128Vdc vdc = TwoByOne();
        SetRegister(vdc, 25, 0xC7);
        vdc.Ram[0x0000] = 0b1100_0011;
        vdc.Ram[0x0002] = 0b0000_1111;
        vdc.Ram[0x0800] = 0x42;
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(new byte[] { 2, 2, 4, 4, 4, 4, 2, 2 }, pixels[0..8]);
        CollectionAssert.AreEqual(new byte[] { 4, 4, 4, 4, 2, 2, 2, 2 }, pixels[16..24]);

        // A bitmap has no text.
        CollectionAssert.AreEqual(new[] { "  " }, vdc.ReadTextScreen());
    }

    /// <summary>
    ///  Horizontal smooth scrolling moves the line left, the row's R27 extra character coming in at the right: on the
    ///  R8 and R9 by R22(7-4) - R25(3-0) pixels, on the R7A by R25(3-0).
    /// </summary>
    /// <param name="version">The chip's version.</param>
    /// <param name="scroll">R25(3-0).</param>
    [TestMethod]
    [DataRow(1, 6)]
    [DataRow(0, 1)]
    public void HorizontalScrollingMovesTheLineLeft(int version, int scroll)
    {
        C128Vdc vdc = TwoByOne(version);
        SetRegister(vdc, 27, 1);
        vdc.Ram[0x0002] = 1;
        vdc.Ram[0x0802] = Foreground;
        SetRegister(vdc, 25, 0x40 | scroll);
        byte[] pixels = Render(vdc);
        byte[] glyph = Row(0b1010_0001);
        CollectionAssert.AreEqual(glyph[1..8], pixels[0..7]);
        Assert.AreEqual(glyph[0], pixels[15], "The extra character's first pixel comes in at the right.");
    }

    /// <summary>
    ///  With intercharacter space, R22(3-0) limits the pixels shown to 5 of 8; in semigraphic mode the last shown pixel
    ///  fills the space; and in a reversed character only the shown pixels reverse, the space following the last one in
    ///  semigraphic mode.
    /// </summary>
    /// <param name="semigraphic">Whether R25 bit 5 is set.</param>
    /// <param name="reverse">Whether the attribute reverses the character.</param>
    /// <param name="glyph">The character's first scan line.</param>
    /// <param name="expected">The first scan line's 8 pixels.</param>
    [TestMethod]
    [DataRow(false, false, 0b1000_1111, 0b1000_1000)]
    [DataRow(true, false, 0b1000_1111, 0b1000_1111)]
    [DataRow(false, true, 0b1000_0111, 0b0111_1000)]
    [DataRow(true, true, 0b1000_0111, 0b0111_1111)]
    public void SpacingShowsTheBackgroundOrTheLastPixel(bool semigraphic, bool reverse, int glyph, int expected)
    {
        C128Vdc vdc = TwoByOne();
        SetRegister(vdc, 22, 0x74);
        SetRegister(vdc, 25, semigraphic ? 0x67 : 0x47);
        vdc.Ram[0x2000 + 16] = (byte)glyph;
        vdc.Ram[0x0800] = (byte)(Foreground | (reverse ? 0x40 : 0));
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(expected), pixels[0..8]);
    }

    /// <summary>
    ///  Scrolling keeps the shown pixels: 5 of 8 scrolled 3, on the R8 and R9 with R25(3-0) 4 and R22(3-0) (5 + 4)
    ///  modulo 8, 1 (the guide's table), and on the R7A with R25(3-0) 3 and R22(3-0) raised by 3, to 7; on the R7A also
    ///  7 of 8 (R22(3-0) 6) raised to 9, 5 of 8 scrolled 4, R22(3-0) raised to 8, the no-space value, and that value
    ///  unscrolled, all 8. The line starts at the character's pixel the scroll names.
    /// </summary>
    /// <param name="version">The chip's version.</param>
    /// <param name="r22">R22.</param>
    /// <param name="r25">R25.</param>
    /// <param name="scroll">The pixels scrolled.</param>
    /// <param name="expected">The character's 8 pixels as drawn, of which the line starts at the scroll's.</param>
    [TestMethod]
    [DataRow(1, 0x71, 0x44, 3, 0b1000_1000)]
    [DataRow(0, 0x77, 0x43, 3, 0b1000_1000)]
    [DataRow(0, 0x79, 0x43, 3, 0b1000_1110)]
    [DataRow(0, 0x78, 0x44, 4, 0b1000_1000)]
    [DataRow(0, 0x78, 0x40, 0, 0b1000_1111)]
    public void ScrollingKeepsTheShownPixels(int version, int r22, int r25, int scroll, int expected)
    {
        C128Vdc vdc = TwoByOne(version);
        SetRegister(vdc, 22, r22);
        SetRegister(vdc, 25, r25);
        vdc.Ram[0x2000 + 16] = 0b1000_1111;
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(expected)[scroll..8], pixels[0..(8 - scroll)]);
    }

    /// <summary>
    ///  Pixel double width draws each pixel as two dots, with R22(7-4) the character's pixels and R22(3-0) one more
    ///  than the no-space setting: 9 shows all 8, 8 only 7.
    /// </summary>
    [TestMethod]
    public void DoubleWidthPixelsAreTwoDots()
    {
        C128Vdc vdc = TwoByOne();
        SetRegister(vdc, 22, 0x89);
        SetRegister(vdc, 25, 0x58);
        Assert.AreEqual(32, vdc.Width);
        byte[] pixels = Render(vdc);
        byte[] glyph = Row(0b1010_0001);
        byte[] doubled = new byte[16];
        for (int pixel = 0; pixel < 8; pixel++)
        {
            doubled[2 * pixel] = doubled[(2 * pixel) + 1] = glyph[pixel];
        }

        CollectionAssert.AreEqual(doubled, pixels[0..16]);

        SetRegister(vdc, 22, 0x88);
        pixels = Render(vdc);
        CollectionAssert.AreEqual(new byte[] { Background, Background }, pixels[14..16]);
    }

    /// <summary>
    ///  Vertical smooth scrolling starts R24(4-0) scan lines into the first row.
    /// </summary>
    [TestMethod]
    public void VerticalScrollingMovesTheRowsUp()
    {
        C128Vdc vdc = TwoByOne();
        vdc.Ram[0x2000 + 16 + 2] = 0b1111_0000;
        SetRegister(vdc, 24, 2);
        byte[] pixels = Render(vdc);
        CollectionAssert.AreEqual(Row(0b1111_0000), pixels[0..8]);
    }

    // Two characters on one row: pointers at $0000 (A, then 0), attributes at $0800, the set at $2000, eight scan
    // lines, no cursor; A's first scan line is 1010 0001.
    private static C128Vdc TwoByOne(int version = 1)
    {
        C128Vdc vdc = new(version: version);
        SetRegister(vdc, 1, 2);
        SetRegister(vdc, 6, 1);
        SetRegister(vdc, 9, 7);
        SetRegister(vdc, 10, 0x20);
        SetRegister(vdc, 12, 0x00);
        SetRegister(vdc, 13, 0x00);
        SetRegister(vdc, 20, 0x08);
        SetRegister(vdc, 21, 0x00);
        SetRegister(vdc, 22, 0x78);
        SetRegister(vdc, 23, 7);
        // Attributes on and unscrolled: R25(3-0) 0 on the R7A and 7, R22(7-4), on the R8 and R9 (the guide's table of
        // R25 values).
        SetRegister(vdc, 25, version == 0 ? 0x40 : 0x47);
        SetRegister(vdc, 26, Background);
        SetRegister(vdc, 28, 0x20);
        vdc.Ram[0x0000] = 1;
        vdc.Ram[0x0800] = Foreground;
        vdc.Ram[0x0801] = Foreground;
        vdc.Ram[0x2000 + 16] = 0b1010_0001;
        return vdc;
    }

    /// <summary>
    ///  A colour written in one scan line draws from the next line on, as a raster bar does. When a whole frame has one
    ///  colour again, so has the picture.
    /// </summary>
    [TestMethod]
    public void AColourWrittenInALineDrawsFromTheNext()
    {
        C128Vdc vdc = FourByFour();
        RunLines(vdc, FrameLines);
        for (int line = 0; line < 4 * 4; line++)
        {
            RunDots(vdc, LineDots - 1);
            SetRegister(vdc, 26, (line + 1) & 0x0F);
            RunDots(vdc, 1);
        }

        RunLines(vdc, FrameLines - (4 * 4));
        vdc.Height.Should().Be(16);
        byte[] pixels = Render(vdc);
        for (int line = 0; line < 16; line++) { pixels[(line * 32) + 31].Should().Be((byte)line, "line {0}", line); }

        RunLines(vdc, FrameLines);
        Render(vdc).Should().OnlyContain(dot => dot == 0);
    }

    /// <summary>
    ///  Each scan line of a bitmap starts R1 + R27 bytes after the last, with R27 as it is when that ends, and scrolls
    ///  as R25 has it.
    /// </summary>
    [TestMethod]
    public void ABitmapLineStepsByTheRowIncrementOfTheLineBefore()
    {
        C128Vdc vdc = FourByFour();
        SetRegister(vdc, 25, 0x87);
        SetRegister(vdc, 26, 0xF0);
        vdc.Ram[4 + 100] = 0b0001_0000;
        vdc.Ram[4 + 100 + 4] = 0b0001_0000;
        RunLines(vdc, FrameLines);
        SetRegister(vdc, 27, 100);
        RunLines(vdc, 1);
        SetRegister(vdc, 27, 0);
        SetRegister(vdc, 25, 0x85);
        RunLines(vdc, FrameLines - 1);

        // The second line is unscrolled still; the third is two pixels to the left.
        byte[] pixels = Render(vdc);
        Array.IndexOf(pixels, (byte)0x0F).Should().Be(32 + 3);
        Array.LastIndexOf(pixels, (byte)0x0F).Should().Be(64 + 1);
        pixels.Count(dot => dot != 0).Should().Be(2);
    }

    /// <summary>
    ///  When a frame's registers change partway, a new start address counts from the next frame.
    /// </summary>
    [TestMethod]
    public void TheStartAddressCountsAtAFramesStart()
    {
        C128Vdc vdc = FourByFour();
        SetRegister(vdc, 25, 0x87);
        SetRegister(vdc, 26, 0xF0);
        for (int address = 0x1000; address < 0x1040; address++) { vdc.Ram[address] = 0xFF; }
        RunLines(vdc, FrameLines + 4);
        SetRegister(vdc, 12, 0x10);
        SetRegister(vdc, 26, 0xE0);
        RunLines(vdc, FrameLines - 4);
        Render(vdc).Should().OnlyContain(dot => dot == 0);
        RunLines(vdc, FrameLines);
        Render(vdc).Should().OnlyContain(dot => dot == 0x0E);
    }

    /// <summary>
    ///  The rows come round again when R4 is lowered below the row, and the picture is still one display high.
    /// </summary>
    [TestMethod]
    public void RowsThatComeRoundAgainAreOneDisplay()
    {
        C128Vdc vdc = FourByFour();
        int height = vdc.Height;
        RunLines(vdc, 4);
        SetRegister(vdc, 26, 0xE0);
        RunLines(vdc, height);
        SetRegister(vdc, 4, 1);
        long frame = vdc.Frames;
        for (int line = 0; vdc.Frames == frame && line < 256 * 32; line++) { RunLines(vdc, 1); }
        vdc.Frames.Should().Be(frame + 1);
        vdc.Height.Should().Be(height);
    }

    /// <summary>
    ///  A frame whose lines change their width is as wide as its widest, whatever R1 is by the time it is drawn.
    /// </summary>
    [TestMethod]
    public void AFrameIsAsWideAsItsWidestLines()
    {
        C128Vdc vdc = FourByFour();
        SetRegister(vdc, 26, 0xF1);
        int width = vdc.Width;
        RunLines(vdc, FrameLines + 4);
        SetRegister(vdc, 1, 2);
        RunLines(vdc, FrameLines - 4);
        vdc.Width.Should().Be(width);
        Render(vdc).Should().HaveCount(width * vdc.Height);
        SetRegister(vdc, 1, 0);
        vdc.Width.Should().Be(width);
    }

    /// <summary>
    ///  With the highest R4 the row counter comes round as the last row ends, which keeps the frame's display.
    /// </summary>
    [TestMethod]
    public void TheLongestFrameKeepsItsDisplay()
    {
        C128Vdc vdc = FourByFour();
        SetRegister(vdc, 4, 0xFF);
        SetRegister(vdc, 26, 0xF1);
        RunLines(vdc, 4);
        SetRegister(vdc, 26, 0xF2);
        long frame = vdc.Frames;
        for (int line = 0; vdc.Frames == frame && line < 257 * 32; line++) { RunLines(vdc, 1); }
        byte[] pixels = Render(vdc);
        pixels[vdc.Width].Should().Be(1, "the second line came before the change");
        pixels[^1].Should().Be(2);
    }

    /// <summary>
    ///  Risen from Oblivion's picture has a row to each scan line, and 217 rows still fill a PAL frame. It writes 0 to
    ///  R9 in the middle of the first row's second line, and 1 in the middle of the row on line 123. That makes 2 + 122
    ///  + (94 × 2) = 312 lines, since each write counts from the row after.
    /// </summary>
    [TestMethod]
    public void RowsCanChangeTheirHeightInAFrame()
    {
        C128Vdc vdc = FourByFour();
        SetRegister(vdc, 4, 216);
        SetRegister(vdc, 6, 124);
        SetRegister(vdc, 9, 1);
        SetRegister(vdc, 25, 0x47);
        vdc.Ram[0x2000] = 0xFF;
        for (int cell = 0; cell < 124 * 4; cell++) { vdc.Ram[0x0800 + cell] = (byte)(cell / 4 % 16); }
        SetRegister(vdc, 20, 0x08);
        for (int frame = 1; frame < 3; frame++)
        {
            RunDots(vdc, LineDots + (LineDots / 2));
            SetRegister(vdc, 9, 0);
            RunLines(vdc, 122);
            SetRegister(vdc, 9, 1);
            RunLines(vdc, 2);
            vdc.VerticalBlank.Should().BeFalse();
            RunLines(vdc, 1);
            vdc.VerticalBlank.Should().BeTrue();
            RunLines(vdc, 312 - 126 - 1);
            vdc.Frames.Should().Be(frame);
            RunDots(vdc, LineDots / 2);
            vdc.Frames.Should().Be(frame + 1);
        }

        // The first and last displayed rows have two lines.
        vdc.Height.Should().Be(126);
        byte[] pixels = Render(vdc);
        for (int row = 0; row < 124; row++)
        {
            int line = row == 0 ? 0 : row + 1;
            pixels[line * 32].Should().Be((byte)(row % 16), "row {0}", row);
        }
    }

    private const int LineDots = 8 * 8;
    private const int FrameLines = 6 * 4;

    // Four characters by four rows of four lines, blank, in a frame of 6 rows of 8 characters, as
    // its second frame starts. A tick is a dot.
    private static C128Vdc FourByFour()
    {
        C128Vdc vdc = new(cpuHertz: 16_000_000);
        SetRegister(vdc, 0, 7);
        SetRegister(vdc, 1, 4);
        SetRegister(vdc, 4, 5);
        SetRegister(vdc, 6, 4);
        SetRegister(vdc, 9, 3);
        SetRegister(vdc, 10, 0x20);
        SetRegister(vdc, 22, 0x78);
        SetRegister(vdc, 23, 3);
        SetRegister(vdc, 25, 0x07);
        SetRegister(vdc, 28, 0x20);

        // The first frame is shorter: its first line started before R9 was set.
        while (vdc.Frames == 0) { vdc.Tick(); }
        return vdc;
    }

    private static void RunLines(C128Vdc vdc, int lines) => RunDots(vdc, lines * LineDots);

    private static void RunDots(C128Vdc vdc, int dots)
    {
        for (int dot = 0; dot < dots; dot++) { vdc.Tick(); }
    }

    private static byte[] Render(C128Vdc vdc)
    {
        byte[] pixels = new byte[vdc.Width * vdc.Height];
        vdc.Render(pixels);
        return pixels;
    }

    private static byte[] Row(int bits)
    {
        byte[] row = new byte[8];
        for (int dot = 0; dot < 8; dot++)
        {
            row[dot] = (byte)((bits & (0x80 >> dot)) != 0 ? Foreground : Background);
        }

        return row;
    }

    private static void SetRegister(C128Vdc vdc, int register, int value)
    {
        vdc.Write(0, (byte)register);
        vdc.Write(1, (byte)value);
    }
}
