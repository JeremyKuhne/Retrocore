// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Machines.Tandy1000;

namespace Retrocore.Tests;

/// <summary>
///  The Tandy 1000's video in each mode, from the registers its technical reference manual gives.
/// </summary>
[TestClass]
public partial class Tandy1000VideoTests
{
    private const int FrameDots = 912 * 262;
    private const int Black = 0x000000;
    private const int Blue = 0x0000AA;
    private const int Green = 0x00AA00;
    private const int Cyan = 0x00AAAA;
    private const int Magenta = 0xAA00AA;
    private const int White = 0xAAAAAA;
    private const int BrightCyan = 0x55FFFF;
    private const int BrightWhite = 0xFFFFFF;

    // From the manual's 6845 tables: 200-line text, the 16 KB graphics modes and the 32 KB ones.
    private static readonly byte[] s_text40 = [0x38, 0x28, 0x2D, 0x08, 0x1F, 0x06, 0x19, 0x1C, 0x02, 0x07, 0x06, 0x07];
    private static readonly byte[] s_text80 = [0x71, 0x50, 0x5A, 0x0E, 0x1F, 0x06, 0x19, 0x1C, 0x02, 0x07, 0x06, 0x07];
    private static readonly byte[] s_graphics40 = [0x38, 0x28, 0x2D, 0x08, 0x7F, 0x06, 0x64, 0x70, 0x02, 0x01, 0x06, 0x07];
    private static readonly byte[] s_graphics80 = [0x71, 0x50, 0x5A, 0x0E, 0x3F, 0x06, 0x32, 0x38, 0x02, 0x03, 0x06, 0x07];

    /// <summary>
    ///  Text shows the character generator's lines in the attribute's colors, inside a border of the color selected.
    /// </summary>
    [TestMethod]
    public void TextShowsCharactersAndAttributes()
    {
        byte[] characters = new byte[Tandy1000Video.CharacterSize];
        characters[0x041] = 0b1000_0001;    // Line 0 of "A".
        characters[0x741] = 0b0111_1110;    // Line 7.
        Tandy1000Video video = Create(s_text80, 0x29, 0x00, characters: characters);
        video.Write(0x3D9, 0x01);
        video.Memory[2] = 0x41;
        video.Memory[3] = 0x1F;
        byte[] frame = Frame(video);

        Pixel(frame, 7, 0).Should().Be(Black);
        Pixel(frame, 8, 0).Should().Be(BrightWhite);
        Pixel(frame, 9, 0).Should().Be(Blue);
        Pixel(frame, 15, 0).Should().Be(BrightWhite);
        Pixel(frame, 8, 7).Should().Be(Blue);
        Pixel(frame, 9, 7).Should().Be(BrightWhite);
        Pixel(frame, -1, 0).Should().Be(Blue);
        Pixel(frame, 640, 199).Should().Be(Blue);
        Pixel(frame, 0, -1).Should().Be(Blue);
        Pixel(frame, 639, 199).Should().Be(Black);
        Pixel(frame, 0, 200).Should().Be(Blue);
    }

    /// <summary>
    ///  The mode register's bit 5 chooses between 16 background colors and 8 with blinking characters.
    /// </summary>
    [TestMethod]
    public void AttributeBit7BlinksOrBrightens()
    {
        byte[] characters = new byte[Tandy1000Video.CharacterSize];
        characters.AsSpan(0, 256).Fill(0xF0);
        Tandy1000Video video = Create(s_text80, 0x09, 0x00, characters: characters);
        video.Memory[0] = 0x41;
        video.Memory[1] = 0xB4;
        Pixel(Frame(video), 7, 0).Should().Be(BrightCyan);

        video.Write(0x3D8, 0x29);
        HashSet<int> colors = [];
        for (int frame = 0; frame < 40; frame++)
        {
            byte[] pixels = Frame(video, frames: 1);
            Pixel(pixels, 7, 0).Should().Be(Cyan);
            colors.Add(Pixel(pixels, 0, 0));
        }

        colors.Should().BeEquivalentTo([0xAA0000, Cyan]);
    }

