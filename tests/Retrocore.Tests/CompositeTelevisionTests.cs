// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C64;
using System.Runtime.InteropServices;

namespace Retrocore.Tests;

/// <summary>
///  The television picture of machines that send their colors themselves and don't make them from patterns of dots.
/// </summary>
[TestClass]
public class CompositeTelevisionTests
{
    private const int Width = 64;
    private const uint Black = 0xFF000000;
    private const uint White = 0xFFFFFFFF;

    // The 6567R8's and the VIC-IIe's lines, the 6567R56A's and the 6560's.
    private static CompositeTelevision Television(int dots, int cycles) => new(dots * VicII.NtscCpuHertz, dots * cycles);

    /// <summary>
    ///  A solid color is as it was, whatever the machine.
    /// </summary>
    /// <param name="dots">The dots to a processor cycle.</param>
    /// <param name="cycles">The processor cycles to a line.</param>
    [TestMethod]
    [DataRow(8, 65)]
    [DataRow(8, 64)]
    [DataRow(4, 65)]
    public void SolidColorsStay(int dots, int cycles)
    {
        CompositeTelevision television = Television(dots, cycles);
        IEnumerable<uint> palette = Enumerable.Range(0, 16).Select(static colour => VicII.Rgb(colour));
        foreach (uint color in palette.Concat<uint>([0xFF0000, 0x00FF00, 0x0000FF, 0xFFFF00]).Select(Rgba))
        {
            uint[] row = Shown(television, _ => color);
            foreach (uint pixel in row) { Difference(pixel, color).Should().BeLessThanOrEqualTo(1, $"{color:X8}"); }
        }
    }

    /// <summary>
    ///  Black and white detail stays gray where the false colors of one frame are the opposite of the next's, and turns
    ///  to color on the 6567R56A, whose lines are a whole number of cycles.
    /// </summary>
    [TestMethod]
    public void OnlyTheEarlyChipShowsFalseColor()
    {
        static uint Lines(int x) => x % 2 == 0 ? White : Black;
        CompositeTelevision late = Television(dots: 8, cycles: 65);
        late.ShowsFalseColor.Should().BeFalse();
        Shown(late, Lines).Should().OnlyContain(pixel => Spread(pixel) <= 1);

        CompositeTelevision vic20 = Television(dots: 4, cycles: 65);
        vic20.ShowsFalseColor.Should().BeFalse();
        Shown(vic20, Lines).Should().Equal(Enumerable.Range(0, Width).Select(Lines), "its dots are too wide to lose brightness");

        CompositeTelevision early = Television(dots: 8, cycles: 64);
        early.ShowsFalseColor.Should().BeTrue();
        Shown(early, Lines).Should().Contain(pixel => Spread(pixel) > 40);
    }

    /// <summary>
    ///  Color runs into its neighbors, and far from an edge is as it was.
    /// </summary>
    [TestMethod]
    public void ColorBleeds()
    {
        uint red = Rgba(VicII.Rgb(2));
        uint gray = Rgba(VicII.Rgb(12));
        uint[] row = Shown(Television(dots: 8, cycles: 65), x => x < Width / 2 ? red : gray);
        Spread(row[(Width / 2) + 1]).Should().BeGreaterThan(10);
        Difference(row[^1], gray).Should().BeLessThanOrEqualTo(1);
        Difference(row[0], red).Should().BeLessThanOrEqualTo(1);
    }

    /// <summary>
    ///  TI's video chips and Yamaha's V9958 draw lines of 228 cycles, so what they draw at the subcarrier's pace is
    ///  colored. Their solid colors stay, and TI's wide dots keep nearly all their contrast.
    /// </summary>
    /// <param name="yamaha">Whether to look at the V9958 rather than the TMS9918A.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void VideoDisplayProcessorsShowFalseColor(bool yamaha)
    {
        CompositeTelevision television = yamaha
            ? new(V9938.ClockHertz / 2, V9938.ClocksPerLine / 2)
            : new(Tms9918.ColecoClockHertz / Tms9918.ClocksPerDot, Tms9918.DotsPerLine);

        television.ShowsFalseColor.Should().BeTrue();
        foreach (uint color in (uint[])[Black, White, 0xFF42C821, 0xFFED5554, 0xFF4D52D4])
        {
            Shown(television, _ => color).Should().OnlyContain(pixel => Difference(pixel, color) <= 1, $"{color:X8}");
        }

        // Three dots are two cycles of TI's and one of Yamaha's.
        Shown(television, x => x % 3 == 0 ? White : Black).Should().Contain(pixel => Spread(pixel) > 40);

        uint[] stripes = Shown(television, x => x % 2 == 0 ? White : Black);
        if (yamaha) { return; }
        for (int x = 8; x < Width - 8; x++)
        {
            int light = Enumerable.Range(0, 3).Sum(part => Part(stripes[x], part)) / 3;
            (x % 2 == 0 ? light : 255 - light).Should().BeGreaterThan(190, $"dot {x} is as it was drawn, nearly");
        }
    }

    /// <summary>
    ///  A row that repeats the one before is shown as that one is, and one that doesn't as it would be alone.
    /// </summary>
    [TestMethod]
    public void RepeatedRowsAreShownAlike()
    {
        CompositeTelevision television = new(V9938.ClockHertz / 2, V9938.ClocksPerLine / 2);
        static uint Dots(int x) => x % 3 == 0 ? White : Black;
        static uint Wide(int x) => x % 8 < 4 ? White : Black;
        Func<int, uint>[] rows = [Dots, Dots, Wide, Dots];
        uint[] frame = [.. rows.SelectMany(row => Enumerable.Range(0, Width).Select(row))];
        television.Show(MemoryMarshal.AsBytes<uint>(frame), Width);
        frame.Should().Equal([.. rows.SelectMany(row => Shown(television, row))]);
    }

    private static uint[] Shown(CompositeTelevision television, Func<int, uint> dot)
    {
        uint[] row = [.. Enumerable.Range(0, Width).Select(dot)];
        television.Show(MemoryMarshal.AsBytes<uint>(row), Width);
        return row;
    }

    private static uint Rgba(uint rgb) => 0xFF000000 | ((rgb & 0xFF) << 16) | (rgb & 0xFF00) | (rgb >> 16);

    private static int Part(uint color, int part) => (int)(color >> (8 * part)) & 0xFF;

    private static int Difference(uint first, uint second) =>
        Enumerable.Range(0, 3).Max(part => Math.Abs(Part(first, part) - Part(second, part)));

    // How far a color is from gray.
    private static int Spread(uint color) =>
        Enumerable.Range(0, 3).Max(part => Part(color, part)) - Enumerable.Range(0, 3).Min(part => Part(color, part));
}
