// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  What the V9958 adds to the V9938, against the MSX turbo R Technical Handbook, chapter 4.
/// </summary>
[TestClass]
public class V9958Tests
{
    // The frame's border in pixels, and the row of the picture's first line.
    private const int Border = 28;
    private const int TopBorder = 26;

    // Register 25's bits.
    private const byte TwoPages = 0x01;
    private const byte MaskLeft = 0x02;
    private const byte Yjk = 0x08;
    private const byte YjkAttributes = 0x10;
    private const byte CommandsInEveryMode = 0x40;

    private static readonly (int Red, int Green, int Blue) s_black = (0, 0, 0);
    private static readonly (int Red, int Green, int Blue) s_red = (255, 36, 36);
    private static readonly (int Red, int Green, int Blue) s_white = (255, 255, 255);

    /// <summary>
    ///  Status register 1 tells the chips apart: 0 for the V9938 and 2, in bits 1-5, for the V9958.
    /// </summary>
    [TestMethod]
    public void IdentificationNumberIsTwo()
    {
        new V9938().PeekStatus(1).Should().Be(0);
        new V9958().PeekStatus(1).Should().Be(0x04);
    }

    /// <summary>
    ///  A V9938 has none of it, whatever is written to the registers.
    /// </summary>
    [TestMethod]
    public void V9938IgnoresTheRegisters()
    {
        V9938 vdp = Prepare(new V9938(), V9938Mode.Graphic7);
        Write(vdp, 0, 0xFF);
        vdp.WriteRegister(25, Yjk | YjkAttributes | MaskLeft | TwoPages);
        vdp.WriteRegister(26, 1);
        vdp.WriteRegister(27, 1);
        Pixel(vdp, 0, 0).Should().Be(s_white);
        Pixel(vdp, 2, 0).Should().Be(s_black);
    }

    /// <summary>
    ///  Four dots' bytes hold a brightness each and one color, J and K, between them.
    /// </summary>
    /// <param name="first">The first dot's byte.</param>
    /// <param name="second">The second's.</param>
    /// <param name="third">The third's.</param>
    /// <param name="fourth">The fourth's.</param>
    /// <param name="red">The first dot's red, 0-31.</param>
    /// <param name="green">Its green.</param>
    /// <param name="blue">Its blue.</param>
    [TestMethod]

    // Y 0 and J and K -32. The handbook calls this black, but its formula gives (64 + 32) / 4 of blue.
    [DataRow(0x00, 0x04, 0x00, 0x04, 0, 0, 24)]

    // Gray, 20: J and K 0 leave blue at 5/4 of Y.
    [DataRow(0xA0, 0xA0, 0xA0, 0xA0, 20, 20, 25)]

    // Y 16, K 10 and J -7: blue is (80 + 14 - 10) / 4.
    [DataRow(0x82, 0x01, 0x01, 0x07, 9, 26, 21)]

    // Y 31, K 31 and J 31 are held to 31: blue is (155 - 62 - 31) / 4.
    [DataRow(0xFF, 0x03, 0x07, 0x03, 31, 31, 15)]
    public void YjkDotsShareTheirColor(int first, int second, int third, int fourth, int red, int green, int blue)
    {
        V9958 vdp = Create(V9938Mode.Graphic7);
        vdp.WriteRegister(25, Yjk);
        WriteAll(vdp, 8, first, second, third, fourth);
        Pixel(vdp, 16, 0).Should().Be((Level(red), Level(green), Level(blue)));
        Pixel(vdp, 17, 0).Should().Be((Level(red), Level(green), Level(blue)));

        vdp.Run(vdp.ClocksPerFrame);
        vdp.ScannedColor(Border + 16, TopBorder * 2).Should().Be((red, green, blue));
    }