    /// <summary>
    ///  The cursor fills its lines of the character with the foreground color, and blinks.
    /// </summary>
    [TestMethod]
    public void CursorBlinks()
    {
        Tandy1000Video video = Create(s_text80, 0x29, 0x00);
        video.Memory[7] = 0x07;
        SetRegister(video, 15, 3);
        int shown = 0;
        for (int frame = 0; frame < 32; frame++)
        {
            byte[] pixels = Frame(video, frames: 1);
            Pixel(pixels, 24, 5).Should().Be(Black);
            if (Pixel(pixels, 24, 6) == White) { shown++; }
        }

        shown.Should().Be(16);
    }

    /// <summary>
    ///  The 320 by 200 4-color mode takes its background and palette from the color select register.
    /// </summary>
    [TestMethod]
    public void FourColorsAt320()
    {
        Tandy1000Video video = Create(s_graphics40, 0x2A, 0x00);
        video.Memory[0] = 0b00_01_10_11;
        video.Memory[0x2000] = 0b11_00_00_00;       // Line 1 is in the second bank.
        video.Write(0x3D9, 0x20);
        byte[] frame = Frame(video);
        Row(frame, 0, 0, 8).Should().Equal(Black, Black, Cyan, Cyan, Magenta, Magenta, White, White);
        Row(frame, 1, 0, 3).Should().Equal(White, White, Black);

        video.Write(0x3D9, 0x11);
        frame = Frame(video);
        Row(frame, 0, 0, 8).Should().Equal(Blue, Blue, 0x55FF55, 0x55FF55, 0xFF5555, 0xFF5555, 0xFFFF55, 0xFFFF55);

        video.Write(0x3D8, 0x2E);
        video.Write(0x3D9, 0x00);
        Row(Frame(video), 0, 2, 6).Should().Equal(Cyan, Cyan, 0xAA0000, 0xAA0000, White, White);
    }

    /// <summary>
    ///  The 640 by 200 mode shows a bit a pixel, in the color select register's color, which the border doesn't take.
    /// </summary>
    [TestMethod]
    public void TwoColorsAt640()
    {
        Tandy1000Video video = Create(s_graphics40, 0x1E, 0x00);
        video.Write(0x3D9, 0x0F);
        video.Memory[0] = 0x80;
        video.Memory[79] = 0x01;
        byte[] frame = Frame(video);
        Pixel(frame, -1, 0).Should().Be(Black);
        Row(frame, 0, 0, 2).Should().Equal(BrightWhite, Black);
        Row(frame, 0, 638, 2).Should().Equal(Black, BrightWhite);
    }

    /// <summary>
    ///  The 160 by 200 16-color mode shows two pixels a byte, each four dots wide.
    /// </summary>
    [TestMethod]
    public void SixteenColorsAt160()
    {
        Tandy1000Video video = Create(s_graphics40, 0x2A, 0x00);
        WriteArray(video, 3, 0x14);
        video.Memory[0] = 0x12;
        video.Memory[1] = 0x3F;
        Row(Frame(video), 0, 0, 16).Should().Equal(
            Blue, Blue, Blue, Blue, Green, Green, Green, Green,
            Cyan, Cyan, Cyan, Cyan, BrightWhite, BrightWhite, BrightWhite, BrightWhite);
    }

    /// <summary>
    ///  The 320 by 200 16-color mode takes four banks of 8 KB, a line from each in turn.
    /// </summary>
    [TestMethod]
    public void SixteenColorsAt320()
    {
        Tandy1000Video video = Create(s_graphics80, 0x2B, 0xF6);
        WriteArray(video, 3, 0x14);
        for (int bank = 0; bank < 4; bank++) { video.Memory[0x18000 + (bank * 0x2000) + 159] = (byte)(bank + 1); }
        video.Memory[0x18000 + 160] = 0x50;
        byte[] frame = Frame(video);
        Row(frame, 0, 636, 4).Should().Equal(Black, Black, Blue, Blue);
        Pixel(frame, 639, 1).Should().Be(Green);
        Pixel(frame, 639, 2).Should().Be(Cyan);
        Pixel(frame, 639, 3).Should().Be(0xAA0000);
        Row(frame, 4, 0, 3).Should().Equal(Magenta, Magenta, Black);
    }

