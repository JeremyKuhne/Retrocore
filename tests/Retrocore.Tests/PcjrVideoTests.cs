// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The PCjr's video in each mode, from the registers its technical reference gives.
/// </summary>
[TestClass]
public partial class PcjrVideoTests
{
    private const int FrameDots = 912 * 262;
    private const int Black = 0x000000;
    private const int Blue = 0x0000AA;
    private const int Green = 0x00AA00;
    private const int Cyan = 0x00AAAA;
    private const int Brown = 0xAA5500;
    private const int BrightWhite = 0xFFFFFF;

    // From the manual's 6845 table.
    private static readonly byte[] s_text40 = [0x38, 0x28, 0x2C, 0x06, 0x1F, 0x06, 0x19, 0x1C, 0x02, 0x07, 0x06, 0x07];
    private static readonly byte[] s_text80 = [0x71, 0x50, 0x5A, 0x0C, 0x1F, 0x06, 0x19, 0x1C, 0x02, 0x07, 0x06, 0x07];
    private static readonly byte[] s_graphics = [0x38, 0x28, 0x2B, 0x06, 0x7F, 0x06, 0x64, 0x70, 0x02, 0x01, 0x26, 0x07];
    private static readonly byte[] s_wide = [0x71, 0x50, 0x56, 0x0C, 0x3F, 0x06, 0x32, 0x38, 0x02, 0x03, 0x26, 0x07];

    private static void SetGate(PcjrVideo video, int register, byte value)
    {
        video.Read(0x3DA);
        video.Write(0x3DA, (byte)register);
        video.Write(0x3DA, value);
    }

    private static PcjrVideo Create(
        byte[] memory,
        byte[] table,
        byte mode,
        byte modeControl,
        byte pages,
        byte[]? characters = null)
    {
        PcjrVideo video = new(memory, characters ?? new byte[PcjrRoms.CharacterSize]);
        for (int register = 0; register < table.Length; register++)
        {
            video.Write(0x3D4, (byte)register);
            video.Write(0x3D5, table[register]);
        }

        SetGate(video, 0, mode);
        SetGate(video, 1, 0x0F);
        SetGate(video, 3, modeControl);
        for (int color = 0; color < 16; color++) { SetGate(video, 0x10 + color, (byte)color); }
        SetGate(video, 0, mode);
        video.Write(0x3DF, pages);
        return video;
    }

    private static byte[] Frame(PcjrVideo video)
    {
        video.Advance(FrameDots * 3);
        return video.RenderBitmap();
    }

    /// <summary>
    ///  The scanned and memory-rendered frames of all seven modes match 51755fcba.
    /// </summary>
    /// <param name="monitor">The connection to the display.</param>
    /// <param name="expected">The original frame hash.</param>
    [TestMethod]
    [DataRow(CgaMonitor.Rgb, "4EA4FD3E08A61241160F2C4423151C26C74F06137BEE7FD088B6E8F0CBCE7748")]
    [DataRow(CgaMonitor.Composite, "3F45B28DF13E8624F21514A2272C78CE19CC0BD98163715FDA1DF811FAF22487")]
    [DataRow(CgaMonitor.Television, "CBBD59CCC85481514BC89A1CBFA8382E143BFF5DBD955525C31F0E17E9376BB3")]
    public void FramesMatchTheOriginalDrawing(CgaMonitor monitor, string expected)
    {
        byte[] memory = new byte[0x20000];
        byte[] characters = new byte[PcjrRoms.CharacterSize];
        Random random = new(0x6845);
        random.NextBytes(memory);
        random.NextBytes(characters);
        byte[] drawn = new byte[PcjrVideo.FrameWidth * PcjrVideo.FrameHeight * 4];
        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        foreach ((byte[] table, byte mode, byte control, byte pages) in
            ((byte[], byte, byte, byte)[])
            [
                (s_text40, 0x08, 0x02, 0x3F),
                (s_text80, 0x09, 0x00, 0x3F),
                (s_graphics, 0x1A, 0x00, 0x7F),
                (s_wide, 0x1B, 0x00, 0xF6),
                (s_graphics, 0x0A, 0x00, 0x7F),
                (s_wide, 0x0B, 0x00, 0xF6),
                (s_graphics, 0x0E, 0x08, 0x7F)
            ])
        {
            PcjrVideo video = Create(memory, table, mode, control, pages, characters);
            video.Monitor = monitor;
            SetGate(video, 1, 0x0D);
            SetGate(video, 2, 0x07);
            hash.AppendData(Frame(video));
            video.Render(drawn, scanned: false);
            hash.AppendData(drawn);
        }

        Assert.AreEqual(expected, Convert.ToHexString(hash.GetHashAndReset()));
    }

