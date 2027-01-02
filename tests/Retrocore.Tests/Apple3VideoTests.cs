// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple3;

namespace Retrocore.Tests;

/// <summary>
///  The Apple III's video modes on made-up memory, so no dump is needed: which bytes each mode and page shows, and
///  how.
/// </summary>
[TestClass]
public class Apple3VideoTests
{
    private const int White = 0xFFFFFF;
    private const int Black = 0x000000;

    // The switches, as $C050-$C057 set them: GR/TEXT, MIX, PG2, HIRES.
    private const byte Gr = 1;
    private const byte Mix = 2;
    private const byte Page2 = 4;
    private const byte Hires = 8;

    /// <summary>
    ///  40-column text draws each dot twice; codes $80-$FF are normal, $00-$7F inverse.
    /// </summary>
    /// <param name="page2">Whether page 2 shows.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FortyColumnTextDoublesDotsAndInvertsLowCodes(bool page2)
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine(page2 ? Page2 : (byte)0);
        machine.Video.CharacterRam[(0x41 * 8) + 0] = 0b0000_0001;   // 'A', row 0: the leftmost dot
        int text = page2 ? 0x800 : 0x400;
        System(bus, text) = 0xC1;
        System(bus, text + 1) = 0x41;

        int[] frame = Render(machine);
        frame[0].Should().Be(White);
        frame[1].Should().Be(White);
        frame[2].Should().Be(Black);
        frame[14].Should().Be(Black, "inverse lights the background, not the dot");
        frame[16].Should().Be(White);
    }

    /// <summary>
    ///  Color text takes its colors from the other page, foreground in the high nibble; page 2 swaps the pages.
    /// </summary>
    /// <param name="page2">Whether page 2 shows.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ColorTextTakesColorsFromTheOtherPage(bool page2)
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine((byte)(Gr | (page2 ? Page2 : 0)));
        machine.Video.CharacterRam[(0x41 * 8) + 0] = 0b0000_0001;
        System(bus, page2 ? 0x800 : 0x400) = 0xC1;
        System(bus, page2 ? 0x400 : 0x800) = 0x9C;               // orange on light green

        int[] frame = Render(machine);
        frame[0].Should().Be(0xFF6600);
        frame[2].Should().Be(0x11DD00);
    }

    /// <summary>
    ///  80-column text alternates the primary page and the secondary, a dot each; page 2 swaps them.
    /// </summary>
    /// <param name="page2">Whether page 2 shows.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void EightyColumnTextAlternatesPages(bool page2)
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine((byte)(Mix | (page2 ? Page2 : 0)));
        machine.Video.CharacterRam[(0x41 * 8) + 0] = 0b0000_0001;
        machine.Video.CharacterRam[(0x42 * 8) + 0] = 0b0000_0010;
        System(bus, page2 ? 0x800 : 0x400) = 0xC1;
        System(bus, page2 ? 0x400 : 0x800) = 0xC2;

        int[] frame = Render(machine);
        frame[0].Should().Be(White);
        frame[1].Should().Be(Black);
        frame[7].Should().Be(Black);
        frame[8].Should().Be(White);
    }

    /// <summary>
    ///  The debugger's current text follows the 80-column page order and does not present hidden RAM as visible.
    /// </summary>
    [TestMethod]
    public void TextSurfaceFollowsPageOrderAndBlanking()
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine(Mix);
        Apple3DebugTarget target = new(machine);
        System(bus, 0x400) = 0xC1;
        System(bus, 0x800) = 0xC2;
        DebugTextSurface initial = TextSurface();
        initial.Columns.Should().Be(80);
        initial.Rows[0].Should().StartWith("AB");
        bus.Write(0xC055, value: 0);
        TextSurface().Rows[0].Should().StartWith("BA");

        bus.Write(0xC057, value: 0);
        TextSurface().Mode.Should().Be("graphics");
        TextSurface().Rows.Should().BeEmpty();
        TextSurface("textMemory").Rows[0].Should().StartWith("B");
        bus.Write(0xC056, value: 0);
        bus.Write(0xFFDF, (byte)(bus.Environment & ~Apple3Bus.VideoEnable));
        bus.Write(0xFFD3, value: 0xFF);
        TextSurface().Mode.Should().Be("blank");
        TextSurface().Rows.Should().BeEmpty();
        TextSurface("textMemory").Rows[0].Should().StartWith("BA");

        DebugTextSurface TextSurface(string surface = "visibleText") =>
            target.ReadTextSurface(surface) ?? throw new AssertFailedException($"No {surface} surface.");
    }

    /// <summary>
    ///  280-dot black and white comes from bank 0, page 1 at $2000 and page 2 at $4000, each dot twice.
    /// </summary>
    /// <param name="page2">Whether page 2 shows.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void HiresIsInBankZero(bool page2)
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine((byte)(Hires | (page2 ? Page2 : 0)));
        bus.Ram[page2 ? 0x2000 : 0x0000] = 0b0000_0011;
        bus.Ram[(page2 ? 0x2000 : 0x0000) + 0x400] = 0b0000_0001;  // line 1

        int[] frame = Render(machine);
        frame[0].Should().Be(White);
        frame[3].Should().Be(White);
        frame[4].Should().Be(Black);
        frame[560].Should().Be(White);
        frame[562].Should().Be(Black);
    }

    /// <summary>
    ///  280 dots with color take a color byte per 7 dots from the next 8K: page 1 at $2000 and $4000, page 2 at $6000
    ///  and $8000.
    /// </summary>
    /// <param name="page2">Whether page 2 shows.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ColorHiresTakesColorsFromTheNextArea(bool page2)
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine((byte)(Hires | Gr | (page2 ? Page2 : 0)));
        bus.Ram[page2 ? 0x4000 : 0x0000] = 0b0000_0001;
        bus.Ram[page2 ? 0x6000 : 0x2000] = 0xD1;                    // yellow on deep red

        int[] frame = Render(machine);
        frame[0].Should().Be(0xFFFF00);
        frame[2].Should().Be(0xDD0033);
    }

    /// <summary>
    ///  560 dots: 7 from the primary byte, then 7 from the secondary; page 1 at $2000 and $4000, page 2 at $6000 and
    ///  $8000.
    /// </summary>
    /// <param name="page2">Whether page 2 shows.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void SuperHiresAlternatesPrimaryAndSecondary(bool page2)
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine((byte)(Hires | Mix | (page2 ? Page2 : 0)));
        bus.Ram[page2 ? 0x4000 : 0x0000] = 0b0000_0001;
        bus.Ram[page2 ? 0x6000 : 0x2000] = 0b0000_0010;

        int[] frame = Render(machine);
        frame[0].Should().Be(White);
        frame[1].Should().Be(Black);
        frame[7].Should().Be(Black);
        frame[8].Should().Be(White);
    }

    /// <summary>
    ///  140 dots in 16 colors: four bytes, primary and secondary alternately, hold seven 4-bit dots, 4 wide each.
    /// </summary>
    [TestMethod]
    public void ColorHiresOf140PacksSevenDotsInFourBytes()
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine(Hires | Mix | Gr);
        bus.Ram[0x0000] = 0x0F | 0x10;          // dot 0 = 15; dot 1's low three bits = 1
        bus.Ram[0x2000] = 0x00 | (0x01 << 1);   // dot 1's high bit 0; dot 2 = 1

        int[] frame = Render(machine);
        frame[0].Should().Be(White);
        frame[3].Should().Be(White);
        frame[4].Should().Be(0xDD0033, "dot 1 is color 1");
        frame[8].Should().Be(0xDD0033, "dot 2 is color 1");
        frame[12].Should().Be(Black);
    }

    /// <summary>
    ///  Smooth scrolling moves graphics lines within their group of eight.
    /// </summary>
    [TestMethod]
    public void SmoothScrollMovesLinesWithinTheirGroup()
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine(Hires);
        bus.Ram[0x0400] = 0x01;                  // line 1
        bus.Write(0xC0D9, 0);                    // smooth scroll on
        bus.Write(0xC0E1, 0);                    // VA: offset 1

        int[] frame = Render(machine);
        frame[0].Should().Be(White, "line 0 shows line 1");
        frame[560].Should().Be(Black);
    }

    /// <summary>
    ///  With video off in the environment register, the screen is black.
    /// </summary>
    [TestMethod]
    public void VideoOffIsBlack()
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine(Hires);
        bus.Ram[0] = 0xFF;
        bus.Write(0xFFDF, (byte)(bus.Environment & ~Apple3Bus.VideoEnable));
        bus.Write(0xFFD3, 0xFF);                 // port A's pins become outputs
        Render(machine).Should().AllSatisfy(pixel => pixel.Should().Be(Black));
    }

    /// <summary>
    ///  With $C0DB on, the character set loads as vertical blanking ends: a page 2 screen hole names the character,
    ///  the page 1 hole below it holds the row.
    /// </summary>
    [TestMethod]
    public void CharacterSetLoadsFromTheScreenHoles()
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine(0);
        System(bus, 0x878) = 0x41;               // the first hole names 'A'
        System(bus, 0x478) = 0x5A;               // its row 0
        System(bus, 0x87C) = 0x42;               // the fifth names 'B'
        System(bus, 0x47C) = 0x3C;               // its row 1
        bus.Write(0xC0DB, 0);
        machine.RunFor(TimeSpan.FromSeconds(0.04));

        machine.Video.CharacterRam[0x41 * 8].Should().Be(0x5A);
        machine.Video.CharacterRam[(0x42 * 8) + 1].Should().Be(0x3C);
    }

    /// <summary>
    ///  In Apple II emulation the graphics modes are the Apple II's: random pages in lo-res and hi-res show what an
    ///  Apple II's video shows, hi-res in the III's colors for the II's four.
    /// </summary>
    /// <param name="hires">Whether the mode is hi-res.</param>
    /// <param name="page2">Whether page 2 shows.</param>
    /// <param name="mixed">Whether the last 32 lines are text, which is not compared.</param>
    [TestMethod]
    [DataRow(false, false, false)]
    [DataRow(false, true, true)]
    [DataRow(true, false, true)]
    [DataRow(true, true, false)]
    public void EmulationsGraphicsAreTheAppleIIs(bool hires, bool page2, bool mixed)
    {
        byte switches = (byte)((mixed ? Mix : 0) | (page2 ? Page2 : 0) | (hires ? Hires : 0));
        (Apple3Machine machine, Apple3Bus bus) = Machine(switches);
        EnterEmulation(bus);
        Apple2Bus appleII = new(new Apple2Roms(new byte[16384], new byte[4096]));
        for (int i = 0; i < 4; i++)
        {
            appleII.Write((ushort)(0xC050 + (2 * i) + ((switches >> i) & 1)), 0);
        }

        Random random = new(3);
        foreach ((int start, int end) in ((int, int)[])[(0x400, 0xC00), (0x2000, 0x6000)])
        {
            for (int address = start; address < end; address++)
            {
                byte value = (byte)random.Next(256);
                bus.Write((ushort)address, value);
                appleII.Write((ushort)address, value);
            }
        }

        int[] expected = Pixels(appleII.Video.RenderBitmap());
        int[] actual = Render(machine);
        for (int i = 0; i < 560 * (mixed ? 160 : 192); i++)
        {
            int color = expected[i] switch
            {
                0xFF01FF when hires => 0xDD22DD,            // violet
                0x01FF01 when hires => 0x11DD00,            // green
                0x0196FF when hires => 0x2222FF,            // blue
                0xFF9601 when hires => 0xFF6600,            // orange
                0x4AFDC5 => 0x44FF99,                       // the lo-res aqua
                int same => same
            };

            if (actual[i] != color) { Assert.Fail($"({i % 560}, {i / 560}) is {actual[i]:X6}, not {color:X6}."); }
        }
    }

    /// <summary>
    ///  In Apple II emulation the first switch is TEXT and MIX shows 40-column text on the last four rows: there are
    ///  no 80 columns or color text, and the debugger's text follows.
    /// </summary>
    [TestMethod]
    public void EmulationsMixedTextIsFortyColumnsOfWhite()
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine(Mix);
        EnterEmulation(bus);
        Apple3DebugTarget target = new(machine);
        machine.Video.CharacterRam[0x41 * 8] = 0b0000_0001;
        System(bus, 0x400) = 0xC1;                          // 'A' on row 0 and row 20
        System(bus, 0x650) = 0xC1;
        System(bus, 0x800) = 0x9C;                          // color text would be orange on green

        int[] frame = Render(machine);
        frame[0].Should().Be(0xDD0033, "row 0 is lo-res, block color 1 above 12");
        frame[(160 * 560) + 1].Should().Be(White, "row 20 is text, each dot twice");
        frame[(160 * 560) + 2].Should().Be(Black);
        DebugTextSurface text = target.ReadTextSurface("visibleText") ?? throw new AssertFailedException("No text.");
        text.Mode.Should().Be("mixed");
        text.Columns.Should().Be(40);
        text.FirstRow.Should().Be(20);
        text.Rows.Should().HaveCount(4);
        text.Rows[0].Should().StartWith("A");

        bus.Write(0xC051, 0);
        frame = Render(machine);
        frame[0].Should().Be(White, "TEXT is all text");
        frame[2].Should().Be(Black);
        target.ReadTextSurface("visibleText")?.Mode.Should().Be("text");
        target.ReadTextSurface("visibleText")?.Rows[0].Should().HaveLength(40).And.StartWith("A");
    }

    /// <summary>
    ///  A filled area of emulation's hi-res is stripes on the plain color monitor, a solid color on the composite one, and
    ///  sharp dots on a monochrome one; the television's is that color too, away from its edges.
    /// </summary>
    /// <param name="even">A fill's byte in even columns.</param>
    /// <param name="odd">Its byte in odd columns.</param>
    /// <param name="color">The color.</param>
    [TestMethod]
    [DataRow(0x55, 0x2A, 0xDD22DD)]
    [DataRow(0x2A, 0x55, 0x11DD00)]
    [DataRow(0xD5, 0xAA, 0x2222FF)]
    [DataRow(0xAA, 0xD5, 0xFF6600)]
    public void EmulationsFilledAreasAreSolidOnAComposite(int even, int odd, int color)
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine(Hires);
        EnterEmulation(bus);
        for (int column = 0; column < 40; column++)
        {
            bus.Write((ushort)(0x2000 + column), (byte)(column % 2 == 0 ? even : odd));
        }

        Line(Apple3Monitor.Color).Distinct().Should().BeEquivalentTo([color, Black]);
        Line(Apple3Monitor.Composite).Should().AllBeEquivalentTo(color);
        Line(Apple3Monitor.Monochrome).Distinct().Should().BeEquivalentTo([0xF0F0F0, Black]);
        foreach (int pixel in Line(Apple3Monitor.Television))
        {
            for (int shift = 0; shift < 24; shift += 8)
            {
                ((pixel >> shift) & 0xFF).Should().BeCloseTo((color >> shift) & 0xFF, 3);
            }
        }

        // Away from the edges, where the last dots have no more after them.
        int[] Line(Apple3Monitor monitor)
        {
            machine.Video.Monitor = monitor;
            return Render(machine)[20..540];
        }
    }

    /// <summary>
    ///  A television shows false color only where there is a color burst: not on a full screen of text, but on mixed
    ///  mode's, nor in the III's black and white modes.
    /// </summary>
    [TestMethod]
    public void TelevisionFollowsTheColorBurst()
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine(Hires);
        for (int column = 0; column < 40; column++) { bus.Ram[column] = (byte)(column % 2 == 0 ? 0x55 : 0x2A); }
        machine.Video.Monitor = Apple3Monitor.Television;
        Render(machine)[..560].Distinct().Should().BeEquivalentTo([White, Black], "native black and white hi-res has no burst");

        (machine, bus) = Machine(Gr | Hires | Mix);
        bus.Ram.Slice(0, 40).Fill(0x33);
        bus.Ram.Slice(0x2000, 40).Fill(0x33);
        int[] plain = Render(machine)[..560];
        machine.Video.Monitor = Apple3Monitor.Television;
        Render(machine)[..560].Should().NotEqual(plain, "the edges of the III's own colors are softer");

        (machine, bus) = Machine(Mix);
        EnterEmulation(bus);
        machine.Video.CharacterRam[0x41 * 8] = 0b0101_0101;
        System(bus, 0x650) = 0xC1;
        machine.Video.Monitor = Apple3Monitor.Television;
        Render(machine).AsSpan(160 * 560, 14).ToArray().Any(pixel => !IsGray(pixel)).Should().BeTrue();
        bus.Write(0xC051, 0);
        Render(machine).AsSpan(160 * 560, 14).ToArray().Should().OnlyContain(pixel => pixel == White || pixel == Black);

        static bool IsGray(int pixel) => (pixel & 0xFF) == ((pixel >> 8) & 0xFF) && (pixel & 0xFF) == (pixel >> 16);
    }

    /// <summary>
    ///  The black and white output's grays rise with the colors' numbers, and the target's screens pick the monitors.
    /// </summary>
    [TestMethod]
    public void MonochromeColorsAreGraysInOrder()
    {
        (Apple3Machine machine, Apple3Bus bus) = Machine(Gr | Hires);
        bus.Ram.Slice(0, 40).Clear();
        for (int column = 0; column < 16; column++) { bus.Ram[0x2000 + column] = (byte)column; }

        Apple3DebugTarget target = new(machine);
        target.Screens.Should().Equal("composite", "color", "tv", "white", "green", "amber");
        machine.Video.Monitor.Should().Be(Apple3Monitor.Composite, "the first is the default");
        target.Screen = DebugScreens.White;
        machine.Video.Monitor.Should().Be(Apple3Monitor.Monochrome);

        int[] frame = Render(machine);
        int[] grays = [.. Enumerable.Range(0, 16).Select(column => frame[column * 14] & 0xFF)];
        grays.Should().BeInAscendingOrder().And.OnlyHaveUniqueItems();
        (grays[0], grays[15]).Should().Be((0, 0xF0));
    }

    // A machine on a made-up ROM, with video on, the given switches and native mode.
    private static (Apple3Machine Machine, Apple3Bus Bus) Machine(byte switches)
    {
        byte[] rom = new byte[0x1000];
        rom[0] = 0x4C;                           // JMP $F000
        rom[2] = 0xF0;
        rom[0xFFC] = 0x00;
        rom[0xFFD] = 0xF0;
        Apple3Machine machine = new(new Apple3Roms(rom, new byte[256]));
        Apple3Bus bus = machine.Bus;
        bus.Ram.Clear();
        for (int i = 0; i < 4; i++)
        {
            bus.Write((ushort)(0xC050 + (2 * i) + ((switches >> i) & 1)), 0);
        }

        return (machine, bus);
    }

    private static ref byte System(Apple3Bus bus, int address) => ref bus.Ram[bus.Ram.Length - 0x8000 + address];

    // Clears VIA 1's port A bit 6, the mode trap: bank register $00, its pins outputs.
    private static void EnterEmulation(Apple3Bus bus)
    {
        bus.Write(0xFFE3, 0xFF);
        bus.Write(0xFFEF, 0x00);
        bus.AppleIIMode.Should().BeTrue();
    }

    private static int[] Render(Apple3Machine machine) => Pixels(machine.Video.RenderBitmap());

    private static int[] Pixels(byte[] rgba)
    {
        int[] pixels = new int[rgba.Length / 4];
        for (int i = 0; i < pixels.Length; i++)
        {
            pixels[i] = (rgba[i * 4] << 16) | (rgba[(i * 4) + 1] << 8) | rgba[(i * 4) + 2];
        }

        return pixels;
    }
}
