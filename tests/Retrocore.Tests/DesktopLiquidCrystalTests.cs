// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Retrocore.Desktop;
using Retrocore.Machines.Trs80Model100;
using SkiaSharp;
using System.Runtime.InteropServices;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop's look of the Model 100's liquid crystal: how its dots change, and the gaps between them.
/// </summary>
[TestClass]
public sealed class DesktopLiquidCrystalTests
{
    private const uint Dark = 0xFF28_3028;
    private const uint Clear = 0xFF98_B4A8;

    /// <summary>
    ///  The contrast goes from the data book's 3 to 24, even for dots at rest, and leaves the clear dots and the ground
    ///  alone.
    /// </summary>
    /// <param name="contrast">The setting.</param>
    /// <param name="ratio">How many times as bright a clear dot is as a dark one.</param>
    [TestMethod]
    [DataRow(-5, 3)]
    [DataRow(0, 3)]
    [DataRow(LiquidCrystal.DefaultContrast, 8.485)]
    [DataRow(100, 24)]
    public void ContrastDarkensTheDarkDots(int contrast, double ratio)
    {
        LiquidCrystal crystal = new();
        crystal.Drive(MemoryMarshal.AsBytes<uint>([Dark, Clear]));
        crystal.Step(TimeSpan.Zero);
        crystal.Step(TimeSpan.Zero).Should().BeFalse("the first frame is at rest at once");
        crystal.Contrast = contrast;
        crystal.Contrast.Should().Be(Math.Max(0, contrast));
        crystal.Drive(MemoryMarshal.AsBytes<uint>([Dark, Clear]));
        crystal.Step(TimeSpan.Zero);
        uint[] dots = [.. MemoryMarshal.Cast<byte, uint>(crystal.Pixels)];
        dots[1].Should().Be(Clear, "a clear dot keeps the machine's color");
        (Light(dots[1]) / Light(dots[0])).Should().BeApproximately(ratio, ratio * 0.03);
        (Light(crystal.Ground) / Light(dots[1])).Should().BeApproximately(1 / 0.9, 0.02);
        crystal.Step(TimeSpan.FromSeconds(1)).Should().BeFalse("nothing is left to change");
    }

    /// <summary>
    ///  A dot goes from a tenth to nine tenths of the way in 150 ms, darkening or clearing, however often it is stepped.
    /// </summary>
    /// <param name="steps">The steps the time is passed in.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(9)]
    public void DotsTakeTheirTime(int steps)
    {
        LiquidCrystal crystal = new();
        crystal.Drive(MemoryMarshal.AsBytes<uint>([Dark, Clear]));
        crystal.Step(TimeSpan.Zero);
        double dark = Light(MemoryMarshal.Cast<byte, uint>(crystal.Pixels)[0]);
        double clear = Light(MemoryMarshal.Cast<byte, uint>(crystal.Pixels)[1]);

        crystal.Drive(MemoryMarshal.AsBytes<uint>([Clear, Dark]));
        double tenth = 150 * Math.Log(1 / 0.9) / Math.Log(9);
        Pass(tenth);
        Way(0).Should().BeApproximately(0.1, 0.01);
        Way(1).Should().BeApproximately(0.9, 0.01);
        Pass(150);
        Way(0).Should().BeApproximately(0.9, 0.01);
        Way(1).Should().BeApproximately(0.1, 0.01);

        Pass(2000);
        MemoryMarshal.Cast<byte, uint>(crystal.Pixels)[0].Should().Be(Clear);
        crystal.Step(TimeSpan.FromSeconds(1)).Should().BeFalse();

        void Pass(double milliseconds)
        {
            for (int step = 0; step < steps; step++) { crystal.Step(TimeSpan.FromMilliseconds(milliseconds / steps)); }
        }

        // How far a dot is from dark to clear.
        double Way(int dot) => (Light(MemoryMarshal.Cast<byte, uint>(crystal.Pixels)[dot]) - dark) / (clear - dark);
    }