    // The picture starts 192 to 224 dots and 38 lines after the syncs; the frame starts at 176 and 20.
    private static int Pixel(byte[] frame, byte[] table, int x, int y)
    {
        int width = table[0] == 0x38 ? 16 : 8;
        int left = ((table[0] + 1 - table[2]) * width) - 176;
        int offset = ((((y + 18) * 2) * PcjrVideo.FrameWidth) + left + x) * 4;
        return (frame[offset] << 16) | (frame[offset + 1] << 8) | frame[offset + 2];
    }

    /// <summary>
    ///  Text shows the character generator's lines in the attribute's colors, twice as wide in the 40-column mode, in a
    ///  border that the palette doesn't change.
    /// </summary>
    /// <param name="columns">The columns.</param>
    [TestMethod]
    [DataRow(40)]
    [DataRow(80)]
    public void TextShowsCharactersAndAttributes(int columns)
    {
        byte[] characters = new byte[PcjrRoms.CharacterSize];
        characters[0x41 * 8] = 0b1000_0001;
        characters[(0x41 * 8) + 7] = 0b0111_1110;
        byte[] memory = new byte[0x20000];
        byte[] table = columns == 40 ? s_text40 : s_text80;
        PcjrVideo video = Create(memory, table, columns == 40 ? (byte)0x08 : (byte)0x09, 0x00, 0x3F, characters);
        SetGate(video, 2, 1);
        SetGate(video, 0x11, 6);
        SetGate(video, 0, video.Mode);
        memory[0x1C002] = 0x41;
        memory[0x1C003] = 0x1F;
        byte[] frame = Frame(video);

        int wide = 80 / columns;
        Pixel(frame, table, (8 * wide) - 1, 0).Should().Be(Black);
        Pixel(frame, table, 8 * wide, 0).Should().Be(BrightWhite);
        Pixel(frame, table, (9 * wide) - 1, 0).Should().Be(BrightWhite);
        Pixel(frame, table, 9 * wide, 0).Should().Be(Brown, "palette register 1 has color 6");
        Pixel(frame, table, 8 * wide, 7).Should().Be(Brown);
        Pixel(frame, table, 9 * wide, 7).Should().Be(BrightWhite);
        Pixel(frame, table, -1, 0).Should().Be(Blue);
        Pixel(frame, table, 640, 199).Should().Be(Blue);
        Pixel(frame, table, 0, -1).Should().Be(Blue);
        Pixel(frame, table, 0, 200).Should().Be(Blue);
        Pixel(frame, table, 639, 199).Should().Be(Black);
    }

    /// <summary>
    ///  The attribute's bit 7 is the background's intensity, or with mode control 2's bit 1 makes the character blink
    ///  every 16 frames.
    /// </summary>
    [TestMethod]
    public void CharactersBlink()
    {
        byte[] characters = new byte[PcjrRoms.CharacterSize];
        characters.AsSpan(8, 8).Fill(0xF0);
        byte[] memory = new byte[0x20000];
        PcjrVideo video = Create(memory, s_text80, 0x09, 0x00, 0x00, characters);
        memory[2] = 0x01;
        memory[3] = 0x9F;
        byte[] frame = Frame(video);
        Pixel(frame, s_text80, 8, 0).Should().Be(BrightWhite);
        Pixel(frame, s_text80, 12, 0).Should().Be(0x5555FF);

        SetGate(video, 3, 0x02);
        HashSet<int> seen = [];
        for (int part = 0; part < 4; part++)
        {
            for (int count = 0; count < 8; count++) { video.Advance(FrameDots); }
            frame = video.RenderBitmap();
            seen.Add(Pixel(frame, s_text80, 8, 0));
            Pixel(frame, s_text80, 12, 0).Should().Be(Blue);
        }

        seen.Should().BeEquivalentTo([BrightWhite, Blue]);
    }

