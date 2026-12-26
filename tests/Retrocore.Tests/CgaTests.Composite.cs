// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

// The composite output on a color monitor, from the phases on sheet 5 of the adapter's diagrams.
public partial class CgaTests
{
    /// <summary>
    ///  The six hues are equally bright, and as far from the burst's as the adapter's flip-flops delay them.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow(CgaMonitor.Composite)]
    [DataRow(CgaMonitor.Television)]
    public void HuesAreThePhasesOfTheirSignals(CgaMonitor monitor)
    {
        (float Y, double Hue)[] colors = [.. Bars(s_text40, 0x28, monitor).Select(Hue)];
        double yellow = colors[6].Hue;
        // The set's tint is a little off the burst's, too.
        Math.Abs(Math.IEEERemainder(yellow - 180, 360)).Should().BeLessThan(30);
        foreach ((int color, double delay) in new[] { (4, 90.0), (5, 147.0), (1, 180.0), (3, 270.0), (2, 327.0) })
        {
            // Some are more than a screen can show, which turns them by up to 20 degrees.
            double difference = yellow - delay - colors[color].Hue;
            Math.Abs(Math.IEEERemainder(difference, 360)).Should().BeLessThan(25, $"of color {color}");
            colors[color].Y.Should().BeApproximately(colors[6].Y, 0.06f);
        }
    }

    /// <summary>
    ///  The 640-dot mode's patterns of four dots are the 16 colors that games draw with: each dot brings its own hue,
    ///  and two dots that are two apart cancel out.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow(CgaMonitor.Composite)]
    [DataRow(CgaMonitor.Television)]
    public void PatternsOfDotsAreColors(CgaMonitor monitor)
    {
        uint[] colors = Patterns(0x1A, monitor);
        colors[0].Should().Be(0xFF000000);
        Parts(1).Should().Match<(int R, int G, int B)>(c => c.G > c.R + 80 && c.G > c.B + 80, "it is green");
        Parts(2).Should().Match<(int R, int G, int B)>(c => c.B > c.R + 80 && c.B > c.G + 80, "it is blue");
        Parts(4).Should().Match<(int R, int G, int B)>(c => c.R > c.G + 80 && c.B > c.G + 80, "it is magenta");
        Parts(8).Should().Match<(int R, int G, int B)>(c => c.R > c.G && c.G > c.B + 40, "it is brown");
        Parts(0xC).Should().Match<(int R, int G, int B)>(c => c.R > c.G + 80 && c.G > c.B + 20, "it is orange");
        Parts(0xF).Should().Be((255, 255, 255));
        foreach (int gray in new[] { 5, 0xA })
        {
            Parts(gray).Should().Match<(int R, int G, int B)>(
                c => Math.Abs(c.R - c.G) < 4 && Math.Abs(c.G - c.B) < 4 && c.G > 100 && c.G < 150,
                "it is gray");
        }

        (int R, int G, int B) Parts(int pattern)
        {
            uint color = colors[pattern];
            return ((int)(color & 0xFF), (int)((color >> 8) & 0xFF), (int)((color >> 16) & 0xFF));
        }
    }

    /// <summary>
    ///  The gates' delays turn the hues that the clock alone would give: by their typical values in the data book,
    ///  magenta's by 12 degrees and a dot's by 37.
    /// </summary>
    [TestMethod]
    public void DelaysTurnHues()
    {
        // None of these is more than a screen can show, so the hues are exact.
        double red = Hue(Bars(s_text40, 0x28, CgaMonitor.Composite)[4]).Hue;
        double magenta = Hue(Bars(s_text40, 0x28, CgaMonitor.Composite)[5]).Hue;
        (red - magenta).Should().BeApproximately(45 + 12.2, 1);

        // With only dot 3 dark, the hue is that of the dot two before it, whose clock pulse is red's.
        double dot = Hue(Patterns(0x1A, CgaMonitor.Composite, foreground: 7)[0xE]).Hue;
        (red - dot).Should().BeApproximately(37.1, 1);
    }

