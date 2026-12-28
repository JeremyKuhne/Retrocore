// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <content>The picture.</content>
public partial class EgaTests
{
    private const uint Black = 0x000000;
    private const uint Red = 0xAA0000;
    private const uint Brown = 0xAA5500;
    private const uint Gray = 0xAAAAAA;
    private const uint White = 0xFFFFFF;
    private const uint Green = 0x00AA00;
    private const uint BrightGreen = 0x00FF00;

    /// <summary>
    ///  Matches scanned dots, whole pictures and status reads recorded with the original per-dot renderer.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    /// <param name="expected">The trace from the old renderer at ae79aef19.</param>
    [TestMethod]
    [DataRow(EgaMonitor.Color, "86E24C3834920EF6")]
    [DataRow(EgaMonitor.Enhanced, "868ED5CD8F3238EB")]
    [DataRow(EgaMonitor.Monochrome, "8B9ACA17E12615A5")]
    public void RandomizedFramesMatchTheOriginalRenderer(EgaMonitor monitor, string expected)
    {
        Random random = new(0x5154);
        ulong trace = 0;
        foreach (string mode in s_modes.Keys)
        {
            Ega video = Create(mode, monitor, mode == "0F-64K" ? 64 : 256);
            byte[] planeData = new byte[video.Memory.PlaneSize];
            byte[] sequencer = video.Memory.Sequencer.ToArray();
            byte[] graphics = video.Memory.Graphics.ToArray();
            WriteIndexed(video, 0x3C4, 4, 0x06);
            WriteIndexed(video, 0x3CE, 5, 0x00);
            WriteIndexed(video, 0x3CE, 6, 0x05);
            for (int plane = 0; plane < 4; plane++)
            {
                random.NextBytes(planeData);
                WriteIndexed(video, 0x3C4, 2, (byte)(1 << plane));
                for (int address = 0; address < planeData.Length; address++)
                {
                    video.WriteMemory(Graphics + (uint)address, planeData[address]);
                }
            }

            WriteIndexed(video, 0x3C4, 2, sequencer[2]);
            WriteIndexed(video, 0x3C4, 4, sequencer[4]);
            WriteIndexed(video, 0x3CE, 5, graphics[5]);
            WriteIndexed(video, 0x3CE, 6, graphics[6]);
            byte miscellaneous = video.Miscellaneous;
            int crtc = video.HasPort(0x3D4) ? 0x3D4 : 0x3B4;
            for (int color = 0; color < 16; color++) { WriteAttribute(video, color, (byte)random.Next(64)); }
            WriteIndexed(video, crtc, 0x07, (byte)(video.Crtc.Registers[0x07] & 0xEF));
            WriteIndexed(video, crtc, 0x18, (byte)random.Next(25, 180));
            WriteIndexed(video, crtc, 0x0D, (byte)random.Next(1, 256));

            Run(video.CyclesPerFrame * 2);
            RecordFrames();

            // Change the picture while the beam is running, including a width change and a change of sync polarity.
            Run(video.CyclesPerFrame / 3);
            WriteAttribute(video, random.Next(16), (byte)random.Next(64));
            WriteAttribute(video, 0x11, (byte)random.Next(64));
            WriteAttribute(video, 0x12, (byte)random.Next(0x40));
            WriteAttribute(video, 0x13, (byte)random.Next(1, 8));
            Run(video.CyclesPerFrame / 5);
            WriteIndexed(video, 0x3C4, 1, (byte)(sequencer[1] ^ 1));
            Run(video.CyclesPerFrame / 7);
            video.WritePort(0x3C2, (byte)(miscellaneous ^ 0x80));
            Run(video.CyclesPerFrame + 49);
            RecordFrames();

            video.WritePort(0x3C2, (byte)(miscellaneous | 0x08));
            Run(53);
            RecordFrames();
            video.WritePort(0x3C2, miscellaneous);
            WriteIndexed(video, 0x3C4, 0, 1);
            Run(71);
            RecordFrames();
            WriteIndexed(video, 0x3C4, 0, 3);
            Run(83);
            RecordFrames();
            video.Reset();
            Run(97);
            RecordFrames();

            void Run(int clocks)
            {
                for (int clock = 0; clock < clocks; clock++)
                {
                    video.Clock();
                    Add(video.ReadPort(crtc + 6));
                }
            }

            void RecordFrames()
            {
                byte[] frame = video.RenderBitmap();
                foreach (byte value in frame) { Add(value); }
                video.Render(frame, scanned: false);
                foreach (byte value in frame) { Add(value); }
            }
        }

        Assert.AreEqual(expected, trace.ToString("X16"));

        void Add(byte value) => trace = (trace * 1_099_511_628_211) ^ value;
    }

