// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  What annunciator 3 does to the picture: the modes of a IIe's RGB card, and the 40-column graphics modes without the
///  half-dot delay.
/// </summary>
[TestClass]
public sealed class Apple2RgbCardTests
{
    private const Apple2Switches Modes = Apple2Switches.RgbMode1 | Apple2Switches.RgbMode2;

    /// <summary>
    ///  The accesses that Video-7's own driver makes for each mode pick it: an access is the low byte of its address.
    /// </summary>
    /// <param name="mode">The mode's bits.</param>
    /// <param name="accesses">The accesses.</param>
    [TestMethod]
    [DataRow(Modes, 0x0C, 0x5E, 0x5F, 0x5E, 0x5F, 0x0D, 0x5E)]
    [DataRow(Apple2Switches.None, 0x0D, 0x5E, 0x5F, 0x5E, 0x5F, 0x5E)]
    [DataRow(Apple2Switches.RgbMode2, 0x0C, 0x5E, 0x5F, 0x0D, 0x5E, 0x5F, 0x5E)]
    [DataRow(Apple2Switches.RgbMode1, 0x0D, 0x5E, 0x5F, 0x0C, 0x5E, 0x5F, 0x0D, 0x5E)]
    public void TheDriversAccessesPickTheMode(Apple2Switches mode, params int[] accesses)
    {
        foreach (Apple2Switches start in (ReadOnlySpan<Apple2Switches>)[Apple2Switches.None, Modes])
        {
            Apple2Bus bus = Bus();
            if (start != Apple2Switches.None) { Access(bus, 0x0C, 0x5E, 0x5F, 0x5E, 0x5F); }
            (bus.Switches & Modes).Should().Be(start);
            Access(bus, accesses);
            (bus.Switches & Modes).Should().Be(mode);

            // A reset goes back to the first mode, and the annunciator turned on when it is on does nothing.
            bus.ResetSwitches();
            Access(bus, 0x0C, 0x5F);
            (bus.Switches & Modes).Should().Be(Apple2Switches.None);
        }
    }

    /// <summary>
    ///  140 dots in color, 560 in black and white, and bit 7 of each byte picking between them.
    /// </summary>
    [TestMethod]
    public void DoubleHiresInColorAndBlackAndWhite()
    {
        Apple2Bus bus = Graphics(0x57, 0x0D, 0x5E);

        // Magenta's pattern all along, but for bit 7, which is set in the auxiliary bytes.
        for (int column = 0; column < 40; column += 2)
        {
            bus.SetRam(auxiliary: true, (ushort)(0x2000 + column), value: 0x88);
            bus.SetRam(auxiliary: false, (ushort)(0x2000 + column), value: 0x11);
            bus.SetRam(auxiliary: true, (ushort)(0x2001 + column), value: 0xA2);
            bus.SetRam(auxiliary: false, (ushort)(0x2001 + column), value: 0x44);
        }

        uint[] color = Line(bus);
        color.Should().OnlyContain(pixel => pixel == Magenta);

        Access(bus, 0x0C, 0x5E, 0x5F, 0x5E, 0x5F, 0x0D, 0x5E);
        uint[] mono = Line(bus);
        mono.Should().Equal(Enumerable.Range(0, 560).Select(dot => (dot & 3) == 3 ? White : Black));

        Access(bus, 0x0C, 0x5E, 0x5F, 0x0D, 0x5E, 0x5F, 0x5E);
        Line(bus).Should().Equal(Enumerable.Range(0, 560).Select(dot => dot / 7 % 2 == 0 ? Magenta : mono[dot]));

        // Only the card does this: the composite output goes on as it was.
        bus.Video.Monitor = Apple2Monitor.Color;
        Line(bus).Should().Equal(color);
    }

    /// <summary>
    ///  160 dots a line, two in each byte with the low four bits' first, the auxiliary memory's byte before the main's.
    ///  A IIc's adapter doesn't have them.
    /// </summary>
    [TestMethod]
    public void OneHundredSixtyColoredDots()
    {
        Apple2Bus bus = Graphics(0x57, 0x0D, 0x5E, 0x5F, 0x0C, 0x5E, 0x5F, 0x0D, 0x5E);
        bus.SetRam(auxiliary: true, 0x2000, value: 0xF1);
        bus.SetRam(auxiliary: false, 0x2000, value: 0x1F);
        uint[] line = Line(bus);
        line[..4].Should().OnlyContain(pixel => pixel == Magenta);
        line[4..11].Should().OnlyContain(pixel => pixel == White);
        line[11..14].Should().OnlyContain(pixel => pixel == Magenta);
        line[14..].Should().OnlyContain(pixel => pixel == Black);
    }

