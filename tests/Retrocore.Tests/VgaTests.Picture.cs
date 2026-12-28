// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <content>The picture.</content>
public partial class VgaTests
{
    /// <summary>
    ///  A mode's frame is what isn't blanked, with the picture in its middle, and the overscan color around it. Drawn
    ///  whole it is the same.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="x">The border's dots at each side.</param>
    /// <param name="y">Its lines above and below.</param>
    /// <param name="width">The picture's dots.</param>
    /// <param name="height">Its lines.</param>
    [TestMethod]
    [DataRow("01+", 18, 7, 720, 400)]
    [DataRow("03", 8, 7, 640, 400)]
    [DataRow("03+", 9, 7, 720, 400)]
    [DataRow("04", 16, 7, 640, 400)]
    [DataRow("06", 8, 7, 640, 400)]
    [DataRow("07+", 9, 7, 720, 400)]
    [DataRow("0D", 16, 7, 640, 400)]
    [DataRow("0F", 8, 6, 640, 350)]
    [DataRow("10", 8, 6, 640, 350)]
    [DataRow("11", 8, 8, 640, 480)]
    [DataRow("12", 8, 8, 640, 480)]
    [DataRow("13", 8, 7, 640, 400)]
    public void FramesFollowTheMode(string mode, int x, int y, int width, int height)
    {
        Vga video = Create(mode);
        WriteAttribute(video, 0x11, 0xA5);
        int[] pixels = Show(video);
        (video.Width, video.Height).Should().Be((width + (2 * x), height + (2 * y)));
        for (int index = 0; index < pixels.Length; index++)
        {
            int column = (index % video.Width) - x;
            int row = (index / video.Width) - y;
            bool isPicture = column >= 0 && column < width && row >= 0 && row < height;
            if (pixels[index] != (isPicture ? 0 : 0xA5)) { Assert.Fail($"{pixels[index]:X2} at {column}, {row}"); }
        }

        byte[] whole = new byte[video.Width * video.Height * 4];
        video.Render(whole, scanned: false);
        whole.Should().Equal(video.RenderBitmap());
    }

    /// <summary>
    ///  The frame keeps its size until two whole frames of another have been drawn.
    /// </summary>
    [TestMethod]
    public void SizeChangesBetweenFrames()
    {
        Vga video = Create("03+");
        Show(video);
        WaitForPicture(video);
        SetMode(video, "12");
        WaitForRetrace(video);
        video.Width.Should().Be(738);
        WaitForRetrace(video);
        video.Width.Should().Be(738);
        WaitForRetrace(video);
        video.Clock();
        video.Clock();
        (video.Width, video.Height).Should().Be((656, 496));

        // A stopped card keeps what it has.
        WriteIndexed(video, 0x3C4, 0, 1);
        for (int clock = 0; clock < 200_000; clock++) { video.Clock(); }
        (video.Width, video.Height).Should().Be((656, 496));
    }

    /// <summary>
    ///  A mode that a program made itself shows whole: 360 by 480 in 256 colors, from mode 13h's planes.
    /// </summary>
    [TestMethod]
    public void ModesOfProgramsShowWhole()
    {
        // The width of mode 3, the height of mode 12h, and byte addresses.
        Vga video = Create("13");
        WriteIndexed(video, 0x3C4, 4, 0x06);
        video.WritePort(0x3C2, 0xE7);
        WriteIndexed(video, 0x3D4, 0x11, 0);
        byte[] horizontal = [0x6B, 0x59, 0x5A, 0x8E, 0x5E, 0x8A];
        for (int index = 0; index < horizontal.Length; index++)
        {
            WriteIndexed(video, 0x3D4, index, horizontal[index]);
        }

        byte[] vertical = [0x0D, 0x3E, 0xEA, 0xAC, 0xDF, 0x2D, 0xE7, 0x06];
        int[] registers = [0x06, 0x07, 0x10, 0x11, 0x12, 0x13, 0x15, 0x16];
        for (int index = 0; index < vertical.Length; index++)
        {
            WriteIndexed(video, 0x3D4, registers[index], vertical[index]);
        }

        WriteIndexed(video, 0x3D4, 0x14, 0x00);
        WriteIndexed(video, 0x3D4, 0x17, 0xE3);
        WritePlanes(video, (90 * 239) + 89, 0x44332211);
        int[] pixels = Show(video);
        (video.Width, video.Height).Should().Be((720 + 16, 480 + 16));
        int[] lit = [.. Enumerable.Range(0, pixels.Length).Where(index => pixels[index] != 0)];
        lit.Should().HaveCount(16);
        (lit[^1] % video.Width).Should().Be(8 + 719);
        lit[..8].Select(index => pixels[index]).Should().Equal(0x11, 0x11, 0x22, 0x22, 0x33, 0x33, 0x44, 0x44);
        (lit[8] - lit[0]).Should().Be(video.Width);
    }