    /// <summary>
    ///  The STacy's dots darken and clear in 80 ms, blue on white, at the same contrasts.
    /// </summary>
    [TestMethod]
    public void TheStacysDotsAreFasterAndBlue()
    {
        LiquidCrystal crystal = new() { Panel = CrystalPanel.Stacy };
        crystal.Drive(MemoryMarshal.AsBytes<uint>([0xFF00_0000, 0xFFFF_FFFF]));
        crystal.Step(TimeSpan.Zero);
        uint dark = Pixel(0);
        uint clear = Pixel(1);
        (dark >> 16 & 0xFF).Should().BeGreaterThan(dark & 0xFF, "a dark dot is blue");
        (Luminance(clear) / Luminance(dark)).Should().BeApproximately(8.485, 0.3);

        crystal.Drive(MemoryMarshal.AsBytes<uint>([0xFFFF_FFFF, 0xFF00_0000]));
        crystal.Step(TimeSpan.FromMilliseconds(80 * Math.Log(10) / Math.Log(9)));
        ((Light(Pixel(1)) - Light(dark)) / (Light(clear) - Light(dark))).Should().BeApproximately(0.1, 0.01);
        ((Light(Pixel(0)) - Light(dark)) / (Light(clear) - Light(dark))).Should().BeApproximately(0.9, 0.01);

        uint Pixel(int dot) => MemoryMarshal.Cast<byte, uint>(crystal.Pixels)[dot];
        static double Luminance(uint pixel) =>
            (0.2126 * Light(pixel << 8)) + (0.7152 * Light(pixel)) + (0.0722 * Light(pixel >> 8));
    }

    /// <summary>
    ///  Changing the panel or the contrast colors dots at rest again, and a frame like the last changes nothing.
    /// </summary>
    [TestMethod]
    public void DotsAtRestAreLeftAlone()
    {
        LiquidCrystal crystal = new();
        crystal.Drive(MemoryMarshal.AsBytes<uint>([Dark, Clear]));
        crystal.Step(TimeSpan.Zero).Should().BeTrue();
        crystal.Drive(MemoryMarshal.AsBytes<uint>([Dark, Clear]));
        crystal.Step(TimeSpan.FromSeconds(1)).Should().BeFalse();
        crystal.Panel = CrystalPanel.Stacy;
        crystal.Step(TimeSpan.Zero).Should().BeTrue();
        MemoryMarshal.Cast<byte, uint>(crystal.Pixels)[1].Should().Be(0xFFDE_DED8);
    }

    /// <summary>
    ///  The first frame shows at once, as does the next after the panel is forgotten.
    /// </summary>
    [TestMethod]
    public void TheFirstFrameShowsAtOnce()
    {
        LiquidCrystal crystal = new();
        crystal.Step(TimeSpan.FromSeconds(1)).Should().BeFalse("there is no frame");
        crystal.Drive(MemoryMarshal.AsBytes<uint>([Dark]));
        crystal.Step(TimeSpan.Zero);
        uint dark = MemoryMarshal.Cast<byte, uint>(crystal.Pixels)[0];
        crystal.Forget();
        crystal.Drive(MemoryMarshal.AsBytes<uint>([Clear]));
        crystal.Step(TimeSpan.Zero);
        MemoryMarshal.Cast<byte, uint>(crystal.Pixels)[0].Should().Be(Clear).And.NotBe(dark);
    }

    /// <summary>
    ///  The machine's own frame has the colors the panel tells dark and clear by.
    /// </summary>
    [TestMethod]
    public void TheMachinesFrameIsClearOrDark()
    {
        Trs80Model100Machine machine = new(new(), new(new byte[Trs80Model100Roms.RomSize]));
        byte[] frame = new byte[Trs80Model100Lcd.Width * Trs80Model100Lcd.Height * 4];
        machine.Lcd.Render(frame, scanned: true);
        MemoryMarshal.Cast<byte, uint>(frame).ToArray().Should().AllBeEquivalentTo(Clear);
    }