    /// <summary>
    ///  The handbook's counts: 19,268 colors in SCREEN 12, and 12,499 in SCREEN 10 and 11, whose Y is even.
    /// </summary>
    /// <param name="attributes">Whether bit 3 of a dot's byte marks a color of the palette.</param>
    /// <param name="count">The colors.</param>
    [TestMethod]
    [DataRow(false, 19_268)]
    [DataRow(true, 12_499)]
    public void YjkHasTheHandbooksColors(bool attributes, int count)
    {
        V9958 vdp = Create(V9938Mode.Graphic7);
        vdp.WriteRegister(25, (byte)(Yjk | (attributes ? YjkAttributes : 0)));
        HashSet<int> colors = [];
        byte[] pixels = new byte[vdp.Width * vdp.Height * 4];
        const int Lines = 128;

        // Each group of four dots has a J and a K, and 64 groups a line take 64 lines for each Y.
        for (int brightness = 0; brightness < 32; brightness += attributes ? 2 : 1)
        {
            for (int group = 0; group < 64 * 64; group++)
            {
                int j = group >> 6;
                int k = group & 63;
                int y = brightness << 3;
                WriteAll(vdp, group * 4, y | (k & 7), y | (k >> 3), y | (j & 7), y | (j >> 3));
            }

            vdp.Render(pixels, scanned: false);
            for (int row = 0; row < Lines; row += 2)
            {
                for (int x = 0; x < 512; x += 8)
                {
                    int index = ((((TopBorder * 2) + row) * vdp.Width) + Border + x) * 4;
                    colors.Add((pixels[index] << 16) | (pixels[index + 1] << 8) | pixels[index + 2]);
                }
            }
        }

        colors.Should().HaveCount(count);
    }

    /// <summary>
    ///  With attributes, a dot whose bit 3 is set shows a color of the palette, and still has its part of J and K.
    /// </summary>
    [TestMethod]
    public void YjkDotsCanTakeThePalette()
    {
        V9958 vdp = Create(V9938Mode.Graphic7);
        vdp.WriteRegister(25, Yjk | YjkAttributes);

        // K is 2 + 8, from the first two dots, and J 0. The second dot's Y is 0b1000, twice what bits 4-7 have.
        WriteAll(vdp, 0, 0x8A, 0x41, 0xF8, 0x08);
        Pixel(vdp, 0, 0).Should().Be(s_red);
        Pixel(vdp, 2, 0).Should().Be((Level(8), Level(18), Level((40 - 10) >> 2)));
        Pixel(vdp, 4, 0).Should().Be(s_white);

        // Color 0 lets the backdrop, register 7's direct color, through, unless register 8 makes it a color.
        vdp.WriteRegister(7, 0x1C);
        Pixel(vdp, 6, 0).Should().Be((255, 0, 0));
        vdp.WriteRegister(8, 0x22);
        Pixel(vdp, 6, 0).Should().Be(s_black);
    }

    /// <summary>
    ///  Sprites over GRAPHIC 7 have fixed colors, and over YJK dots the palette's.
    /// </summary>
    [TestMethod]
    public void YjkSpritesTakeThePalette()
    {
        V9958 vdp = CreateWithSprite(V9938Mode.Graphic7);
        Pixel(vdp, 200, 10).Should().Be((255, 146, 73));
        vdp.WriteRegister(25, Yjk);
        Pixel(vdp, 200, 10).Should().Be(s_red);
    }

    /// <summary>
    ///  Register 26 scrolls to the left by eight dots, and register 27 to the right by one, showing the backdrop there.
    ///  What leaves at the left comes back at the right.
    /// </summary>
    /// <param name="mode">The screen mode.</param>
    /// <param name="address">The address of the byte 16 dots from the left, or 32 of the wide modes' 512.</param>
    /// <param name="value">A byte whose first dot shows white.</param>
    [TestMethod]
    [DataRow(V9938Mode.Graphic4, 8, 0xF0)]
    [DataRow(V9938Mode.Graphic6, 16, 0xFF)]
    [DataRow(V9938Mode.Graphic7, 16, 0xFF)]
    public void PictureScrollsAcrossOnePage(V9938Mode mode, int address, int value)
    {
        V9958 vdp = Create(mode);
        Write(vdp, address, (byte)value);
        Pixel(vdp, 32, 0).Should().Be(s_white);

        vdp.WriteRegister(26, 1);
        Pixel(vdp, 32, 0).Should().Be(s_black);
        Pixel(vdp, 16, 0).Should().Be(s_white);

        vdp.WriteRegister(27, 7);
        Pixel(vdp, 16, 0).Should().Be(s_black);
        Pixel(vdp, 30, 0).Should().Be(s_white);

        vdp.WriteRegister(26, 3);
        vdp.WriteRegister(27, 0);
        Pixel(vdp, 512 - 16, 0).Should().Be(s_white);

        // With one page register 26's bit 5 is left out.
        vdp.WriteRegister(26, 0x20 | 2);
        Pixel(vdp, 0, 0).Should().Be(s_white);

        // The dots that register 27 leaves at the left are the backdrop's, not the picture's dots before the first.
        Write(vdp, mode == V9938Mode.Graphic4 ? 11 : 23, (byte)(mode == V9938Mode.Graphic4 ? 0x0F : 0xFF));
        vdp.WriteRegister(26, 3);
        vdp.WriteRegister(27, 7);
        vdp.WriteRegister(7, mode == V9938Mode.Graphic7 ? (byte)0x1C : (byte)0x08);
        (int Red, int Green, int Blue) backdrop = mode == V9938Mode.Graphic7 ? (255, 0, 0) : s_red;
        Pixel(vdp, 13, 0).Should().Be(backdrop);
    }

