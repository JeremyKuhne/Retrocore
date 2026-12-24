// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Retrocore.Desktop;
using SkiaSharp;
using System.Runtime.InteropServices;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop's Authentic scaling: the shapes of the machines' dots, and pictures scaled with every dot the same
///  size.
/// </summary>
[TestClass]
public sealed class DesktopPictureScalingTests
{
    private const uint Black = 0xFF00_0000;
    private const uint White = 0xFFFF_FFFF;

    /// <summary>
    ///  A 64's dots are three quarters as wide as tall on NTSC and nearly square on PAL, and an Apple II's 280 across
    ///  are six sevenths.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="dots">The dots across the frame.</param>
    /// <param name="height">The frame's lines.</param>
    /// <param name="lines">The scan lines those are.</param>
    /// <param name="dot">A dot's width over its height.</param>
    [TestMethod]
    [DataRow("c64", 384, 235, 235, 0.75)]
    [DataRow("c64", 384, 234, 234, 0.75)]
    [DataRow("c64", 384, 272, 272, 0.9357)]
    [DataRow("c128", 384, 235, 235, 0.75)]
    [DataRow("apple2", 280, 192, 192, 6.0 / 7)]
    [DataRow("apple1", 280, 192, 192, 6.0 / 7)]
    [DataRow("apple3", 280, 384, 192, 6.0 / 7)]
    public void DotsHaveTheirMonitorsShape(string machine, int dots, int height, int lines, double dot)
    {
        PictureShape.Of(machine, other: false, height).Should().BeApproximately(dots * dot / lines, 0.0005);
    }

    /// <summary>
    ///  A picture's lines are whole pixels tall once two fit, and its dots whole pixels across where that is their
    ///  shape: an NTSC 64's are 3 by 4, and an Apple II's 560 are 3 by 7.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="dots">The dots across the frame.</param>
    /// <param name="height">The frame's lines.</param>
    /// <param name="space">The height there is.</param>
    /// <param name="across">The width it takes.</param>
    /// <param name="down">The height it takes.</param>
    [TestMethod]
    [DataRow("c64", 384, 235, 1000, 1152, 940)]
    [DataRow("c64", 384, 235, 777, 864, 705)]
    [DataRow("c64", 384, 235, 400, 490, 400)]
    [DataRow("c64", 384, 235, 1410, 1728, 1410)]
    [DataRow("apple2", 560, 192, 1370, 1680, 1344)]
    [DataRow("apple2", 560, 192, 777, 960, 768)]
    public void LinesAreWholePixels(string machine, int dots, int height, int space, int across, int down)
    {
        double aspect = PictureShape.Of(machine, other: false, height) ?? throw new InvalidOperationException();
        PictureShape.Fit(new Size(3440, space), aspect, dots, height).Should().Be(new PixelSize(across, down));
    }

    /// <summary>
    ///  Frames with two rows to a scan line count each line once.
    /// </summary>
    [TestMethod]
    public void DoubledRowsAreOneLine()
    {
        PictureShape.Lines("bbc", 576).Should().Be(288);
        PictureShape.Lines("atarist", 552).Should().Be(276);
        PictureShape.Lines("atarist", 400).Should().Be(400);
        PictureShape.Lines("apple3", 384).Should().Be(192);
        PictureShape.Lines("apple3", 192).Should().Be(192);
        PictureShape.Lines("c64", 235).Should().Be(235);
    }

    /// <summary>
    ///  The 128's 80 columns, and machines not worked out, have no shape of their own here.
    /// </summary>
    [TestMethod]
    public void OtherPicturesHaveNoShape()
    {
        PictureShape.Of("c128", other: true, 200).Should().BeNull();
        PictureShape.Of("trs80-model1", other: false, 192).Should().BeNull();
    }