    /// <summary>
    ///  Matches the old clock and renderer when the guest changes clock sources and character widths mid-frame.
    /// </summary>
    [TestMethod]
    public void ClockAndWidthChangesMatchTheOriginalTrace()
    {
        Ega video = Create("07", EgaMonitor.Monochrome);
        Random random = new(0x3C4);
        byte[] memory = new byte[0x1000];
        random.NextBytes(memory);
        for (uint offset = 0; offset < memory.Length; offset++) { video.WriteMemory(0xB0000 + offset, memory[offset]); }
        for (int character = 0; character < 256; character++)
        {
            for (int row = 0; row < 14; row++) { SetFont(video, 0, character, row, (byte)random.Next(256)); }
        }

        ulong trace = 0;
        byte[] frame = new byte[video.Width * video.Height * 4];
        byte miscellaneous = (byte)(video.Miscellaneous & ~0x0C);
        for (int segment = 0; segment < 32; segment++)
        {
            byte width = (byte)((segment & 1) | ((segment & 2) << 2));
            WriteIndexed(video, 0x3C4, 1, (byte)(width | random.Next(0, 4) * 2));
            WriteIndexed(video, 0x3B4, 0x0A, (byte)random.Next(16));
            WriteIndexed(video, 0x3B4, 0x0B, (byte)random.Next(16));
            WriteIndexed(video, 0x3B4, 0x0E, (byte)random.Next(8));
            WriteIndexed(video, 0x3B4, 0x0F, (byte)random.Next(256));
            video.WritePort(0x3C2, (byte)(miscellaneous | (random.Next(4) << 2)));
            int clocks = random.Next(13_000, 27_000);
            for (int clock = 0; clock < clocks; clock++)
            {
                if ((clock % 29) == 0) { video.SelectMemory(0xB0000, value: null); }
                video.Clock();
                Add((byte)video.CharacterPixels);
                Add(video.ReadPort(0x3BA));
                Add((byte)video.InterruptRequests);
                Add(video.IsReady ? (byte)1 : (byte)0);
            }

            video.Render(frame, scanned: true);
            foreach (byte value in frame) { Add(value); }
            video.Render(frame, scanned: false);
            foreach (byte value in frame) { Add(value); }
            if ((segment & 7) == 7)
            {
                video.Reset();
                Add((byte)video.CharacterPixels);
                SetMode(video, "07");
            }
        }

        // Recorded at bfdbef3da.
        Assert.AreEqual("4E302C8DB14D87BE", trace.ToString("X16"));

        void Add(byte value) => trace = (trace * 1_099_511_628_211) ^ value;
    }

