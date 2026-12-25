// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The V9938's ports, screen modes, sprites, status and timing, against Yamaha's data book.
/// </summary>
[TestClass]
public class V9938Tests
{
    // The frame's border in pixels, and the frame's row of the picture's first line with 192 lines on NTSC.
    private const int Border = 28;
    private const int TopBorder = 26;

    // Register values the tests share.
    private const byte ScreenOn = 0x40;

    /// <summary>
    ///  Two bytes to port 1 set the address's low 14 bits and register 14 the rest; a carry steps register 14 on.
    /// </summary>
    [TestMethod]
    public void DataPortReachesAll128K()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        SetWriteAddress(vdp, 0x1_3FFF);
        vdp.WriteData(0xAA);
        vdp.WriteData(0xBB);
        vdp.Memory[0x1_3FFF].Should().Be(0xAA);
        vdp.Memory[0x1_4000].Should().Be(0xBB);
        vdp.Registers[14].Should().Be(5);
        vdp.Address.Should().Be(0x1_4001);

        SetReadAddress(vdp, 0x1_3FFF);
        vdp.ReadData().Should().Be(0xAA);
        vdp.ReadData().Should().Be(0xBB);

        // The last address steps on to the first.
        SetWriteAddress(vdp, 0x1_FFFF);
        vdp.WriteData(1);
        vdp.Address.Should().Be(0);
    }

    /// <summary>
    ///  The TMS9918A's modes keep register 14, so that the address wraps at 16 KB; the new ones step it on.
    /// </summary>
    /// <param name="mode">The screen mode.</param>
    /// <param name="steps">Whether register 14 steps on.</param>
    [TestMethod]
    [DataRow(V9938Mode.Graphic1, false)]
    [DataRow(V9938Mode.Graphic2, false)]
    [DataRow(V9938Mode.Multicolor, false)]
    [DataRow(V9938Mode.Text1, false)]
    [DataRow(V9938Mode.Text2, true)]
    [DataRow(V9938Mode.Graphic3, true)]
    [DataRow(V9938Mode.Graphic4, true)]
    [DataRow(V9938Mode.Graphic5, true)]
    [DataRow(V9938Mode.Graphic6, true)]
    [DataRow(V9938Mode.Graphic7, true)]
    public void AddressCarryDependsOnTheMode(V9938Mode mode, bool steps)
    {
        V9938 vdp = Create(mode);
        vdp.Mode.Should().Be(mode);
        SetWriteAddress(vdp, 0x3FFF);
        vdp.WriteData(1);
        vdp.Address.Should().Be(steps ? 0x4000 : 0);
    }

    /// <summary>
    ///  GRAPHIC 6 and 7 keep even addresses in the memory's first half and odd ones in the second.
    /// </summary>
    [TestMethod]
    public void WideBitmapsUseBothHalvesOfTheMemory()
    {
        V9938 vdp = Create(V9938Mode.Graphic7);
        SetWriteAddress(vdp, 0x0002);
        vdp.WriteData(0x12);
        vdp.WriteData(0x34);
        vdp.Memory[0x0001].Should().Be(0x12);
        vdp.Memory[0x1_0001].Should().Be(0x34);
        SetReadAddress(vdp, 0x0002);
        vdp.ReadData().Should().Be(0x12);
        vdp.ReadData().Should().Be(0x34);
    }

    /// <summary>
    ///  Port 3 writes the register that register 17 names and steps on, unless bit 7 is set; it can't write 17.
    /// </summary>
    [TestMethod]
    public void IndirectWritesStepOnThroughTheRegisters()
    {
        V9938 vdp = new();
        WriteRegister(vdp, 17, 15);
        vdp.WriteIndirect(0x01);
        vdp.WriteIndirect(0x02);
        vdp.WriteIndirect(0x55);
        vdp.WriteIndirect(0x03);
        vdp.Registers[15].Should().Be(1);
        vdp.Registers[16].Should().Be(2);
        vdp.Registers[17].Should().Be(19);
        vdp.Registers[18].Should().Be(3);

        WriteRegister(vdp, 17, 0x80 | 7);
        vdp.WriteIndirect(0x11);
        vdp.WriteIndirect(0x22);
        vdp.Registers[7].Should().Be(0x22);
        vdp.Registers[8].Should().Be(0);
        vdp.Registers[17].Should().Be(0x87);
    }

    /// <summary>
    ///  Port 2 takes red and blue and then green, and register 16 steps on; a write to it starts a color again.
    /// </summary>
    [TestMethod]
    public void PaletteTakesTwoBytesAColor()
    {
        V9938 vdp = new();
        vdp.GetPaletteColor(2).Should().Be((1, 6, 1));
        vdp.GetPaletteColor(8).Should().Be((7, 1, 1));
        vdp.GetPaletteColor(13).Should().Be((6, 2, 5));

        WriteRegister(vdp, 16, 15);
        vdp.WritePalette(0x35);
        vdp.WritePalette(0x02);
        vdp.WritePalette(0x71);
        vdp.WritePalette(0x06);
        vdp.GetPaletteColor(15).Should().Be((3, 2, 5));
        vdp.GetPaletteColor(0).Should().Be((7, 6, 1));

        vdp.WritePalette(0x77);
        WriteRegister(vdp, 16, 4);
        vdp.WritePalette(0x12);
        vdp.WritePalette(0x03);
        vdp.GetPaletteColor(4).Should().Be((1, 3, 2));
    }

    /// <summary>
    ///  A frame is 262 lines of 1,368 clocks, or 313 with register 9's bit 1, and the frame flag comes after the last
    ///  picture line: 192, or 212 with bit 7.
    /// </summary>
    /// <param name="register9">Register 9.</param>
    /// <param name="lines">The lines in the frame.</param>
    /// <param name="top">The picture's first line.</param>
    /// <param name="height">The picture's lines.</param>
    [TestMethod]
    [DataRow(0x00, 262, 42, 192)]
    [DataRow(0x80, 262, 32, 212)]
    [DataRow(0x02, 313, 69, 192)]
    [DataRow(0x82, 313, 59, 212)]
    public void FrameHasTheStandardsLines(int register9, int lines, int top, int height)
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        WriteRegister(vdp, 9, (byte)register9);
        WriteRegister(vdp, 1, ScreenOn | 0x20);
        vdp.LinesPerFrame.Should().Be(lines);
        vdp.PictureTop.Should().Be(top);

        (vdp.PeekStatus(2) & 0x40).Should().Be(0x40);
        RunTo(vdp, top);
        (vdp.PeekStatus(2) & 0x40).Should().Be(0);
        RunTo(vdp, top + height - 1);
        vdp.Run(V9938.ClocksPerLine - 1);
        vdp.InterruptRequest.Should().BeFalse();
        vdp.Run(1);
        vdp.InterruptRequest.Should().BeTrue();
        (vdp.PeekStatus(2) & 0x40).Should().Be(0x40);
        vdp.ReadStatus().Should().Be(0x9F);
        vdp.InterruptRequest.Should().BeFalse();

        vdp.Run((lines - vdp.Line) * V9938.ClocksPerLine);
        vdp.Frames.Should().Be(1);
        vdp.Line.Should().Be(0);
    }

    /// <summary>
    ///  HR is clear for the 1,024 clocks of a line's picture.
    /// </summary>
    [TestMethod]
    public void HorizontalFlagFollowsTheLine()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        int shown = 0;
        for (int clock = 0; clock < V9938.ClocksPerLine; clock++)
        {
            if ((vdp.PeekStatus(2) & 0x20) == 0) { shown++; }
            vdp.Run(1);
        }

        shown.Should().Be(1024);
    }

    /// <summary>
    ///  The line interrupt comes at the end of the line register 19 names, which register 23 scrolls, and a read of
    ///  status register 1 ends it.
    /// </summary>
    [TestMethod]
    public void LineInterruptComesAfterItsLine()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        WriteRegister(vdp, 0, (byte)(vdp.Registers[0] | 0x10));
        WriteRegister(vdp, 19, 110);
        WriteRegister(vdp, 23, 10);
        RunTo(vdp, 42 + 100);
        vdp.InterruptRequest.Should().BeFalse();
        vdp.Run(V9938.ClocksPerLine);
        vdp.InterruptRequest.Should().BeTrue();

        WriteRegister(vdp, 15, 1);
        vdp.ReadStatus().Should().Be(1);
        vdp.InterruptRequest.Should().BeFalse();
        vdp.ReadStatus().Should().Be(0);
    }

    /// <summary>
    ///  Without its interrupt the line flag lasts until the next line ends.
    /// </summary>
    [TestMethod]
    public void LineFlagWithoutItsInterruptLastsALine()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        WriteRegister(vdp, 19, 5);
        RunTo(vdp, 42 + 6);
        vdp.PeekStatus(1).Should().Be(1);
        vdp.Run(V9938.ClocksPerLine);
        vdp.PeekStatus(1).Should().Be(0);
    }

    /// <summary>
    ///  A program that has 212 lines at line 192 and 192 lines at 212 has the picture go on through the borders.
    /// </summary>
    [TestMethod]
    public void PictureGoesOnWhenItsHeightChangesInTime()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        RunTo(vdp, 42 + 100);
        WriteRegister(vdp, 9, 0x80);
        RunTo(vdp, 42 + 200);
        WriteRegister(vdp, 9, 0x00);
        RunTo(vdp, 42 + 215);
        (vdp.PeekStatus(2) & 0x40).Should().Be(0);
        (vdp.PeekStatus(0) & 0x80).Should().Be(0);
    }

    /// <summary>
    ///  Register 18 moves the picture: 1-7 left and up, 15-8 right and down.
    /// </summary>
    [TestMethod]
    public void AdjustmentMovesThePicture()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        vdp.Memory[0] = 0xF0;
        Pixel(vdp, 0, 0).Should().Be((7, 7, 7));

        WriteRegister(vdp, 18, 0x17);
        Pixel(vdp, -14, -1).Should().Be((7, 7, 7));

        WriteRegister(vdp, 18, 0x88);
        Pixel(vdp, 16, 8).Should().Be((7, 7, 7));
    }

    /// <summary>
    ///  TEXT 1 shows 40 characters of six dots, nine dots in from the other modes' left edge.
    /// </summary>
    [TestMethod]
    public void Text1ShowsCharacters()
    {
        V9938 vdp = Create(V9938Mode.Text1);
        WriteRegister(vdp, 2, 0x00);
        WriteRegister(vdp, 4, 0x01);
        WriteRegister(vdp, 7, 0xF4);
        vdp.Memory[40 + 1] = 0x41;
        vdp.Memory[0x800 + (0x41 * 8) + 2] = 0x84;

        // Character (1, 1), its third line.
        for (int dot = 0; dot < 6; dot++)
        {
            Pixel(vdp, 18 + ((6 + dot) * 2), 8 + 2).Should().Be(dot is 0 or 5 ? (7, 7, 7) : (1, 1, 7));
        }
    }

    /// <summary>
    ///  TEXT 2 shows 80 characters, and those its color table marks in register 12's colors while register 13 says so.
    /// </summary>
    [TestMethod]
    public void Text2MarksCharacters()
    {
        V9938 vdp = Create(V9938Mode.Text2);
        WriteRegister(vdp, 2, 0x03);
        WriteRegister(vdp, 3, 0x2F);
        WriteRegister(vdp, 10, 0x00);
        WriteRegister(vdp, 4, 0x02);
        WriteRegister(vdp, 7, 0xF4);
        WriteRegister(vdp, 12, 0x8D);
        vdp.Memory[81] = 0x41;
        vdp.Memory[0x1000 + (0x41 * 8)] = 0x80;

        // Character 81's bit in the table at $0A00.
        vdp.Memory[0x0A00 + 10] = 0x40;
        Pixel(vdp, 18 + 6, 8).Should().Be((7, 7, 7));
        Pixel(vdp, 18 + 7, 8).Should().Be((1, 1, 7));

        WriteRegister(vdp, 13, 0x10);
        Pixel(vdp, 18 + 6, 8).Should().Be((7, 1, 1));
        Pixel(vdp, 18 + 7, 8).Should().Be((6, 2, 5));
        Pixel(vdp, 18, 8).Should().Be((1, 1, 7));

        // Ten frames of each.
        WriteRegister(vdp, 13, 0x11);
        for (int frame = 0; frame < 40; frame++)
        {
            Pixel(vdp, 18 + 6, 8).Should().Be((frame / 10) % 2 == 0 ? (7, 1, 1) : (7, 7, 7), $"in frame {frame}");
            vdp.Run(vdp.ClocksPerFrame);
        }
    }

    /// <summary>
    ///  GRAPHIC 1 takes a character's colors from its group of eight, and color 0 shows the backdrop.
    /// </summary>
    [TestMethod]
    public void Graphic1ShowsPatterns()
    {
        V9938 vdp = Create(V9938Mode.Graphic1);
        WriteRegister(vdp, 2, 0x06);
        WriteRegister(vdp, 3, 0x80);
        WriteRegister(vdp, 4, 0x00);
        WriteRegister(vdp, 7, 0x04);
        vdp.Memory[0x1800 + 33] = 0x41;
        vdp.Memory[(0x41 * 8) + 1] = 0xF0;
        vdp.Memory[0x2000 + 8] = 0x80;
        Pixel(vdp, 16 + 6, 9).Should().Be((7, 1, 1));
        Pixel(vdp, 16 + 8, 9).Should().Be((1, 1, 7));

        // Register 8's bit 5 makes color 0 the palette's.
        WriteRegister(vdp, 8, 0x20);
        Pixel(vdp, 16 + 8, 9).Should().Be((0, 0, 0));
    }

    /// <summary>
    ///  GRAPHIC 2 and 3 have a set of patterns for each third of the screen, and two colors for each pattern line.
    /// </summary>
    /// <param name="mode">The screen mode.</param>
    [TestMethod]
    [DataRow(V9938Mode.Graphic2)]
    [DataRow(V9938Mode.Graphic3)]
    public void Graphic2HasThreeSetsOfPatterns(V9938Mode mode)
    {
        V9938 vdp = Create(mode);
        WriteRegister(vdp, 8, 0x02);
        WriteRegister(vdp, 2, 0x06);
        WriteRegister(vdp, 3, 0xFF);
        WriteRegister(vdp, 4, 0x03);
        vdp.Memory[0x1800 + (17 * 32) + 2] = 0x10;
        vdp.Memory[0x1000 + (0x10 * 8) + 5] = 0x01;
        vdp.Memory[0x3000 + (0x10 * 8) + 5] = 0xF4;
        Pixel(vdp, 32 + 12, 141).Should().Be((1, 1, 7));
        Pixel(vdp, 32 + 14, 141).Should().Be((7, 7, 7));

        // With the mask's bits clear, all three thirds use the first's.
        WriteRegister(vdp, 3, 0x9F);
        WriteRegister(vdp, 4, 0x00);
        vdp.Memory[(0x10 * 8) + 5] = 0x80;
        vdp.Memory[0x2000 + (0x10 * 8) + 5] = 0x8D;
        Pixel(vdp, 32, 141).Should().Be((7, 1, 1));
        Pixel(vdp, 32 + 2, 141).Should().Be((6, 2, 5));
    }

    /// <summary>
    ///  MULTICOLOR shows blocks of 4 × 4 dots.
    /// </summary>
    [TestMethod]
    public void MulticolorShowsBlocks()
    {
        V9938 vdp = Create(V9938Mode.Multicolor);
        WriteRegister(vdp, 2, 0x02);
        vdp.Memory[0x800 + 32] = 0x05;

        // Row 1's name uses the pattern's bytes 2 and 3.
        vdp.Memory[(5 * 8) + 3] = 0x8F;
        Pixel(vdp, 7, 15).Should().Be((7, 1, 1));
        Pixel(vdp, 8, 12).Should().Be((7, 7, 7));
    }

    /// <summary>
    ///  The bitmap modes' dots, on the page register 2 names.
    /// </summary>
    /// <param name="mode">The screen mode.</param>
    /// <param name="page">Register 2.</param>
    /// <param name="address">The address of the byte.</param>
    /// <param name="value">The byte.</param>
    /// <param name="x">A pixel of the byte.</param>
    /// <param name="y">Its line.</param>
    /// <param name="red">The pixel's red.</param>
    /// <param name="green">The pixel's green.</param>
    /// <param name="blue">The pixel's blue.</param>
    [TestMethod]
    [DataRow(V9938Mode.Graphic4, 0x3F, 0x8000 + (100 * 128) + 3, 0x8F, 12, 100, 7, 1, 1)]
    [DataRow(V9938Mode.Graphic4, 0x3F, 0x8000 + (100 * 128) + 3, 0x8F, 15, 100, 7, 7, 7)]
    [DataRow(V9938Mode.Graphic4, 0x7F, 0x1_8000 + 3, 0x8F, 14, 0, 7, 7, 7)]
    [DataRow(V9938Mode.Graphic5, 0x1F, (3 * 128) + 1, 0x1B, 7, 3, 3, 7, 3)]
    [DataRow(V9938Mode.Graphic5, 0x1F, (3 * 128) + 1, 0x1B, 6, 3, 1, 6, 1)]
    [DataRow(V9938Mode.Graphic6, 0x1F, (3 * 256) + 1, 0x8F, 2, 3, 7, 1, 1)]
    [DataRow(V9938Mode.Graphic6, 0x3F, 0x1_0000 + (3 * 256) + 255, 0x8F, 511, 3, 7, 7, 7)]
    [DataRow(V9938Mode.Graphic7, 0x1F, (191 * 256) + 254, 0xB6, 509, 191, 5, 5, 4)]
    public void BitmapsShowTheirPage(
        V9938Mode mode, int page, int address, int value, int x, int y, int red, int green, int blue)
    {
        V9938 vdp = Create(mode);
        WriteRegister(vdp, 2, (byte)page);
        SetWriteAddress(vdp, address);
        vdp.WriteData((byte)value);
        Pixel(vdp, x, y).Should().Be((red, green, blue));
    }

    /// <summary>
    ///  GRAPHIC 5's backdrop has a color for even dots and one for odd ones.
    /// </summary>
    [TestMethod]
    public void Graphic5BackdropTiles()
    {
        V9938 vdp = Create(V9938Mode.Graphic5);
        WriteRegister(vdp, 7, 0x0B);
        Pixel(vdp, -2, 0).Should().Be((1, 6, 1));
        Pixel(vdp, -1, 0).Should().Be((3, 7, 3));
        Pixel(vdp, 0, 0).Should().Be((1, 6, 1));
        Pixel(vdp, 1, 0).Should().Be((3, 7, 3));
    }

    /// <summary>
    ///  Register 23 scrolls the picture up, round the page's 256 lines.
    /// </summary>
    [TestMethod]
    public void VerticalOffsetScrolls()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        vdp.Memory[20 * 128] = 0xF0;
        WriteRegister(vdp, 23, 200);
        Pixel(vdp, 0, 76).Should().Be((7, 7, 7));
    }

    /// <summary>
    ///  Register 9's bit 2 shows the even page in the first field and the odd one in the second; with bit 3 the second
    ///  field's lines lie between the first's.
    /// </summary>
    [TestMethod]
    public void InterlaceShowsBothPages()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        WriteRegister(vdp, 2, 0x3F);
        WriteRegister(vdp, 9, 0x0C);
        vdp.Memory[0] = 0x80;
        vdp.Memory[0x8000] = 0xF0;
        vdp.Run(vdp.ClocksPerFrame * 2);
        vdp.ScannedColor(Border, TopBorder * 2).Should().Be((7, 1, 1));
        vdp.ScannedColor(Border, (TopBorder * 2) + 1).Should().Be((7, 7, 7));

        // The frame of current memory has both too.
        byte[] pixels = new byte[vdp.Width * vdp.Height * 4];
        vdp.Render(pixels, scanned: false);
        int blue = (((TopBorder * 2 * vdp.Width) + Border) * 4) + 2;
        pixels[blue].Should().Be(36);
        pixels[blue + (vdp.Width * 4)].Should().Be(255);
    }

    /// <summary>
    ///  A 60 Hz frame is in the middle of a PAL monitor's.
    /// </summary>
    [TestMethod]
    public void NtscFrameIsCenteredOnAPalMonitor()
    {
        V9938 vdp = Create(V9938Mode.Graphic4, palMonitor: true);
        vdp.Height.Should().Be(294 * 2);
        vdp.Memory[0] = 0xF0;
        WriteRegister(vdp, 7, 4);
        vdp.Run(vdp.ClocksPerFrame);
        vdp.ScannedColor(0, 24 * 2).Should().Be((0, 0, 0));
        vdp.ScannedColor(0, 25 * 2).Should().Be((1, 1, 7));
        vdp.ScannedColor(Border, (25 + TopBorder) * 2).Should().Be((7, 7, 7));

        // Nothing stays of a 50 Hz frame's border around it.
        WriteRegister(vdp, 9, 0x02);
        vdp.Run(vdp.ClocksPerFrame);
        vdp.ScannedColor(0, 0).Should().Be((1, 1, 7));
        vdp.ScannedColor(0, 293 * 2).Should().Be((1, 1, 7));
        WriteRegister(vdp, 9, 0x00);
        vdp.Run(vdp.ClocksPerFrame);
        vdp.ScannedColor(0, 0).Should().Be((0, 0, 0));
        vdp.ScannedColor(0, 293 * 2).Should().Be((0, 0, 0));
    }

    /// <summary>
    ///  The line interrupt comes once a frame, also with the picture as high up as it goes, 261 lines before the end.
    /// </summary>
    [TestMethod]
    public void LineInterruptComesOnceAFrame()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        WriteRegister(vdp, 0, (byte)(vdp.Registers[0] | 0x10));
        WriteRegister(vdp, 9, 0x82);
        WriteRegister(vdp, 18, 0x70);
        WriteRegister(vdp, 19, 2);
        WriteRegister(vdp, 15, 1);
        int interrupts = 0;
        for (int line = 0; line < vdp.LinesPerFrame; line++)
        {
            vdp.Run(V9938.ClocksPerLine);
            interrupts += vdp.ReadStatus() & 1;
        }

        interrupts.Should().Be(1);
    }

    /// <summary>
    ///  Sprite mode 1 shows four sprites on a line, notes the fifth, and flags two that touch.
    /// </summary>
    [TestMethod]
    public void SpriteMode1ShowsFourOnALine()
    {
        V9938 vdp = Create(V9938Mode.Graphic1);
        WriteRegister(vdp, 8, 0x00);
        WriteRegister(vdp, 5, 0x10);
        WriteRegister(vdp, 6, 0x03);
        vdp.Memory.Slice(0x1800, 8).Fill(0x80);
        for (int sprite = 0; sprite < 5; sprite++)
        {
            SetSprite(vdp, 0x800, sprite, 49, 20 * sprite, 0, 0x0F);
        }

        vdp.Memory[0x800 + 20] = 208;
        vdp.Run(vdp.ClocksPerFrame);
        vdp.ScannedColor(Border + 120, (TopBorder + 50) * 2).Should().Be((7, 7, 7));
        vdp.ScannedColor(Border + 160, (TopBorder + 50) * 2).Should().NotBe((7, 7, 7));
        vdp.ReadStatus().Should().Be(0x80 | 0x40 | 4);

        // The early clock puts a sprite 32 dots to the left.
        SetSprite(vdp, 0x800, 1, 49, 32, 0, 0x8F);
        vdp.Run(vdp.ClocksPerFrame);
        vdp.ReadStatus().Should().Be(0xE4);

        // A transparent one doesn't touch any.
        SetSprite(vdp, 0x800, 1, 49, 32, 0, 0x80);
        vdp.Run(vdp.ClocksPerFrame);
        vdp.ReadStatus().Should().Be(0xC4);

        // A line with five is noted also while the last frame's flag is still set.
        vdp.Memory[0x800 + 16] = 208;
        vdp.Run(vdp.ClocksPerFrame);
        vdp.PeekStatus(0).Should().Be(0x84);
        SetSprite(vdp, 0x800, 4, 49, 80, 0, 0x0F);
        vdp.Run(vdp.ClocksPerFrame);
        vdp.ReadStatus().Should().Be(0xC4);
    }

    /// <summary>
    ///  Sprite mode 2 shows eight sprites on a line, takes a color for each line, and ends at 216.
    /// </summary>
    [TestMethod]
    public void SpriteMode2HasAColorForEachLine()
    {
        V9938 vdp = CreateWithSprites(V9938Mode.Graphic4);
        vdp.Memory.Slice(0x7800, 8).Fill(0x80);
        for (int sprite = 0; sprite < 9; sprite++)
        {
            SetSprite(vdp, 0x7600, sprite, 49, 20 * sprite, 0, 0);
            vdp.Memory[0x7400 + (sprite * 16)] = 0x08;
            vdp.Memory[0x7400 + (sprite * 16) + 1] = 0x0F;
        }

        vdp.Memory[0x7600 + 36] = 216;
        vdp.Run(vdp.ClocksPerFrame);
        vdp.ScannedColor(Border + 280, (TopBorder + 50) * 2).Should().Be((7, 1, 1));
        vdp.ScannedColor(Border + 280, (TopBorder + 51) * 2).Should().Be((7, 7, 7));
        vdp.ScannedColor(Border + 320, (TopBorder + 50) * 2).Should().NotBe((7, 1, 1));
        vdp.ReadStatus().Should().Be(0x80 | 0x40 | 8);

        // Register 8's bit 1 turns them off.
        WriteRegister(vdp, 8, 0x02);
        vdp.Run(vdp.ClocksPerFrame);
        vdp.ScannedColor(Border + 280, (TopBorder + 50) * 2).Should().NotBe((7, 1, 1));
    }

    /// <summary>
    ///  Three sprites in seven colors, as in the data book's example: those with CC set share the priority of the one
    ///  before them without it, their colors combine, and they don't collide.
    /// </summary>
    [TestMethod]
    public void ThreeSpritesMakeSevenColors()
    {
        V9938 vdp = CreateWithSprites(V9938Mode.Graphic4);
        for (int sprite = 0; sprite < 3; sprite++)
        {
            // Each dot of the eight has another combination of the three.
            vdp.Memory[0x7800 + (sprite * 8)] = (byte)(sprite switch { 0 => 0x0F, 1 => 0x33, _ => 0x55 });
            SetSprite(vdp, 0x7600, sprite, 49, 100, sprite, 0);
            vdp.Memory[0x7400 + (sprite * 16)] = (byte)(sprite == 0 ? 8 : 0x40 | (8 >> sprite));
        }

        SetSprite(vdp, 0x7600, 3, 216, 0, 0, 0);
        vdp.Run(vdp.ClocksPerFrame);
        for (int dot = 1; dot < 8; dot++)
        {
            vdp.ScannedColor(Border + ((100 + dot) * 2), (TopBorder + 50) * 2).Should()
                .Be(vdp.GetPaletteColor(dot * 2), $"at dot {dot}");
        }

        (vdp.ReadStatus() & 0x20).Should().Be(0);
    }

    /// <summary>
    ///  A sprite with CC set combines its color with the one before it and doesn't collide with it; without, the first is
    ///  in front and they collide, unless IC is set.
    /// </summary>
    [TestMethod]
    public void SpritesWithoutPriorityCombineColors()
    {
        V9938 vdp = CreateWithSprites(V9938Mode.Graphic4);
        vdp.Memory[0x7800] = 0xF0;
        vdp.Memory[0x7808] = 0x3C;
        SetSprite(vdp, 0x7600, 0, 49, 100, 0, 0);
        SetSprite(vdp, 0x7600, 1, 49, 100, 1, 0);
        SetSprite(vdp, 0x7600, 2, 216, 0, 0, 0);
        vdp.Memory[0x7400] = 0x08;
        vdp.Memory[0x7410] = 0x40 | 0x04;
        vdp.Run(vdp.ClocksPerFrame);
        SpritePixel(100).Should().Be(vdp.GetPaletteColor(8));
        SpritePixel(102).Should().Be(vdp.GetPaletteColor(12));
        SpritePixel(104).Should().Be(vdp.GetPaletteColor(4));
        (vdp.ReadStatus() & 0x20).Should().Be(0);

        // With CC clear the first is in front, and they collide at (102, 50), which the registers have as (114, 58).
        vdp.Memory[0x7410] = 0x04;
        vdp.Run(vdp.ClocksPerFrame);
        SpritePixel(102).Should().Be(vdp.GetPaletteColor(8));
        vdp.PeekStatus(3).Should().Be(114);
        vdp.PeekStatus(4).Should().Be(0xFE);
        vdp.PeekStatus(6).Should().Be(0xFC);
        (vdp.ReadStatus() & 0x20).Should().Be(0x20);
        WriteRegister(vdp, 15, 5);
        vdp.ReadStatus().Should().Be(58);
        vdp.PeekStatus(3).Should().Be(0);

        // IC turns collisions off for the line.
        WriteRegister(vdp, 15, 0);
        vdp.Memory[0x7410] = 0x24;
        vdp.Run(vdp.ClocksPerFrame);
        (vdp.ReadStatus() & 0x20).Should().Be(0);

        // A sprite with CC set and none before it doesn't show.
        vdp.Memory[0x7400] = 0x48;
        vdp.Run(vdp.ClocksPerFrame);
        SpritePixel(100).Should().NotBe(vdp.GetPaletteColor(8));

        (int, int, int) SpritePixel(int x) => vdp.ScannedColor(Border + (x * 2), (TopBorder + 50) * 2);
    }

    /// <summary>
    ///  Sprites in GRAPHIC 5 have a color for each half of a dot, and in GRAPHIC 7 fixed colors.
    /// </summary>
    [TestMethod]
    public void SpriteColorsFollowTheMode()
    {
        V9938 vdp = CreateWithSprites(V9938Mode.Graphic5);
        vdp.Memory[0x7800] = 0x80;
        SetSprite(vdp, 0x7600, 0, 49, 10, 0, 0);
        SetSprite(vdp, 0x7600, 1, 216, 0, 0, 0);
        vdp.Memory[0x7400] = 0x0B;
        Pixel(vdp, 20, 50).Should().Be(vdp.GetPaletteColor(2));
        Pixel(vdp, 21, 50).Should().Be(vdp.GetPaletteColor(3));

        vdp = CreateWithSprites(V9938Mode.Graphic7);
        Write(vdp, 0x7800, 0x80);
        Write(vdp, 0x7600, 49);
        Write(vdp, 0x7601, 10);
        Write(vdp, 0x7604, 216);
        Write(vdp, 0x7400, 0x08);
        Pixel(vdp, 20, 50).Should().Be((7, 4, 2));
        Pixel(vdp, 21, 50).Should().Be((7, 4, 2));
    }

    /// <summary>
    ///  Large sprites have four patterns, and register 1's bit 0 doubles their dots.
    /// </summary>
    [TestMethod]
    public void SpritesCanBeLargeAndDoubled()
    {
        V9938 vdp = CreateWithSprites(V9938Mode.Graphic4);
        WriteRegister(vdp, 1, ScreenOn | 0x03);
        WriteRegister(vdp, 8, 0x08);

        // The last dot of the lower right pattern.
        vdp.Memory[0x7800 + (4 * 8) + 31] = 0x01;
        SetSprite(vdp, 0x7600, 0, 255, 10, 5, 0);
        SetSprite(vdp, 0x7600, 1, 216, 0, 0, 0);
        vdp.Memory[0x7400 + 15] = 0x0F;
        Pixel(vdp, (10 + 30) * 2, 30).Should().Be((7, 7, 7));
        Pixel(vdp, ((10 + 31) * 2) + 1, 31).Should().Be((7, 7, 7));
        Pixel(vdp, (10 + 29) * 2, 31).Should().NotBe((7, 7, 7));
        Pixel(vdp, (10 + 31) * 2, 32).Should().NotBe((7, 7, 7));
    }

    /// <summary>
    ///  A command fills a rectangle with bytes, and leaves DY past it and NY 0.
    /// </summary>
    [TestMethod]
    public void ByteFillFillsARectangle()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        SetNumbers(vdp, 36, 10, 300, 6, 3);
        WriteRegister(vdp, 44, 0x5A);
        WriteRegister(vdp, 45, 0);
        WriteRegister(vdp, 46, 0xC0);
        (vdp.PeekStatus(2) & 1).Should().Be(1);
        FinishCommand(vdp);
        for (int y = 299; y < 304; y++)
        {
            for (int column = 3; column < 10; column++)
            {
                bool inside = y is >= 300 and < 303 && column is >= 5 and < 8;
                vdp.Memory[(y * 128) + column].Should().Be((byte)(inside ? 0x5A : 0), $"at {column}, {y}");
            }
        }

        Number(vdp, 38).Should().Be(303);
        Number(vdp, 42).Should().Be(0);
        Number(vdp, 36).Should().Be(10);
        Number(vdp, 40).Should().Be(6);
        (vdp.Registers[46] >> 4).Should().Be(0);
    }

    /// <summary>
    ///  Moves work toward either side, stop at the screen's edge, and end above line 0.
    /// </summary>
    [TestMethod]
    public void MovesFollowTheirDirections()
    {
        V9938 vdp = Create(V9938Mode.Graphic7);
        for (int x = 0; x < 8; x++) { Write(vdp, (20 * 256) + x, (byte)(x + 1)); }

        // One line of eight, moved one dot to the right from its right end, over itself.
        SetNumbers(vdp, 32, 7, 20, 8, 20, 8, 1);
        WriteRegister(vdp, 45, 0x04);
        WriteRegister(vdp, 46, 0xD0);
        FinishCommand(vdp);
        for (int x = 1; x <= 8; x++) { Read(vdp, (20 * 256) + x).Should().Be((byte)x); }

        // To the edge, and not round it.
        SetNumbers(vdp, 36, 252, 30, 10, 1);
        WriteRegister(vdp, 44, 0x77);
        WriteRegister(vdp, 45, 0);
        WriteRegister(vdp, 46, 0xC0);
        FinishCommand(vdp);
        Read(vdp, (30 * 256) + 255).Should().Be(0x77);
        Read(vdp, 31 * 256).Should().Be(0);

        // Upward from line 1: two lines of the five, and NY has the rest.
        SetNumbers(vdp, 36, 0, 1, 1, 5);
        WriteRegister(vdp, 45, 0x08);
        WriteRegister(vdp, 46, 0xC0);
        FinishCommand(vdp);
        Read(vdp, 0).Should().Be(0x77);
        Read(vdp, 256).Should().Be(0x77);
        Read(vdp, 1023 * 256).Should().Be(0);
        Number(vdp, 42).Should().Be(3);

        // An X past the edge counts from the left of its line.
        SetNumbers(vdp, 36, 256 + 9, 40, 1, 1);
        WriteRegister(vdp, 45, 0);
        WriteRegister(vdp, 46, 0xC0);
        FinishCommand(vdp);
        Read(vdp, (40 * 256) + 9).Should().Be(0x77);
        Read(vdp, (41 * 256) + 9).Should().Be(0);
    }

    /// <summary>
    ///  YMMM moves lines from DX to the screen's edge.
    /// </summary>
    [TestMethod]
    public void MoveDownTakesTheLinesToTheEdge()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        vdp.Memory.Slice(10 * 128, 256).Fill(0x33);
        SetNumbers(vdp, 34, 10);
        SetNumbers(vdp, 36, 200, 50);
        SetNumbers(vdp, 42, 2);

        // The source's memory bit isn't this command's.
        WriteRegister(vdp, 45, 0x10);
        WriteRegister(vdp, 46, 0xE0);
        FinishCommand(vdp);
        vdp.Memory[(50 * 128) + 99].Should().Be(0);
        vdp.Memory[(50 * 128) + 100].Should().Be(0x33);
        vdp.Memory[(51 * 128) + 127].Should().Be(0x33);
        vdp.Memory[52 * 128].Should().Be(0);
        Number(vdp, 34).Should().Be(12);
        Number(vdp, 38).Should().Be(52);
    }

    /// <summary>
    ///  The dot commands combine colors with the dots already there.
    /// </summary>
    /// <param name="operation">The operation, register 46's bits 0-3.</param>
    /// <param name="source">The color.</param>
    /// <param name="result">The dot after it, over a dot of color 5.</param>
    [TestMethod]
    [DataRow(0, 3, 3)]
    [DataRow(1, 3, 1)]
    [DataRow(2, 3, 7)]
    [DataRow(3, 3, 6)]
    [DataRow(4, 3, 12)]
    [DataRow(0, 0, 0)]
    [DataRow(8, 0, 5)]
    [DataRow(8, 3, 3)]
    [DataRow(9, 3, 1)]
    [DataRow(9, 0, 5)]
    [DataRow(10, 3, 7)]
    [DataRow(11, 3, 6)]
    [DataRow(12, 3, 12)]
    [DataRow(12, 0, 5)]
    public void LogicalOperationsCombineDots(int operation, int source, int result)
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        vdp.Memory[(9 * 128) + 2] = 0x55;
        SetNumbers(vdp, 36, 5, 9);
        WriteRegister(vdp, 44, (byte)source);
        WriteRegister(vdp, 45, 0);
        WriteRegister(vdp, 46, (byte)(0x50 | operation));
        FinishCommand(vdp);
        vdp.Memory[(9 * 128) + 2].Should().Be((byte)(0x50 | result));

        // POINT reads it back, to status register 7.
        SetNumbers(vdp, 32, 5, 9);
        WriteRegister(vdp, 46, 0x40);
        FinishCommand(vdp);
        vdp.PeekStatus(7).Should().Be((byte)result);
    }

    /// <summary>
    ///  A transfer from the processor takes its first byte from register 44, and each other when TR asks for it.
    /// </summary>
    [TestMethod]
    public void ProcessorSendsBytesWhenAsked()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        SetNumbers(vdp, 36, 0, 4, 4, 2);
        WriteRegister(vdp, 45, 0);
        WriteRegister(vdp, 44, 0x11);
        WriteRegister(vdp, 46, 0xF0);
        byte value = 0x11;
        while ((vdp.PeekStatus(2) & 1) != 0)
        {
            if ((vdp.PeekStatus(2) & 0x80) != 0)
            {
                value += 0x11;
                WriteRegister(vdp, 44, value);
                (vdp.PeekStatus(2) & 0x80).Should().Be(0);
            }

            vdp.Run(6);
        }

        value.Should().Be(0x44);
        vdp.Memory.Slice(4 * 128, 3).ToArray().Should().Equal(0x11, 0x22, 0);
        vdp.Memory.Slice(5 * 128, 3).ToArray().Should().Equal(0x33, 0x44, 0);
    }

    /// <summary>
    ///  A transfer to the processor waits for each read of status register 7; the last leaves TR set and CE clear.
    /// </summary>
    [TestMethod]
    public void ProcessorReadsDots()
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        vdp.Memory[4 * 128] = 0x12;
        vdp.Memory[(4 * 128) + 1] = 0x34;
        SetNumbers(vdp, 32, 1, 4);
        SetNumbers(vdp, 40, 3, 1);
        WriteRegister(vdp, 45, 0);
        WriteRegister(vdp, 15, 7);
        WriteRegister(vdp, 46, 0xA0);
        List<byte> dots = [];
        for (int count = 0; count < 3; count++)
        {
            vdp.Run(4 * V9938.ClocksPerLine);
            (vdp.PeekStatus(2) & 0x81).Should().Be(count < 2 ? 0x81 : 0x80);
            dots.Add(vdp.ReadStatus());
        }

        dots.Should().Equal(2, 3, 4);
        (vdp.PeekStatus(2) & 0x80).Should().Be(0);
    }

    /// <summary>
    ///  LINE draws one dot more than its long side, and DY ends on the last dot, or past it for a steep line.
    /// </summary>
    /// <param name="argument">Register 45: bit 0 for a steep line, bits 2 and 3 for left and up.</param>
    /// <param name="endX">The last dot across.</param>
    /// <param name="endY">The last dot down.</param>
    /// <param name="endRegister">DY at the end.</param>
    [TestMethod]
    [DataRow(0x00, 110, 104, 104)]
    [DataRow(0x04, 90, 104, 104)]
    [DataRow(0x08, 110, 96, 96)]
    [DataRow(0x01, 104, 110, 111)]
    [DataRow(0x0D, 96, 90, 89)]
    public void LineDrawsBetweenItsEnds(int argument, int endX, int endY, int endRegister)
    {
        V9938 vdp = Create(V9938Mode.Graphic7);
        SetNumbers(vdp, 36, 100, 100, 10, 4);
        WriteRegister(vdp, 44, 0xE0);
        WriteRegister(vdp, 45, (byte)argument);
        WriteRegister(vdp, 46, 0x70);
        FinishCommand(vdp);
        Read(vdp, (100 * 256) + 100).Should().Be(0xE0);
        Read(vdp, (endY * 256) + endX).Should().Be(0xE0);
        Number(vdp, 38).Should().Be(endRegister);

        int dots = 0;
        for (int index = 0; index < V9938.VideoMemorySize; index++) { dots += vdp.Memory[index] != 0 ? 1 : 0; }
        dots.Should().Be(11);
    }

    /// <summary>
    ///  SRCH finds a color, or with register 45's bit 1 any other, and stops at the edge.
    /// </summary>
    [TestMethod]
    public void SearchFindsAColor()
    {
        V9938 vdp = Create(V9938Mode.Graphic5);
        vdp.Memory[(9 * 128) + 100] = 0x02;
        SetNumbers(vdp, 32, 300, 9);
        WriteRegister(vdp, 44, 2);
        WriteRegister(vdp, 45, 0);
        WriteRegister(vdp, 46, 0x60);
        FinishCommand(vdp);
        (vdp.PeekStatus(2) & 0x10).Should().Be(0x10);
        vdp.PeekStatus(8).Should().Be(403 & 0xFF);
        vdp.PeekStatus(9).Should().Be(0xFF);

        WriteRegister(vdp, 44, 0);
        WriteRegister(vdp, 45, 0x02);
        WriteRegister(vdp, 46, 0x60);
        FinishCommand(vdp);
        vdp.PeekStatus(8).Should().Be(403 & 0xFF);

        // To the left there is nothing.
        WriteRegister(vdp, 45, 0x06);
        WriteRegister(vdp, 46, 0x60);
        FinishCommand(vdp);
        (vdp.PeekStatus(2) & 0x10).Should().Be(0);
    }

    /// <summary>
    ///  Commands run only in the bitmap modes, STOP ends one, and expansion memory isn't there.
    /// </summary>
    [TestMethod]
    public void CommandsStop()
    {
        V9938 vdp = Create(V9938Mode.Graphic2);
        WriteRegister(vdp, 46, 0xC0);
        vdp.IsCommandRunning.Should().BeFalse();

        vdp = Create(V9938Mode.Graphic4);
        SetNumbers(vdp, 36, 0, 0, 0, 0);
        WriteRegister(vdp, 44, 0xFF);
        WriteRegister(vdp, 46, 0xC0);
        vdp.Run(V9938.ClocksPerLine);
        vdp.IsCommandRunning.Should().BeTrue();
        WriteRegister(vdp, 46, 0);
        vdp.IsCommandRunning.Should().BeFalse();

        SetNumbers(vdp, 32, 0, 0, 0, 500, 2, 1);
        WriteRegister(vdp, 45, 0x10);
        WriteRegister(vdp, 46, 0xD0);
        FinishCommand(vdp);
        vdp.Memory[500 * 128].Should().Be(0xFF);
        WriteRegister(vdp, 44, 0x11);
        SetNumbers(vdp, 36, 0, 500, 2, 1);
        WriteRegister(vdp, 45, 0x20);
        WriteRegister(vdp, 46, 0xC0);
        FinishCommand(vdp);
        vdp.Memory[500 * 128].Should().Be(0xFF);
    }

    /// <summary>
    ///  Commands are slower with the screen on, and slowest with sprites.
    /// </summary>
    /// <param name="register1">Register 1.</param>
    /// <param name="register8">Register 8.</param>
    /// <param name="lines">The lines a fill of 100 lines of 128 bytes takes.</param>
    [TestMethod]
    [DataRow(0x00, 0x00, 411)]
    [DataRow(0x40, 0x02, 497)]
    [DataRow(0x40, 0x00, 514)]
    public void CommandsTakeTime(int register1, int register8, int lines)
    {
        V9938 vdp = Create(V9938Mode.Graphic4);
        WriteRegister(vdp, 1, (byte)register1);
        WriteRegister(vdp, 8, (byte)register8);
        SetNumbers(vdp, 36, 0, 0, 0, 100);
        WriteRegister(vdp, 46, 0xC0);
        int taken = 0;
        for (; vdp.IsCommandRunning; taken++) { vdp.Run(V9938.ClocksPerLine); }
        taken.Should().Be(lines);
    }

    /// <summary>
    ///  A rendered frame of current memory is the frame the beam drew when nothing changes.
    /// </summary>
    /// <param name="mode">The screen mode.</param>
    [TestMethod]
    [DataRow(V9938Mode.Text1)]
    [DataRow(V9938Mode.Text2)]
    [DataRow(V9938Mode.Graphic3)]
    [DataRow(V9938Mode.Graphic6)]
    public void CurrentFrameMatchesTheScannedOne(V9938Mode mode)
    {
        V9938 vdp = Create(mode, palMonitor: true);
        new Random(9938).NextBytes(vdp.Memory);
        WriteRegister(vdp, 7, 0x4E);
        WriteRegister(vdp, 9, 0x82);
        vdp.Run(vdp.ClocksPerFrame);
        byte[] scanned = new byte[vdp.Width * vdp.Height * 4];
        byte[] current = new byte[scanned.Length];
        vdp.Render(scanned, scanned: true);
        vdp.Render(current, scanned: false);
        current.AsSpan().SequenceEqual(scanned).Should().BeTrue();
        scanned[3].Should().Be(0xFF);
    }

    private static V9938 Create(V9938Mode mode, bool palMonitor = false)
    {
        V9938 vdp = new(palMonitor);
        WriteRegister(vdp, 0, (byte)(((int)mode >> 1) & 0x0E));
        WriteRegister(vdp, 1, (byte)(ScreenOn | (((int)mode & 1) << 4) | (((int)mode & 2) << 2)));

        // Past the sprites, whose table is all zeroes.
        WriteRegister(vdp, 8, 0x02);
        WriteRegister(vdp, 2, 0x1F);
        return vdp;
    }

    // Sprites on, with their colors at $7400, attributes at $7600 and patterns at $7800.
    private static V9938 CreateWithSprites(V9938Mode mode)
    {
        V9938 vdp = Create(mode);
        WriteRegister(vdp, 8, 0x00);
        WriteRegister(vdp, 5, 0xEF);
        WriteRegister(vdp, 11, 0x00);
        WriteRegister(vdp, 6, 0x0F);
        return vdp;
    }

    private static void SetSprite(V9938 vdp, int table, int sprite, int y, int x, int pattern, int color)
    {
        Span<byte> entry = vdp.Memory.Slice(table + (sprite * 4), 4);
        entry[0] = (byte)y;
        entry[1] = (byte)x;
        entry[2] = (byte)pattern;
        entry[3] = (byte)color;
    }

    private static void WriteRegister(V9938 vdp, int register, byte value)
    {
        vdp.WriteControl(value);
        vdp.WriteControl((byte)(0x80 | register));
    }

    // Writes 16-bit numbers to pairs of registers.
    private static void SetNumbers(V9938 vdp, int register, params int[] values)
    {
        foreach (int value in values)
        {
            WriteRegister(vdp, register++, (byte)value);
            WriteRegister(vdp, register++, (byte)(value >> 8));
        }
    }

    private static int Number(V9938 vdp, int register) => vdp.Registers[register] | (vdp.Registers[register + 1] << 8);

    private static void SetWriteAddress(V9938 vdp, int address)
    {
        WriteRegister(vdp, 14, (byte)(address >> 14));
        vdp.WriteControl((byte)address);
        vdp.WriteControl((byte)(0x40 | ((address >> 8) & 0x3F)));
    }

    private static void SetReadAddress(V9938 vdp, int address)
    {
        WriteRegister(vdp, 14, (byte)(address >> 14));
        vdp.WriteControl((byte)address);
        vdp.WriteControl((byte)((address >> 8) & 0x3F));
    }

    private static void Write(V9938 vdp, int address, byte value) => vdp.Memory[vdp.MemoryIndex(address)] = value;

    private static byte Read(V9938 vdp, int address) => vdp.Memory[vdp.MemoryIndex(address)];

    private static void RunTo(V9938 vdp, int line)
    {
        while (vdp.Line != line) { vdp.Run(V9938.ClocksPerLine); }
    }

    private static void FinishCommand(V9938 vdp)
    {
        for (int line = 0; line < 100_000 && vdp.IsCommandRunning; line++) { vdp.Run(V9938.ClocksPerLine); }
        vdp.IsCommandRunning.Should().BeFalse();
    }

    // A pixel of the current frame's 192-line picture: two pixels to a dot, one line to a line.
    private static (int Red, int Green, int Blue) Pixel(V9938 vdp, int x, int y)
    {
        byte[] pixels = new byte[vdp.Width * vdp.Height * 4];
        vdp.Render(pixels, scanned: false);
        int index = ((((TopBorder + y) * 2 * vdp.Width) + Border + x) * 4);
        return (Level(pixels[index]), Level(pixels[index + 1]), Level(pixels[index + 2]));

        static int Level(byte value) => ((value * 7) + 127) / 255;
    }
}