    /// <summary>
    ///  With two pages the second follows the first: register 2 names the odd page of the pair.
    /// </summary>
    /// <param name="mode">The screen mode.</param>
    /// <param name="page">The second page's address.</param>
    /// <param name="value">A byte whose first dot shows white.</param>
    [TestMethod]
    [DataRow(V9938Mode.Graphic4, 0x8000, 0xF0)]
    [DataRow(V9938Mode.Graphic7, 0x1_0000, 0xFF)]
    public void PictureScrollsAcrossTwoPages(V9938Mode mode, int page, int value)
    {
        V9958 vdp = Create(mode);
        vdp.WriteRegister(2, 0x3F);
        Write(vdp, 0, 0x88);
        Write(vdp, page, (byte)value);
        vdp.WriteRegister(25, TwoPages);
        (int Red, int Green, int Blue) first = Pixel(vdp, 0, 0);
        first.Should().NotBe(s_black).And.NotBe(s_white);

        vdp.WriteRegister(26, 1);
        Pixel(vdp, 512 - 16, 0).Should().Be(s_white);
        vdp.WriteRegister(26, 32);
        Pixel(vdp, 0, 0).Should().Be(s_white);
        vdp.WriteRegister(26, 33);
        Pixel(vdp, 512 - 16, 0).Should().Be(first);
    }

    /// <summary>
    ///  The patterns' names come from two tables 32 KB apart, and their shapes and colors from the same ones.
    /// </summary>
    [TestMethod]
    public void PatternsScrollAcrossTwoPages()
    {
        V9958 vdp = Create(V9938Mode.Graphic1);
        vdp.WriteRegister(2, 0x20);
        vdp.WriteRegister(3, 0x40);
        vdp.WriteRegister(4, 0x01);
        vdp.WriteRegister(25, TwoPages);

        // Pattern 1 is solid, in color 15.
        Write(vdp, 0x800 + 8, 0xFF);
        Write(vdp, 0x1000, 0xF0);
        Write(vdp, 0x8000 + 3, 1);
        Pixel(vdp, 3 * 16, 0).Should().Be(s_black);
        vdp.WriteRegister(26, 32);
        Pixel(vdp, 3 * 16, 0).Should().Be(s_white);
    }

    /// <summary>
    ///  Register 25's bit 1 hides the left eight dots, sprites and all; sprites don't scroll.
    /// </summary>
    [TestMethod]
    public void LeftCanBeMasked()
    {
        V9958 vdp = CreateWithSprite(V9938Mode.Graphic4);
        vdp.WriteRegister(26, 2);
        Pixel(vdp, 200, 10).Should().Be(s_red);

        vdp.Memory[0x7600 + 1] = 4;
        Pixel(vdp, 8, 10).Should().Be(s_red);
        vdp.WriteRegister(25, MaskLeft);
        Pixel(vdp, 8, 10).Should().Be(s_black);
        Pixel(vdp, 15, 10).Should().Be(s_black);
        Pixel(vdp, 16, 10).Should().Be(s_red);
    }