    /// <summary>
    ///  What goes past U68 and U45 is 33.5 ns ahead of what they select, by their typical delays, which is 43 degrees.
    ///  Dark gray's dots are only that. White's are what is selected, and on the new version both, so its hue differs.
    /// </summary>
    /// <param name="version">The version.</param>
    [TestMethod]
    [DataRow(CgaVersion.Old)]
    [DataRow(CgaVersion.New)]
    public void DirectColorsAreAhead(CgaVersion version)
    {
        double red = Hue(Bars(s_text40, 0x28, CgaMonitor.Composite, version: version)[12]).Hue;
        double gray = Hue(Patterns(0x1A, CgaMonitor.Composite, foreground: 8, version)[0xE]).Hue;
        double white = Hue(Patterns(0x1A, CgaMonitor.Composite, foreground: 7, version)[0xE]).Hue;
        (red - gray).Should().BeApproximately(37.1 - 43.2, 1);

        // The new version's white is more than a screen can show, which turns it a little.
        (white - gray).Should().BeApproximately(version == CgaVersion.New ? 25.2 - 43.2 : -43.2, 3);
    }

    /// <summary>
    ///  In black and white there is no burst, and all colors but black are as bright as each other but for the
    ///  intensity.
    /// </summary>
    [TestMethod]
    public void BlackAndWhiteHasNoColor()
    {
        uint[] colors = Bars(s_text40, 0x2C, CgaMonitor.Television);
        colors[1..8].Should().AllBeEquivalentTo(colors[1]);
        colors[9..].Should().AllBeEquivalentTo(0xFFFFFFFF);
        IsGray(colors[1]).Should().BeTrue();
        IsGray(Patterns(0x1E, CgaMonitor.Television)[4]).Should().BeTrue();
    }

    /// <summary>
    ///  The new version adds blue, green, red and the intensity to the signal, by resistors of 3K, 1K, 2K and 680
    ///  ohms to the signal's 750, so in black and white each color has a gray of its own.
    /// </summary>
    [TestMethod]
    public void TheNewVersionHas16Grays()
    {
        uint[] colors = Bars(s_text40, 0x2C, CgaMonitor.Television, version: CgaVersion.New);
        colors.Should().OnlyContain(color => IsGray(color));
        colors.Should().OnlyHaveUniqueItems();
        const double All = 1 + 0.25 + 0.75 + 0.375 + (0.75 / 0.68);
        double[] parts = [0.25 / All, 0.75 / All, 0.375 / All, 0.75 / 0.68 / All];
        for (int color = 0; color < 16; color++)
        {
            double level = (color & 7) == 0 ? 0 : 1 / All;
            for (int bit = 0; bit < 4; bit++) { level += ((color >> bit) & 1) * parts[bit]; }
            ((double)(colors[color] & 0xFF)).Should().BeApproximately(level * 255, 1, $"of color {color}");
        }
    }

    /// <summary>
    ///  The new version's colors have the old one's hues, from the same circuit, and green is brighter than red, and
    ///  red than blue, as they are to the eye.
    /// </summary>
    [TestMethod]
    public void TheNewVersionHasTheSameHues()
    {
        (float Y, double Hue)[] old = [.. Bars(s_text40, 0x28, CgaMonitor.Composite).Select(Hue)];
        (float Y, double Hue)[] fresh =
            [.. Bars(s_text40, 0x28, CgaMonitor.Composite, version: CgaVersion.New).Select(Hue)];

        double turn = old[4].Hue - fresh[4].Hue;
        for (int color = 1; color < 7; color++)
        {
            // Some are more than a screen can show, which turns them.
            double difference = old[color].Hue - fresh[color].Hue - turn;
            Math.Abs(Math.IEEERemainder(difference, 360)).Should().BeLessThan(25, $"of color {color}");
        }

        fresh[2].Y.Should().BeGreaterThan(fresh[4].Y + 0.05f);
        fresh[4].Y.Should().BeGreaterThan(fresh[1].Y + 0.02f);
    }