    /// <summary>
    ///  A mode's picture has its size, inside the frame of its monitor.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="x">The picture's left edge.</param>
    /// <param name="y">Its top edge.</param>
    /// <param name="width">Its width in the frame's pixels.</param>
    /// <param name="height">Its height.</param>
    [TestMethod]
    [DataRow("01", EgaMonitor.Color, 16, 40, 640, 400)]
    [DataRow("03", EgaMonitor.Color, 32, 40, 640, 400)]
    [DataRow("04", EgaMonitor.Color, 32, 40, 640, 400)]
    [DataRow("06", EgaMonitor.Color, 40, 42, 640, 400)]
    [DataRow("0D", EgaMonitor.Enhanced, 32, 40, 640, 400)]
    [DataRow("03*", EgaMonitor.Enhanced, 32, 65, 640, 350)]
    [DataRow("10", EgaMonitor.Enhanced, 40, 65, 640, 350)]
    [DataRow("07", EgaMonitor.Monochrome, 16, 16, 720, 350)]
    [DataRow("0F-64K", EgaMonitor.Monochrome, 1, 16, 640, 350)]
    public void PicturesHaveTheirSizes(string mode, EgaMonitor monitor, int x, int y, int width, int height)
    {
        Ega video = Create(mode, monitor);
        Fill(video, 0x0FFFFFFF);
        uint[] pixels = Show(video);
        int[] lit = [.. Enumerable.Range(0, pixels.Length).Where(index => pixels[index] != Black)];
        (lit.Min(index => index % video.Width), lit[0] / video.Width).Should().Be((x, y));
        (lit.Max(index => index % video.Width) - x + 1, (lit[^1] / video.Width) - y + 1).Should().Be((width, height));
        lit.Should().HaveCount(width * height);

        // Drawn whole, it is the same.
        byte[] whole = new byte[video.Width * video.Height * 4];
        video.Render(whole, scanned: false);
        whole.Should().Equal(video.RenderBitmap());
    }

    /// <summary>
    ///  A character's shape is in plane 2, 32 bytes to each, and its attribute picks the two colors.
    /// </summary>
    [TestMethod]
    public void CharactersComeFromPlaneTwo()
    {
        Ega video = Create("03*");
        SetText(video, 1, 'A', 0x46);
        SetFont(video, 0, 'A', 13, 0b1010_0001);
        Row(Show(video), video, 32, 65 + 13, 16).Should().Equal(
            Black, Black, Black, Black, Black, Black, Black, Black,
            Brown, Red, Brown, Red, Red, Red, Red, Brown);
    }

    /// <summary>
    ///  With two fonts chosen, attribute bit 3 picks between them, if the sequencer is told of the expansion card's
    ///  memory.
    /// </summary>
    [TestMethod]
    public void AttributePicksTheFont()
    {
        Ega video = Create("03*");
        SetText(video, 0, 'A', 0x07);
        SetText(video, 1, 'A', 0x0F);
        SetFont(video, 1, 'A', 0, 0xF0);
        SetFont(video, 2, 'A', 0, 0x0F);
        WriteIndexed(video, 0x3C4, 3, 0b1001);
        Row(Show(video), video, 32, 65, 16).Should().Equal(
            Gray, Gray, Gray, Gray, Black, Black, Black, Black,
            Black, Black, Black, Black, White, White, White, White);

        WriteIndexed(video, 0x3C4, 4, 0x01);
        Row(Show(video), video, 32, 65, 16).Should().OnlyContain(static color => color == Black);
    }

    /// <summary>
    ///  Characters of 9 dots end with the background, but for the line characters from C0h to DFh, which repeat their
    ///  eighth dot.
    /// </summary>
    [TestMethod]
    public void LineCharactersReachTheNextOne()
    {
        Ega video = Create("07", EgaMonitor.Monochrome);
        for (int index = 0; index < 4; index++)
        {
            SetText(video, index, 0xBF + (index * 11), 0x07);
            SetFont(video, 0, 0xBF + (index * 11), 0, 0x01);
        }

        // BFh, CAh, D5h and E0h.
        uint[] row = Row(Show(video), video, 16, 16, 36);
        int[] lit = [.. Enumerable.Range(0, 36).Where(index => row[index] != Black)];
        lit.Should().Equal(7, 16, 17, 25, 26, 34);
    }