    /// <summary>
    ///  The 640 by 200 4-color mode takes a pixel's low bit from the even byte and its high bit from the odd one, and
    ///  its colors straight from the first four palette registers.
    /// </summary>
    [TestMethod]
    public void FourColorsAt640()
    {
        Tandy1000Video video = Create(s_graphics80, 0x3B, 0xF6);
        WriteArray(video, 3, 0x0C);
        WriteArray(video, 0x11, 3);
        WriteArray(video, 0x12, 5);
        WriteArray(video, 0x13, 15);
        video.Write(0x3DA, 0);
        video.Memory[0x18000] = 0b0101_0000;
        video.Memory[0x18001] = 0b0011_0000;
        Row(Frame(video), 0, 0, 5).Should().Equal(Black, Cyan, Magenta, BrightWhite, Black);
    }

    /// <summary>
    ///  The mask clears bits of a color before the palette, and the border register's color comes after it.
    /// </summary>
    [TestMethod]
    public void MaskPaletteAndBorder()
    {
        Tandy1000Video video = Create(s_graphics40, 0x2A, 0x00);
        WriteArray(video, 3, 0x14);
        WriteArray(video, 2, 4);
        WriteArray(video, 1, 0x03);
        WriteArray(video, 0x12, 9);
        WriteArray(video, 0x14, 1);
        video.Write(0x3DA, 0);
        video.Memory[0] = 0xE0;     // 14 masked to 2.
        byte[] frame = Frame(video);
        Pixel(frame, 0, 0).Should().Be(0x5555FF);
        Pixel(frame, -1, 0).Should().Be(0xAA0000);
    }

    /// <summary>
    ///  While a palette register is addressed, the picture and a border from the palette show its color.
    /// </summary>
    [TestMethod]
    public void AddressedPaletteRegisterFillsTheScreen()
    {
        Tandy1000Video video = Create(s_graphics40, 0x2A, 0x00);
        video.Memory[0] = 0xFF;
        video.Write(0x3DA, 0x12);
        byte[] frame = Frame(video);
        Pixel(frame, 0, 0).Should().Be(Green);
        Pixel(frame, -1, 100).Should().Be(Green);
        video.Write(0x3DA, 0);
        Pixel(Frame(video), 0, 0).Should().NotBe(Green);
    }

    /// <summary>
    ///  The window at B8000h is 32 KB from an even page and 16 KB twice from an odd one.
    /// </summary>
    [TestMethod]
    public void WindowFollowsTheProcessorPage()
    {
        Tandy1000Video video = new(new byte[Tandy1000Video.CharacterSize], extended: true);
        video.Write(0x3DF, 0x30);
        video.WindowAddress(0x0000).Should().Be(0x18000);
        video.WindowAddress(0x7FFF).Should().Be(0x1FFFF);
        video.Write(0x3DF, 0x38);
        video.WindowAddress(0x0000).Should().Be(0x1C000);
        video.WindowAddress(0x4001).Should().Be(0x1C001);
        video.Write(0x3DF, 0x3F);
        video.Write(0x3DD, 0x20);
        video.WindowAddress(0).Should().Be(0x1C000);        // A17 has no RAM with 128 KB.
    }