    /// <summary>
    ///  Each graphics mode's pixels, at the start of the lines that its banks give.
    /// </summary>
    /// <param name="wide">Whether the mode takes 32K.</param>
    /// <param name="mode">Mode control 1.</param>
    /// <param name="modeControl">Mode control 2.</param>
    /// <param name="first">The first byte.</param>
    /// <param name="second">The second byte.</param>
    /// <param name="width">The dots in a pixel.</param>
    /// <param name="expected">The first pixels' colors, a hexadecimal digit each.</param>
    [TestMethod]
    [DataRow(false, 0x1A, 0, 0x12, 0x3F, 4, "123F")]            // 160 by 200 by 16.
    [DataRow(true, 0x1B, 0, 0x12, 0x3F, 2, "123F")]             // 320 by 200 by 16.
    [DataRow(false, 0x0A, 0, 0x1B, 0xE4, 2, "01233210")]        // 320 by 200 by 4.
    [DataRow(true, 0x0B, 0, 0x55, 0x0F, 1, "01012323")]         // 640 by 200 by 4.
    [DataRow(false, 0x0E, 8, 0xA0, 0x01, 1, "1010000000000001")] // 640 by 200 by 2.
    public void GraphicsModesDrawTheirPixels(
        bool wide,
        int mode,
        int modeControl,
        int first,
        int second,
        int width,
        string expected)
    {
        byte[] memory = new byte[0x20000];
        byte[] table = wide ? s_wide : s_graphics;
        int[] banks = wide ? [0x18000, 0x1A000, 0x1C000, 0x1E000] : [0x1C000, 0x1E000];
        PcjrVideo video = Create(memory, table, (byte)mode, (byte)modeControl, wide ? (byte)0xF6 : (byte)0x7F);

        // The pixels on the screen's last bank only, past its first line.
        memory[banks[^1] + (wide ? 160 : 80)] = (byte)first;
        memory[banks[^1] + (wide ? 161 : 81)] = (byte)second;
        byte[] frame = Frame(video);
        int line = (banks.Length * 2) - 1;
        for (int pixel = 0; pixel < expected.Length; pixel++)
        {
            int color = Convert.ToInt32(expected[pixel..(pixel + 1)], 16);
            int rgb = color switch { 0 => Black, 1 => Blue, 2 => Green, 3 => Cyan, _ => BrightWhite };
            Pixel(frame, table, pixel * width, line).Should().Be(rgb, "of pixel {0}", pixel);
            Pixel(frame, table, (pixel * width) + width - 1, line).Should().Be(rgb);
            Pixel(frame, table, pixel * width, line - 1).Should().Be(Black);
        }
    }

    /// <summary>
    ///  The palette mask takes bits of a pixel away before the palette.
    /// </summary>
    [TestMethod]
    public void TheMaskComesBeforeThePalette()
    {
        byte[] memory = new byte[0x20000];
        PcjrVideo video = Create(memory, s_graphics, 0x1A, 0, 0x40);
        memory[0] = 0xF3;
        SetGate(video, 1, 0x02);
        byte[] frame = Frame(video);
        Pixel(frame, s_graphics, 0, 0).Should().Be(Green);
        Pixel(frame, s_graphics, 4, 0).Should().Be(Green);
        Pixel(frame, s_graphics, 8, 0).Should().Be(Black);
    }

    /// <summary>
    ///  With the video disabled all is border, and while a palette register is addressed all is its color.
    /// </summary>
    [TestMethod]
    public void TheGateArrayCoversThePicture()
    {
        byte[] memory = new byte[0x20000];
        memory.AsSpan().Fill(0xFF);
        PcjrVideo video = Create(memory, s_graphics, 0x12, 0, 0x40);
        SetGate(video, 2, 2);
        byte[] frame = Frame(video);
        Pixel(frame, s_graphics, 300, 100).Should().Be(Green);
        SetGate(video, 0, 0x1A);
        Pixel(Frame(video), s_graphics, 300, 100).Should().Be(BrightWhite);
        SetGate(video, 0x15, 3);
        frame = Frame(video);
        Pixel(frame, s_graphics, 300, 100).Should().Be(Cyan);
        Pixel(frame, s_graphics, -4, 0).Should().Be(Cyan);
    }

    /// <summary>
    ///  The status port makes the next write an address, and shows the syncs and the dot of the color line chosen.
    /// </summary>
    [TestMethod]
    public void TheStatusPortShowsTheBeam()
    {
        byte[] memory = new byte[0x20000];
        memory.AsSpan().Fill(0x22);
        PcjrVideo video = Create(memory, s_graphics, 0x1A, 0, 0x40);
        int enabled = 0;
        int sync = 0;
        bool hasRed = false;
        video.Advance(FrameDots);
        video.Read(0x3DA);
        video.Write(0x3DA, 0x02);
        for (int dot = 0; dot < FrameDots; dot += 16)
        {
            byte status = video.Read(0x3DA);
            enabled += status & 1;
            sync += (status >> 3) & 1;
            hasRed |= (status & 0x10) != 0;
            video.Advance(16);
        }

        // 40 characters of 200 lines, and a sync of 16 lines of 57.
        enabled.Should().Be(8000);
        sync.Should().Be(16 * 57);
        hasRed.Should().BeFalse();
        video.Write(0x3DA, 0x01);
        bool hasGreen = false;
        for (int dot = 0; dot < FrameDots; dot += 16)
        {
            hasGreen |= (video.Read(0x3DA) & 0x10) != 0;
            video.Advance(16);
        }

        hasGreen.Should().BeTrue();
    }

    /// <summary>
    ///  The picture drawn from the memory is the one scanned out, when nothing changes.
    /// </summary>
    [TestMethod]
    public void TheMemorysPictureIsTheScannedOne()
    {
        byte[] memory = new byte[0x20000];
        new Random(1).NextBytes(memory);
        PcjrVideo video = Create(memory, s_wide, 0x1B, 0, 0xF6);
        byte[] scanned = Frame(video);
        byte[] drawn = new byte[scanned.Length];
        video.Render(drawn, scanned: false);
        drawn.AsSpan().SequenceEqual(scanned).Should().BeTrue();
    }
}
