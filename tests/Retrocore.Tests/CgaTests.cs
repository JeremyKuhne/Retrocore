// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Reflection;
using System.Security.Cryptography;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The color/graphics adapter in each of its BIOS's modes, from the registers and colors of IBM's technical reference
///  manual.
/// </summary>
[TestClass]
public partial class CgaTests
{
    private const int ClocksPerFrame = 912 * 262 / 3;
    private const int Black = 0x000000;
    private const int Blue = 0x0000AA;
    private const int Green = 0x00AA00;
    private const int Cyan = 0x00AAAA;
    private const int Red = 0xAA0000;
    private const int Magenta = 0xAA00AA;
    private const int Brown = 0xAA5500;
    private const int White = 0xAAAAAA;
    private const int BrightCyan = 0x55FFFF;
    private const int BrightRed = 0xFF5555;
    private const int BrightWhite = 0xFFFFFF;

    // The manual's 6845 tables: 40 and 80 columns, and graphics.
    private static readonly byte[] s_text40 = [0x38, 0x28, 0x2D, 0x0A, 0x1F, 0x06, 0x19, 0x1C, 0x02, 0x07, 0x06, 0x07];
    private static readonly byte[] s_text80 = [0x71, 0x50, 0x5A, 0x0A, 0x1F, 0x06, 0x19, 0x1C, 0x02, 0x07, 0x06, 0x07];
    private static readonly byte[] s_graphics = [0x38, 0x28, 0x2D, 0x0A, 0x7F, 0x06, 0x64, 0x70, 0x02, 0x01, 0x06, 0x07];

    /// <summary>
    ///  Text shows the character generator's third font in the attribute's colors, inside the border's color.
    /// </summary>
    [TestMethod]
    public void TextShowsCharactersAndAttributes()
    {
        Cga video = Create(s_text80, 0x29, characters: Font((0x41, 0, 0b1000_0001), (0x41, 7, 0b0111_1110)));
        video.WritePort(0x3D9, 0x01);
        video.Memory[2] = 0x41;
        video.Memory[3] = 0x4E;
        byte[] frame = Frame(video);

        Pixel(frame, 7, 0).Should().Be(Black);
        Pixel(frame, 8, 0).Should().Be(0xFFFF55);
        Pixel(frame, 9, 0).Should().Be(Red);
        Pixel(frame, 15, 0).Should().Be(0xFFFF55);
        Pixel(frame, 8, 7).Should().Be(Red);
        Pixel(frame, 9, 7).Should().Be(0xFFFF55);
        Pixel(frame, -1, 0).Should().Be(Blue);
        Pixel(frame, 640, 199).Should().Be(Blue);
        Pixel(frame, 0, -1).Should().Be(Blue);
        Pixel(frame, 639, 199).Should().Be(Black);
        Pixel(frame, 0, 200).Should().Be(Blue);
    }

    /// <summary>
    ///  The beam waits past the right edge when the 6845 makes no syncs, however long that lasts.
    /// </summary>
    [TestMethod]
    public void MissingSyncsAreHarmless()
    {
        Cga video = Create(s_text80, 0x29);
        while ((video.ReadPort(0x3DA) & 1) != 0) { Run(video, 1); }
        SetRegister(video, 1, 107);
        SetRegister(video, 2, 0xFF);
        SetRegister(video, 7, 0x7F);

        // Two and a half minutes, in which the dots would pass an int's range as the picture ends, at column 107.
        Run(video, 720_000_000);
        SetRegister(video, 1, 0x50);
        SetRegister(video, 2, 0x5A);
        SetRegister(video, 7, 0x1C);
        Frame(video).Length.Should().Be(video.Width * video.Height * 4);
    }

