// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Retrocore.Desktop;
using Retrocore.Hosting.Catalog;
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
    ///  The dots of machines with a television's time have their clock's shape: a 64's are three quarters as wide as tall on
    ///  NTSC and nearly square on PAL, and an Apple II's 280 across are six sevenths.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="other">Whether the picture is its second display's.</param>
    /// <param name="dots">The dots across the frame.</param>
    /// <param name="height">The frame's rows.</param>
    /// <param name="lines">The scan lines those are.</param>
    /// <param name="fiftyHertz">Whether it draws 50 a second.</param>
    /// <param name="dot">A dot's width over its height.</param>
    [TestMethod]
    [DataRow("c64", false, 384, 235, 235, false, 0.75)]
    [DataRow("c64", false, 384, 234, 234, false, 0.75)]
    [DataRow("c64", false, 384, 272, 272, true, 0.9357)]
    [DataRow("c128", false, 384, 235, 235, false, 0.75)]
    [DataRow("c128", true, 640, 200, 200, false, 0.3835)]
    [DataRow("c128", true, 640, 200, 200, true, 0.4609)]
    [DataRow("c128", true, 640, 400, 200, false, 0.3835)]
    [DataRow("vic20", false, 200, 248, 248, false, 1.5)]
    [DataRow("vic20", false, 224, 296, 296, true, 1.6634)]
    [DataRow("apple2", false, 280, 192, 192, false, 6.0 / 7)]
    [DataRow("apple2", false, 720, 216, 216, false, 0.3521)]
    [DataRow("apple1", false, 280, 192, 192, false, 6.0 / 7)]
    [DataRow("apple3", false, 280, 384, 192, false, 6.0 / 7)]
    [DataRow("apple2gs", false, 704, 240, 240, false, 3.0 / 7)]
    [DataRow("coco", false, 320, 240, 240, false, 6.0 / 7)]
    [DataRow("coco", false, 704, 249, 249, false, 3.0 / 7)]
    [DataRow("dragon", false, 320, 240, 240, true, 1.0374)]
    [DataRow("atari800", false, 376, 240, 240, false, 6.0 / 7)]
    [DataRow("atari800", false, 376, 240, 240, true, 1.0396)]
    [DataRow("ti99-4a", false, 280, 216, 216, false, 8.0 / 7)]
    [DataRow("msx", false, 280, 216, 216, true, 1.3736)]
    [DataRow("msx", false, 568, 486, 243, false, 4.0 / 7)]
    [DataRow("spectrum", false, 352, 296, 296, true, 1.0536)]
    [DataRow("zx81", false, 320, 288, 288, true, 1.1346)]
    [DataRow("jupiterace", false, 320, 288, 288, true, 1.1346)]
    [DataRow("zx81", false, 320, 240, 240, false, 0.9441)]
    [DataRow("cpc", false, 768, 544, 272, true, 0.4609)]
    [DataRow("bbc", false, 704, 576, 288, true, 0.4609)]
    [DataRow("imsai", false, 560, 240, 240, false, 0.5017)]
    [DataRow("sol", false, 576, 208, 208, false, 3.0 / 7)]
    [DataRow("ibmpc", false, 704, 480, 240, false, 3.0 / 7)]
    [DataRow("tandy1000", false, 704, 480, 240, false, 3.0 / 7)]
    public void DotsHaveTheirClocksShape(string machine, bool other, int dots, int height, int lines, bool fiftyHertz, double dot)
    {
        PictureShape.Of(machine, other, new PixelSize(dots, height), lines, fiftyHertz)
            .Should().BeApproximately(dots * dot / lines, 0.0005);
    }

    /// <summary>
    ///  The pictures on monitors of their own have the size the monitors' documents give, or that pictures of them show.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="dots">The dots across the frame.</param>
    /// <param name="height">The frame's rows.</param>
    /// <param name="lines">The scan lines those are.</param>
    /// <param name="shape">The picture's width over its height.</param>
    [TestMethod]
    [DataRow("pet", 320, 200, 200, 1.47)]
    [DataRow("trs80-model1", 384, 192, 192, 1.22)]
    [DataRow("trs80-model3", 512, 192, 192, 1.3333)]
    [DataRow("trs80-model3", 640, 240, 240, 1.3333)]
    [DataRow("trs80-model2", 640, 288, 288, 1.1111)]
    [DataRow("kaypro2", 560, 240, 240, 1.4359)]
    [DataRow("altair", 640, 240, 240, 1.4310)]
    [DataRow("imsai", 640, 240, 240, 1.4310)]
    [DataRow("atarist", 832, 552, 276, 1.3188)]
    [DataRow("atarist", 640, 400, 400, 1.6)]
    [DataRow("lisa", 720, 364, 364, 1.3187)]
    [DataRow("macplus", 512, 342, 342, 1.4971)]
    [DataRow("alto", 606, 808, 808, 0.75)]
    [DataRow("ibmpc", 752, 382, 382, 1.4067)]
    [DataRow("ibmpc", 704, 382, 382, 1.3438)]
    [DataRow("ibmpc", 656, 496, 496, 1.3226)]
    [DataRow("ibmpc", 738, 414, 414, 1.3226)]
    [DataRow("tandy1000", 738, 362, 362, 1.3226)]
    public void PicturesHaveTheirMonitorsShape(string machine, int dots, int height, int lines, double shape)
    {
        PictureShape.Of(machine, other: false, new PixelSize(dots, height), lines, fiftyHertz: false)
            .Should().BeApproximately(shape, 0.0005);
    }

    /// <summary>
    ///  Every machine in the catalog has a shape.
    /// </summary>
    [TestMethod]
    public void EveryMachineHasAShape()
    {
        foreach (CatalogMachine machine in MachineCatalog.Machines)
        {
            string kind = MachineCatalog.Kind(machine.Configuration.First(option => option.Key == "machine").Value);
            PictureShape.Of(kind, other: false, new PixelSize(640, 400), 200, fiftyHertz: false).Should().NotBeNull(machine.Id);
        }

        PictureShape.Of("none", other: false, new PixelSize(640, 400), 200, fiftyHertz: false).Should().BeNull();
    }

    /// <summary>
    ///  The EGA's 350-line picture is shown without the empty rows above and below it, and other frames are whole.
    /// </summary>
    [TestMethod]
    public void AnEgasTallPictureFillsTheFrame()
    {
        PictureShape.Shown("ibmpc", new PixelSize(704, 480), 480).Should().Be((49, 382));
        PictureShape.Shown("ibmpc", new PixelSize(704, 480), 240).Should().Be((0, 480));
        PictureShape.Shown("ibmpc", new PixelSize(752, 382), 382).Should().Be((0, 382));
        PictureShape.Shown("tandy1000", new PixelSize(704, 480), 0).Should().Be((0, 480));
    }

    /// <summary>
    ///  A picture whose lines would blend has whole dots instead when those fit.
    /// </summary>
    /// <param name="width">The width it was fitted to.</param>
    /// <param name="height">The height it was fitted to.</param>
    /// <param name="lines">The frame's lines.</param>
    /// <param name="wholeWidth">The width with whole dots.</param>
    /// <param name="wholeHeight">The height with whole dots.</param>
    /// <param name="isWhole">Whether it has whole dots.</param>
    [TestMethod]
    [DataRow(712, 950, 808, 606, 808, true)]
    [DataRow(1256, 950, 496, 656, 496, true)]
    [DataRow(1152, 940, 235, 768, 470, false)]
    [DataRow(490, 400, 235, 768, 470, false)]
    [DataRow(512, 342, 342, 512, 342, false)]
    public void LinesThatWouldBlendGetWholeDots(int width, int height, int lines, int wholeWidth, int wholeHeight, bool isWhole)
    {
        PixelSize fitted = new(width, height);
        PixelSize whole = new(wholeWidth, wholeHeight);
        PictureShape.Unblended(fitted, lines, whole, new Size(Math.Max(width, 1300), height)).Should().Be(isWhole ? whole : fitted);
    }

    /// <summary>
    ///  A picture made wider or narrower is as tall as it was, and gets no wider than the space.
    /// </summary>
    /// <param name="percent">How wide to make it, as a percentage.</param>
    /// <param name="space">The space's width.</param>
    /// <param name="expected">The width a picture 960 wide gets.</param>
    [TestMethod]
    [DataRow(80, 1000, 768)]
    [DataRow(100, 1000, 960)]
    [DataRow(120, 1300, 1152)]
    [DataRow(120, 1000, 1000)]
    public void AWiderPictureStaysAsTallAndInside(int percent, int space, int expected)
    {
        PictureShape.Widened(new PixelSize(960, 600), percent / 100.0, new Size(space, 700)).Should().Be(new PixelSize(expected, 600));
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
        double aspect = PictureShape.Of(machine, other: false, new PixelSize(dots, height), height, fiftyHertz: false) ?? throw new InvalidOperationException();
        PictureShape.Fit(new Size(3440, space), aspect, dots, height).Should().Be(new PixelSize(across, down));
    }

    /// <summary>
    ///  A frame of any size, as a VGA's is, has whole dots: as many pixels across as fit, and down the whole number
    ///  nearest to a 4:3 screen, or where that was rounded up, the one below it when it is less than a third off.
    /// </summary>
    /// <param name="dots">The dots across the frame.</param>
    /// <param name="height">The frame's lines.</param>
    /// <param name="wide">The width there is.</param>
    /// <param name="space">The height there is.</param>
    /// <param name="across">The width it takes.</param>
    /// <param name="down">The height it takes.</param>
    [TestMethod]
    [DataRow(656, 496, 1400, 1000, 1312, 992)]
    [DataRow(656, 496, 1400, 900, 656, 496)]
    [DataRow(738, 414, 1480, 1300, 1476, 1242)]
    [DataRow(738, 414, 1480, 900, 1476, 828)]
    [DataRow(738, 414, 700, 400, 738, 414)]
    [DataRow(738, 414, 2300, 1300, 1476, 1242)]
    [DataRow(738, 362, 1200, 800, 738, 724)]
    public void WholeDotsOfAnyFrame(int dots, int height, int wide, int space, int across, int down)
    {
        PictureShape.WholeDots(new Size(wide, space), new PixelSize(dots, height)).Should().Be(new PixelSize(across, down));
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
        PictureShape.Lines("msx", 588).Should().Be(294);
        PictureShape.Lines("msx", 486).Should().Be(243);
        PictureShape.Lines("msx", 216).Should().Be(216);
        PictureShape.Lines("cpc", 544).Should().Be(272);
        PictureShape.Lines("spectrum", 296).Should().Be(296);
        PictureShape.Lines("c64", 235).Should().Be(235);
        PictureShape.Lines("c128", 200).Should().Be(200);
        PictureShape.Lines("c128", 272).Should().Be(272);
        PictureShape.Lines("c128", 400).Should().Be(200);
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
    [DataRow(30, 37)]
    [DataRow(10, 6)]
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
    ///  Scan lines darken the picture between lines, alike on every line, and spread nothing: each line's light, dark or
    ///  lit, adds up to what it is without them, but for bright colors, which lose a little.
    /// </summary>
    /// <param name="pixelsPerLine">The pixels to a line.</param>
    /// <param name="width">The picture's width, of 64 dots.</param>
    /// <param name="rowsPerLine">The frame's rows to a line.</param>
    /// <param name="hard">Whether each pixel shows one dot.</param>
    [TestMethod]
    [DataRow(2, 128, 1, true)]
    [DataRow(3, 144, 1, false)]
    [DataRow(5, 240, 1, false)]
    [DataRow(5, 200, 1, true)]
    [DataRow(4, 50, 1, false)]
    [DataRow(4, 192, 2, false)]
    public void ScanLinesKeepEachLinesLight(int pixelsPerLine, int width, int rowsPerLine, bool hard)
    {
        const int dots = 64;
        const int lines = 48;
        int rows = lines * rowsPerLine;

        // Letters' worth of lit and dark dots, the same on every eighth line.
        uint[] source = new uint[dots * rows];
        for (int at = 0; at < source.Length; at++)
        {
            int line = at / dots / rowsPerLine % 8;
            source[at] = Black | (((0xB4_5A_2D_96 >> ((at + (line * 5)) % 32)) & 1) == 0 ? 0x30_2010u : 0xA0_C8F0u);
        }

        SKImageInfo frame = new(dots, rows, SKColorType.Rgba8888, SKAlphaType.Opaque);
        using SKImage image = SKImage.FromPixelCopy(frame, MemoryMarshal.AsBytes<uint>(source));
        PixelSize size = new(width, lines * pixelsPerLine);
        SKImageInfo info = new(size.Width, size.Height, SKColorType.Rgba8888, SKAlphaType.Opaque);
        using SKSurface plain = SKSurface.Create(info);
        using SKSurface scanned = SKSurface.Create(info);
        PictureDrawing.Draw(plain.Canvas, image, size, opacity: 1, lines: 0, hard).Should().BeTrue();
        PictureDrawing.Draw(scanned.Canvas, image, size, opacity: 1, lines, hard).Should().BeTrue();
        using SKPixmap without = plain.PeekPixels();
        using SKPixmap with = scanned.PeekPixels();
        for (int x = 0; x < size.Width; x++)
        {
            for (int line = 0; line < lines; line++)
            {
                double sum = 0;
                double brightest = 0;
                double most = 0;
                double least = 1;
                for (int y = line * pixelsPerLine; y < (line + 1) * pixelsPerLine; y++)
                {
                    double before = LightOf(without.GetPixelColor(x, y).Green);
                    double after = LightOf(with.GetPixelColor(x, y).Green);
                    double share = after / before;
                    SKColor color = without.GetPixelColor(x, y);
                    brightest = Math.Max(brightest, LightOf(Math.Max(color.Red, Math.Max(color.Green, color.Blue))));
                    sum += share;
                    most = Math.Max(most, share);
                    least = Math.Min(least, share);
                    if (line >= 8)
                    {
                        int same = with.GetPixelColor(x, y - (8 * pixelsPerLine)).Green;
                        ((int)with.GetPixelColor(x, y).Green).Should().BeInRange(same - 1, same + 1, "every line has the same pattern");
                    }
                }

                double mean = sum / pixelsPerLine;
                mean.Should().BeInRange(brightest < 0.3 ? 0.92 : 0.86, 1.08);
                (least / most).Should().BeLessThan(0.85);
            }
        }
    }

    /// <summary>
    ///  Making up for the dark between lines leaves every gray apart from the next, and white white.
    /// </summary>
    [TestMethod]
    public void ScanLinesKeepGraysApart()
    {
        const int grays = 52;
        const int lines = 4;
        uint[] source = [.. Enumerable.Range(0, grays * lines).Select(at => Black | ((uint)(at % grays * 5) * 0x01_0101u))];
        using SKImage image = SKImage.FromPixelCopy(new SKImageInfo(grays, lines, SKColorType.Rgba8888, SKAlphaType.Opaque), MemoryMarshal.AsBytes<uint>(source));
        using SKSurface surface = SKSurface.Create(new SKImageInfo(grays, lines * 5, SKColorType.Rgba8888, SKAlphaType.Opaque));
        PictureDrawing.Draw(surface.Canvas, image, new PixelSize(grays, lines * 5), opacity: 1, lines, hard: true).Should().BeTrue();
        using SKPixmap pixels = surface.PeekPixels();
        int before = -1;
        for (int x = 0; x < grays; x++)
        {
            int green = Enumerable.Range(5, 5).Max(y => (int)pixels.GetPixelColor(x, y).Green);
            green.Should().BeGreaterThan(before);
            before = green;
        }

        before.Should().BeGreaterThan(250);
    }

    /// <summary>
    ///  Pictures drawn on liquid crystals have no scan lines: the Model 100's, and the STacy's on its own panel.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="model">Its model's name, as the host has it.</param>
    /// <param name="height">The frame's rows.</param>
    /// <param name="beam">Whether a beam draws it.</param>
    [TestMethod]
    [DataRow("trs80-model100", null, 64, false)]
    [DataRow("atarist", "Atari STacy", 400, false)]
    [DataRow("atarist", "Atari STacy", 552, true)]
    [DataRow("atarist", "Atari ST", 400, true)]
    [DataRow("c64", null, 235, true)]
    public void LiquidCrystalsHaveNoBeam(string machine, string? model, int height, bool beam) =>
        PictureShape.HasBeam(machine, model, height).Should().Be(beam);

    /// <summary>
    ///  The shaders take a frame up to four times the picture's size, and lines two pixels apart or more.
    /// </summary>
    [TestMethod]
    public void VerySmallPicturesAreLeftToTheScaler()
    {
        PictureDrawing.Takes(new PixelSize(640, 400), new PixelSize(160, 100), hard: false).Should().BeTrue();
        PictureDrawing.Takes(new PixelSize(640, 400), new PixelSize(160, 99), hard: false).Should().BeFalse();
        PictureDrawing.Takes(new PixelSize(640, 400), new PixelSize(320, 200), hard: true).Should().BeTrue();
        PictureDrawing.Takes(new PixelSize(640, 400), new PixelSize(319, 200), hard: true).Should().BeFalse();
        PictureDrawing.ShowsLines(200, new PixelSize(640, 400)).Should().BeTrue();
        PictureDrawing.ShowsLines(200, new PixelSize(640, 399)).Should().BeFalse();
        PictureDrawing.ShowsLines(0, new PixelSize(640, 400)).Should().BeFalse();
    }

    /// <summary>
    ///  A mask's triads are whole pixels, as many to the glass as its monitor has, and it is left out where a triad has
    ///  no room.
    /// </summary>
    /// <param name="width">The space's width.</param>
    /// <param name="height">The space's height.</param>
    /// <param name="triads">The monitor's triads.</param>
    /// <param name="pitch">The pixels to a triad, or 0 for no mask.</param>
    /// <param name="row">The pixels a row of a shadow mask's dots is tall.</param>
    [TestMethod]
    [DataRow(890, 2000, 600, 0, 0)]
    [DataRow(1920, 660, 600, 0, 0)]
    [DataRow(910, 2000, 600, 2, 2)]
    [DataRow(1920, 1080, 600, 2, 2)]
    [DataRow(2560, 1440, 600, 3, 3)]
    [DataRow(3840, 2160, 600, 5, 4)]
    [DataRow(1920, 1080, 757, 2, 2)]
    [DataRow(2560, 1440, 757, 3, 3)]
    [DataRow(3840, 2160, 757, 4, 3)]
    public void MasksFitTheGlass(int width, int height, int triads, int pitch, int row)
    {
        Size space = new(width, height);
        PictureMaskShape shadow = PictureMaskShape.On(PictureMask.Shadow, triads, space, picture: default);
        PictureMaskShape grille = PictureMaskShape.On(PictureMask.Grille, triads, space, picture: default);
        (shadow.Pitch, shadow.Row).Should().Be((pitch, row));
        (grille.Pitch, grille.Row).Should().Be((pitch, 0));
        PictureMaskShape.On(PictureMask.None, triads, space, picture: default).Should().Be(expected: default(PictureMaskShape));
    }

    /// <summary>
    ///  Each adapter's monitor has one mask in all its modes, and a VGA's has more triads.
    /// </summary>
    [TestMethod]
    public void MonitorsHaveOneMask()
    {
        (int Width, int Height)[] vga = [(738, 414), (756, 414), (656, 414), (672, 414), (656, 362), (656, 496), (704, 414)];
        foreach (string machine in (string[])["ibmpc", "tandy1000"])
        {
            vga.Select(frame => PictureMaskShape.Across(machine, new PixelSize(frame.Width, frame.Height))).Should().AllBeEquivalentTo(757);
        }

        PictureMaskShape.Across("ibmpc", new PixelSize(704, 480)).Should().Be(600);
        PictureMaskShape.Across("ibmpc", new PixelSize(704, 382)).Should().Be(600);
        PictureMaskShape.Across("c128", new PixelSize(384, 235)).Should().Be(600);
        PictureMaskShape.Across("c128", new PixelSize(640, 200)).Should().Be(600);
    }

    /// <summary>
    ///  A mask stays where it is on the screen when the picture's place, size and dots change, also outside the glass.
    /// </summary>
    /// <param name="mask">The mask.</param>
    [TestMethod]
    [DataRow(nameof(PictureMask.Grille))]
    [DataRow(nameof(PictureMask.Shadow))]
    public void MasksStayWhereTheyAre(string mask)
    {
        Size space = new(400, 60);
        SKImageInfo info = new(400, 60, SKColorType.Rgba8888, SKAlphaType.Opaque);
        using SKSurface whole = SKSurface.Create(info);
        Show(whole, dots: 40, new PixelRect(0, 0, 400, 60));
        using SKPixmap expected = whole.PeekPixels();
        (int Dots, PixelRect Place)[] pictures = [(23, new(7, 5, 301, 50)), (80, new(161, 11, 97, 33)), (330, new(202, 2, 180, 58))];
        foreach ((int dots, PixelRect place) in pictures)
        {
            using SKSurface other = SKSurface.Create(info);
            Show(other, dots, place);
            using SKPixmap pixels = other.PeekPixels();
            for (int y = place.Y; y < place.Bottom; y++)
            {
                for (int x = place.X; x < place.Right; x++)
                {
                    pixels.GetPixelColor(x, y).Should().Be(expected.GetPixelColor(x, y), $"{x}, {y} of {place}");
                }
            }
        }

        void Show(SKSurface surface, int dots, PixelRect place)
        {
            uint[] gray = new uint[dots * 4];
            Array.Fill(gray, 0xFF80_8080);
            using SKImage image = SKImage.FromPixelCopy(new SKImageInfo(dots, 4, SKColorType.Rgba8888, SKAlphaType.Opaque), MemoryMarshal.AsBytes<uint>(gray));

            // 16 triads across a glass 80 pixels wide, which starts 160 along.
            PictureMaskShape shape = PictureMaskShape.On(Enum.Parse<PictureMask>(mask), triads: 16, space, place.Position);
            shape.Pitch.Should().Be(5);
            surface.Canvas.Translate(place.X, place.Y);
            PictureDrawing.Draw(surface.Canvas, image, place.Size, opacity: 1, lines: 0, hard: true, shape).Should().BeTrue();
        }
    }

    /// <summary>
    ///  Over a triad a mask keeps a color's hue, and its brightness but for what a bright one has no room for, and it
    ///  leaves every gray apart from the next.
    /// </summary>
    /// <param name="stripes">Whether the mask is a grille rather than a shadow mask.</param>
    /// <param name="dot">The pixels to a dot, one triad.</param>
    /// <param name="scanned">Whether the picture shows its scan lines too.</param>
    [TestMethod]
    [DataRow(true, 2, false)]
    [DataRow(true, 3, false)]
    [DataRow(true, 4, true)]
    [DataRow(false, 2, false)]
    [DataRow(false, 3, true)]
    [DataRow(false, 4, false)]
    public void MasksKeepColors(bool stripes, int dot, bool scanned)
    {
        // A dot is as wide as a triad: the grays, then colors, over and over.
        const int dots = 600;
        const int lines = 4;
        const int grays = 52;
        uint[] colors = [.. Enumerable.Range(0, grays).Select(gray => Black | ((uint)(gray * 5) * 0x01_0101u)), 0xFF00_00FF, 0xFF20_C060, 0xFFA0_6030, 0xFFE0_F0A0];
        uint[] source = [.. Enumerable.Range(0, dots * lines).Select(at => colors[at % dots % colors.Length])];
        using SKImage image = SKImage.FromPixelCopy(new SKImageInfo(dots, lines, SKColorType.Rgba8888, SKAlphaType.Opaque), MemoryMarshal.AsBytes<uint>(source));
        PixelSize size = new(dots * dot, lines * 12);
        PictureMaskShape mask = PictureMaskShape.On(stripes ? PictureMask.Grille : PictureMask.Shadow, dots, new Size(size.Width, size.Width), picture: default);
        mask.Pitch.Should().Be(dot);
        SKImageInfo info = new(size.Width, size.Height, SKColorType.RgbaF32, SKAlphaType.Opaque);
        using SKSurface plain = SKSurface.Create(info);
        using SKSurface masked = SKSurface.Create(info);
        PictureDrawing.Draw(plain.Canvas, image, size, opacity: 1, scanned ? lines : 0, hard: true).Should().BeTrue();
        PictureDrawing.Draw(masked.Canvas, image, size, opacity: 1, scanned ? lines : 0, hard: true, mask).Should().BeTrue();
        using SKPixmap without = plain.PeekPixels();
        using SKPixmap with = masked.PeekPixels();
        ReadOnlySpan<float> before = MemoryMarshal.Cast<byte, float>(without.GetPixelSpan());
        ReadOnlySpan<float> after = MemoryMarshal.Cast<byte, float>(with.GetPixelSpan());
        for (int y = 0; y < 12; y++)
        {
            double lastGray = -1;
            for (int color = 0; color < colors.Length; color++)
            {
                double[] was = new double[3];
                double[] now = new double[3];
                for (int x = color * dot; x < (color + 1) * dot; x++)
                {
                    for (int channel = 0; channel < 3; channel++)
                    {
                        int at = (((y * size.Width) + x) * 4) + channel;
                        was[channel] += LightOf(before[at]) / dot;
                        now[channel] += LightOf(after[at]) / dot;
                    }
                }

                double brightest = Math.Max(was[0], Math.Max(was[1], was[2]));
                if (color is > 0 and < grays) { now[1].Should().BeGreaterThan(lastGray); }
                lastGray = now[1];
                if (brightest < 0.001) { continue; }
                double kept = now[Array.IndexOf(was, brightest)] / brightest;
                kept.Should().BeInRange(brightest < 0.5 ? 0.98 : 0.86, 1.02);
                for (int channel = 0; channel < 3; channel++)
                {
                    now[channel].Should().BeApproximately(was[channel] * kept, 0.005);
                }
            }
        }
    }

    // sRGB's transfer function (IEC 61966-2-1).
    private static double LightOf(float part) => part <= 0.04045 ? part / 12.92 : Math.Pow((part + 0.055) / 1.055, 2.4);

    // The same of a whole value.
    private static double LightOf(byte value)
    {
        double part = value / 255.0;
        return part <= 0.04045 ? part / 12.92 : Math.Pow((part + 0.055) / 1.055, 2.4);
    }

    /// <summary>
    ///  With hard edges each pixel shows the one dot its middle is on, as Sharp and Fit draw theirs, also where the middle
    ///  is just where two dots meet.
    /// </summary>
    /// <param name="width">The pixels 40 dots are drawn over, half as many or more.</param>
    [TestMethod]
    [DataRow(107)]
    [DataRow(100)]
    [DataRow(60)]
    [DataRow(50)]
    [DataRow(40)]
    [DataRow(33)]
    [DataRow(20)]
    public void HardEdgesMixNothing(int width)
    {
        const int dots = 40;
        uint[] source = [.. Enumerable.Range(0, dots).Select(dot => Black | ((uint)(dot * 101 % 256) << 8))];
        using SKImage image = SKImage.FromPixelCopy(new SKImageInfo(dots, 1, SKColorType.Rgba8888, SKAlphaType.Opaque), MemoryMarshal.AsBytes<uint>(source));
        using SKSurface surface = SKSurface.Create(new SKImageInfo(width, 3, SKColorType.Rgba8888, SKAlphaType.Opaque));
        PictureDrawing.Draw(surface.Canvas, image, new PixelSize(width, 3), opacity: 1, lines: 0, hard: true).Should().BeTrue();
        using SKPixmap pixels = surface.PeekPixels();
        for (int x = 0; x < width; x++)
        {
            byte expected = (byte)(source[((2 * x) + 1) * dots / (2 * width)] >> 8);
            ((int)pixels.GetPixelColor(x, 1).Green).Should().BeInRange(expected - 1, expected + 1);
        }
    }

    /// <summary>
    ///  The scaling and the machines with scan lines are kept, and without a scaling, or with an unknown name, it is Authentic.
    /// </summary>
    [TestMethod]
    public void ThePictureIsKept()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.json");
        try
        {
            DesktopSettings settings = DesktopSettings.Load(path);
            settings.Scaling.Should().Be(PictureScaling.Authentic);
            settings.ScanLines.Should().BeEmpty();
            settings.Masks.Should().BeEmpty();
            settings.Widths.Should().BeEmpty();
            settings.Widths["pet"] = 115;
            settings.Scaling = PictureScaling.Sharp;
            settings.ScanLines.Add("c64");
            settings.Masks["c64"] = PictureMask.Shadow;
            settings.Masks["apple2"] = PictureMask.Grille;
            settings.Save().Should().BeTrue();

            settings = DesktopSettings.Load(path);
            settings.Scaling.Should().Be(PictureScaling.Sharp);
            settings.ScanLines.Should().Equal("c64");
            settings.Widths.Should().Equal(new Dictionary<string, int> { ["pet"] = 115 });
            settings.Masks.Should().Equal(new Dictionary<string, PictureMask>
            {
                ["apple2"] = PictureMask.Grille,
                ["c64"] = PictureMask.Shadow,
            });

            File.WriteAllText(path, """{ "desktop": { "scaling": "monitor", "scanLines": [3, "apple2"], "masks": { "c64": "dots", "bbc": 3, "coco": "grille" }, "pictureWidths": { "pet": 300, "c64": 100, "bbc": "wide", "adam": 5 }, "volume": 40 } }""");
            settings = DesktopSettings.Load(path);
            settings.Scaling.Should().Be(PictureScaling.Authentic);
            settings.ScanLines.Should().Equal("apple2");
            settings.Masks.Should().Equal(new Dictionary<string, PictureMask> { ["coco"] = PictureMask.Grille });
            settings.Widths.Should().Equal(new Dictionary<string, int> { ["pet"] = 120, ["adam"] = 80 });
            settings.Volume.Should().Be(40);
        }
        finally
        {
            File.Delete(path);
            File.Delete(path + ".lock");
        }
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