    /// <summary>
    ///  The monochrome display's attributes: underlined, bright and reverse.
    /// </summary>
    [TestMethod]
    public void MonochromeAttributesUnderline()
    {
        Ega video = Create("07", EgaMonitor.Monochrome);
        SetText(video, 0, ' ', 0x01);
        SetText(video, 1, ' ', 0x09);
        SetText(video, 2, ' ', 0x07);
        SetText(video, 3, ' ', 0x70);
        uint[] frame = Show(video);
        uint[] last = Row(frame, video, 16, 16 + 13, 36);
        last[..9].Should().OnlyContain(static color => color == Green);
        last[9..18].Should().OnlyContain(static color => color == BrightGreen);
        last[18..27].Should().OnlyContain(static color => color == Black);
        last[27..].Should().OnlyContain(static color => color == Green);
        Row(frame, video, 16, 16 + 12, 18).Should().OnlyContain(static color => color == Black);
    }

    /// <summary>
    ///  Attribute bit 7 blinks, 16 frames on and 16 off, or with blinking off it makes the background bright.
    /// </summary>
    [TestMethod]
    public void CharactersBlink()
    {
        Ega video = Create("03*");
        SetText(video, 0, 'A', 0x87);
        SetFont(video, 0, 'A', 0, 0xFF);
        int on = 0;
        for (int frame = 0; frame < 32; frame++) { on += Show(video)[(65 * video.Width) + 32] == Gray ? 1 : 0; }
        on.Should().Be(16);

        SetFont(video, 0, 'A', 0, 0x00);
        WriteAttribute(video, 0x10, 0x00);
        Show(video)[(65 * video.Width) + 32].Should().Be(0x555555);
    }

    /// <summary>
    ///  The cursor goes on at its first line and off at its end line, which is the one after its last. An end of
    ///  0 lets it go on to the character's last line. It is on for 8 frames in 16.
    /// </summary>
    /// <param name="start">The cursor start register.</param>
    /// <param name="end">The cursor end register.</param>
    /// <param name="first">The first line that shows it, or -1.</param>
    /// <param name="count">The lines.</param>
    [TestMethod]
    [DataRow(0x0B, 0x0D, 11, 2)]
    [DataRow(0x0C, 0x00, 12, 2)]
    [DataRow(0x00, 0x00, 0, 14)]
    [DataRow(0x1E, 0x00, -1, 0)]
    public void CursorEndsBeforeItsEndLine(int start, int end, int first, int count)
    {
        Ega video = Create("03*");
        SetText(video, 81, ' ', 0x07);
        WriteIndexed(video, 0x3D4, 0x0A, (byte)start);
        WriteIndexed(video, 0x3D4, 0x0B, (byte)end);
        WriteIndexed(video, 0x3D4, 0x0F, 81);
        List<int> seen = [];
        for (int frame = 0; frame < 16; frame++)
        {
            uint[] pixels = Show(video);
            int[] lines = [.. Enumerable.Range(0, 350).Where(line => pixels[((65 + line) * video.Width) + 40] != Black)];
            if (lines.Length == 0) { continue; }
            lines.Should().Equal(Enumerable.Range(14 + first, count));
            seen.Add(frame);
        }

        seen.Should().HaveCount(count == 0 ? 0 : 8);
    }

    /// <summary>
    ///  The cursor's skew delays it by characters, and past the end of its row it doesn't show on the next.
    /// </summary>
    /// <param name="location">The cursor's character.</param>
    /// <param name="shown">The character that shows it, or -1.</param>
    [TestMethod]
    [DataRow(81, 82)]
    [DataRow(79, -1)]
    public void CursorSkewStaysInItsRow(int location, int shown)
    {
        Ega video = Create("03*");
        for (int i = 0; i < 240; i++) { SetText(video, i, ' ', 0x07); }
        WriteIndexed(video, 0x3D4, 0x0A, 0);
        WriteIndexed(video, 0x3D4, 0x0B, 0x20);
        WriteIndexed(video, 0x3D4, 0x0F, (byte)location);
        HashSet<int> seen = [];
        for (int frame = 0; frame < 16; frame++)
        {
            uint[] pixels = Show(video);
            seen.UnionWith(Enumerable.Range(0, 240).Where(cell =>
                pixels[((65 + (cell / 80 * 14)) * video.Width) + 32 + (cell % 80 * 8)] != Black));
        }

        seen.Should().Equal(shown < 0 ? [] : [shown]);
    }

