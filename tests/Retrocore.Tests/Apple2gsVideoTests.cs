// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2gs;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's video as the documents numbered in <c>docs/AppleIIgsHardware.md</c> give it: the IIe's modes in
///  the Video Graphics Controller's colors, the border around them, and Super Hi-Res.
/// </summary>
[TestClass]
public class Apple2gsVideoTests
{
    // [4 IIgs #63, Table 1], as $0RGB.
    private static readonly int[] s_masterColors =
    [
        0x000, 0xD03, 0x009, 0xD2D, 0x072, 0x555, 0x22F, 0x6AF,
        0x850, 0xF60, 0xAAA, 0xF98, 0x1D0, 0xFF0, 0x4F9, 0xFFF
    ];

    private const int PaletteStart = 0x1_9E00;
    private const int SuperHiResLeft = (Apple2gsVideo.Width - 640) / 2;

    // A character generator whose every line of a character is the character's code, or in the second language its
    // complement.
    private static byte[] Characters()
    {
        byte[] characters = new byte[Apple2gsVideo.CharacterRomSize];
        for (int i = 0; i < 0x800; i++)
        {
            characters[i] = (byte)(i >> 3);
            characters[0x800 + i] = (byte)~(i >> 3);
        }

        return characters;
    }

    // A machine that waits in a loop.
    private static Apple2gsMachine Machine()
    {
        byte[] rom = new byte[0x2_0000];
        ReadOnlySpan<byte> program = [0x4C, 0x00, 0xFF];
        program.CopyTo(rom.AsSpan(0x1_FF00));
        rom[0x1_FFFD] = 0xFF;
        return new(Apple2gsRomVersion.Rom01, rom, characters: Characters());
    }

    private static void Write(Apple2gsMachine machine, uint address, byte value) =>
        machine.Bus.Write(address, Cpu.W65C816.W65C816BusAccess.Data, value);

    private static byte Read(Apple2gsMachine machine, uint address)
    {
        machine.Bus.Read(address, Cpu.W65C816.W65C816BusAccess.Data, out byte value);
        return value;
    }

    private static byte[] Render(Apple2gsMachine machine, bool scanned = false)
    {
        byte[] pixels = new byte[Apple2gsVideo.Width * Apple2gsVideo.Height * 4];
        machine.Bus.Video.Render(pixels, scanned);
        return pixels;
    }

    // The color of a pixel of the frame, as its number among the 16.
    private static int Color(byte[] pixels, int x, int line)
    {
        ReadOnlySpan<byte> pixel = pixels.AsSpan(((line * Apple2gsVideo.Width) + x) * 4, 4);
        pixel[3].Should().Be(0xFF);
        int master = ((pixel[0] >> 4) << 8) | ((pixel[1] >> 4) << 4) | (pixel[2] >> 4);
        return Array.IndexOf(s_masterColors, master);
    }

    // The colors of the first dots of the display's first line.
    private static int[] Dots(byte[] pixels, int count) =>
        [.. Enumerable.Range(Apple2gsVideo.DisplayLeft, count).Select(x => Color(pixels, x, Apple2gsVideo.DisplayTop))];

    private static void RunToLine(Apple2gsMachine machine, int line)
    {
        while (machine.Bus.Clock.Line == line) { machine.StepCycle(); }
        while (machine.Bus.Clock.Line != line) { machine.StepCycle(); }
    }