    /// <summary>
    ///  Characters of nine dots end with the background, but for the line characters, and the attribute picks two of
    ///  the palette's colors.
    /// </summary>
    [TestMethod]
    public void CharactersHaveNineDots()
    {
        Vga video = Create("03+");
        SetText(video, 0, 'A', 0x46);
        SetText(video, 1, 0xC4, 0x07);
        SetFont(video, 0, 'A', 5, 0b1010_0001);
        SetFont(video, 0, 0xC4, 5, 0b0000_0001);
        Row(Show(video), video, 9, 7 + 5, 18).Should().Equal(
            0x14, 0x04, 0x14, 0x04, 0x04, 0x04, 0x04, 0x14, 0x04,
            0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x07);
    }

    /// <summary>
    ///  With two fonts chosen, attribute bit 3 picks between them.
    /// </summary>
    [TestMethod]
    public void AttributePicksTheFont()
    {
        Vga video = Create("03");
        SetText(video, 0, 'A', 0x07);
        SetText(video, 1, 'A', 0x0F);
        SetFont(video, 5, 'A', 0, 0xF0);
        SetFont(video, 2, 'A', 0, 0x0F);
        WriteIndexed(video, 0x3C4, 3, 0b01_1001);
        Row(Show(video), video, 8, 7, 16).Should().Equal(
            0x07, 0x07, 0x07, 0x07, 0x00, 0x00, 0x00, 0x00,
            0x00, 0x00, 0x00, 0x00, 0x17, 0x17, 0x17, 0x17);
    }

    /// <summary>
    ///  The monochrome attributes underline at the CRT controller's line, whatever the brightness, and the ninth dot
    ///  only for a line's character.
    /// </summary>
    [TestMethod]
    public void MonochromeAttributesUnderline()
    {
        Vga video = Create("07+", VgaMonitor.Monochrome);
        byte[] attributes = [0x01, 0x09, 0x07, 0x70, 0x11];
        for (int index = 0; index < attributes.Length; index++) { SetText(video, index, ' ', attributes[index]); }
        SetText(video, attributes.Length, 0xC4, 0x01);
        int[] pixels = Show(video);
        int[] last = [.. Row(pixels, video, 9, 7 + 15, 54).Select(static color => color & 0x3F)];
        last.Chunk(9).Select(static cell => cell[..8].Distinct().Single()).Should().Equal(
            0x08, 0x18, 0x00, 0x08, 0x08, 0x08);

        // The background of the fourth and the fifth is as bright as the line.
        last.Chunk(9).Select(static cell => cell[8]).Should().Equal(0x00, 0x00, 0x00, 0x08, 0x08, 0x08);
        Row(pixels, video, 9, 7 + 12, 18).Should().OnlyContain(static color => color == 0);
        byte[] bitmap = video.RenderBitmap();
        int dot = (((7 + 15) * video.Width) + 9) * 4;
        bitmap[dot..(dot + 4)].Should().Equal(0x20, 0x20, 0x20, 0xFF);
    }

