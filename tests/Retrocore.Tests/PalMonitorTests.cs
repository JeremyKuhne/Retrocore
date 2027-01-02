// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  The picture of a PAL composite monitor and a PAL television, on the 64's signal.
/// </summary>
[TestClass]
public class PalMonitorTests
{
    private const int Width = 64;
    private const int Height = 8;
    private const uint Black = 0xFF000000;
    private const uint White = 0xFFFFFFFF;

    /// <summary>
    ///  The 64's line is a whole number of the subcarrier's cycles and a half, and its frame a whole number, which
    ///  <see cref="PalMonitor"/> counts on.
    /// </summary>
    [TestMethod]
    public void TheLineIsHalfACycleOff()
    {
        double cycles = 63 * 8 * PalMonitor.SubcarrierHertz / (8 * VicII.PalCpuHertz);
        cycles.Should().BeApproximately(283.5, 0.001);
    }

    /// <summary>
    ///  A solid color is as it was.
    /// </summary>
    /// <param name="television">Whether it is a television.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SolidColorsStay(bool television)
    {
        for (int colour = 0; colour < 16; colour++)
        {
            uint color = Colour(colour);
            Shown(television, (_, _) => color).Should().OnlyContain(pixel => Difference(pixel, color) <= 1, $"{color:X8}");
        }
    }

    /// <summary>
    ///  Two colors on alternate lines make one: orange and purple, equally bright, a new solid color, and green and light
    ///  blue one color with the lines' own brightnesses.
    /// </summary>
    /// <param name="television">Whether it is a television.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AlternateLinesBlend(bool television)
    {
        uint[] equal = Shown(television, static (_, y) => Colour(y % 2 == 0 ? 8 : 4));
        uint mixed = equal[Pixel(20, 4)];
        Difference(mixed, equal[Pixel(20, 5)]).Should().BeLessThanOrEqualTo(3);
        Difference(mixed, Colour(8)).Should().BeGreaterThan(20);
        Difference(mixed, Colour(4)).Should().BeGreaterThan(20);

        uint[] uneven = Shown(television, static (_, y) => Colour(y % 2 == 0 ? 5 : 14));
        (float evenY, float evenU, float evenV) = CompositeDecoder.Components(uneven[Pixel(20, 4)]);
        (float oddY, float oddU, float oddV) = CompositeDecoder.Components(uneven[Pixel(20, 5)]);
        evenU.Should().BeApproximately(oddU, 0.01f);
        evenV.Should().BeApproximately(oddV, 0.01f);
        evenY.Should().BeApproximately(CompositeDecoder.Components(Colour(5)).Y, 0.01f);
        oddY.Should().BeApproximately(CompositeDecoder.Components(Colour(14)).Y, 0.01f);
    }

    /// <summary>
    ///  The monitor leaves black and white detail as it is. The television makes color of it: red and green, as the false U
    ///  of one line is the opposite of the next's.
    /// </summary>
    [TestMethod]
    public void OnlyTheTelevisionShowsFalseColor()
    {
        static uint Stripes(int x, int y) => x % 2 == 0 ? White : Black;
        uint[] monitor = Shown(television: false, Stripes);
        for (int index = 0; index < monitor.Length; index++) { monitor[index].Should().Be(Stripes(index % Width, 0)); }

        uint[] television = Shown(television: true, Stripes);
        float red = 0;
        float green = 0;
        for (int x = 8; x < Width - 8; x++)
        {
            uint pixel = television[Pixel(x, 4)];
            pixel.Should().Be(television[Pixel(x, 5)], "it stands still from line to line");
            int warmth = (int)(pixel & 0xFF) - (int)((pixel >> 8) & 0xFF);
            red = Math.Max(red, warmth);
            green = Math.Max(green, -warmth);
        }

        red.Should().BeGreaterThan(40);
        green.Should().BeGreaterThan(40);
    }

    private static uint[] Shown(bool television, Func<int, int, uint> dot)
    {
        uint[] frame = [.. Enumerable.Range(0, Width * Height).Select(index => dot(index % Width, index / Width))];
        new PalMonitor(8 * VicII.PalCpuHertz, television).Show(MemoryMarshal.AsBytes<uint>(frame), Width);
        return frame;
    }

    private static int Pixel(int x, int y) => (y * Width) + x;

    private static uint Colour(int colour)
    {
        uint rgb = VicII.Rgb(colour);
        return 0xFF000000 | ((rgb & 0xFF) << 16) | (rgb & 0xFF00) | (rgb >> 16);
    }

    private static int Difference(uint first, uint second) =>
        Enumerable.Range(0, 3).Max(part => Math.Abs((int)((first >> (8 * part)) & 0xFF) - (int)((second >> (8 * part)) & 0xFF)));
}