    /// <summary>
    ///  The text modes don't scroll across.
    /// </summary>
    [TestMethod]
    public void TextStays()
    {
        V9958 vdp = Create(V9938Mode.Text1);
        vdp.WriteRegister(2, 0);
        vdp.WriteRegister(4, 1);
        vdp.WriteRegister(7, 0xF0);
        Write(vdp, 0x800 + 8, 0xFF);
        Write(vdp, 0, 1);
        Pixel(vdp, 18, 0).Should().Be(s_white);
        vdp.WriteRegister(26, 1);
        Pixel(vdp, 18, 0).Should().Be(s_white);
    }

    /// <summary>
    ///  Commands work outside the bitmap modes only with register 25's bit 6, on lines of 256 bytes, as in GRAPHIC 7.
    /// </summary>
    /// <param name="register25">Register 25.</param>
    /// <param name="fills">Whether the command works.</param>
    [TestMethod]
    [DataRow(0, false)]
    [DataRow(CommandsInEveryMode, true)]
    public void CommandsCanWorkInEveryMode(int register25, bool fills)
    {
        V9958 vdp = Create(V9938Mode.Graphic2);
        vdp.WriteRegister(25, (byte)register25);

        // HMMV: 3 bytes by 2 lines at 5, 300.
        (int, int)[] command = [(36, 5), (38, 300 & 0xFF), (39, 1), (40, 3), (42, 2), (44, 0xA5)];
        foreach ((int register, int value) in command)
        {
            vdp.WriteRegister(register, (byte)value);
        }

        vdp.WriteRegister(46, 0xC0);
        vdp.Run(V9938.ClocksPerLine * 10);
        vdp.IsCommandRunning.Should().BeFalse();
        vdp.Memory[(300 * 256) + 5].Should().Be(fills ? (byte)0xA5 : (byte)0);
        vdp.Memory[(301 * 256) + 7].Should().Be(fills ? (byte)0xA5 : (byte)0);
        vdp.Memory[(301 * 256) + 8].Should().Be(0);
        vdp.Memory[(302 * 256) + 5].Should().Be(0);
    }

    private static V9958 Create(V9938Mode mode)
    {
        V9958 vdp = new();
        Prepare(vdp, mode);
        return vdp;
    }

    // The screen on, no sprites and page 0.
    private static V9938 Prepare(V9938 vdp, V9938Mode mode)
    {
        vdp.WriteRegister(0, (byte)(((int)mode >> 1) & 0x0E));
        vdp.WriteRegister(1, (byte)(0x40 | (((int)mode & 1) << 4) | (((int)mode & 2) << 2)));
        vdp.WriteRegister(8, 0x02);
        vdp.WriteRegister(2, 0x1F);
        return vdp;
    }

    // A solid sprite of color 8 at 100, 10, with the colors at $7400, attributes at $7600 and patterns at $7800.
    private static V9958 CreateWithSprite(V9938Mode mode)
    {
        V9958 vdp = Create(mode);
        vdp.WriteRegister(8, 0x00);
        vdp.WriteRegister(5, 0xEF);
        vdp.WriteRegister(6, 0x0F);
        for (int line = 0; line < 8; line++)
        {
            Write(vdp, 0x7400 + line, 0x08);
            Write(vdp, 0x7800 + line, 0xFF);
        }

        WriteAll(vdp, 0x7600, 9, 100, 0, 0, 216);
        return vdp;
    }

    private static void Write(V9938 vdp, int address, byte value) => vdp.Memory[vdp.MemoryIndex(address)] = value;

    private static void WriteAll(V9938 vdp, int address, params ReadOnlySpan<int> values)
    {
        foreach (int value in values) { Write(vdp, address++, (byte)value); }
    }

    private static int Level(int level) => ((level * 255) + 15) / 31;

    // A pixel of the picture, as the monitor shows it.
    private static (int Red, int Green, int Blue) Pixel(V9938 vdp, int x, int y)
    {
        byte[] pixels = new byte[vdp.Width * vdp.Height * 4];
        vdp.Render(pixels, scanned: false);
        int index = (((TopBorder + y) * 2 * vdp.Width) + Border + x) * 4;
        return (pixels[index], pixels[index + 1], pixels[index + 2]);
    }
}