    /// <summary>
    ///  A pixel's color has a bit from each plane.
    /// </summary>
    [TestMethod]
    public void PlanesMakeSixteenColors()
    {
        Ega video = Create("10");
        WritePlanes(video, 80, 0xF0CCAA0F);
        Row(Show(video), video, 40, 66, 8).Should().Equal(
            0xFFFF55u, 0xFF5555, 0x55FF55, 0x555555, 0xAAAAAA, 0xAA00AA, 0x00AAAA, 0x0000AA);
    }

    /// <summary>
    ///  The color/graphics adapter's 320 by 200 mode has two bits to a pixel, and odd lines 8K higher; the processor
    ///  writes it as it does there.
    /// </summary>
    [TestMethod]
    public void FourColorModeIsCompatible()
    {
        Ega video = Create("04", EgaMonitor.Color);
        video.WriteMemory(ColorText + 0x2000, 0b00_01_10_11);
        video.WriteMemory(ColorText + 0x2001, 0b11_10_01_00);
        uint[] row = Row(Show(video), video, 32, 42, 16);
        row.Should().Equal(
            Black, Black, 0x55FFFF, 0x55FFFF, 0xFF55FF, 0xFF55FF, White, White,
            White, White, 0xFF55FF, 0xFF55FF, 0x55FFFF, 0x55FFFF, Black, Black);

        Row(Show(video), video, 32, 40, 16).Should().OnlyContain(static color => color == Black);
    }

    /// <summary>
    ///  With 64K the monochrome graphics mode puts even bytes in planes 0 and 2 and odd ones in 1 and 3, and the picture
    ///  reads them in the order that the processor writes them, also in the memory's second half.
    /// </summary>
    [TestMethod]
    public void SmallMemoryChainsPlanes()
    {
        Ega video = Create("0F-64K", EgaMonitor.Monochrome, kilobytes: 64);
        foreach (int line in new[] { 0, 204, 205, 349 })
        {
            uint address = Graphics + (uint)(line * 80) + 4;
            video.WriteMemory(address, 0xF0);
            video.WriteMemory(address + 1, 0x3C);
            uint[] row = Row(Show(video), video, 1 + 32, 16 + line, 16);
            string.Concat(row.Select(static color => color != Black ? '1' : '0')).Should().Be("1111000000111100");
        }
    }

    /// <summary>
    ///  The panning moves the picture by pixels, and brings in the character after the line's last.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="panning">The horizontal pel panning register.</param>
    /// <param name="shift">The pixels to the left.</param>
    [TestMethod]
    [DataRow("10", 0, 0)]
    [DataRow("10", 3, 3)]
    [DataRow("10", 7, 7)]
    [DataRow("07", 8, 0)]
    [DataRow("07", 0, 1)]
    [DataRow("07", 7, 8)]
    public void PanningMovesPixels(string mode, int panning, int shift)
    {
        bool isText = mode == "07";
        Ega video = Create(mode, isText ? EgaMonitor.Monochrome : EgaMonitor.Enhanced);
        if (isText)
        {
            SetText(video, 1, 'A', 0x07);
            SetText(video, 80, 'A', 0x07);
            SetFont(video, 0, 'A', 0, 0x80);
        }
        else
        {
            WritePlanes(video, 1, 0x80);
            WritePlanes(video, 80, 0x80);
        }

        WriteAttribute(video, 0x13, (byte)panning);
        int width = isText ? 9 : 8;
        uint[] row = Row(Show(video), video, isText ? 16 : 40, isText ? 16 : 65, width * 80);
        int[] lit = [.. Enumerable.Range(0, row.Length).Where(index => row[index] != Black)];
        lit.Should().Equal(shift == 0 ? [width] : [width - shift, (width * 80) - shift]);
    }