    /// <summary>
    ///  A whole number of pixels a dot gives solid dots, and leaves the target's padding alone.
    /// </summary>
    [TestMethod]
    public void WholeStepsAreSolid()
    {
        uint[] source = [0xFF11_2233, 0xFF44_5566, 7, 0xFF77_8899, 0xFFAA_BBCC, 7];
        uint[] target = new uint[4 * 5];
        new PictureScaler().Scale(source, 2, 2, 3, target, 4, 4, 5);
        target.Should().Equal(
            0xFF11_2233, 0xFF11_2233, 0xFF44_5566, 0xFF44_5566, 0,
            0xFF11_2233, 0xFF11_2233, 0xFF44_5566, 0xFF44_5566, 0,
            0xFF77_8899, 0xFF77_8899, 0xFFAA_BBCC, 0xFFAA_BBCC, 0,
            0xFF77_8899, 0xFF77_8899, 0xFFAA_BBCC, 0xFFAA_BBCC, 0);
    }

    /// <summary>
    ///  A pixel two dots share is a mix of their light, half of white's being sRGB 188, each way across and down.
    /// </summary>
    [TestMethod]
    public void SharedPixelsMixLight()
    {
        const uint half = 0xFFBC_BCBC;
        uint[] across = new uint[3];
        new PictureScaler().Scale([Black, White], 2, 1, 2, across, 3, 1, 3);
        across.Should().Equal(Black, half, White);

        uint[] down = new uint[3];
        new PictureScaler().Scale([Black, White], 1, 2, 1, down, 1, 3, 1);
        down.Should().Equal(Black, half, White);
    }

    /// <summary>
    ///  A picture of one color stays that color at any size, larger or smaller, for every value.
    /// </summary>
    [TestMethod]
    public void OneColorStaysItself()
    {
        PictureScaler scaler = new();
        for (uint value = 0; value < 256; value++)
        {
            uint color = Black | value | ((255 - value) << 8) | ((value / 2) << 16);
            uint[] source = [.. Enumerable.Repeat(color, 7 * 5)];
            foreach ((int width, int height) in ((int, int)[])[(11, 13), (3, 2)])
            {
                uint[] target = new uint[width * height];
                scaler.Scale(source, 7, 5, 7, target, width, height, width);
                target.Should().AllBeEquivalentTo(color);
            }
        }
    }

    /// <summary>
    ///  The shader draws what the CPU scales, larger or smaller, to within its half-precision rounding.
    /// </summary>
    /// <param name="width">The scaled picture's width.</param>
    /// <param name="height">The scaled picture's height.</param>
    [TestMethod]
    [DataRow(80, 48)]
    [DataRow(101, 113)]
    [DataRow(53, 97)]
    [DataRow(17, 11)]
    public void TheShaderMatchesTheScaler(int width, int height)
    {
        const int across = 40;
        const int down = 24;
        Random random = new(64);
        uint[] source = [.. Enumerable.Range(0, across * down).Select(_ => Black | (uint)random.Next(0x100_0000))];
        uint[] expected = new uint[width * height];
        new PictureScaler().Scale(source, across, down, across, expected, width, height, width);

        SKImageInfo frame = new(across, down, SKColorType.Rgba8888, SKAlphaType.Opaque);
        using SKImage image = SKImage.FromPixelCopy(frame, MemoryMarshal.AsBytes<uint>(source));
        SKImageInfo info = new(width, height, SKColorType.Rgba8888, SKAlphaType.Opaque);
        using SKSurface surface = SKSurface.Create(info);
        PictureDrawing.Draw(surface.Canvas, image, new PixelSize(width, height), opacity: 1).Should().BeTrue();
        using SKPixmap pixels = surface.PeekPixels();
        ReadOnlySpan<byte> drawn = pixels.GetPixelSpan();
        ReadOnlySpan<byte> scaled = MemoryMarshal.AsBytes<uint>(expected);
        int most = 0;
        for (int at = 0; at < scaled.Length; at++)
        {
            most = Math.Max(most, Math.Abs(drawn[at] - scaled[at]));
        }

        most.Should().BeLessThanOrEqualTo(2);
    }

    /// <summary>
    ///  The scaling is named the same on the command line and in the settings, and an unknown name is none.
    /// </summary>
    [TestMethod]
    public void ScalingsHaveNames()
    {
        DesktopSettings.ReadScaling("sharp").Should().Be(PictureScaling.Sharp);
        DesktopSettings.ReadScaling("fit").Should().Be(PictureScaling.Fit);
        DesktopSettings.ReadScaling("authentic").Should().Be(PictureScaling.Authentic);
        DesktopSettings.ReadScaling("monitor").Should().BeNull();
    }
}