    /// <summary>
    ///  With 80 columns off and annunciator 3 off, text and hi-res have two colors a byte, from the auxiliary memory.
    /// </summary>
    [TestMethod]
    public void TwoColorsAByte()
    {
        byte[] characters = new byte[4096];
        characters[0x81 * 8] = 0b1111_1110;
        Apple2Bus bus = Graphics(characters, 0x51, 0x5E);
        bus.SetRam(auxiliary: false, 0x400, value: 0x81);
        bus.SetRam(auxiliary: true, 0x400, value: 0x1F);
        uint[] text = Line(bus);
        text[..2].Should().OnlyContain(pixel => pixel == Magenta);
        text[2..14].Should().OnlyContain(pixel => pixel == White);

        Access(bus, 0x50, 0x57);
        bus.SetRam(auxiliary: false, 0x2000, value: 0x81);
        bus.SetRam(auxiliary: true, 0x2000, value: 0xF1);
        uint[] hires = Line(bus);
        hires[..2].Should().OnlyContain(pixel => pixel == White);
        hires[2..14].Should().OnlyContain(pixel => pixel == Magenta);

        // Lo-res stays itself on the card.
        Access(bus, 0x56);
        bus.SetRam(auxiliary: false, 0x400, value: 0x01);
        Line(bus)[..14].Should().OnlyContain(pixel => pixel == Magenta);
    }

    /// <summary>
    ///  On the machine's own video, 40-column hi-res loses its half-dot delay with annunciator 3 off: orange is green and
    ///  blue is violet, a dot to the left.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow(Apple2Monitor.Color)]
    [DataRow(Apple2Monitor.Composite)]
    [DataRow(Apple2Monitor.Television)]
    [DataRow(Apple2Monitor.White)]
    public void HiresLosesItsDelay(Apple2Monitor monitor)
    {
        Apple2Bus bus = Graphics(0x57);
        bus.Video.Monitor = monitor;
        Fill(bus, 0x55, 0x2A);
        uint[] violet = Line(bus);
        Fill(bus, 0xD5, 0xAA);
        uint[] blue = Line(bus);
        blue.Should().NotEqual(violet);
        Access(bus, 0x5E);
        Line(bus).Should().Equal(violet);
        Access(bus, 0x5F);
        Line(bus).Should().Equal(blue);

        static void Fill(Apple2Bus bus, byte even, byte odd)
        {
            for (int column = 0; column < 40; column++)
            {
                bus.SetRam(auxiliary: false, (ushort)(0x2000 + column), (column & 1) == 0 ? even : odd);
            }
        }
    }

    /// <summary>
    ///  Lo-res with annunciator 3 off is its patterns at half the speed: color 5 is hi-res's violet in an even column and
    ///  its green in an odd one, 10 the other way around, and 15 is white (Sather's <i>Understanding the Apple IIe</i>).
    /// </summary>
    [TestMethod]
    public void LoresPatternsComeOutAtHiresSpeed()
    {
        Apple2Bus bus = Graphics(0x56, 0x5E);
        bus.Video.Monitor = Apple2Monitor.White;
        (int Color, int Even, int Odd)[] colors = [(0, 0, 0), (5, 0x55, 0x55), (10, 0x2A, 0x2A), (15, 0x7F, 0x7F), (1, 0x11, 0x44)];
        foreach ((int color, int even, int odd) in colors)
        {
            for (int column = 0; column < 40; column++)
            {
                bus.SetRam(auxiliary: false, (ushort)(0x400 + column), (byte)color);
            }

            uint[] line = Line(bus);
            for (int dot = 0; dot < 560; dot++)
            {
                int bits = (dot / 14 & 1) == 0 ? even : odd;
                ((line[dot] & 0xFFFFFF) != 0).Should().Be(((bits >> (dot % 14 / 2)) & 1) != 0, $"color {color}, dot {dot}");
            }
        }
    }

    private const uint Black = 0xFF000000;
    private const uint White = 0xFFFFFFFF;
    private const uint Magenta = 0xFF3300DD;

    private static Apple2Bus Bus() => new(new Apple2Roms(new byte[16384], new byte[4096]));

    private static Apple2Bus Graphics(params int[] accesses) => Graphics(new byte[4096], accesses);

    private static Apple2Bus Graphics(byte[] characters, params int[] accesses)
    {
        Apple2Bus bus = new(new Apple2Roms(new byte[16384], characters));
        bus.Video.Monitor = Apple2Monitor.ColorRgb;
        Access(bus, 0x50);
        Access(bus, accesses);
        return bus;
    }

    private static void Access(Apple2Bus bus, params int[] accesses)
    {
        foreach (int access in accesses) { bus.Write((ushort)(0xC000 + access), value: 0); }
    }

    private static uint[] Line(Apple2Bus bus) =>
        MemoryMarshal.Cast<byte, uint>(bus.Video.RenderBitmap())[..560].ToArray();
}