    /// <summary>
    ///  The address modes put the 6845's row address on the address lines the manual's table says.
    /// </summary>
    /// <param name="pages">Port 3DFh.</param>
    /// <param name="extended">Port 3DDh.</param>
    /// <param name="address">The 6845's address.</param>
    /// <param name="line">The 6845's row address.</param>
    /// <param name="expected">The RAM address.</param>
    [TestMethod]
    [DataRow(0x00, 0, 0x1FFF, 3, 0x3FFE)]
    [DataRow(0x01, 0, 0x1FFF, 3, 0x7FFE)]
    [DataRow(0x41, 0, 0x1000, 1, 0x6000)]
    [DataRow(0x81, 0, 0x1FFF, 1, 0x7FFE)]
    [DataRow(0xC2, 0, 0x0FFF, 2, 0xDFFE)]
    [DataRow(0x03, 1, 0x3FFF, 1, 0xFFFE)]
    [DataRow(0x44, 1, 0x3FFF, 1, 0x1FFFE)]
    [DataRow(0x44, 1, 0x3FFF, 0, 0x17FFE)]
    public void FetchAddresses(int pages, int extended, int address, int line, int expected)
    {
        Tandy1000Video video = new(new byte[Tandy1000Video.CharacterSize], extended: true);
        video.Write(0x3DF, (byte)pages);
        video.Write(0x3DD, (byte)extended);
        video.FetchAddress(address, line).Should().Be(expected);
    }

    /// <summary>
    ///  Only the 1000 SX has the extended RAM page register.
    /// </summary>
    [TestMethod]
    public void ExtendedPagesAreTheSxs()
    {
        Tandy1000Video video = new(new byte[Tandy1000Video.CharacterSize], extended: false);
        video.Write(0x3DD, 1);
        video.FetchAddress(0x3FFF, 0).Should().Be(0x3FFE);
    }

    /// <summary>
    ///  The status gives the display's gaps and the vertical sync for as long as the 6845 makes them.
    /// </summary>
    [TestMethod]
    public void StatusFollowsTheBeam()
    {
        Tandy1000Video video = Create(s_text80, 0x29, 0x00);
        int hidden = 0;
        int sync = 0;
        for (int dot = 0; dot < FrameDots; dot += 8)
        {
            video.Advance(8);
            byte status = video.Read(0x3DA);
            (status & 4).Should().Be(4);
            hidden += status & 1;
            sync += (status >> 3) & 1;
        }

        hidden.Should().Be((114 * 262) - (80 * 200));
        sync.Should().Be(114 * 16);
    }

    /// <summary>
    ///  The light pen latch takes one strobe until it is cleared.
    /// </summary>
    [TestMethod]
    public void LightPenLatches()
    {
        Tandy1000Video video = Create(s_text80, 0x29, 0x00);
        video.Advance(80);
        video.Write(0x3DC, 0);
        (video.Read(0x3DA) & 2).Should().Be(2);
        byte latched = LightPenLow(video);
        video.Advance(80);
        video.Write(0x3DC, 0);
        LightPenLow(video).Should().Be(latched);
        video.Write(0x3DB, 0);
        (video.Read(0x3DA) & 2).Should().Be(0);
        video.Write(0x3DC, 0);
        LightPenLow(video).Should().NotBe(latched);
    }

    /// <summary>
    ///  A frame drawn from memory is the one the beam draws.
    /// </summary>
    [TestMethod]
    public void RenderedFrameIsTheScannedOne()
    {
        byte[] characters = new byte[Tandy1000Video.CharacterSize];
        new Random(1000).NextBytes(characters);
        Tandy1000Video video = Create(s_text80, 0x09, 0x00, characters: characters);
        new Random(1984).NextBytes(video.Memory);
        SetRegister(video, 10, 0x20);       // No cursor, which blinks.
        byte[] scanned = Frame(video, frames: 3);
        byte[] rendered = new byte[scanned.Length];
        video.Render(rendered, scanned: false);
        rendered.AsSpan().SequenceEqual(scanned).Should().BeTrue();
    }