    /// <summary>
    ///  Text is in the color of <c>$C022</c>'s high four bits on the color of its low four [1 ch. 4, Table 4-11], a dot
    ///  of 40 columns two pixels wide, and in 80 columns the auxiliary character before the main one.
    /// </summary>
    [TestMethod]
    public void TextIsInItsColors()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC022, 0xD2);
        Write(machine, 0xE0_0400, 0x85);
        Dots(Render(machine), 14).Should().Equal(13, 13, 2, 2, 13, 13, 2, 2, 2, 2, 2, 2, 2, 2);

        Write(machine, 0xC00D, 0);
        machine.Bus.MegaII.Ram[0x1_0400] = 0x83;
        Dots(Render(machine), 14).Should().Equal(13, 13, 2, 2, 2, 2, 2, 13, 2, 13, 2, 2, 2, 2);
    }

    /// <summary>
    ///  The high three bits of <c>$C02B</c> choose the character generator's language, but for English while bit 3
    ///  chooses the secondary one [2 App. E].
    /// </summary>
    [TestMethod]
    public void TheLanguageChoosesTheCharacters()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC022, 0xF0);
        Write(machine, 0xE0_0400, 0x81);
        Color(Render(machine), Apple2gsVideo.DisplayLeft, Apple2gsVideo.DisplayTop).Should().Be(15);
        Write(machine, 0xC02B, 0x20);
        Read(machine, 0xC02B).Should().Be(0x20);
        Color(Render(machine), Apple2gsVideo.DisplayLeft, Apple2gsVideo.DisplayTop).Should().Be(0);
        Write(machine, 0xC02B, 0x28);
        Color(Render(machine), Apple2gsVideo.DisplayLeft, Apple2gsVideo.DisplayTop).Should().Be(15);
    }

    /// <summary>
    ///  Lo-res blocks and the border take the same 16 colors.
    /// </summary>
    [TestMethod]
    public void BlocksAndTheBorderHaveThe16Colors()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC050, 0);
        for (byte color = 0; color < 16; color++)
        {
            Write(machine, 0xE0_0400u + color, color);
            Write(machine, 0xC034, color);
            byte[] pixels = Render(machine);
            Color(pixels, Apple2gsVideo.DisplayLeft + (color * 14), Apple2gsVideo.DisplayTop).Should().Be(color);
            Color(pixels, 0, 0).Should().Be(color);
            Color(pixels, Apple2gsVideo.DisplayLeft - 1, 100).Should().Be(color);
            Color(pixels, Apple2gsVideo.Width - 1, Apple2gsVideo.Height - 1).Should().Be(color);
        }
    }

    /// <summary>
    ///  A lit hi-res dot with dark ones beside it is purple or green, or blue or orange with the byte's high bit, by
    ///  its column, and lit neighbors are white [1 ch. 4, Table 4-15].
    /// </summary>
    /// <param name="value">The line's first byte.</param>
    /// <param name="dot">The dot.</param>
    /// <param name="color">Its color.</param>
    [TestMethod]
    [DataRow((byte)0x01, 0, 3)]
    [DataRow((byte)0x02, 1, 12)]
    [DataRow((byte)0x81, 0, 6)]
    [DataRow((byte)0x82, 1, 9)]
    [DataRow((byte)0x03, 0, 15)]
    [DataRow((byte)0x03, 1, 15)]
    [DataRow((byte)0x03, 2, 0)]
    public void HiresDotsHaveTheirColumnsColors(byte value, int dot, int color)
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC050, 0);
        Write(machine, 0xC057, 0);
        Write(machine, 0xE0_2000, value);
        int[] dots = Dots(Render(machine), 14);
        dots[dot * 2].Should().Be(color);
        dots[(dot * 2) + 1].Should().Be(color);
    }

    /// <summary>
    ///  Double hi-res shows groups of four dots as colors, or each dot black or white with bit 5 of the New-Video
    ///  register [1 ch. 4, Table 4-17].
    /// </summary>
    [TestMethod]
    public void NewVideoChoosesDoubleHiresDots()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC050, 0);
        Write(machine, 0xC057, 0);
        Write(machine, 0xC00D, 0);
        Write(machine, 0xC05E, 0);
        machine.Bus.MegaII.Ram[0x1_2000] = 0x05;
        machine.Bus.MegaII.Ram[0x2000] = 0x02;
        int[] colored = Dots(Render(machine), 4);
        colored[0].Should().NotBe(0).And.NotBe(15);
        colored.Should().AllBeEquivalentTo(colored[0]);

        Write(machine, 0xC029, 0x20);
        Dots(Render(machine), 14).Should().Equal(15, 0, 15, 0, 0, 0, 0, 0, 15, 0, 0, 0, 0, 0);
    }

    // A machine showing Super Hi-Res, with color c of palette p being $0pcF.
    private static Apple2gsMachine SuperHiRes()
    {
        Apple2gsMachine machine = Machine();
        Span<byte> ram = machine.Bus.MegaII.Ram;
        for (int i = 0; i < 256; i++)
        {
            ram[PaletteStart + (i * 2)] = (byte)((i << 4) | 0x0F);
            ram[PaletteStart + (i * 2) + 1] = (byte)(i >> 4);
        }

        Write(machine, 0xC029, 0xC1);
        return machine;
    }

    // The first pixels of a Super Hi-Res line, as $0RGB.
    private static int[] Pixels(byte[] frame, int line, int count)
    {
        int[] colors = new int[count];
        for (int x = 0; x < count; x++)
        {
            int start = (((Apple2gsVideo.DisplayTop + line) * Apple2gsVideo.Width) + SuperHiResLeft + x) * 4;
            ReadOnlySpan<byte> pixel = frame.AsSpan(start, 4);
            (pixel[0] % 0x11, pixel[1] % 0x11, pixel[2] % 0x11, pixel[3]).Should().Be((0, 0, 0, (byte)0xFF));
            colors[x] = ((pixel[0] / 0x11) << 8) | ((pixel[1] / 0x11) << 4) | (pixel[2] / 0x11);
        }

        return colors;
    }

    /// <summary>
    ///  A 320-pixel line's bytes are two pixels of four bits, the high one first, in the colors of the palette its
    ///  control byte names [1 ch. 4, Figures 4-19 to 4-21], and 160 bytes are a line.
    /// </summary>
    /// <param name="scanned">Whether to draw the scanned frame.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void WidePixelsAreFourBits(bool scanned)
    {
        Apple2gsMachine machine = SuperHiRes();
        Span<byte> ram = machine.Bus.MegaII.Ram;
        ram[0x1_2000] = 0x1E;
        ram[0x1_2001] = 0x07;
        ram[0x1_2000 + (199 * 160)] = 0x23;
        ram[0x1_9CFF] = 0x45;
        ram[0x1_9D00] = 0x03;
        ram[0x1_9DC7] = 0x0B;
        RunToLine(machine, 0);
        RunToLine(machine, 210);

        byte[] frame = Render(machine, scanned);
        Pixels(frame, line: 0, 8).Should().Equal(0x31F, 0x31F, 0x3EF, 0x3EF, 0x30F, 0x30F, 0x37F, 0x37F);
        int[] last = Pixels(frame, line: 199, 640);
        last[..4].Should().Equal(0xB2F, 0xB2F, 0xB3F, 0xB3F);
        last[^4..].Should().Equal(0xB4F, 0xB4F, 0xB5F, 0xB5F);
    }

    /// <summary>
    ///  A 640-pixel line's bytes are four pixels of two bits, each with four of the palette's colors to itself: 8 to
    ///  11, 12 to 15, 0 to 3 and 4 to 7 [1 ch. 4, Table 4-21]. Color Fill does nothing there.
    /// </summary>
    /// <param name="scanned">Whether to draw the scanned frame.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void NarrowPixelsTakeTurnsInThePalette(bool scanned)
    {
        Apple2gsMachine machine = SuperHiRes();
        Span<byte> ram = machine.Bus.MegaII.Ram;
        ram[0x1_2000] = 0b00_01_10_11;
        ram[0x1_2001] = 0b11_10_01_00;
        ram[0x1_9D00] = 0xA5;
        RunToLine(machine, 0);
        RunToLine(machine, 1);
        Pixels(Render(machine, scanned), line: 0, 8)
            .Should().Equal(0x58F, 0x5DF, 0x52F, 0x57F, 0x5BF, 0x5EF, 0x51F, 0x54F);
    }

    /// <summary>
    ///  With Color Fill a pixel of color 0 is the color of the one before it [1 ch. 4].
    /// </summary>
    [TestMethod]
    public void ColorFillRepeatsThePixelBefore()
    {
        Apple2gsMachine machine = SuperHiRes();
        Span<byte> ram = machine.Bus.MegaII.Ram;
        ram[0x1_2000] = 0xA0;
        ram[0x1_2002] = 0x0B;
        ram[0x1_9D00] = 0x20;
        int[] pixels = Pixels(Render(machine), line: 0, 16);
        pixels[..10].Should().AllBeEquivalentTo(0x0AF);
        pixels[10..].Should().AllBeEquivalentTo(0x0BF);

        ram[0x1_9D00] = 0x00;
        pixels = Pixels(Render(machine), line: 0, 16);
        pixels[..2].Should().AllBeEquivalentTo(0x0AF);
        pixels[2..10].Should().AllBeEquivalentTo(0x00F);
    }

    /// <summary>
    ///  Each line of the scanned frame keeps its mode, its palette and its pixels, and the border goes around them.
    /// </summary>
    [TestMethod]
    public void SuperHiResLinesKeepWhatTheyFetched()
    {
        Apple2gsMachine machine = SuperHiRes();
        Write(machine, 0xC034, 2);
        machine.Bus.MegaII.Ram.Slice(0x1_2000, 0x7D00).Fill(0x11);
        RunToLine(machine, 0);
        RunToLine(machine, 50);
        machine.Bus.MegaII.Ram[PaletteStart + 2] = 0xC3;
        RunToLine(machine, 100);
        machine.Bus.MegaII.Ram.Slice(0x1_2000, 0x7D00).Fill(0x22);
        RunToLine(machine, 150);
        Write(machine, 0xC029, 0x01);
        RunToLine(machine, 210);

        byte[] frame = Render(machine, scanned: true);
        Pixels(frame, line: 49, 1).Should().Equal(0x01F);
        Pixels(frame, line: 51, 1).Should().Equal(0x0C3);
        Pixels(frame, line: 101, 1).Should().Equal(0x02F);
        Color(frame, SuperHiResLeft - 1, Apple2gsVideo.DisplayTop + 101).Should().Be(2);
        Color(frame, SuperHiResLeft + 640, Apple2gsVideo.DisplayTop + 101).Should().Be(2);
        Color(frame, SuperHiResLeft, Apple2gsVideo.DisplayTop + 151).Should().Be(2, "text starts further in");
    }

    /// <summary>
    ///  A line whose control byte has bit 6 set sets the scan-line interrupt's status as it starts, in Super Hi-Res
    ///  only [1 ch. 4, Tables 4-1 and 4-19].
    /// </summary>
    [TestMethod]
    public void ALinesControlByteInterrupts()
    {
        Apple2gsMachine machine = SuperHiRes();
        machine.Bus.MegaII.Ram[0x1_9D00 + 60] = 0x40;
        RunToLine(machine, 210);
        Write(machine, 0xC032, 0);
        RunToLine(machine, 59);
        Read(machine, 0xC023).Should().Be(0);
        RunToLine(machine, 60);
        Read(machine, 0xC023).Should().Be(0x20);
        Write(machine, 0xC023, 0x02);
        Read(machine, 0xC023).Should().Be(0xA2);
        machine.Bus.MegaII.InterruptRequest.Should().BeTrue();
        Write(machine, 0xC032, 0x40);
        Read(machine, 0xC023).Should().Be(0x02);

        Write(machine, 0xC029, 0x01);
        RunToLine(machine, 59);
        RunToLine(machine, 61);
        Read(machine, 0xC023).Should().Be(0x02);
    }

    /// <summary>
    ///  The scanned frame holds what each line was fetched as: colors and bytes changed in the middle of a frame show
    ///  from there down.
    /// </summary>
    [TestMethod]
    public void TheScanKeepsWhatItFetched()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC050, 0);
        Write(machine, 0xC034, 1);
        for (int i = 0x400; i < 0x800; i++) { machine.Bus.MegaII.Ram[i] = 0x22; }
        RunToLine(machine, 0);
        RunToLine(machine, 100);
        Write(machine, 0xC034, 4);
        for (int i = 0x400; i < 0x800; i++) { machine.Bus.MegaII.Ram[i] = 0x77; }
        RunToLine(machine, 230);

        byte[] pixels = Render(machine, scanned: true);
        const int Top = Apple2gsVideo.DisplayTop;
        const int Middle = Apple2gsVideo.Width / 2;
        Color(pixels, 0, 0).Should().Be(1, "the border above is scanned at the end of the blanking before");
        Color(pixels, 0, Top + 99).Should().Be(1);
        Color(pixels, 0, Top + 101).Should().Be(4);
        Color(pixels, 0, Apple2gsVideo.Height - 1).Should().Be(4);
        Color(pixels, Middle, Top + 99).Should().Be(2);
        Color(pixels, Middle, Top + 101).Should().Be(7);
        Color(Render(machine), Middle, Top + 99).Should().Be(7, "the frame as it is now");
    }

    /// <summary>
    ///  A language chosen in the middle of a frame leaves the characters above it as they were.
    /// </summary>
    [TestMethod]
    public void TheScanKeepsTheLanguage()
    {
        Apple2gsMachine machine = Machine();
        Write(machine, 0xC022, 0xF0);
        for (int i = 0x400; i < 0x800; i++) { machine.Bus.MegaII.Ram[i] = 0x81; }
        RunToLine(machine, 0);
        RunToLine(machine, 100);
        Write(machine, 0xC02B, 0x20);
        RunToLine(machine, 230);

        byte[] pixels = Render(machine, scanned: true);
        Color(pixels, Apple2gsVideo.DisplayLeft, Apple2gsVideo.DisplayTop + 99).Should().Be(15);
        Color(pixels, Apple2gsVideo.DisplayLeft, Apple2gsVideo.DisplayTop + 101).Should().Be(0);
    }

    /// <summary>
    ///  A switch with no state to give reads as the byte the video fetches in the same cycle, as on the IIe.
    /// </summary>
    [TestMethod]
    public void AnUnansweredReadSeesTheVideosByte()
    {
        Apple2gsMachine machine = Machine();
        for (int i = 0x400; i < 0x800; i++) { machine.Bus.MegaII.Ram[i] = 0x5A; }
        for (int i = 0x800; i < 0xC00; i++) { machine.Bus.MegaII.Ram[i] = 0xA5; }
        RunToLine(machine, 10);
        Read(machine, 0xC050).Should().Be(0x5A);
        Read(machine, 0xC055);
        Read(machine, 0xC030).Should().Be(0xA5);
    }

    /// <summary>
    ///  The character generator is all eight languages or none.
    /// </summary>
    [TestMethod]
    public void TheCharacterGeneratorIsWhole()
    {
        Action create = () => _ = new Apple2gsMachine(
            Apple2gsRomVersion.Rom01,
            new byte[0x2_0000],
            characters: new byte[0x800]);

        create.Should().Throw<ArgumentException>().WithParameterName("characters");
    }
}
