// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Atari;

namespace Retrocore.Tests;

/// <summary>
///  Tests of the composite video decoder and the Atari's picture through it, against the colors the Altirra Hardware
///  Reference Manual (6.4) and COMPUTE! describe.
/// </summary>
[TestClass]
public class CompositeDecoderTests
{
    private const int Width = 120;
    private const int Middle = Width / 2;

    /// <summary>
    ///  Flat brightness stays as it is, gray, however strong false colors are, at any dot clock.
    /// </summary>
    /// <param name="dotsPerCycle">The dots to a cycle of the subcarrier.</param>
    [TestMethod]
    [DataRow(2.0)]
    [DataRow(4.0)]
    [DataRow(16.0 / 7)]
    public void FlatBrightnessHasNoColor(double dotsPerCycle)
    {
        foreach (uint pixel in Decode(dotsPerCycle, _ => 0.6f)) { pixel.Should().Be(0xFF999999); }
    }

    /// <summary>
    ///  Every other dot lit, at the subcarrier's frequency, is one even color at half the brightness, and the other dots
    ///  lit give the opposite color.
    /// </summary>
    [TestMethod]
    public void AlternateDotsAreOneColor()
    {
        uint[] even = Decode(2, dot => dot % 2 == 0 ? 0.6f : 0);
        uint[] odd = Decode(2, dot => dot % 2 != 0 ? 0.6f : 0);
        for (int dot = Middle - 20; dot < Middle + 20; dot++)
        {
            even[dot].Should().Be(even[Middle]);
            odd[dot].Should().Be(odd[Middle]);
            for (int shift = 0; shift < 24; shift += 8)
            {
                double mean = (Part(even[dot], shift) + Part(odd[dot], shift)) / 2.0;
                mean.Should().BeApproximately(0.3 * 255, 1);
            }
        }

        Part(even[Middle], 0).Should().BeGreaterThan(Part(odd[Middle], 0), "the phase puts the even dots' color toward red");
    }

    /// <summary>
    ///  A lone lit dot stays a sharp line: most of its brightness is in it, and little in the dots beside it.
    /// </summary>
    [TestMethod]
    public void ALoneDotStaysSharp()
    {
        uint[] line = Decode(2, dot => dot == Middle ? 0.6f : 0.2f, gain: 0);
        ((Part(line[Middle], 0) - 51) / 102.0).Should().BeGreaterThan(0.75);
        for (int dot = 0; dot < Width; dot++)
        {
            if (dot != Middle) { Math.Abs((Part(line[dot], 0) - 51) / 102.0).Should().BeLessThan(0.2); }
        }
    }

    /// <summary>
    ///  The false colors of solid patterns are those the documents name for each model: blue on the odd columns of an 800
    ///  and a 130XE, whose even columns are green and red, and green and purple on an 800XL. A CTIA's are swapped.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="chip">The graphics chip.</param>
    /// <param name="column">0 with the even columns lit, or 1 with the odd.</param>
    /// <param name="least">The least hue of the named color, in degrees from red through green.</param>
    /// <param name="most">The most.</param>
    [TestMethod]
    [DataRow(AtariModel.Atari800, AtariGraphicsChip.Gtia, 0, 75, 150, DisplayName = "800: even green")]
    [DataRow(AtariModel.Atari800, AtariGraphicsChip.Gtia, 1, 200, 270, DisplayName = "800: odd blue")]
    [DataRow(AtariModel.Atari800, AtariGraphicsChip.Ctia, 0, 200, 270, DisplayName = "800 with a CTIA: even blue")]
    [DataRow(AtariModel.Atari800XL, AtariGraphicsChip.Gtia, 0, 270, 310, DisplayName = "800XL: even purple")]
    [DataRow(AtariModel.Atari800XL, AtariGraphicsChip.Gtia, 1, 75, 150, DisplayName = "800XL: odd green")]
    [DataRow(AtariModel.Atari130XE, AtariGraphicsChip.Gtia, 0, 0, 30, DisplayName = "130XE: even red")]
    [DataRow(AtariModel.Atari130XE, AtariGraphicsChip.Gtia, 1, 200, 270, DisplayName = "130XE: odd blue")]
    public void ModelsShowTheirFalseColors(AtariModel model, AtariGraphicsChip chip, int column, int least, int most)
    {
        foreach (bool adaptive in (bool[])[false, true])
        {
            uint[] frame = Atari(model, chip, x => (x & 1) == column ? (byte)0x0E : (byte)0x00, adaptive);
            Hue(frame[100 * Gtia.FrameWidth + 180]).Should().BeInRange(least, most);
        }
    }