    /// <summary>
    ///  The picture starts at the start address and the preset line, and again at 0 after the line compare's.
    /// </summary>
    [TestMethod]
    public void ScreenSplits()
    {
        Ega video = Create("03*");
        SetText(video, 0, 'A', 0x07);
        SetText(video, 160, 'B', 0x07);
        SetFont(video, 0, 'A', 0, 0xFF);
        SetFont(video, 0, 'B', 3, 0xFF);
        WriteIndexed(video, 0x3D4, 0x0A, 0x1E);
        WriteIndexed(video, 0x3D4, 0x0D, 160);
        WriteIndexed(video, 0x3D4, 0x08, 2);
        WriteIndexed(video, 0x3D4, 0x18, 199);
        WriteIndexed(video, 0x3D4, 0x07, 0x0F);
        WaitForRetrace(video);
        uint[] pixels = Show(video);
        Enumerable.Range(0, 350).Where(line => pixels[((65 + line) * video.Width) + 32] != Black)
            .Should().Equal(1, 200, 231);
    }

    /// <summary>
    ///  The color plane enable register's bits 4 and 5 choose the two colors that the input status register 1 shows,
    ///  which the BIOS's power-on test looks for.
    /// </summary>
    /// <param name="select">The choice.</param>
    /// <param name="color">The colors on the screen.</param>
    /// <param name="expected">Bits 4 and 5.</param>
    [TestMethod]
    [DataRow(0, 0b000101, 0x30)]
    [DataRow(0, 0b111010, 0x00)]
    [DataRow(1, 0b000010, 0x10)]
    [DataRow(1, 0b001000, 0x20)]
    [DataRow(2, 0b010000, 0x10)]
    [DataRow(2, 0b100000, 0x20)]
    [DataRow(3, 0b111111, 0x00)]
    public void StatusShowsTheColors(int select, int color, int expected)
    {
        Ega video = Create("10");
        Fill(video, 0xFFFFFFFF);
        WriteAttribute(video, 0x0F, (byte)color);
        WriteAttribute(video, 0x12, (byte)((select << 4) | 0x0F));
        WaitForRetrace(video);
        while ((video.ReadPort(0x3DA) & 0x01) != 0) { video.Clock(); }
        (video.ReadPort(0x3DA) & 0x38).Should().Be(expected);
    }

    /// <summary>
    ///  The 5154 takes all six colors only with the negative vertical retrace of the 350-line modes; with the other, bit
    ///  4 is the intensity, as on the 5153, and the rest doesn't count.
    /// </summary>
    [TestMethod]
    public void RetracePolarityPicksTheColors()
    {
        Ega video = Create("10");
        Fill(video, 0x0FFFFFFF);
        WriteAttribute(video, 0x0F, 0b101010);
        Show(video)[(100 * video.Width) + 100].Should().Be(0x55AA55);
        video.WritePort(0x3C2, 0x27);
        Show(video)[(100 * video.Width) + 100].Should().Be(Green);
        WriteAttribute(video, 0x0F, 0b010110);
        Show(video)[(100 * video.Width) + 100].Should().Be(0xFFFF55);
        WriteAttribute(video, 0x0F, 0b000110);
        Show(video)[(100 * video.Width) + 100].Should().Be(Brown);
    }

    /// <summary>
    ///  The overscan color is around the picture, and over all of it while the processor has the palette.
    /// </summary>
    [TestMethod]
    public void OverscanIsAroundThePicture()
    {
        Ega video = Create("0D");
        WriteAttribute(video, 0x11, 0x04);
        uint[] pixels = Show(video);
        pixels[(100 * video.Width) + 31].Should().Be(Red);
        pixels[(39 * video.Width) + 300].Should().Be(Red);
        pixels[(100 * video.Width) + 300].Should().Be(Black);
        video.ReadPort(0x3DA);
        video.WritePort(0x3C0, 0x00);
        Show(video)[(100 * video.Width) + 300].Should().Be(Red);
    }