    /// <summary>
    ///  Attribute bit 7 blinks, 16 frames on and 16 off, or with blinking off it makes the background bright. The
    ///  cursor is on for 8 frames in 16.
    /// </summary>
    [TestMethod]
    public void CharactersAndTheCursorBlink()
    {
        Vga video = Create("03+");
        SetText(video, 0, 'A', 0x87);
        SetText(video, 1, ' ', 0x07);
        SetFont(video, 0, 'A', 13, 0xFF);
        WriteIndexed(video, 0x3D4, 0x0F, 1);
        int characters = 0;
        int cursors = 0;
        Show(video);
        for (int frame = 0; frame < 32; frame++)
        {
            WaitForRetrace(video);
            int[] row = Row(Colors(video), video, 9, 7 + 13, 18);
            characters += row[0] == 0x07 ? 1 : 0;
            cursors += row[9] == 0x07 ? 1 : 0;
        }

        characters.Should().Be(16);
        cursors.Should().Be(16);
        WriteAttribute(video, 0x10, 0x04);
        Row(Show(video), video, 9, 7 + 12, 1).Should().Equal(0x38);
    }

    /// <summary>
    ///  In the graphics modes the blinking changes bit 3 of the color: of every pixel with the monochrome bit, and
    ///  otherwise of those that have it, while the others keep it on.
    /// </summary>
    /// <param name="attribute">The attribute mode control register.</param>
    /// <param name="first">The colors in half of the frames, of pixels without and with the bit.</param>
    /// <param name="second">The colors in the other half.</param>
    [TestMethod]
    [DataRow(0x01, new[] { 0x01, 0x39 }, new[] { 0x01, 0x39 })]
    [DataRow(0x0B, new[] { 0x01, 0x39 }, new[] { 0x39, 0x01 })]
    [DataRow(0x09, new[] { 0x39, 0x39 }, new[] { 0x39, 0x01 })]
    public void GraphicsBlink(int attribute, int[] first, int[] second)
    {
        Vga video = Create("10");
        WritePlanes(video, 0, 0x400000C0);
        WriteAttribute(video, 0x10, (byte)attribute);
        Show(video);
        List<int[]> seen = [];
        for (int frame = 0; frame < 32; frame++)
        {
            WaitForRetrace(video);
            seen.Add(Row(Colors(video), video, 8, 6, 2));
        }

        seen.Count(row => row.SequenceEqual(first)).Should().Be(first.SequenceEqual(second) ? 32 : 16);
        seen.Count(row => row.SequenceEqual(second)).Should().Be(first.SequenceEqual(second) ? 32 : 16);
    }

    /// <summary>
    ///  A pixel's color has a bit from each plane that the color plane enable register lets through.
    /// </summary>
    [TestMethod]
    public void PlanesMakeSixteenColors()
    {
        Vga video = Create("12");
        WritePlanes(video, 80, 0xF0CCAA0F);
        Row(Show(video), video, 8, 9, 8).Should().Equal(0x3E, 0x3C, 0x3A, 0x38, 0x07, 0x05, 0x03, 0x01);
        WriteAttribute(video, 0x12, 0x07);
        Row(Show(video), video, 8, 9, 8).Should().Equal(0x14, 0x04, 0x02, 0x00, 0x07, 0x05, 0x03, 0x01);
    }

    /// <summary>
    ///  The CGA's mode of 320 by 200 has two bits to a pixel, and odd lines 8K higher.
    /// </summary>
    [TestMethod]
    public void FourColorModeIsCompatible()
    {
        Vga video = Create("04");
        video.WriteMemory(ColorText + 0x2000, 0b00_01_10_11);
        video.WriteMemory(ColorText + 0x2001, 0b11_10_01_00);
        int[] pixels = Show(video);
        int[] expected = [0, 0x13, 0x15, 0x17, 0x17, 0x15, 0x13, 0];
        Row(pixels, video, 16, 9, 16).Where(static (_, dot) => dot % 2 == 0).Should().Equal(expected);
        Row(pixels, video, 16, 9, 16).Where(static (_, dot) => dot % 2 == 1).Should().Equal(expected);
        Row(pixels, video, 16, 7, 32).Should().OnlyContain(static color => color == 0);
    }

