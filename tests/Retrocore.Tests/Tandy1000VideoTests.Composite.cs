// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;

namespace Retrocore.Tests;

// The composite output on a color monitor, from the resistors in the schematics of both models.
public partial class Tandy1000VideoTests
{
    /// <summary>
    ///  The 16 colors have the brightness that their resistors give them, and their hues are yellow's less the CGA's
    ///  delays.
    /// </summary>
    /// <param name="isSx">Whether it is the 1000 SX.</param>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow(false, CgaMonitor.Composite)]
    [DataRow(false, CgaMonitor.Television)]
    [DataRow(true, CgaMonitor.Composite)]
    [DataRow(true, CgaMonitor.Television)]
    public void EachColorHasItsBrightnessAndHue(bool isSx, CgaMonitor monitor)
    {
        (float Y, double Hue)[] colors = [.. Bars(isGray: false, monitor, isSx).Select(CgaTests.Hue)];

        // What each input lets through, in thousandths of a siemens. The means of the six waves are half of the signal's.
        // A hue that is more than a screen can show moves its brightness a little.
        double signal = isSx ? 1 / 1.2 : 1 / 0.75;
        double all = signal + (1 / 3.3) + (1 / 1.1) + (1 / 2.2) + (1 / 0.75);
        for (int color = 0; color < 8; color++)
        {
            double expected = color switch { 0 => 0, 7 => signal, _ => signal / 2 };
            expected += ((color & 1) / 3.3) + (((color >> 1) & 1) / 1.1) + ((color >> 2) / 2.2);

            colors[color].Y.Should().BeApproximately((float)(expected / all), 0.04f, $"of color {color}");
            colors[color + 8].Y.Should().BeApproximately(
                (float)((expected + (1 / 0.75)) / all), 0.09f, $"of color {color + 8}");
        }

        foreach ((int color, double delay) in new[] { (4, 90.0), (5, 135.0), (1, 180.0), (3, 270.0), (2, 315.0) })
        {
            double difference = colors[6].Hue - delay - colors[color].Hue;
            Math.Abs(Math.IEEERemainder(difference, 360)).Should().BeLessThan(25, $"of color {color}");
        }
    }

    /// <summary>
    ///  In black and white, each color is a gray of its own on both monitors.
    /// </summary>
    [TestMethod]
    public void BlackAndWhiteHasSixteenGrays()
    {
        uint[] colors = Bars(isGray: true, CgaMonitor.Television);
        colors.Should().OnlyContain(color => CgaTests.IsGray(color)).And.OnlyHaveUniqueItems();
        Bars(isGray: true, CgaMonitor.Composite).Should().Equal(colors);
        Bars(isGray: true, CgaMonitor.Rgb)[1].Should().Be(0xFFAA0000, "an RGB display has its colors in text");
    }

    /// <summary>
    ///  A pattern of 640 dots is a color on a composite monitor and a television, and letters are only on a television.
    /// </summary>
    [TestMethod]
    public void DotsAreColorsAndLettersOnATelevision()
    {
        Tandy1000Video video = Create(s_graphics40, 0x1A, 0x00);
        video.Write(0x3D9, 0x0F);
        video.Memory.AsSpan().Fill(0x11);
        IsColored(video, CgaMonitor.Rgb).Should().BeFalse();
        IsColored(video, CgaMonitor.Composite).Should().BeTrue();
        IsColored(video, CgaMonitor.Television).Should().BeTrue();

        byte[] characters = new byte[Tandy1000Video.CharacterSize];
        characters.AsSpan().Fill(0b1100_1100);
        video = Create(s_text80, 0x09, 0x00, characters);
        video.Memory.AsSpan().Fill(0x0F);
        IsColored(video, CgaMonitor.Composite).Should().BeFalse();
        IsColored(video, CgaMonitor.Television).Should().BeTrue();

        static bool IsColored(Tandy1000Video video, CgaMonitor monitor)
        {
            video.Monitor = monitor;
            return Row(Frame(video), 50, 100, 200).Any(color => !CgaTests.IsGray((uint)color));
        }
    }

    // The 16 colors as bars of 40 dots, 0xAABBGGRR.
    private static uint[] Bars(bool isGray, CgaMonitor monitor, bool isSx = false)
    {
        Tandy1000Video video = Create(s_text80, (byte)(isGray ? 0x0D : 0x09), 0x00, isSx: isSx);
        SetRegister(video, 10, 0x20);
        for (int cell = 0; cell < 80 * 25; cell++) { video.Memory[(cell * 2) + 1] = (byte)((cell % 80 / 5) << 4); }
        video.Monitor = monitor;
        byte[] frame = Frame(video);
        return [.. Enumerable.Range(0, 16).Select(bar =>
        {
            int color = Pixel(frame, (bar * 40) + 20, 50);
            return 0xFF000000 | (uint)(((color & 0xFF) << 16) | (color & 0xFF00) | (color >> 16));
        })];
    }
}