    /// <summary>
    ///  A mode whose lines are shorter leaves nothing of the one before at the edges.
    /// </summary>
    [TestMethod]
    public void OldPictureGoesDark()
    {
        Ega video = Create("07", EgaMonitor.Monochrome);
        Fill(video, 0x0FFFFFFF);
        Show(video)[(100 * video.Width) + 730].Should().NotBe(Black);
        SetMode(video, "0F-64K");
        WaitForRetrace(video);
        Show(video)[(100 * video.Width) + 730].Should().Be(Black);
    }

    // Fills the memory: plane 3's byte is the highest.
    private static void Fill(Ega video, uint planes)
    {
        byte[] graphics = video.Memory.Graphics.ToArray();
        byte[] sequencer = video.Memory.Sequencer.ToArray();
        WriteIndexed(video, 0x3C4, 4, 0x06);
        WriteIndexed(video, 0x3CE, 5, 0x00);
        WriteIndexed(video, 0x3CE, 6, 0x05);
        for (int plane = 0; plane < 4; plane++)
        {
            WriteIndexed(video, 0x3C4, 2, (byte)(1 << plane));
            for (uint address = 0; address < video.Memory.PlaneSize; address++)
            {
                video.WriteMemory(Graphics + address, (byte)(planes >> (plane * 8)));
            }
        }

        WriteIndexed(video, 0x3C4, 2, sequencer[2]);
        WriteIndexed(video, 0x3C4, 4, sequencer[4]);
        WriteIndexed(video, 0x3CE, 5, graphics[5]);
        WriteIndexed(video, 0x3CE, 6, graphics[6]);
    }

    private static void SetText(Ega video, int index, int character, byte attribute)
    {
        uint address = (video.AreaAt(ColorText) == PcMemoryArea.Video ? ColorText : 0xB0000) + (uint)(index * 2);
        video.WriteMemory(address, (byte)character);
        video.WriteMemory(address + 1, attribute);
    }

    // Writes a line of a character's shape as the BIOS does, with plane 2 alone at A0000h.
    private static void SetFont(Ega video, int font, int character, int line, byte shape)
    {
        byte window = video.Memory.Graphics[6];
        byte memory = video.Memory.Sequencer[4];
        byte mode = video.Memory.Graphics[5];
        WriteIndexed(video, 0x3C4, 2, 0x04);
        WriteIndexed(video, 0x3C4, 4, 0x07);
        WriteIndexed(video, 0x3CE, 5, 0x00);
        WriteIndexed(video, 0x3CE, 6, 0x04);
        video.WriteMemory(Graphics + (uint)((font * 0x4000) + (character * 32) + line), shape);
        WriteIndexed(video, 0x3C4, 2, 0x03);
        WriteIndexed(video, 0x3C4, 4, memory);
        WriteIndexed(video, 0x3CE, 5, mode);
        WriteIndexed(video, 0x3CE, 6, window);
    }

    // Draws a whole frame and gives its pixels as RRGGBB.
    private static uint[] Show(Ega video)
    {
        WaitForRetrace(video);
        WaitForRetrace(video);
        byte[] bitmap = video.RenderBitmap();
        uint[] pixels = new uint[bitmap.Length / 4];
        for (int index = 0; index < pixels.Length; index++)
        {
            pixels[index] = (uint)((bitmap[index * 4] << 16) | (bitmap[(index * 4) + 1] << 8) | bitmap[(index * 4) + 2]);
        }

        return pixels;
    }

    private static uint[] Row(uint[] pixels, Ega video, int x, int y, int count) =>
        pixels.AsSpan((y * video.Width) + x, count).ToArray();
}