    /// <summary>
    ///  Mode 13h has a byte to a pixel, two dots wide and two lines high, and its color goes past the color select
    ///  register.
    /// </summary>
    [TestMethod]
    public void ManyColorsHaveAByteToAPixel()
    {
        Vga video = Create("13");
        WriteAttribute(video, 0x14, 0x0F);
        byte[] colors = [0x01, 0x40, 0x80, 0xFF, 0x7E];
        for (uint index = 0; index < colors.Length; index++)
        {
            video.WriteMemory(Graphics + 320 + index, colors[index]);
        }

        int[] pixels = Show(video);
        foreach (int line in new[] { 2, 3 })
        {
            Row(pixels, video, 8, 7 + line, 10).Should().Equal(
                0x01, 0x01, 0x40, 0x40, 0x80, 0x80, 0xFF, 0xFF, 0x7E, 0x7E);
        }
    }

    /// <summary>
    ///  The color select register gives the converters' two highest bits, and with the mode control register's bit 7
    ///  the two below them too.
    /// </summary>
    [TestMethod]
    public void ColorSelectMakesEightBits()
    {
        Vga video = Create("12");
        WritePlanes(video, 0, 0xFFFFFFFF);
        WriteAttribute(video, 0x0F, 0x2A);
        WriteAttribute(video, 0x14, 0x0D);
        Row(Show(video), video, 8, 8, 1).Should().Equal(0xEA);
        WriteAttribute(video, 0x10, 0x81);
        Row(Show(video), video, 8, 8, 1).Should().Equal(0xDA);
    }

    /// <summary>
    ///  The panning moves the picture by dots, and brings in the character after the line's last.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="panning">The horizontal panning register.</param>
    /// <param name="shift">The dots to the left.</param>
    [TestMethod]
    [DataRow("12", 0, 0)]
    [DataRow("12", 3, 3)]
    [DataRow("12", 7, 7)]
    [DataRow("13", 2, 2)]
    [DataRow("13", 6, 6)]
    [DataRow("13", 3, 2)]
    [DataRow("03+", 8, 0)]
    [DataRow("03+", 0, 1)]
    [DataRow("03+", 7, 8)]
    public void PanningMovesDots(string mode, int panning, int shift)
    {
        Vga video = Create(mode);
        int width = mode == "03+" ? 9 : 8;
        if (width == 9)
        {
            SetText(video, 1, 'A', 0x07);
            SetText(video, 80, 'A', 0x07);
            SetFont(video, 0, 'A', 13, 0x80);
        }
        else
        {
            uint step = mode == "13" ? 4u : 1;
            WritePlanes(video, 1 * step, mode == "13" ? 0x01u : 0x80);
            WritePlanes(video, 80 * step, mode == "13" ? 0x01u : 0x80);
        }

        WriteAttribute(video, 0x13, (byte)panning);
        int line = mode switch { "12" => 8, "13" => 7, _ => 7 + 13 };
        int[] row = Row(Show(video), video, width, line, width * 80);
        int[] lit = [.. Enumerable.Range(0, row.Length).Where(index => row[index] != 0)];
        int[] expected = shift == 0 ? [width] : [width - shift, (width * 80) - shift];
        lit.Should().Equal(mode == "13" ? expected.SelectMany(static dot => new[] { dot, dot + 1 }) : expected);
    }

    /// <summary>
    ///  The byte panning moves the picture by whole characters, on top of the dots, also where the serializers load at
    ///  every fourth character.
    /// </summary>
    /// <param name="clocking">The sequencer's clocking mode register.</param>
    /// <param name="bytes">The byte panning.</param>
    [TestMethod]
    [DataRow(0x01, 1)]
    [DataRow(0x01, 3)]
    [DataRow(0x11, 1)]
    [DataRow(0x11, 3)]
    public void BytePanningMovesCharacters(int clocking, int bytes)
    {
        Vga video = Create("12");
        WritePlanes(video, 0, 0x80808080);
        WritePlanes(video, 4, 0x80808080);
        WriteIndexed(video, 0x3C4, 1, (byte)clocking);
        int[] before = Row(Show(video), video, 8, 8, 64);
        WriteIndexed(video, 0x3D4, 0x08, (byte)(bytes << 5));
        WriteAttribute(video, 0x13, 5);
        int shift = (bytes * 8) + 5;
        Row(Show(video), video, 8, 8, 64 - shift).Should().Equal(before[shift..]).And.Contain(static color => color != 0);
    }