    /// <summary>
    ///  The BIOS's sync is too short for a burst with 80 columns, so there is no color until a program makes it longer
    ///  or gives the border the burst's color; another border's turns every hue.
    /// </summary>
    [TestMethod]
    public void EightyColumnsNeedALongerSyncOrABorder()
    {
        uint[] plain = Bars(s_text80, 0x29, CgaMonitor.Composite);
        plain.Should().OnlyContain(color => IsGray(color));

        uint[] expected = Bars(s_text40, 0x28, CgaMonitor.Composite);
        Bars(s_text80, 0x29, CgaMonitor.Composite, sync: 0x0F).Should().Equal(expected);
        Bars(s_text80, 0x29, CgaMonitor.Composite, border: 6).Should().Equal(expected);

        // Red's signal comes a dot after yellow's, blue's a dot after that, and cyan's another dot later.
        uint[] turned = Bars(s_text80, 0x29, CgaMonitor.Composite, border: 4);
        BeClose(turned[4], expected[6]);
        BeClose(turned[1], expected[4]);
        BeClose(turned[3], expected[1]);

        // But for rounding.
        static void BeClose(uint color, uint other)
        {
            for (int shift = 0; shift < 24; shift += 8)
            {
                int difference = (int)((color >> shift) & 0xFF) - (int)((other >> shift) & 0xFF);
                difference.Should().BeInRange(-1, 1);
            }
        }
    }

    /// <summary>
    ///  Letters are in their own color on a composite monitor, and get others on a television.
    /// </summary>
    [TestMethod]
    public void TextIsSharpOnACompositeMonitor()
    {
        Cga video = Create(s_text80, 0x09, Font((0x48, 0, 0b1100_1100)));
        for (int address = 0; address < Cga.MemorySize; address += 2)
        {
            video.Memory[address] = 0x48;
            video.Memory[address + 1] = 0x0F;
        }

        SetRegister(video, 3, 0x0F);
        Row(CgaMonitor.Composite).Should().OnlyContain(color => color == 0 || color == 0xFFFFFF);
        Row(CgaMonitor.Television).Should().NotContain(color => color == 0 || color == 0xFFFFFF);

        int[] Row(CgaMonitor monitor)
        {
            video.Monitor = monitor;
            byte[] frame = Frame(video);
            return [.. Enumerable.Range(100, 200).Select(x => Pixel(frame, x, 0))];
        }
    }

    // The 16 colors as the backgrounds of blanks, five to 80 columns, or two and a half to 40.
    private static uint[] Bars(
        byte[] crtc,
        byte mode,
        CgaMonitor monitor,
        byte sync = 0x0A,
        byte border = 0,
        CgaVersion version = CgaVersion.Old)
    {
        Cga video = Create(crtc, (byte)(mode & ~0x20), version: version);
        SetRegister(video, 3, sync);
        SetRegister(video, 10, 0x20);
        video.WritePort(0x3D9, border);
        int columns = crtc[1];
        for (int cell = 0; cell < columns * 25; cell++)
        {
            video.Memory[(cell * 2) + 1] = (byte)(((cell % columns) * 80 / columns / 5) << 4);
        }

        return Middles(video, monitor);
    }

    // The 640-dot mode's 16 patterns of four dots, 40 dots wide.
    private static uint[] Patterns(byte mode, CgaMonitor monitor, byte foreground = 0x0F, CgaVersion version = CgaVersion.Old)
    {
        Cga video = Create(s_graphics, mode, version: version);
        video.WritePort(0x3D9, foreground);
        for (int address = 0; address < Cga.MemorySize; address++)
        {
            video.Memory[address] = (byte)(((address & 0x1FFF) % 80 / 5) * 0x11);
        }

        return Middles(video, monitor);
    }

    // The color in the middle of each of 16 bars, 0xAABBGGRR.
    private static uint[] Middles(Cga video, CgaMonitor monitor)
    {
        video.Monitor = monitor;
        byte[] frame = Frame(video);
        return [.. Enumerable.Range(0, 16).Select(bar =>
        {
            int color = Pixel(frame, (bar * 40) + 20, 50);
            return 0xFF000000 | (uint)(((color & 0xFF) << 16) | (color & 0xFF00) | (color >> 16));
        })];
    }

    /// <summary>
    ///  Gets whether a color is a gray.
    /// </summary>
    /// <param name="color">The color, its parts in the low 24 bits.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsGray(uint color) =>
        (color & 0xFF) == ((color >> 8) & 0xFF) && (color & 0xFF) == ((color >> 16) & 0xFF);

    /// <summary>
    ///  Gets a color's brightness and hue.
    /// </summary>
    /// <param name="color">The color, <c>0xAABBGGRR</c>.</param>
    /// <returns>The brightness, 0 to 1, and the hue in degrees.</returns>
    internal static (float Y, double Hue) Hue(uint color)
    {
        (float y, float u, float v) = CompositeDecoder.Components(color);
        return (y, Math.Atan2(v, u) * 180 / Math.PI);
    }
}