    /// <summary>
    ///  The RGB, composite and television inputs match the dots and bursts recorded before changing the draw loop.
    /// </summary>
    [TestMethod]
    public void RandomizedDotsMatchTheOriginalFrames()
    {
        Random random = new(1000);
        byte[] characters = new byte[Tandy1000Video.CharacterSize];
        random.NextBytes(characters);
        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        (byte Mode, byte Control)[] modes =
        [
            (0x28, 0), (0x29, 0), (0x2D, 0), (0x2A, 0), (0x1E, 0), (0x1F, 0),
            (0x2E, 0x14), (0x2F, 0x18), (0x2F, 0x08), (0x2F, 0x04), (0x21, 0x04)
        ];

        foreach ((byte mode, byte control) in modes)
        {
            bool isFast = (mode & 1) != 0;
            byte[] crtc = (mode & 2) != 0
                ? (isFast ? s_graphics80 : s_graphics40)
                : (isFast ? s_text80 : s_text40);

            Tandy1000Video video = Create(crtc, mode, (byte)random.Next(256), characters);
            random.NextBytes(video.Memory);
            for (int color = 0; color < 16; color++) { WriteArray(video, (byte)(0x10 + color), (byte)random.Next(16)); }
            WriteArray(video, 1, (byte)random.Next(16));
            WriteArray(video, 2, (byte)random.Next(16));
            WriteArray(video, 3, control);
            video.Write(0x3D9, (byte)random.Next(64));
            for (int field = 0; field < 3; field++)
            {
                int scroll = random.Next(0x2000);
                int cursor = scroll + random.Next(40);
                SetRegister(video, 12, (byte)(scroll >> 8));
                SetRegister(video, 13, (byte)scroll);
                SetRegister(video, 14, (byte)(cursor >> 8));
                SetRegister(video, 15, (byte)cursor);
                video.Advance(FrameDots * 8);
                CgaTests.AppendScannedFrame(hash, video);
            }
        }

        Assert.AreEqual("436438CBD7A4F695C8134CCEE99D83F5687B72CE50B9EE531D3F7116556EE579",
            Convert.ToHexString(hash.GetHashAndReset()));
    }

    private static Tandy1000Video Create(byte[] crtc, byte mode, byte pages, byte[]? characters = null, bool isSx = false)
    {
        Tandy1000Video video = new(characters ?? new byte[Tandy1000Video.CharacterSize], extended: isSx);
        for (int register = 0; register < crtc.Length; register++) { SetRegister(video, register, crtc[register]); }
        video.Write(0x3D8, mode);
        video.Write(0x3DF, pages);
        video.Crtc.Reset();

        // Under the picture, so a test's whole frames end between two pictures.
        video.Advance(912 * 230);
        return video;
    }

    private static void SetRegister(Tandy1000Video video, int register, byte value)
    {
        video.Write(0x3D4, (byte)register);
        video.Write(0x3D5, value);
    }

    private static void WriteArray(Tandy1000Video video, byte register, byte value)
    {
        video.Write(0x3DA, register);
        video.Write(0x3DE, value);
    }

    private static byte LightPenLow(Tandy1000Video video)
    {
        video.Write(0x3D4, 17);
        return video.Read(0x3D5);
    }

    private static byte[] Frame(Tandy1000Video video, int frames = 2)
    {
        video.Advance(FrameDots * frames);
        return video.RenderBitmap();
    }

    // A pixel of the 200-line picture, whose first is 32 dots and 18 lines into the frame.
    private static int Pixel(byte[] frame, int x, int y)
    {
        int offset = ((((y + 18) * 2) * Tandy1000Video.FrameWidth) + x + 32) * 4;
        int color = (frame[offset] << 16) | (frame[offset + 1] << 8) | frame[offset + 2];
        int below = offset + (Tandy1000Video.FrameWidth * 4);
        ((frame[below] << 16) | (frame[below + 1] << 8) | frame[below + 2]).Should().Be(color);
        return color;
    }

    private static int[] Row(byte[] frame, int y, int x, int count) =>
        [.. Enumerable.Range(x, count).Select(column => Pixel(frame, column, y))];
}
