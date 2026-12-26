// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

// The composite output on a color monitor, from the resistors on sheet 6 of the system board's diagrams.
public partial class PcjrVideoTests
{
    /// <summary>
    ///  In the modes of low and of high bandwidth the 16 colors have the brightness that their resistors give them, and
    ///  their hues are yellow's less the CGA's delays, moved by what red, green and blue add.
    /// </summary>
    /// <param name="isWide">Whether the mode is of high bandwidth.</param>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow(false, CgaMonitor.Composite)]
    [DataRow(false, CgaMonitor.Television)]
    [DataRow(true, CgaMonitor.Composite)]
    [DataRow(true, CgaMonitor.Television)]
    public void EachColorHasItsBrightnessAndHue(bool isWide, CgaMonitor monitor)
    {
        (float Y, double Hue)[] colors = [.. Bars(isWide, isGray: false, monitor).Select(CgaTests.Hue)];

        // The means of the six waves are half of what the signal's 750 ohms let through. In thousandths of a
        // siemens the inputs make 4.333. A hue that is more than a screen can show moves its brightness a little.
        double[] expected = [0, 0.97, 1.576, 1.879, 1.121, 1.424, 2.03, 3.0];
        for (int color = 0; color < 8; color++)
        {
            colors[color].Y.Should().BeApproximately((float)(expected[color] / 4.333), 0.04f, $"of color {color}");
            if (color != 7)
            {
                colors[color + 8].Y.Should().BeApproximately(
                    (float)((expected[color] + 1.333) / 4.333), 0.09f, $"of color {color + 8}");
            }
        }

        colors[15].Y.Should().BeApproximately(1, 0.01f);
        foreach ((int color, double delay) in new[] { (4, 90.0), (5, 135.0), (1, 180.0), (3, 270.0), (2, 315.0) })
        {
            double difference = colors[6].Hue - delay - colors[color].Hue;
            Math.Abs(Math.IEEERemainder(difference, 360)).Should().BeLessThan(25, $"of color {color}");
        }
    }

    /// <summary>
    ///  With the color off, each color is a gray of its own, on both monitors.
    /// </summary>
    /// <param name="isWide">Whether the mode is of high bandwidth.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void BlackAndWhiteHasSixteenGrays(bool isWide)
    {
        uint[] colors = Bars(isWide, isGray: true, CgaMonitor.Television);
        colors.Should().OnlyContain(color => CgaTests.IsGray(color)).And.OnlyHaveUniqueItems();
        Bars(isWide, isGray: true, CgaMonitor.Composite).Should().Equal(colors);
        Bars(isWide, isGray: true, CgaMonitor.Rgb).Skip(1).First().Should().Be(0xFFAA0000, "the bit is not the RGB output's");
    }

    /// <summary>
    ///  A pattern of 640 dots is a color on both monitors, and letters are only on a television.
    /// </summary>
    [TestMethod]
    public void DotsAreColorsAndLettersOnATelevision()
    {
        byte[] memory = new byte[0x20000];
        memory.AsSpan().Fill(0x11);
        PcjrVideo video = Create(memory, s_graphics, 0x0A, 0x08, 0x40);

        // The gate array shows a palette register's color for as long as it is addressed.
        SetGate(video, 0x11, 0x0F);
        SetGate(video, 0, 0x0A);
        IsColored(video, CgaMonitor.Rgb).Should().BeFalse();
        IsColored(video, CgaMonitor.Composite).Should().BeTrue();
        IsColored(video, CgaMonitor.Television).Should().BeTrue();

        byte[] characters = new byte[PcjrRoms.CharacterSize];
        characters.AsSpan().Fill(0b1100_1100);
        for (int address = 1; address < memory.Length; address += 2) { memory[address] = 0x0F; }
        video = Create(memory, s_text80, 0x09, 0, 0, characters);
        IsColored(video, CgaMonitor.Composite).Should().BeFalse();
        IsColored(video, CgaMonitor.Television).Should().BeTrue();

        static bool IsColored(PcjrVideo video, CgaMonitor monitor)
        {
            video.Monitor = monitor;
            byte[] frame = Frame(video);
            return Enumerable.Range(100, 200).Any(x => !CgaTests.IsGray((uint)Pixel(frame, s_graphics, x, 50)));
        }
    }

    // The 16 colors as bars of 40 dots, 0xAABBGGRR, by 40 or 80 columns of blanks.
    private static uint[] Bars(bool isWide, bool isGray, CgaMonitor monitor)
    {
        byte[] memory = new byte[0x20000];
        int columns = isWide ? 80 : 40;
        for (int cell = 0; cell < columns * 25; cell++)
        {
            memory[(cell * 2) + 1] = (byte)((cell % columns * 80 / columns / 5) << 4);
        }

        byte[] table = isWide ? s_text80 : s_text40;
        PcjrVideo video = Create(memory, table, (byte)(0x08 | (isWide ? 1 : 0) | (isGray ? 4 : 0)), 0, 0);
        video.Monitor = monitor;
        video.Write(0x3D4, 10);
        video.Write(0x3D5, 0x20);
        byte[] frame = Frame(video);
        return [.. Enumerable.Range(0, 16).Select(bar =>
        {
            int color = Pixel(frame, table, (bar * 40) + 20, 50);
            return 0xFF000000 | (uint)(((color & 0xFF) << 16) | (color & 0xFF00) | (color >> 16));
        })];
    }
}