    /// <summary>
    ///  The lower part of a split screen starts at address 0, and with the compatibility bit it doesn't pan.
    /// </summary>
    /// <param name="attribute">The attribute mode control register.</param>
    /// <param name="shift">The dots that the lower part moves.</param>
    [TestMethod]
    [DataRow(0x01, 8 + 3)]
    [DataRow(0x21, 0)]
    public void ScreenSplits(int attribute, int shift)
    {
        Vga video = Create("12");
        WritePlanes(video, 2, 0x80);
        WritePlanes(video, 0x8002, 0x80);
        WriteIndexed(video, 0x3D4, 0x08, 0x20);
        WriteIndexed(video, 0x3D4, 0x0C, 0x80);
        WriteIndexed(video, 0x3D4, 0x18, 199);
        WriteIndexed(video, 0x3D4, 0x07, 0x2E);
        WriteIndexed(video, 0x3D4, 0x09, 0x00);
        WriteAttribute(video, 0x13, 3);
        WriteAttribute(video, 0x10, (byte)attribute);
        WaitForRetrace(video);
        int[] pixels = Show(video);
        int[] lit = [.. Enumerable.Range(0, pixels.Length).Where(index => pixels[index] != 0)];
        lit.Select(index => ((index % video.Width) - 8, (index / video.Width) - 8)).Should().Equal(
            (16 - 8 - 3, 0),
            (16 - shift, 200));
    }

    /// <summary>
    ///  The screen off bit makes the screen dark and leaves the frame and the retraces, and the attribute controller's
    ///  outputs, which the BIOS's power-on test watches.
    /// </summary>
    [TestMethod]
    public void ScreenGoesOff()
    {
        Vga video = Create("12");
        WriteAttribute(video, 0x11, 0x3F);
        WriteAttribute(video, 0x00, 0x3D);
        Show(video).Should().Contain(0x3F);
        WriteIndexed(video, 0x3C4, 1, 0x21);
        Show(video).Should().OnlyContain(static color => color == 0);
        (video.Width, video.Height).Should().Be((656, 496));
        WaitForPicture(video);
        (video.ReadPort(0x3DA) & 0x30).Should().Be(0x30);
        (video.ReadPort(0x3C2) & 0x10).Should().Be(0x10, "nothing is put out");
    }

    /// <summary>
    ///  The color plane enable register's bits 4 and 5 choose the two outputs that the input status register 1 shows.
    /// </summary>
    /// <param name="select">The choice.</param>
    /// <param name="low">The output in bit 4.</param>
    /// <param name="high">The output in bit 5.</param>
    [TestMethod]
    [DataRow(0, 0, 2)]
    [DataRow(1, 4, 5)]
    [DataRow(2, 1, 3)]
    [DataRow(3, 6, 7)]
    public void StatusShowsTheOutputs(int select, int low, int high)
    {
        Vga video = Create("12");
        WriteAttribute(video, 0x12, (byte)((select << 4) | 0x0F));
        for (int output = 0; output < 8; output++)
        {
            WriteAttribute(video, 0x00, (byte)((1 << output) & 0x3F));
            WriteAttribute(video, 0x14, (byte)(((1 << output) >> 4) & 0x0C));
            WaitForPicture(video);
            int expected = (output == low ? 0x10 : 0) | (output == high ? 0x20 : 0);
            (video.ReadPort(0x3DA) & 0x39).Should().Be(expected);
        }
    }