    /// <summary>
    ///  Characters are twice as wide with 40 columns.
    /// </summary>
    [TestMethod]
    public void FortyColumnsAreTwiceAsWide()
    {
        Cga video = Create(s_text40, 0x28, characters: Font((0x41, 0, 0b0100_0001)));
        video.Memory[0] = 0x41;
        video.Memory[1] = 0x06;
        byte[] frame = Frame(video);
        Row(frame, 0, 0, 16).Should().Equal(
            Black, Black, Brown, Brown, Black, Black, Black, Black,
            Black, Black, Black, Black, Black, Black, Brown, Brown);
    }

    /// <summary>
    ///  The mode register's bit 5 chooses between 16 background colors and 8 with blinking characters.
    /// </summary>
    [TestMethod]
    public void AttributeBit7BlinksOrBrightens()
    {
        Cga video = Create(s_text80, 0x09, characters: Font((0x41, 0, 0xF0)));
        video.Memory[0] = 0x41;
        video.Memory[1] = 0xB4;
        Pixel(Frame(video), 7, 0).Should().Be(BrightCyan);

        video.WritePort(0x3D8, 0x29);
        int shown = 0;
        for (int frame = 0; frame < 32; frame++)
        {
            byte[] pixels = Frame(video, frames: 1);
            Pixel(pixels, 7, 0).Should().Be(Cyan);
            if (Pixel(pixels, 0, 0) == Red) { shown++; }
        }

        shown.Should().Be(16);
    }

    /// <summary>
    ///  The cursor fills its lines of the character with the foreground color, and blinks twice as fast as a character.
    /// </summary>
    [TestMethod]
    public void CursorBlinks()
    {
        Cga video = Create(s_text80, 0x29);
        video.Memory[7] = 0x07;
        SetRegister(video, 15, 3);
        List<bool> shown = [];
        for (int frame = 0; frame < 32; frame++)
        {
            byte[] pixels = Frame(video, frames: 1);
            Pixel(pixels, 24, 5).Should().Be(Black);
            shown.Add(Pixel(pixels, 24, 6) == White);
        }

        shown.Count(isShown => isShown).Should().Be(16);
        for (int frame = 8; frame < 32; frame++) { shown[frame].Should().Be(!shown[frame - 8]); }
    }

    /// <summary>
    ///  The 320 by 200 mode has two palettes, each in two intensities, a third in black and white, and a background
    ///  color.
    /// </summary>
    /// <param name="mode">The mode register.</param>
    /// <param name="colors">The color select register.</param>
    /// <param name="expected">The four colors.</param>
    [TestMethod]
    [DataRow(0x2A, 0x04, new[] { Red, Green, Red, Brown })]
    [DataRow(0x2A, 0x20, new[] { Black, Cyan, Magenta, White })]
    [DataRow(0x2A, 0x31, new[] { Blue, BrightCyan, 0xFF55FF, BrightWhite })]
    [DataRow(0x2E, 0x10, new[] { Black, BrightCyan, BrightRed, BrightWhite })]
    [DataRow(0x2E, 0x20, new[] { Black, Cyan, Red, White })]
    public void FourColorsAt320(int mode, int colors, int[] expected)
    {
        Cga video = Create(s_graphics, (byte)mode);
        video.WritePort(0x3D9, (byte)colors);
        video.Memory[0] = 0b00_01_10_11;
        video.Memory[0x2000] = 0b11_10_01_00;
        byte[] frame = Frame(video);
        Row(frame, 0, 0, 8).Should().Equal(expected.SelectMany(color => new[] { color, color }));
        Row(frame, 1, 0, 8).Should().Equal(expected.Reverse().SelectMany(color => new[] { color, color }));
        Pixel(frame, -1, 0).Should().Be(expected[0]);
    }

    /// <summary>
    ///  The 640 by 200 mode draws in the color select register's color on black, and its border is black.
    /// </summary>
    [TestMethod]
    public void OneColorAt640()
    {
        Cga video = Create(s_graphics, 0x1E);
        video.WritePort(0x3D9, 0x0F);
        video.Memory[1] = 0b1010_0011;
        video.Memory[0x2000] = 0x80;
        byte[] frame = Frame(video);
        Row(frame, 0, 8, 8).Should().Equal(BrightWhite, Black, BrightWhite, Black, Black, Black, BrightWhite, BrightWhite);
        Pixel(frame, 0, 1).Should().Be(BrightWhite);
        Pixel(frame, -1, 0).Should().Be(Black);
        Pixel(frame, 0, 200).Should().Be(Black);
    }