    /// <summary>
    ///  Flat color has no false color: every color register's value shows just as a plain color screen shows it.
    /// </summary>
    [TestMethod]
    public void RegisterColorsAreKept()
    {
        Gtia gtia = new(AtariGraphicsChip.Gtia, AtariVideoStandard.Ntsc);
        foreach (AtariModel model in (AtariModel[])[AtariModel.Atari800, AtariModel.Atari800XL, AtariModel.Atari130XE])
        {
            // Every row a different color value, the same across.
            byte[] colors = new byte[Gtia.FrameWidth * Gtia.FrameHeight];
            for (int index = 0; index < colors.Length; index++) { colors[index] = (byte)(index / Gtia.FrameWidth); }
            byte[] rgba = Shown(colors);
            new AtariCompositeVideo(model).Show(rgba, adaptive: false);
            uint[] frame = Pixels(rgba);
            for (int pixel = 0; pixel < frame.Length; pixel++)
            {
                uint plain = gtia.Rgba(colors[pixel]);
                for (int shift = 0; shift < 24; shift += 8)
                {
                    if (Math.Abs(Part(frame[pixel], shift) - Part(plain, shift)) > 1)
                    {
                        frame[pixel].Should().Be(plain);
                    }
                }
            }
        }
    }

    /// <summary>
    ///  The adaptive decoding keeps every dot of letters as a plain color screen shows it, including the alternate dots
    ///  of an M, and turns a longer run into one color with clean ends.
    /// </summary>
    [TestMethod]
    public void AdaptiveDecodingKeepsTextSharp()
    {
        const string line = "..##..##...#####...##.##..#.#.#......#.#.#.#.#......";
        Gtia gtia = new(AtariGraphicsChip.Gtia, AtariVideoStandard.Ntsc);
        uint[] frame = Atari(
            AtariModel.Atari800XL,
            AtariGraphicsChip.Gtia,
            x => x < line.Length && line[x] == '#' ? (byte)0x9A : (byte)0x94,
            adaptive: true);

        int run = line.IndexOf("#.#.#.#.#", StringComparison.Ordinal);
        for (int x = 0; x < line.Length; x++)
        {
            if (x >= run && x < run + 9)
            {
                frame[x].Should().Be(frame[run], "the run is one color");
                continue;
            }

            frame[x].Should().Be(gtia.Rgba(line[x] == '#' ? (byte)0x9A : (byte)0x94), $"dot {x} is as on a plain screen");
        }

        frame[run].Should().NotBe(gtia.Rgba(0x9A)).And.NotBe(gtia.Rgba(0x94));
    }

    /// <summary>
    ///  An NTSC Atari starts on the composite monitor, where its high-resolution games have their false colors, and offers
    ///  the plain color one; a PAL one has only that.
    /// </summary>
    [TestMethod]
    public void NtscAtarisOfferIt()
    {
        using AtariDebugTarget target = Launch("ntsc");
        target.Screen.Should().Be(DebugScreens.Composite);
        target.Screens.Should().Equal("composite", "color", "tv", "white", "green", "amber");
        target.Screen = DebugScreens.Color;
        byte[] plain = target.RenderVideo().ToArray();
        target.Screen = DebugScreens.Composite;
        target.RenderVideo().Length.Should().Be(plain.Length);
        target.RenderVideo().SequenceEqual(plain).Should().BeFalse();
        target.Screen = DebugScreens.Color;
        target.RenderVideo().SequenceEqual(plain).Should().BeTrue();

        using AtariDebugTarget asked = Launch("ntsc", DebugScreens.Color);
        asked.Screen.Should().Be(DebugScreens.Color, "the launch's screen option chooses it");

        using AtariDebugTarget pal = Launch("pal");
        pal.Screens.Should().Equal("color", "white", "green", "amber");
        pal.Screen.Should().Be(DebugScreens.Color);
    }