    /// <summary>
    ///  The serializers can load at every second or fourth character, and take the planes' bytes one after the other.
    /// </summary>
    /// <param name="clocking">The sequencer's clocking mode register.</param>
    /// <param name="expected">Plane 0's pixels in the first four characters.</param>
    [TestMethod]
    [DataRow(0x01, "81000000")]
    [DataRow(0x05, "81420000")]
    [DataRow(0x11, "81422418")]
    public void PlanesFollowEachOther(int clocking, string expected)
    {
        Vga video = Create("12");
        WritePlanes(video, 0, 0x18244281);
        WriteIndexed(video, 0x3C4, 1, (byte)clocking);
        WriteAttribute(video, 0x12, 0x01);
        int[] row = Row(Show(video), video, 8, 8, 32);
        byte[] cells =
        [
            .. row.Chunk(8).Select(static cell =>
                (byte)cell.Aggregate(0, static (value, color) => (value << 1) | (color != 0 ? 1 : 0)))
        ];

        Convert.ToHexString(cells).Should().Be(expected);
    }

    /// <summary>
    ///  A color shows six bits of each primary color as eight, and a monochrome monitor only the green.
    /// </summary>
    [TestMethod]
    public void MonitorsShowTheColors()
    {
        Pixel(VgaMonitor.Color).Should().Equal(0x82, 0xFF, 0x04, 0xFF);
        Pixel(VgaMonitor.Monochrome).Should().Equal(0xFF, 0xFF, 0xFF, 0xFF);

        static byte[] Pixel(VgaMonitor monitor)
        {
            Vga video = Create("13", monitor);
            video.WritePort(0x3C8, 0);
            foreach (byte value in new byte[] { 0x20, 0x3F, 0x01 }) { video.WritePort(0x3C9, value); }
            Show(video);
            return video.RenderBitmap()[..4];
        }
    }

    private static void SetText(Vga video, int index, int character, byte attribute)
    {
        uint address = (video.AreaAt(ColorText) == PcMemoryArea.Video ? ColorText : MonochromeText) + (uint)(index * 2);
        video.WriteMemory(address, (byte)character);
        video.WriteMemory(address + 1, attribute);
    }

    // Writes a line of a character's shape as the BIOS does, with plane 2 alone at A0000h. Fonts 0 to 3 start at each
    // 16K, and 4 to 7 are 8K after them.
    private static void SetFont(Vga video, int font, int character, int line, byte shape) =>
        WritePlanes(
            video,
            (uint)(((font & 3) * 0x4000) + ((font >> 2) * 0x2000) + (character * 32) + line),
            (uint)shape << 16,
            planes: 0x04);

    // Writes the planes' bytes at an address, plane 3's the highest.
    private static void WritePlanes(Vga video, uint address, uint value, int planes = 0x0F)
    {
        byte[] sequencer = video.Memory.Sequencer.ToArray();
        byte[] graphics = video.Memory.Graphics.ToArray();
        WriteIndexed(video, 0x3C4, 4, 0x06);
        WriteIndexed(video, 0x3CE, 5, 0x00);
        WriteIndexed(video, 0x3CE, 6, 0x05);
        for (int plane = 0; plane < 4; plane++)
        {
            if ((planes & (1 << plane)) == 0) { continue; }
            WriteIndexed(video, 0x3C4, 2, (byte)(1 << plane));
            video.WriteMemory(Graphics + address, (byte)(value >> (plane * 8)));
        }

        WriteIndexed(video, 0x3C4, 2, sequencer[2]);
        WriteIndexed(video, 0x3C4, 4, sequencer[4]);
        WriteIndexed(video, 0x3CE, 5, graphics[5]);
        WriteIndexed(video, 0x3CE, 6, graphics[6]);
    }

    // Draws whole frames until the size has settled, and gives the pixels as the color table's entries.
    private static int[] Show(Vga video)
    {
        for (int frame = 0; frame < 4; frame++) { WaitForRetrace(video); }
        return Colors(video);
    }

    // The entries of the table that Create makes.
    private static int[] Colors(Vga video)
    {
        byte[] bitmap = video.RenderBitmap();
        int[] pixels = new int[bitmap.Length / 4];
        for (int index = 0; index < pixels.Length; index++)
        {
            pixels[index] = (bitmap[(index * 4) + 1] >> 2) | (bitmap[(index * 4) + 2] >> 2 << 6);
        }

        return pixels;
    }

    private static int[] Row(int[] pixels, Vga video, int x, int y, int count) =>
        pixels.AsSpan((y * video.Width) + x, count).ToArray();
}