    /// <summary>
    ///  With the video signal off, text is black inside its border, and 320 by 200 graphics have the background's
    ///  color.
    /// </summary>
    [TestMethod]
    public void DisabledVideoIsBlank()
    {
        Cga video = Create(s_text80, 0x21);
        video.Memory.AsSpan().Fill(0x70);
        video.WritePort(0x3D9, 0x02);
        byte[] frame = Frame(video);
        Pixel(frame, -1, 0).Should().Be(Green);
        Pixel(frame, 0, 0).Should().Be(Black);
        Pixel(frame, 639, 199).Should().Be(Black);
        Pixel(frame, 640, 199).Should().Be(Green);

        video = Create(s_graphics, 0x2A);
        video.Memory.AsSpan().Fill(0xFF);
        video.WritePort(0x3D9, 0x02);
        Pixel(Frame(video), 0, 0).Should().Be(Brown);
        video.WritePort(0x3D8, 0x22);
        Pixel(Frame(video), 0, 0).Should().Be(Green);
    }

    /// <summary>
    ///  The status register shows the picture and the vertical sync, and its unused bits read as ones.
    /// </summary>
    [TestMethod]
    public void StatusFollowsTheBeam()
    {
        Cga video = Create(s_text80, 0x29);
        int display = 0;
        int sync = 0;
        for (int clock = 0; clock < ClocksPerFrame; clock++)
        {
            video.Clock();
            int status = video.ReadPort(0x3DA);
            (status & 0xF6).Should().Be(0xF4);
            if ((status & 1) == 0) { display++; }
            if ((status & 8) != 0) { sync++; }
        }

        display.Should().BeCloseTo(640 * 200 / 3, 200);
        sync.Should().BeCloseTo(912 * 16 / 3, 3);
    }

    /// <summary>
    ///  The light pen latches the address once, until its latch is cleared.
    /// </summary>
    [TestMethod]
    public void LightPenLatchesOnce()
    {
        Cga video = Create(s_text80, 0x29);
        video.WritePort(0x3DB, 0);
        Run(video, 40_000);
        video.WritePort(0x3DC, 0);
        (video.ReadPort(0x3DA) & 2).Should().Be(2);
        byte latched = LightPenLow(video);
        Run(video, 11);
        video.WritePort(0x3DC, 0);
        LightPenLow(video).Should().Be(latched);
        video.ReadPort(0x3DB);
        (video.ReadPort(0x3DA) & 2).Should().Be(0);
        video.ReadPort(0x3DC);
        LightPenLow(video).Should().NotBe(latched);
    }

    /// <summary>
    ///  The memory is there twice in its 32K, and its ports are the sixteen from 3D0h.
    /// </summary>
    [TestMethod]
    public void DecodesItsAddresses()
    {
        Cga video = Create(s_text80, 0x29);
        video.AreaAt(0xB7FFF).Should().Be(PcMemoryArea.Empty);
        video.AreaAt(0xB8000).Should().Be(PcMemoryArea.Video);
        video.AreaAt(0xBFFFF).Should().Be(PcMemoryArea.Video);
        video.AreaAt(0xC0000).Should().Be(PcMemoryArea.Empty);
        video.WriteMemory(0xBC123, 0x5A);
        video.ReadMemory(0xB8123).Should().Be(0x5A);
        video.HasPort(0x3CF).Should().BeFalse();
        video.HasPort(0x3D0).Should().BeTrue();
        video.HasPort(0x3DF).Should().BeTrue();
        video.HasPort(0x3E0).Should().BeFalse();
        video.WritePort(0x3D6, 14);
        video.WritePort(0x3D1, 0x12);
        video.ReadPort(0x3D5).Should().Be(0x12);
        video.ReadPort(0x3D8).Should().Be(0xFF);
    }