    /// <summary>
    ///  Dots that differ from each other but not from the background are looked at to the line's end and no farther, as
    ///  with the CoCo 3's palette entries 8 and 16 on a border of entry 1.
    /// </summary>
    [TestMethod]
    public void PatternsNearTheBackgroundStayInTheLine()
    {
        const float border = 0.1749f;
        float[] line = [.. Enumerable.Range(0, 64).Select(dot => dot is < 8 or >= 56 ? border : dot % 4 < 2 ? 0.1660f : 0.1765f)];
        CompositeDecoder.FindPattern(line, dot: 8, cycle: 4, out _, out _).Should().BeFalse();

        byte[] rgba = new byte[line.Length * 4];
        CompositeDecoder decoder = new(4 * CompositeDecoder.SubcarrierHertz, phase: 0, gain: 1);
        Action decode = () => decoder.DecodeAdaptive(line, new float[line.Length], new float[line.Length], rgba);
        decode.Should().NotThrow();
    }

    /// <summary>
    ///  A player over a pattern keeps its color, though the brightness alternates the same under it.
    /// </summary>
    [TestMethod]
    public void PatternsKeepAPlayersColor()
    {
        static byte Playfield(int dot) => (byte)(dot % 2 == 0 ? 0x9E : 0x94);
        static byte Player(int dot) => (byte)(dot is >= 100 and < 140 ? (Playfield(dot) & 0x0F) | 0x30 : Playfield(dot));
        uint[] without = Atari(AtariModel.Atari800, AtariGraphicsChip.Gtia, Playfield, adaptive: true);
        uint[] with = Atari(AtariModel.Atari800, AtariGraphicsChip.Gtia, Player, adaptive: true);
        with[..100].Should().Equal(without[..100]);
        with[140..Gtia.FrameWidth].Should().Equal(without[140..Gtia.FrameWidth]);
        with[100..140].Distinct().Should().ContainSingle().Which.Should().NotBe(without[120]);
    }

    private static AtariDebugTarget Launch(string video, string? screen = null) => AtariDebugTarget.Launch(new JsonObject
    {
        ["machine"] = "atari800",
        ["roms"] = "sdk",
        ["video"] = video,
        ["screen"] = screen,
        ["diskDrives"] = 0,
        ["controllers"] = false
    });

    // A line of gray dots through a decoder whose false color for the first dot of each cycle is V, toward red.
    private static uint[] Decode(double dotsPerCycle, Func<int, float> luminance, double gain = 0.5)
    {
        CompositeDecoder decoder = new(dotsPerCycle * CompositeDecoder.SubcarrierHertz, phase: 90, gain);
        float[] y = [.. Enumerable.Range(-decoder.Margin, Width + (2 * decoder.Margin)).Select(luminance)];
        float[] none = new float[y.Length];
        byte[] rgba = new byte[Width * 4];
        decoder.Decode(y, none, none, rgba);
        return Pixels(rgba);
    }

    // A frame of the same line on every row, by its columns' color values.
    private static uint[] Atari(AtariModel model, AtariGraphicsChip chip, Func<int, byte> color, bool adaptive = false)
    {
        byte[] colors = [.. Enumerable.Range(0, Gtia.FrameWidth * Gtia.FrameHeight).Select(index => color(index % Gtia.FrameWidth))];
        byte[] rgba = Shown(colors);
        new AtariCompositeVideo(model, chip).Show(rgba, adaptive);
        return Pixels(rgba);
    }

    // A frame of color values as the chip draws it.
    private static byte[] Shown(byte[] colors)
    {
        uint[] palette = AtariPalette.Create(AtariVideoStandard.Ntsc);
        return [.. colors.SelectMany(color => BitConverter.GetBytes(palette[color]))];
    }

    private static uint[] Pixels(byte[] rgba) =>
        [.. Enumerable.Range(0, rgba.Length / 4).Select(pixel => BitConverter.ToUInt32(rgba, pixel * 4))];

    private static int Part(uint pixel, int shift) => (int)(pixel >> shift) & 0xFF;

    private static double Hue(uint pixel) =>
        System.Drawing.Color.FromArgb(Part(pixel, 0), Part(pixel, 8), Part(pixel, 16)).GetHue();
}