    /// <summary>
    ///  Every pixel is its own dot's, never its neighbor's, and each dot ends in the same gap: 0.07 of the 0.8 mm from
    ///  one to the next, in one pixel until the gap is wider than that.
    /// </summary>
    /// <param name="width">The pixels 40 dots are drawn over.</param>
    /// <param name="gaps">The most pixels of a dot with some gap.</param>
    [TestMethod]
    [DataRow(80, 1)]
    [DataRow(120, 1)]
    [DataRow(320, 1)]
    [DataRow(107, 1)]
    [DataRow(333, 1)]
    [DataRow(560, 2)]
    public void GapsAreAlikeAndSharp(int width, int gaps)
    {
        const int dots = 40;
        const int height = 6;
        uint[] source = [.. Enumerable.Range(0, dots).Select(dot => dot % 3 == 0 ? Dark : Clear)];
        using SKImage image = SKImage.FromPixelCopy(new SKImageInfo(dots, 1, SKColorType.Rgba8888, SKAlphaType.Opaque), MemoryMarshal.AsBytes<uint>(source));
        using SKSurface surface = SKSurface.Create(new SKImageInfo(width, height, SKColorType.Rgba8888, SKAlphaType.Opaque));
        PixelSize size = new(width, height);
        PictureDrawing.ShowsGaps(new PixelSize(dots, 1), size).Should().BeTrue();
        PictureDrawing.DrawPanel(surface.Canvas, image, size, opacity: 1, CrystalPanel.Model100.Gap, new LiquidCrystal().Ground).Should().BeTrue();
        using SKPixmap pixels = surface.PeekPixels();
        double ground = Light(new LiquidCrystal().Ground);
        double gap = 0.07 / 0.8 * width / dots;
        for (int x = 0; x < width; x++)
        {
            int dot = DotAt(x);
            int after = 0;
            while (x + after + 1 < width && DotAt(x + after + 1) == dot) { after++; }
            double bare = Math.Clamp(gap - after, 0, 1);
            double own = Light(source[dot]);
            Light((uint)pixels.GetPixelColor(x, 0).Green << 8).Should().BeApproximately(own + ((ground - own) * bare), 0.006);
            if (after >= gaps) { bare.Should().Be(0); }
        }

        int DotAt(int x) => ((2 * x) + 1) * dots / (2 * width);
    }

    /// <summary>
    ///  Dots need two pixels each way for their gaps to show.
    /// </summary>
    [TestMethod]
    public void SmallPicturesHaveNoGaps()
    {
        PixelSize frame = new(240, 64);
        PictureDrawing.ShowsGaps(frame, new PixelSize(480, 128)).Should().BeTrue();
        PictureDrawing.ShowsGaps(frame, new PixelSize(479, 128)).Should().BeFalse();
        PictureDrawing.ShowsGaps(frame, new PixelSize(480, 127)).Should().BeFalse();
    }

    /// <summary>
    ///  The machines with the look are kept, apart from those with scan lines.
    /// </summary>
    [TestMethod]
    public void TheLookIsKept()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.json");
        try
        {
            DesktopSettings settings = DesktopSettings.Load(path);
            settings.Crystals.Should().BeEmpty();
            settings.CrystalContrast.Should().Be(LiquidCrystal.DefaultContrast);
            settings.Crystals.Add("trs80-model100");
            settings.CrystalContrast = 70;
            settings.Save().Should().BeTrue();
            settings = DesktopSettings.Load(path);
            settings.Crystals.Should().Equal("trs80-model100");
            settings.CrystalContrast.Should().Be(70);
            settings.ScanLines.Should().BeEmpty();
        }
        finally
        {
            File.Delete(path);
            File.Delete(path + ".lock");
        }
    }

    // The light of a pixel's green, by sRGB's transfer function (IEC 61966-2-1).
    private static double Light(uint pixel)
    {
        double part = ((pixel >> 8) & 0xFF) / 255.0;
        return part <= 0.04045 ? part / 12.92 : Math.Pow((part + 0.055) / 1.055, 2.4);
    }
}