    /// <summary>
    ///  The processor's bytes take the place of every other character with 80 columns, always the even ones or always
    ///  the odd ones, and never show with 40.
    /// </summary>
    [TestMethod]
    public void EightyColumnTextSnows()
    {
        Snow(s_text80, 0x29).Should().BeInRange(10_000, 40_000);
        Snow(s_text40, 0x28).Should().Be(0);
        Snow(s_graphics, 0x2A).Should().Be(0);

        // Counts the dots that a loop writing gray on gray, or pixels of which some are gray, outside the picture puts
        // in it.
        static int Snow(byte[] crtc, byte mode)
        {
            Cga video = Create(crtc, mode);
            video.WritePort(0x3D9, 0x20);

            // More than a frame of them, until the vertical sync.
            for (int access = 0; access < 4000 || (video.ReadPort(0x3DA) & 8) == 0; access++)
            {
                video.SelectMemory(0xB8000 + 0x3FF0, 0x77);
                while (!video.IsReady) { video.Clock(); }
                video.WriteMemory(0xB8000 + 0x3FF0, 0x77);
                Run(video, 9);
            }

            byte[] frame = video.RenderBitmap();
            int count = 0;
            HashSet<int> places = [];
            for (int row = 0; row < 200; row++)
            {
                for (int column = 0; column < 640; column++)
                {
                    if (Pixel(frame, column, row) == White)
                    {
                        count++;
                        places.Add((column >> 3) & 1);
                    }
                }
            }

            places.Should().HaveCountLessThan(2);
            return count;
        }
    }

    /// <summary>
    ///  A frame drawn from memory is the one the beam draws.
    /// </summary>
    /// <param name="mode">The mode register.</param>
    [TestMethod]
    [DataRow(0x09)]
    [DataRow(0x08)]
    [DataRow(0x2A)]
    [DataRow(0x1E)]
    public void RenderedFrameIsTheScannedOne(int mode)
    {
        byte[] characters = new byte[PcRoms.CharacterSize];
        new Random(5150).NextBytes(characters);
        byte[] crtc = (mode & 2) != 0 ? s_graphics : (mode & 1) != 0 ? s_text80 : s_text40;
        Cga video = Create(crtc, (byte)mode, characters);
        new Random(1981).NextBytes(video.Memory);
        SetRegister(video, 10, 0x20);       // No cursor, which blinks.
        byte[] scanned = Frame(video, frames: 3);
        byte[] rendered = new byte[scanned.Length];
        foreach (CgaMonitor monitor in Enum.GetValues<CgaMonitor>())
        {
            video.Monitor = monitor;
            video.Render(scanned, scanned: true);
            video.Render(rendered, scanned: false);
            rendered.AsSpan().SequenceEqual(scanned).Should().BeTrue();
        }
    }

    /// <summary>
    ///  The RGB, composite and television inputs match the dots and bursts recorded before changing the draw loop.
    /// </summary>
    [TestMethod]
    public void RandomizedDotsMatchTheOriginalFrames()
    {
        Random random = new(5150);
        byte[] characters = new byte[PcRoms.CharacterSize];
        random.NextBytes(characters);
        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        foreach (byte mode in new byte[] { 0x28, 0x29, 0x2D, 0x2A, 0x1E, 0x1F, 0x21 })
        {
            byte[] crtc = (mode & 2) != 0 ? s_graphics : (mode & 1) != 0 ? s_text80 : s_text40;
            Cga video = Create(crtc, mode, characters);
            random.NextBytes(video.Memory);
            video.WritePort(0x3D9, (byte)random.Next(64));
            for (int field = 0; field < 3; field++)
            {
                byte scroll = (byte)random.Next(256);
                SetRegister(video, 12, (byte)random.Next(32));
                SetRegister(video, 13, scroll);
                SetRegister(video, 14, (byte)random.Next(32));
                SetRegister(video, 15, (byte)(scroll + random.Next(40)));
                Run(video, ClocksPerFrame * 8);
                AppendScannedFrame(hash, video);
            }
        }

        Assert.AreEqual("62663F6E7429951B21BD1BE27350ECABD42F5727248927F94CEF252C4564CA6E",
            Convert.ToHexString(hash.GetHashAndReset()));
    }

    /// <summary>
    ///  Adds the scanned frame's raw colors, mode bits and bursts to the trace.
    /// </summary>
    /// <param name="hash">The rolling frame hash.</param>
    /// <param name="video">The adapter holding the frame.</param>
    internal static void AppendScannedFrame(IncrementalHash hash, object video)
    {
        if (video is Cga cga) { _ = cga.Crtc; }
        FieldInfo? field = video.GetType().GetField("_scanned", BindingFlags.Instance | BindingFlags.NonPublic);
        if (field?.GetValue(video) is not CgaFrame frame)
        {
            throw new AssertFailedException("No scanned frame.");
        }

        hash.AppendData(frame.Dots);
        hash.AppendData(frame.Bursts);
    }

    private static Cga Create(byte[] crtc, byte mode, byte[]? characters = null, CgaVersion version = CgaVersion.Old)
    {
        Cga video = new(characters ?? new byte[PcRoms.CharacterSize], version);
        for (int register = 0; register < crtc.Length; register++) { SetRegister(video, register, crtc[register]); }
        video.WritePort(0x3D8, mode);
        video.Crtc.Reset();

        // Under the picture, so a test's whole frames end between two pictures.
        Run(video, 912 * 230 / 3);
        return video;
    }

    /// <summary>
    ///  Programs the BIOS's 80-column timing for a machine's clock trace.
    /// </summary>
    /// <param name="video">The machine's CGA.</param>
    internal static void SetTextTiming(Cga video)
    {
        for (int register = 0; register < s_text80.Length; register++)
        {
            SetRegister(video, register, s_text80[register]);
        }

        video.WritePort(0x3D8, 0x29);
        video.Crtc.Reset();
    }

    // The character generator with lines of characters in the font the adapter uses.
    private static byte[] Font(params ReadOnlySpan<(int Character, int Line, int Dots)> lines)
    {
        byte[] characters = new byte[PcRoms.CharacterSize];
        foreach ((int character, int line, int dots) in lines)
        {
            characters[0x1800 + (character * 8) + line] = (byte)dots;
        }

        return characters;
    }

    private static void Run(Cga video, int clocks)
    {
        for (int clock = 0; clock < clocks; clock++) { video.Clock(); }
    }

    private static void SetRegister(Cga video, int register, byte value)
    {
        video.WritePort(0x3D4, (byte)register);
        video.WritePort(0x3D5, value);
    }

    private static byte LightPenLow(Cga video)
    {
        video.WritePort(0x3D4, 17);
        return video.ReadPort(0x3D5);
    }

    private static byte[] Frame(Cga video, int frames = 2)
    {
        Run(video, ClocksPerFrame * frames);
        return video.RenderBitmap();
    }

    // A pixel of the 200-line picture, whose first is 32 dots and 18 lines into the frame.
    private static int Pixel(byte[] frame, int x, int y)
    {
        int offset = ((((y + 18) * 2) * Cga.FrameWidth) + x + 32) * 4;
        int color = (frame[offset] << 16) | (frame[offset + 1] << 8) | frame[offset + 2];
        int below = offset + (Cga.FrameWidth * 4);
        ((frame[below] << 16) | (frame[below + 1] << 8) | frame[below + 2]).Should().Be(color);
        return color;
    }

    private static int[] Row(byte[] frame, int y, int x, int count) =>
        [.. Enumerable.Range(x, count).Select(column => Pixel(frame, column, y))];
}
