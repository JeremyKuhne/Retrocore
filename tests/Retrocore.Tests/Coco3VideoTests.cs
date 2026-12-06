// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;
using System.Runtime.InteropServices;

namespace Retrocore.Tests;

/// <summary>
///  The CoCo 3's GIME video on the RGB monitor: its text and graphics modes through the palette.
/// </summary>
[TestClass]
public class Coco3VideoTests
{
    private const int Width = 704;
    private const int BorderX = 32;

    /// <summary>
    ///  Debugger text and both live and scanned graphics wrap from the top of physical RAM to its first byte.
    /// </summary>
    /// <param name="kilobytes">The CoCo 3 RAM size.</param>
    [TestMethod]
    [DataRow(128)]
    [DataRow(512)]
    public void TextAndGraphicsWrapAtTheTopOfPhysicalRam(int kilobytes)
    {
        CocoMachine machine = new(
            new() { Model = CocoModel.Coco3, RamKilobytes = kilobytes, RgbMonitor = true },
            CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size]));

        CocoBus bus = machine.Bus;
        CocoGime gime = bus.Gime ?? throw new AssertFailedException("A CoCo 3 has a GIME.");
        int start = (kilobytes * 1024) - 8;
        gime.Write(0xFF90, 0);
        gime.Write(0xFF9D, (byte)(start >> 11));
        gime.Write(0xFF9E, (byte)(start >> 3));
        gime.Write(0xFF98, 3);
        gime.Write(0xFF99, 0);
        bus.Ram.Slice(start, 8).Fill((byte)'A');
        bus.Ram[..24].Fill((byte)'B');
        bus.TextRows()[0].Should().Be(new string('A', 8) + new string('B', 24));

        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 2);
        gime.Write(0xFFB1, 0);
        gime.Write(0xFFB2, 63);
        bus.Ram.Slice(start, 8).Fill(0x11);
        bus.Ram[..8].Fill(0x22);
        bus.RequireCoco3Video().Reset();

        // Past line 25's picture start, where its picture is captured.
        bus.Tick((25 * CocoTiming.UnitsPerLine) + 24);
        foreach (bool scanned in new[] { false, true })
        {
            uint[] frame = Render(machine, scanned);
            Pixel(frame, 319, 0).Should().Be(0xFF000000);
            Pixel(frame, 320, 0).Should().Be(0xFFFFFFFF);
        }
    }

    /// <summary>
    ///  WIDTH 40 shows characters in two palette colors, sixteen dots wide each.
    /// </summary>
    [TestMethod]
    public void FortyColumnTextUsesThePalette()
    {
        CocoMachine machine = Boot();
        CocoMachineTests.Type(machine, "width 40\r");
        CocoGime gime = machine.Bus.Gime ?? throw new AssertFailedException("A CoCo 3 has a GIME.");
        uint[] frame = Render(machine);
        int top = machine.Bus.RequireCoco3Video().FirstActiveRow;

        // The first row's first cell holds O of OK: its colors are the attribute's foreground and background.
        HashSet<uint> cell = [];
        for (int y = 0; y < 8; y++)
        {
            for (int x = 0; x < 16; x++) { cell.Add(frame[((top + y) * Width) + BorderX + x]); }
        }

        cell.Should().HaveCount(2);
        HashSet<uint> palette = [.. Enumerable.Range(0, 16).Select(index => Rgb(gime.Palette(index)))];
        cell.Should().BeSubsetOf(palette);
    }

    /// <summary>
    ///  HSCREEN 2 shows 320 x 192 graphics in sixteen colors; HCLS fills with a palette entry.
    /// </summary>
    [TestMethod]
    public void SixteenColorGraphicsFillsWithAPaletteEntry()
    {
        CocoMachine machine = Boot();
        CocoMachineTests.Type(machine, "10 hscreen 2:palette 5,36:hcls 5\r20 goto 20\rrun\r");
        machine.Run(2 * (ulong)CocoTiming.ClockHertz);
        CocoGime gime = machine.Bus.Gime ?? throw new AssertFailedException("A CoCo 3 has a GIME.");
        machine.Bus.RequireCoco3Video().IsText.Should().BeFalse();
        uint[] frame = Render(machine);
        int top = machine.Bus.RequireCoco3Video().FirstActiveRow;
        frame[((top + 100) * Width) + BorderX + 320].Should().Be(Rgb(36));
        gime.Palette(5).Should().Be(36);
    }

    /// <summary>
    ///  Palette writes made straight to the GIME, not through the bus, so the beam does not see them, affect the next
    ///  captured line, never dots or lines already captured.
    /// </summary>
    /// <param name="rgb">The monitor's color decoding.</param>
    /// <param name="mode">Native graphics, native text or compatible semigraphics.</param>
    [TestMethod]
    [DataRow(true, 0)]
    [DataRow(false, 0)]
    [DataRow(true, 1)]
    [DataRow(true, 2)]
    public void ScannedLinesKeepTheirPalette(bool rgb, int mode)
    {
        byte[] rom = new byte[0x8000];
        CocoMachine machine = new(new() { Model = CocoModel.Coco3, RgbMonitor = rgb }, CocoRoms.ForCoco3(rom));
        CocoBus bus = machine.Bus;
        CocoGime gime = bus.Gime ?? throw new AssertFailedException("A CoCo 3 has a GIME.");
        gime.Write(0xFF90, mode == 2 ? (byte)0x80 : (byte)0);
        gime.Write(0xFF98, mode == 0 ? (byte)0x80 : (byte)3);
        gime.Write(0xFF99, mode == 0 ? (byte)2 : (byte)0);
        bus.Pia1.Write(3, 0);
        bus.Pia1.Write(2, 0xF8);
        bus.Pia1.Write(3, 4);
        bus.Pia1.Write(2, 0);
        bus.Ram.Fill(mode == 2 ? (byte)0x8F : (byte)0);
        gime.Write(0xFFB0, 0);
        Coco3Video video = bus.RequireCoco3Video();
        video.Reset();

        // Past line 25's picture start, where its picture is captured.
        bus.Tick((25 * CocoTiming.UnitsPerLine) + 24);
        int x = 64;
        uint first = Pixel(Render(machine), x, 0);
        first.Should().Be(0xFF000000);

        bus.Tick(17);
        gime.Write(0xFFB0, 63);
        Pixel(Render(machine), x, 0).Should().Be(first);
        Pixel(Render(machine, scanned: false), x, 0).Should().Be(0xFFFFFFFF);
        bus.Tick(CocoTiming.UnitsPerLine - 17);
        uint[] changed = Render(machine);
        Pixel(changed, x, 0).Should().Be(first);
        Pixel(changed, x, 1).Should().Be(0xFFFFFFFF);

        // Finish the field; a late palette write must not change either captured line.
        bus.Tick((CocoTiming.Coco3LinesPerField - 26) * CocoTiming.UnitsPerLine);
        video.Fields.Should().Be(1);
        gime.Write(0xFFB0, 0);
        uint[] boundary = Render(machine);
        Pixel(boundary, x, 0).Should().Be(first);
        Pixel(boundary, x, 1).Should().Be(0xFFFFFFFF);
        bus.Tick(25 * CocoTiming.UnitsPerLine);
        Pixel(Render(machine), x, 1).Should().Be(0xFFFFFFFF);
        bus.Tick(CocoTiming.UnitsPerLine);
        Pixel(Render(machine), x, 1).Should().Be(first);
    }

    /// <summary>
    ///  The GIME's wide modes (40 and 80 columns, 20, 40, 80 and 160 bytes a row) fill 640 dots and the others the
    ///  middle 512, as MAME's gime.cpp borders them.
    /// </summary>
    /// <param name="mode">$FF98.</param>
    /// <param name="resolution">$FF99.</param>
    /// <param name="wide">Whether the mode is 640 dots.</param>
    [TestMethod]
    [DataRow(0x80, 0x00, false)]
    [DataRow(0x80, 0x04, true)]
    [DataRow(0x80, 0x08, false)]
    [DataRow(0x80, 0x0D, true)]
    [DataRow(0x80, 0x12, false)]
    [DataRow(0x80, 0x15, true)]
    [DataRow(0x80, 0x19, false)]
    [DataRow(0x80, 0x1E, true)]
    [DataRow(0x03, 0x01, false)]
    [DataRow(0x03, 0x05, true)]
    [DataRow(0x03, 0x11, false)]
    [DataRow(0x03, 0x15, true)]
    public void NarrowModesShowTheMiddle512Dots(int mode, int resolution, bool wide)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        gime.Write(0xFF98, (byte)mode);
        gime.Write(0xFF99, (byte)resolution);
        gime.Write(0xFF9A, 0x09);
        machine.Bus.Ram.Fill(0x00);
        uint[] frame = Field(machine, 30);
        uint border = Rgb(0x09);
        int row = Video(machine).FirstActiveRow;
        At(frame, -1, row).Should().Be(border);
        At(frame, 0, row).Should().Be(wide ? Rgb(0) : border);
        At(frame, 63, row).Should().Be(wide ? Rgb(0) : border);
        At(frame, 64, row).Should().Be(Rgb(0));
        At(frame, 575, row).Should().Be(Rgb(0));
        At(frame, 576, row).Should().Be(wide ? Rgb(0) : border);
        At(frame, 640, row).Should().Be(border);
    }

    /// <summary>
    ///  Two colors at 128 or 160 bytes a row would be 1,024 or 1,280 dots; the GIME shows them as 4 colors, 2 bits a
    ///  dot, as MAME's gime.cpp has it.
    /// </summary>
    /// <param name="resolution">$FF99.</param>
    /// <param name="left">The first dot's place.</param>
    [TestMethod]
    [DataRow(0x18, 64)]
    [DataRow(0x1C, 0)]
    public void TwoColorsAt128Or160BytesTakeTwoBitsADot(int resolution, int left)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, (byte)resolution);
        SetPalette(gime, 0, 0x00, 0x24, 0x12, 0x3F);
        machine.Bus.Ram.Fill(0x1B);
        uint[] frame = Field(machine, 30);
        int row = Video(machine).FirstActiveRow;
        for (int dot = 0; dot < 8; dot++)
        {
            At(frame, left + dot, row).Should().Be(Rgb(gime.Palette(dot & 3)));
        }
    }

    /// <summary>
    ///  The lines-per-field bits set where the body starts and ends, and the vertical border interrupt marks its end.
    /// </summary>
    /// <param name="resolution">$FF99.</param>
    /// <param name="first">The body's first line.</param>
    /// <param name="lines">The body's lines.</param>
    [TestMethod]
    [DataRow(0x00, 25, 192)]
    [DataRow(0x20, 23, 200)]
    [DataRow(0x60, 8, 225)]
    public void LinesPerFieldSetTheBody(int resolution, int first, int lines)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        Coco3Video video = Video(machine);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, (byte)resolution);
        gime.Write(0xFF9A, 0x09);
        gime.Write(0xFF92, CocoGime.VerticalBorderInterrupt);
        machine.Bus.Ram.Fill(0x00);
        video.ActiveLines.Should().Be(lines);
        video.FirstActiveRow.Should().Be(first + 4);
        video.Reset();
        // The interrupt comes 21 units into the bottom border's first line.
        machine.Bus.Tick(((first + lines) * CocoTiming.UnitsPerLine) + 20);
        gime.PendingIrq.Should().Be(0);
        machine.Bus.Tick(1);
        gime.PendingIrq.Should().Be(CocoGime.VerticalBorderInterrupt);
        uint[] frame = Render(machine);
        At(frame, 64, first + 3).Should().Be(Rgb(0x09));
        At(frame, 64, first + 4).Should().Be(Rgb(0));
        At(frame, 64, first + lines + 3).Should().Be(Rgb(0));
        At(frame, 64, first + lines + 4).Should().Be(Rgb(0x09));
    }

    /// <summary>
    ///  Lines-per-field 10 never ends the top border or the body: set at a field's start, the field is all border;
    ///  set in the body, the body runs on to field sync. Neither raises the vertical border interrupt.
    /// </summary>
    [TestMethod]
    public void LinesPerFieldTenEndsNeitherBorderNorBody()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        Coco3Video video = Video(machine);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x40);
        gime.Write(0xFF9A, 0x09);
        gime.Write(0xFF92, CocoGime.VerticalBorderInterrupt);
        machine.Bus.Ram.Fill(0x00);
        video.ActiveLines.Should().Be(0);
        video.FirstActiveRow.Should().Be(-1);
        uint[] frame = Field(machine, 262);
        Enumerable.Range(0, video.Height).Select(row => At(frame, 320, row)).Should().AllBeEquivalentTo(Rgb(0x09));
        gime.PendingIrq.Should().Be(0);

        gime.Write(0xFF99, 0x00);
        video.Reset();
        machine.Bus.Tick(100 * CocoTiming.UnitsPerLine);
        gime.Write(0xFF99, 0x40);
        machine.Bus.Tick(160 * CocoTiming.UnitsPerLine);
        frame = Render(machine);
        At(frame, 64, 25 + 4).Should().Be(Rgb(0));
        At(frame, 64, 243 + 4).Should().Be(Rgb(0));
        At(frame, 64, 244 + 4).Should().Be(Rgb(0x09));
        gime.PendingIrq.Should().Be(0);
    }

    /// <summary>
    ///  No body starts once the vertical retrace has begun at line 244, even if the lines-per-field bits leave the
    ///  never-ending top border for one that has ended.
    /// </summary>
    [TestMethod]
    public void NoBodyStartsAfterFieldSync()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x40);
        gime.Write(0xFF9A, 0x09);
        machine.Bus.Ram.Fill(0x00);
        Video(machine).Reset();
        machine.Bus.Tick(259 * CocoTiming.UnitsPerLine);
        gime.Write(0xFF99, 0x00);
        machine.Bus.Tick(3 * CocoTiming.UnitsPerLine);
        uint[] frame = Render(machine);
        for (int row = 0; row < 4; row++) { At(frame, 320, row).Should().Be(Rgb(0x09), $"row {row}"); }
    }

    /// <summary>
    ///  The compatible mode is latched as each field starts, as MAME's gime.cpp has it: INIT0 written mid-field
    ///  changes neither the mode nor the border until the next field.
    /// </summary>
    [TestMethod]
    public void TheCompatibleModeIsLatchedEachField()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        gime.Write(0xFF90, 0x00);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x00);
        gime.Write(0xFF9A, 0x09);
        SetPalette(gime, 0, 0x3F);
        SetPalette(gime, 8, 0x24);
        SetVdgMode(machine.Bus, 0xF0);
        machine.Bus.Ram.Fill(0x00);
        Video(machine).Reset();
        machine.Bus.Tick(100 * CocoTiming.UnitsPerLine);
        gime.Write(0xFF90, 0x80);
        machine.Bus.Tick(50 * CocoTiming.UnitsPerLine);
        uint[] frame = Render(machine);
        At(frame, 64, 140 + 4).Should().Be(Rgb(0x3F), "still the GIME's graphics");
        At(frame, -1, 140 + 4).Should().Be(Rgb(0x09), "still $FF9A's border");
        machine.Bus.Tick((CocoTiming.Coco3LinesPerField - 150 + 30) * CocoTiming.UnitsPerLine);
        frame = Render(machine);
        At(frame, 64, 29 + 4).Should().Be(Rgb(0x24), "the compatible mode's two-color graphics");
        At(frame, -1, 29 + 4).Should().Be(Rgb(0x12), "its green border");
    }

    /// <summary>
    ///  The GIME's own modes start the field's first row at $FF9C's line, unless the row is shorter; the
    ///  compatible mode starts at its first line.
    /// </summary>
    /// <param name="scroll">$FF9C.</param>
    /// <param name="compatible">Whether the compatible mode is on.</param>
    /// <param name="linesOfFirstRow">How many lines the first row shows.</param>
    [TestMethod]
    [DataRow(5, false, 3)]
    [DataRow(0, false, 8)]
    [DataRow(9, false, 8)]
    [DataRow(5, true, 6)]
    public void VerticalScrollStartsTheFirstRow(int scroll, bool compatible, int linesOfFirstRow)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF90, compatible ? (byte)0x80 : (byte)0);
        gime.Write(0xFF98, 0x83);
        gime.Write(0xFF99, 0x00);
        gime.Write(0xFF9C, (byte)scroll);
        SetPalette(gime, 0, 0x00, 0x3F);
        SetPalette(gime, 12, 0x00, 0x3F);
        SetVdgMode(bus, 0x00);
        bus.Ram.Fill(0x00);

        // Compatible: 32-column text, whose $FF9C of 5 is six lines a row; the first row's @ has a blank first
        // column, and the second row's inverse spaces are lit.
        bus.Ram.Slice(compatible ? 32 : 16, compatible ? 32 : 16).Fill(compatible ? (byte)0x60 : (byte)0xFF);
        uint[] frame = Field(machine, 30 + 10);
        int row = Video(machine).FirstActiveRow;
        At(frame, 64, row + linesOfFirstRow - 1).Should().Be(Rgb(0));
        At(frame, 64, row + linesOfFirstRow).Should().Be(Rgb(0x3F));
    }

    /// <summary>
    ///  $FF9F's horizontal offset is added to each byte's place in the row, wrapping within 256 bytes, and the sum to
    ///  the row's address, as MAME's gime.cpp has it, rather than wrapping within the address's 256-byte page.
    /// </summary>
    [TestMethod]
    public void HorizontalOffsetWrapsWithinTheRow()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x02);
        gime.Write(0xFF9D, 0x20);
        gime.Write(0xFF9E, 0x01);
        gime.Write(0xFF9F, 0x7F);
        SetPalette(gime, 0, 0x00, 0x3F, 0x24, 0x12);
        bus.Ram.Fill(0x00);
        int start = 0x10008;
        bus.Ram[start + 254] = 0x11;
        bus.Ram[start + 255] = 0x22;
        bus.Ram[start] = 0x33;
        uint[] frame = Field(machine, 30);
        int row = Video(machine).FirstActiveRow;
        At(frame, 64, row).Should().Be(Rgb(0x3F));
        At(frame, 64 + 32, row).Should().Be(Rgb(0x24));
        At(frame, 64 + 64, row).Should().Be(Rgb(0x12));
    }

    /// <summary>
    ///  A blinking character in its blank half is a space without its underline, as MAME's gime.cpp has it.
    /// </summary>
    [TestMethod]
    public void BlinkingHidesTheUnderline()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x03);
        gime.Write(0xFF99, 0x05);
        SetPalette(gime, 0, 0x00);
        SetPalette(gime, 9, 0x3F);
        bus.Ram.Fill(0x00);
        for (int column = 0; column < 40; column++)
        {
            bus.Ram[column * 2] = 0x20;
            bus.Ram[(column * 2) + 1] = 0xC8;
        }

        int row = Video(machine).FirstActiveRow;
        At(Field(machine, 40), 0, row + 7).Should().Be(Rgb(0x3F), "the underline, before blinking");

        gime.Write(0xFF95, 1);
        gime.Write(0xFF94, 0);
        for (int line = 0; line < 10 && !gime.Blink; line++) { bus.Tick(CocoTiming.UnitsPerLine); }
        gime.Blink.Should().BeTrue();
        gime.Write(0xFF95, 0);
        gime.Write(0xFF94, 0);
        At(Field(machine, 40), 0, row + 7).Should().Be(Rgb(0x00), "the blank half");
    }

    /// <summary>
    ///  The compatible mode's border is green or white in graphics as CSS selects, green or orange in text with GM2
    ///  set and GM1 clear, and black otherwise, as MAME's gime.cpp has it.
    /// </summary>
    /// <param name="vdgMode">PIA 1's VDG mode bits.</param>
    /// <param name="color">The border's 6-bit color.</param>
    [TestMethod]
    [DataRow(0xF0, 0x12)]
    [DataRow(0xF8, 0x3F)]
    [DataRow(0x80, 0x12)]
    [DataRow(0x00, 0x00)]
    [DataRow(0x08, 0x00)]
    [DataRow(0x40, 0x12)]
    [DataRow(0x48, 0x26)]
    [DataRow(0x68, 0x00)]
    public void CompatibleBorderFollowsTheVdgMode(int vdgMode, int color)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        gime.Write(0xFF90, 0x80);
        gime.Write(0xFF9A, 0x09);
        SetVdgMode(machine.Bus, (byte)vdgMode);
        uint[] frame = Field(machine, 30);
        At(frame, -1, Video(machine).FirstActiveRow - 1).Should().Be(Rgb((byte)color));
        At(frame, 63, Video(machine).FirstActiveRow).Should().Be(Rgb((byte)color));
    }

    /// <summary>
    ///  The border is captured with each line, so a change shows from the line the beam starts next.
    /// </summary>
    [TestMethod]
    public void BorderChangesFromTheNextLine()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF9A, 0x00);
        Video(machine).Reset();
        machine.Bus.Tick(100 * CocoTiming.UnitsPerLine);
        gime.Write(0xFF9A, 0x3F);
        machine.Bus.Tick(161 * CocoTiming.UnitsPerLine);
        uint[] frame = Render(machine);
        At(frame, -1, 100 + 4).Should().Be(Rgb(0x00));
        At(frame, -1, 101 + 4).Should().Be(Rgb(0x3F));
        At(frame, 0, 50 + 4).Should().Be(Rgb(0x00));
        At(frame, 0, 150 + 4).Should().Be(Rgb(0x3F));
    }

    /// <summary>
    ///  On composite, $FF98 bit 5 inverts the burst's phase, shifting every hue, and bit 4 shows grays, the average of
    ///  each color's three; the RGB monitor ignores both.
    /// </summary>
    /// <param name="rgb">The monitor's color decoding.</param>
    /// <param name="mode">$FF98.</param>
    /// <param name="expected">The color 1 shows, 0xRRGGBB.</param>
    [TestMethod]
    [DataRow(false, 0x80, 0x004C00)]
    [DataRow(false, 0xA0, 0x5A0E5A)]
    [DataRow(false, 0x90, 0x191919)]
    [DataRow(false, 0xB0, 0x404040)]
    [DataRow(true, 0x80, 0x000055)]
    [DataRow(true, 0xB0, 0x000055)]
    public void CompositeFollowsThePhaseAndMonochromeBits(bool rgb, int mode, int expected)
    {
        CocoMachine machine = Machine(rgb);
        CocoGime gime = Gime(machine);
        gime.Write(0xFF98, (byte)mode);
        gime.Write(0xFF99, 0x02);
        gime.Write(0xFF9A, 0x01);
        SetPalette(gime, 0, 0x01);
        machine.Bus.Ram.Fill(0x00);
        uint[] frame = Field(machine, 30);
        uint red = (uint)(expected >> 16) & 0xFF;
        uint blue = (uint)expected & 0xFF;
        uint color = 0xFF000000 | (blue << 16) | ((uint)expected & 0xFF00) | red;
        At(frame, 64, Video(machine).FirstActiveRow).Should().Be(color);
        At(frame, -1, Video(machine).FirstActiveRow - 1).Should().Be(color, "the border too");
    }

    /// <summary>
    ///  In the compatible mode the SAM's mode sets the row's bytes across the 512 dots and the VDG's how each is
    ///  drawn; when they disagree, four-color modes from 16 bytes shift one bit a dot and two-color modes from 32
    ///  bytes show bits 6, 4, 2 and 0 twice, as MAME's gime.cpp has it.
    /// </summary>
    /// <param name="vdgMode">PIA 1's VDG mode bits.</param>
    /// <param name="samMode">The SAM's video mode.</param>
    /// <param name="first">The first byte.</param>
    /// <param name="entries">The palette entries of the second dot of each of the first eight 4-dot runs.</param>
    [TestMethod]
    [DataRow(0xF0, 6, 0x80, new[] { 9, 8, 8, 8, 8, 8, 8, 8 })]
    [DataRow(0xF0, 1, 0x80, new[] { 9, 8, 8, 8, 8, 8, 8, 8 })]
    [DataRow(0xE0, 6, 0x40, new[] { 1, 0, 0, 0, 0, 0, 0, 0 })]
    [DataRow(0xE0, 1, 0x40, new[] { 1, 2, 0, 0, 0, 0, 0, 0 })]
    [DataRow(0x90, 1, 0x80, new[] { 9, 8, 8, 8, 8, 8, 8, 8 })]
    [DataRow(0x90, 2, 0x80, new[] { 8, 8, 8, 8, 8, 8, 8, 8 })]
    [DataRow(0x90, 2, 0x40, new[] { 9, 8, 8, 8, 8, 8, 8, 8 })]
    public void CompatibleGraphicsTakeTheSamsRowWidth(int vdgMode, int samMode, int first, int[] entries)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF90, 0x80);
        SetPalette(gime, 0, 0x00, 0x3F, 0x24, 0x12, 0x09, 0x1B, 0x2D, 0x36, 0x00, 0x3F);
        SetVdgMode(bus, (byte)vdgMode);
        for (int bit = 0; bit < 3; bit++)
        {
            bus.Sam.Write((ushort)(0xFFC0 + (bit * 2) + ((samMode >> bit) & 1)));
        }

        bus.Ram.Fill(0x00);
        bus.Ram[0x400] = (byte)first;
        gime.Write(0xFF9D, 0x00);
        gime.Write(0xFF9E, 0x00);
        bus.Sam.Write(0xFFC9);
        uint[] frame = Field(machine, 30);
        int row = Video(machine).FirstActiveRow;
        for (int run = 0; run < entries.Length; run++)
        {
            At(frame, 64 + (run * 4) + 1, row).Should().Be(Rgb(gime.Palette(entries[run])), $"run {run}");
        }
    }

    /// <summary>
    ///  A row advances when the line within it reaches the shorter of the last line's and this line's lines per row,
    ///  as MAME's gime.cpp has it, so that a shorter row set mid-row starts the next row at once.
    /// </summary>
    [TestMethod]
    public void RowsAdvanceAtTheShorterLinesPerRow()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x83);
        gime.Write(0xFF99, 0x00);
        SetPalette(gime, 0, 0x00, 0x3F);
        bus.Ram.Fill(0x00);
        bus.Ram.Slice(16, 16).Fill(0xFF);
        Video(machine).Reset();
        bus.Tick(26 * CocoTiming.UnitsPerLine);
        gime.Write(0xFF98, 0x82);
        bus.Tick(CocoTiming.UnitsPerLine + 24);
        uint[] frame = Render(machine);
        int row = Video(machine).FirstActiveRow;
        At(frame, 64, row + 1).Should().Be(Rgb(0));
        At(frame, 64, row + 2).Should().Be(Rgb(0x3F));
    }

    /// <summary>
    ///  Lines the beam has not yet scanned show as opaque black.
    /// </summary>
    [TestMethod]
    public void UnscannedLinesAreOpaque()
    {
        CocoMachine machine = Machine();
        Render(machine).Should().AllSatisfy(pixel => (pixel >> 24).Should().Be(0xFF));
    }

    /// <summary>
    ///  On composite, the compatible mode's 256-dot two-color graphics show artifact colors, by MAME's mc6847.cpp
    ///  artifacter: a lit-then-dark pattern is blue in the blue-red order and red in the red-blue, $FF98's burst phase
    ///  bit swaps them, and solid runs stay their own colors.
    /// </summary>
    /// <param name="artifacts">The artifacts option.</param>
    /// <param name="mode">$FF98.</param>
    /// <param name="value">Each byte of the row.</param>
    /// <param name="expected">The color in the row's middle, 0xRRGGBB.</param>
    [TestMethod]
    [DataRow(CocoArtifactColors.BlueRed, 0x00, 0xAA, 0x0080FF)]
    [DataRow(CocoArtifactColors.BlueRed, 0x00, 0x55, 0xFF8000)]
    [DataRow(CocoArtifactColors.RedBlue, 0x00, 0xAA, 0xFF8000)]
    [DataRow(CocoArtifactColors.BlueRed, 0x20, 0xAA, 0xFF8000)]
    [DataRow(CocoArtifactColors.RedBlue, 0x20, 0xAA, 0x0080FF)]
    [DataRow(CocoArtifactColors.BlueRed, 0x00, 0xFF, 0xFFFFFF)]
    [DataRow(CocoArtifactColors.BlueRed, 0x00, 0x00, 0x000000)]
    [DataRow(CocoArtifactColors.BlueRed, 0x10, 0xAA, 0xFFFFFF)]
    [DataRow(CocoArtifactColors.None, 0x00, 0xAA, 0xFFFFFF)]
    public void CompatibleTwoColorGraphicsShowArtifacts(CocoArtifactColors artifacts, int mode, int value, int expected)
    {
        CocoMachine machine = Machine(rgb: false, artifacts);
        CocoGime gime = Gime(machine);
        gime.Write(0xFF90, 0x80);
        gime.Write(0xFF98, (byte)mode);
        SetPalette(gime, 10, 0x00, 0x3F);
        SetVdgMode(machine.Bus, 0xF8);
        SetSamMode(machine.Bus, 6);
        machine.Bus.Ram.Fill((byte)value);
        uint[] frame = Field(machine, 30);

        // The monochrome bit grays the colors, white staying white; the first dot of each pair is the lit one.
        At(frame, 64 + 256, Video(machine).FirstActiveRow).Should().Be(Abgr(expected));
    }

    /// <summary>
    ///  A single lit dot colors the pairs its six-dot windows reach, as MAME's tables give them, between black and
    ///  white in the blue-red order: lit at dot 128, windows $02, $08 and $20 take mixed colors 0 and 6, 8 and 6, and
    ///  14 and 0; lit at dot 129, windows $01, $04 and $10 take 0 and 0, 5 and 7, and 5 and 13.
    /// </summary>
    /// <param name="value">Byte 16, holding dots 128-135.</param>
    /// <param name="expected">Dots 126-133, 0xRRGGBB.</param>
    [TestMethod]
    [DataRow(0x80, new[] { 0x000000, 0x003278, 0x46C8FF, 0x003278, 0x00003C, 0x000000, 0x000000, 0x000000 })]
    [DataRow(0x40, new[] { 0x000000, 0x000000, 0xB43C1E, 0xFF8C64, 0xB43C1E, 0x3C0000, 0x000000, 0x000000 })]
    public void ALitDotColorsTheWindowsItReaches(int value, int[] expected)
    {
        CocoMachine machine = Machine(rgb: false);
        CocoGime gime = Gime(machine);
        gime.Write(0xFF90, 0x80);
        SetPalette(gime, 10, 0x00, 0x3F);
        SetVdgMode(machine.Bus, 0xF8);
        SetSamMode(machine.Bus, 6);
        machine.Bus.Ram.Fill(0x00);
        machine.Bus.Ram[16] = (byte)value;
        uint[] frame = Field(machine, 30);
        int row = Video(machine).FirstActiveRow;
        for (int dot = 0; dot < expected.Length; dot++)
        {
            int x = 64 + 252 + (dot * 2);
            At(frame, x, row).Should().Be(Abgr(expected[dot]), $"x {x}");
            At(frame, x + 1, row).Should().Be(Abgr(expected[dot]), $"x {x + 1}");
        }
    }

    /// <summary>
    ///  Past either end of the row the window sees the border, lit where it is the lit color, as MAME reads the border
    ///  pixels there: in color set 1 the compatible border is white, so a dark row's first pair takes window $30 (mixed
    ///  colors 2 and 13) and its last window $03 (0 and 2).
    /// </summary>
    [TestMethod]
    public void TheWindowSeesTheBorderPastTheRow()
    {
        CocoMachine machine = Machine(rgb: false);
        CocoGime gime = Gime(machine);
        gime.Write(0xFF90, 0x80);
        SetPalette(gime, 10, 0x00, 0x3F);
        SetVdgMode(machine.Bus, 0xF8);
        SetSamMode(machine.Bus, 6);
        machine.Bus.Ram.Fill(0x00);
        uint[] frame = Field(machine, 30);
        int row = Video(machine).FirstActiveRow;
        At(frame, -1, row).Should().Be(Abgr(0xFFFFFF), "the border");
        At(frame, 64, row).Should().Be(Abgr(0x002800));
        At(frame, 66, row).Should().Be(Abgr(0x3C0000));
        At(frame, 64 + 508, row).Should().Be(Abgr(0x000000));
        At(frame, 64 + 510, row).Should().Be(Abgr(0x002800));
    }

    /// <summary>
    ///  The RGB monitor shows no artifacts: its dots are the palette's colors.
    /// </summary>
    [TestMethod]
    public void RgbShowsNoArtifacts()
    {
        CocoMachine machine = Machine(rgb: true);
        CocoGime gime = Gime(machine);
        gime.Write(0xFF90, 0x80);
        SetPalette(gime, 10, 0x00, 0x3F);
        SetVdgMode(machine.Bus, 0xF8);
        SetSamMode(machine.Bus, 6);
        machine.Bus.Ram.Fill(0xAA);
        uint[] frame = Field(machine, 30);
        int row = Video(machine).FirstActiveRow;
        At(frame, 64 + 256, row).Should().Be(Rgb(0x3F));
        At(frame, 64 + 258, row).Should().Be(Rgb(0x00));
    }

    /// <summary>
    ///  The GIME's own two-color graphics show artifacts between palette entries 0 and 1: at 256 and 320 dots, half a
    ///  color cycle each, lit then dark is blue; at 512 and 640, a quarter cycle each, it is the gray of a pattern
    ///  repeating every other quarter cycle. Four colors at 160 and 320 dots show their dots.
    /// </summary>
    /// <param name="resolution">$FF99.</param>
    /// <param name="x">A dot in the picture.</param>
    /// <param name="expected">Its color, 0xRRGGBB.</param>
    [TestMethod]
    [DataRow(0x0C, 320, 0x0080FF)]
    [DataRow(0x08, 320, 0x0080FF)]
    [DataRow(0x14, 320, 0x808080)]
    [DataRow(0x10, 320, 0x808080)]
    [DataRow(0x0D, 320, 0xFFFFFF)]
    [DataRow(0x15, 320, 0xFFFFFF)]
    public void GimeGraphicsShowArtifactsByTheirDotsWidth(int resolution, int x, int expected)
    {
        CocoMachine machine = Machine(rgb: false);
        CocoGime gime = Gime(machine);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, (byte)resolution);
        SetPalette(gime, 0, 0x00, 0x3F, 0x00, 0x3F);
        machine.Bus.Ram.Fill((resolution & 3) == 0 ? (byte)0xAA : (byte)0x44);
        uint[] frame = Field(machine, 30);
        At(frame, x, Video(machine).FirstActiveRow).Should().Be(Abgr(expected));
    }

    /// <summary>
    ///  The GIME's 512 and 640-dot two-color graphics, whose dots are a quarter of a color cycle, show one of 16 colors
    ///  for each pattern of four dots: lit, lit, dark, dark is the 256-dot artifacts' blue, its complement their red,
    ///  the other order and $FF98's burst phase bit swap them, a pattern repeating every other dot is gray, and the
    ///  monochrome bit and the none option show the dots.
    /// </summary>
    /// <param name="artifacts">The artifacts option.</param>
    /// <param name="mode">$FF98.</param>
    /// <param name="resolution">$FF99.</param>
    /// <param name="value">Each byte of the row.</param>
    /// <param name="expected">The color at dot 321 of the 640, 0xRRGGBB.</param>
    [TestMethod]
    [DataRow(CocoArtifactColors.BlueRed, 0x80, 0x14, 0xCC, 0x0080FF)]
    [DataRow(CocoArtifactColors.BlueRed, 0x80, 0x14, 0x33, 0xFF8000)]
    [DataRow(CocoArtifactColors.RedBlue, 0x80, 0x14, 0xCC, 0xFF8000)]
    [DataRow(CocoArtifactColors.BlueRed, 0xA0, 0x14, 0xCC, 0xFF8000)]
    [DataRow(CocoArtifactColors.RedBlue, 0xA0, 0x14, 0xCC, 0x0080FF)]
    [DataRow(CocoArtifactColors.BlueRed, 0x80, 0x14, 0x66, 0x2BCF00)]
    [DataRow(CocoArtifactColors.BlueRed, 0x80, 0x14, 0x99, 0xD430FF)]
    [DataRow(CocoArtifactColors.BlueRed, 0x80, 0x14, 0xEE, 0x55E7A2)]
    [DataRow(CocoArtifactColors.BlueRed, 0x80, 0x14, 0x55, 0x808080)]
    [DataRow(CocoArtifactColors.BlueRed, 0x80, 0x14, 0xFF, 0xFFFFFF)]
    [DataRow(CocoArtifactColors.BlueRed, 0x80, 0x14, 0x00, 0x000000)]
    [DataRow(CocoArtifactColors.BlueRed, 0x80, 0x10, 0xCC, 0x0080FF)]
    [DataRow(CocoArtifactColors.BlueRed, 0x80, 0x10, 0x33, 0xFF8000)]
    [DataRow(CocoArtifactColors.BlueRed, 0x90, 0x14, 0xCC, 0xFFFFFF)]
    [DataRow(CocoArtifactColors.None, 0x80, 0x14, 0xCC, 0xFFFFFF)]
    public void GimeTwoColorGraphicsShowArtifactsAtAQuarterCycle(
        CocoArtifactColors artifacts,
        int mode,
        int resolution,
        int value,
        int expected)
    {
        CocoMachine machine = Machine(rgb: false, artifacts);
        CocoGime gime = Gime(machine);
        gime.Write(0xFF98, (byte)mode);
        gime.Write(0xFF99, (byte)resolution);
        SetPalette(gime, 0, 0x00, 0x3F);
        machine.Bus.Ram.Fill((byte)value);
        uint[] frame = Field(machine, 30);

        // Dot 321 is lit in $CC and $FF; with no burst, or no artifacts, it shows as it is.
        At(frame, 321, Video(machine).FirstActiveRow).Should().Be(Abgr(expected));
    }

    /// <summary>
    ///  At a quarter cycle a dot shows the color of the four from the dot before it to the two after: a lit dot at
    ///  phase 0, alone in its byte, colors the two dots before it, itself and the one after the dark blue of its
    ///  pattern, and leaves the others dark; the 512 dots start 64 into the 640, a whole number of cycles, so take
    ///  the same colors. The RGB monitor shows the dots.
    /// </summary>
    /// <param name="resolution">$FF99.</param>
    /// <param name="rgb">Whether the monitor is RGB.</param>
    /// <param name="expected">Dots 7-11 of the active picture, 0xRRGGBB.</param>
    [TestMethod]
    [DataRow(0x14, false, new[] { 0x2A18DC, 0x2A18DC, 0x2A18DC, 0x000000, 0x000000 })]
    [DataRow(0x10, false, new[] { 0x2A18DC, 0x2A18DC, 0x2A18DC, 0x000000, 0x000000 })]
    [DataRow(0x14, true, new[] { 0x000000, 0xFFFFFF, 0x000000, 0x000000, 0x000000 })]
    public void AQuarterCycleDotColorsTheDotsAroundIt(int resolution, bool rgb, int[] expected)
    {
        CocoMachine machine = Machine(rgb);
        CocoGime gime = Gime(machine);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, (byte)resolution);
        SetPalette(gime, 0, 0x00, 0x3F);
        machine.Bus.Ram.Fill(0x80);
        uint[] frame = Field(machine, 30);
        int start = resolution == 0x10 ? 64 : 0;
        int row = Video(machine).FirstActiveRow;
        for (int index = 0; index < expected.Length; index++)
        {
            At(frame, start + 7 + index, row).Should().Be(Abgr(expected[index]), $"dot {7 + index}");
        }
    }

    /// <summary>
    ///  The quarter-cycle colors mix channel by channel between palette entries 0 and 1, as the half-cycle colors do: a
    ///  pattern repeating every other dot goes half way from a gray ($10) to white in each channel.
    /// </summary>
    [TestMethod]
    public void QuarterCycleColorsMixThePalettesEntries()
    {
        uint dark = QuarterCycleDot(0x00);
        uint lit = QuarterCycleDot(0xFF);
        uint mixed = QuarterCycleDot(0x55);
        dark.Should().NotBe(lit);
        for (int shift = 0; shift < 24; shift += 8)
        {
            uint expected = (uint)((((dark >> shift) & 0xFF) * 0.5) + (((lit >> shift) & 0xFF) * 0.5) + 0.5);
            ((mixed >> shift) & 0xFF).Should().Be(expected, $"the channel at bit {shift}");
        }

        static uint QuarterCycleDot(byte value)
        {
            CocoMachine machine = Machine(rgb: false);
            CocoGime gime = Gime(machine);
            gime.Write(0xFF98, 0x80);
            gime.Write(0xFF99, 0x14);
            SetPalette(gime, 0, 0x10, 0x3F);
            machine.Bus.Ram.Fill(value);
            return At(Field(machine, 30), 321, Video(machine).FirstActiveRow);
        }
    }

    /// <summary>
    ///  John Kowalski's Coco 3 Composite Artifact Color Slideshow shows its pictures in the GIME's 640-dot four-color
    ///  graphics with four grays, set up as its LOADER.BAS does ($FF9A 0, $FF90 $4C, $FF98 $80, $FF99 $3D, $FF9D 192,
    ///  palette 0, 16, 32 and 63): each gray adds its share by the phase each dot falls on, so white, white, black,
    ///  black is the two-color blue, and a gray in its place a darker blue; a solid gray keeps its own color.
    /// </summary>
    /// <param name="value">Each byte of the row, four dots of two bits.</param>
    /// <param name="solid">The byte whose solid gray scales the colors.</param>
    /// <param name="red">The share of that gray in red, out of 1000.</param>
    /// <param name="green">The share in green.</param>
    /// <param name="blue">The share in blue.</param>
    [TestMethod]
    [DataRow(0xF0, 0xFF, 0, 500, 1000)]
    [DataRow(0x0F, 0xFF, 1000, 500, 0)]
    [DataRow(0xA0, 0xAA, 0, 500, 1000)]
    [DataRow(0x50, 0x55, 0, 500, 1000)]
    [DataRow(0x05, 0x55, 1000, 500, 0)]
    [DataRow(0xCC, 0xFF, 500, 500, 500)]
    [DataRow(0x55, 0x55, 1000, 1000, 1000)]
    [DataRow(0xAA, 0xAA, 1000, 1000, 1000)]
    public void TheArtifactSlideshowsGraysShowColors(int value, int solid, int red, int green, int blue)
    {
        uint gray = SlideshowDot((byte)solid, CocoArtifactColors.None);
        uint shown = SlideshowDot((byte)value, CocoArtifactColors.BlueRed);
        int[] shares = [red, green, blue];
        for (int channel = 0; channel < 3; channel++)
        {
            int shift = channel * 8;
            int expected = (int)((((gray >> shift) & 0xFF) * shares[channel] / 1000.0) + 0.5);
            ((int)((shown >> shift) & 0xFF)).Should().Be(expected, $"channel {channel}");
        }

        static uint SlideshowDot(byte value, CocoArtifactColors artifacts)
        {
            CocoMachine machine = Machine(rgb: false, artifacts);
            CocoGime gime = Gime(machine);
            gime.Write(0xFF9A, 0x00);
            gime.Write(0xFF90, 0x4C);
            gime.Write(0xFF98, 0x80);
            gime.Write(0xFF99, 0x3D);
            gime.Write(0xFF9D, 192);
            SetPalette(gime, 0, 0, 16, 32, 63);
            machine.Bus.Ram.Fill(value);
            return At(Field(machine, 30), 320, Video(machine).FirstActiveRow);
        }
    }

    /// <summary>
    ///  Four colors at 512 dots ($FF99 $39, 128 bytes a row) and two colors read two bits a dot at 160 bytes ($FF99
    ///  $1C) are quarter-cycle dots too, so show the colors; four colors at 320 dots, half a cycle, show their dots.
    /// </summary>
    /// <param name="resolution">$FF99.</param>
    /// <param name="value">Each byte of the row.</param>
    /// <param name="expected">The color at dot 321 of the 640, 0xRRGGBB.</param>
    [TestMethod]
    [DataRow(0x39, 0xF0, 0x0080FF)]
    [DataRow(0x1C, 0x0F, 0xFF8000)]
    [DataRow(0x15, 0xF0, 0xFFFFFF)]
    public void TwoBitDotsShowColorsOnlyAtAQuarterCycle(int resolution, int value, int expected)
    {
        CocoMachine machine = Machine(rgb: false);
        CocoGime gime = Gime(machine);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, (byte)resolution);
        SetPalette(gime, 0, 0x00, 0x00, 0x00, 0x3F);
        machine.Bus.Ram.Fill((byte)value);
        uint[] frame = Field(machine, 30);
        At(frame, 321, Video(machine).FirstActiveRow).Should().Be(Abgr(expected));
    }

    /// <summary>
    ///  Colored entries mix channel by channel: dots alternating every quarter cycle between palette entries $24 and
    ///  $09 (dark yellow and purple on composite) show the mean of the two in each channel.
    /// </summary>
    [TestMethod]
    public void QuarterCycleColoredEntriesMixByChannel()
    {
        uint yellow = Dot(0xFF);
        uint purple = Dot(0x00);
        uint mixed = Dot(0x55);
        yellow.Should().NotBe(purple);
        for (int shift = 0; shift < 24; shift += 8)
        {
            int expected = (int)((((yellow >> shift) & 0xFF) * 0.5) + (((purple >> shift) & 0xFF) * 0.5) + 0.5);
            ((int)((mixed >> shift) & 0xFF)).Should().Be(expected, $"the channel at bit {shift}");
        }

        static uint Dot(byte value)
        {
            CocoMachine machine = Machine(rgb: false);
            CocoGime gime = Gime(machine);
            gime.Write(0xFF98, 0x80);
            gime.Write(0xFF99, 0x14);
            SetPalette(gime, 0, 0x09, 0x24);
            machine.Bus.Ram.Fill(value);
            return At(Field(machine, 30), 321, Video(machine).FirstActiveRow);
        }
    }

    /// <summary>
    ///  A pattern repeating every four quarter-cycle dots puts the same entry at each phase in every dot's window, so
    ///  all four dots show one color: each color's weighted terms are added in phase order whichever phase its window
    ///  starts on. With the palette $00, $00, $03 and $3F, $BC's entries 2, 3, 3 and 0 are a case where adding them
    ///  in the window's own order instead gives 44 rather than 45 in red for windows starting on phase 2, in the
    ///  blue-red order (the red-blue order shares the code); a solid run keeps its color.
    /// </summary>
    /// <param name="entry2">Palette entry 2, a 6-bit color.</param>
    /// <param name="value">Each byte of the row.</param>
    [TestMethod]
    [DataRow(0x03, 0xBC)]
    [DataRow(0x2D, 0xAA)]
    [DataRow(0x37, 0xAA)]
    public void APatternRepeatingEveryCycleShowsOneColor(int entry2, int value)
    {
        CocoMachine machine = Machine(rgb: false, CocoArtifactColors.BlueRed);
        CocoGime gime = Gime(machine);
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x1D);
        SetPalette(gime, 0, 0x00, 0x00, (byte)entry2, 0x3F);
        machine.Bus.Ram.Fill((byte)value);
        uint[] frame = Field(machine, 30);
        int row = Video(machine).FirstActiveRow;
        uint first = At(frame, 320, row);
        for (int x = 321; x < 324; x++) { At(frame, x, row).Should().Be(first, $"dot {x}"); }
        if (value == 0xAA)
        {
            CocoMachine plain = Machine(rgb: false, CocoArtifactColors.None);
            CocoGime plainGime = Gime(plain);
            plainGime.Write(0xFF98, 0x80);
            plainGime.Write(0xFF99, 0x1D);
            SetPalette(plainGime, 0, 0x00, 0x00, (byte)entry2, 0x3F);
            plain.Bus.Ram.Fill((byte)value);
            first.Should().Be(At(Field(plain, 30), 320, row), "a solid run keeps its color");
        }
    }

    /// <summary>
    ///  A palette write through the bus within a line shows from the dot the beam reaches as the write's cycle ends,
    ///  eight dots a time unit from the picture's start 23 units into the line in the GIME's narrow modes: before it
    ///  the line keeps its color, after it, and on the next line, the new one.
    /// </summary>
    /// <param name="unit">The unit the write's slow cycle starts at.</param>
    [TestMethod]
    [DataRow(40)]
    [DataRow(60)]
    [DataRow(80)]
    public void APaletteWriteShowsFromTheBeamsDot(int unit)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x02);
        gime.Write(0xFF9A, 0x09);
        SetPalette(gime, 0, 0x00);
        bus.Ram.Fill(0x00);
        Video(machine).Reset();
        bus.Tick((30 * CocoTiming.UnitsPerLine) + unit);
        bus.Write(0xFFB0, 0x3F);
        bus.Tick((CocoTiming.UnitsPerLine * 2) - unit);
        uint[] frame = Render(machine);

        // The slow cycle ends two units on; the frame's picture starts 32 dots into the row.
        int x = ((unit + 2) * 8) - 88 - 32;
        int row = 30 + 4;
        At(frame, x - 1, row).Should().Be(Rgb(0x00));
        At(frame, x, row).Should().Be(Rgb(0x3F));
        At(frame, 575, row).Should().Be(Rgb(0x3F));
        At(frame, 64, row - 1).Should().Be(Rgb(0x00), "the line before");
        At(frame, 64, row + 1).Should().Be(Rgb(0x3F), "the line after");
    }

    /// <summary>
    ///  A border write within a line shows from the beam's dot too: the line's left border keeps its color and its
    ///  right border takes the new one.
    /// </summary>
    [TestMethod]
    public void ABorderWriteShowsFromTheBeamsDot()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x02);
        gime.Write(0xFF9A, 0x09);
        bus.Ram.Fill(0x00);
        Video(machine).Reset();
        bus.Tick((10 * CocoTiming.UnitsPerLine) + 50);
        bus.Write(0xFF9A, 0x24);
        bus.Tick(CocoTiming.UnitsPerLine);
        uint[] frame = Render(machine);
        int x = (52 * 8) - 88 - 32;
        At(frame, x - 1, 14).Should().Be(Rgb(0x09));
        At(frame, x, 14).Should().Be(Rgb(0x24));
        At(frame, 30 * 8, 15).Should().Be(Rgb(0x24), "the next line");
    }

    /// <summary>
    ///  In the compatible mode, a color set (CSS) write within a line shows from the beam's dot, 33 VDG clocks after HS
    ///  rises for the picture's start: PMODE 4's color set 1 takes palette entries 10-11 and the white border from
    ///  there.
    /// </summary>
    [TestMethod]
    public void ACompatibleColorSetWriteShowsFromTheBeamsDot()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF90, 0x80);
        SetPalette(gime, 8, 0x12, 0x00, 0x24, 0x00);
        SetVdgMode(bus, 0xF0);
        SetSamMode(bus, 6);
        bus.Ram.Fill(0x00);
        Video(machine).Reset();
        bus.Tick((30 * CocoTiming.UnitsPerLine) + 40);
        bus.Write(0xFF22, 0xF8);
        bus.Tick(CocoTiming.UnitsPerLine);
        uint[] frame = Render(machine);
        int x = (42 * 8) - 36 - 32;
        At(frame, x - 1, 34).Should().Be(Rgb(0x12));
        At(frame, x, 34).Should().Be(Rgb(0x24));
        At(frame, -1, 34).Should().Be(Rgb(0x12), "the left border, green");
        At(frame, 640, 34).Should().Be(Rgb(0x3F), "the right border, white");
    }

    /// <summary>
    ///  The burst phase bit ($FF98 bit 5) takes effect at the next line, even written before the line's picture
    ///  starts: the line's color burst, at its start, sets the phase its colors are decoded against. MAME's gime.cpp
    ///  applies the bit to the whole frame; this records it with each line's start.
    /// </summary>
    /// <param name="unit">The unit the write's slow cycle starts at.</param>
    [TestMethod]
    [DataRow(5)]
    [DataRow(60)]
    public void ABurstPhaseWriteTakesEffectAtTheNextLine(int unit)
    {
        CocoMachine machine = Machine(rgb: false);
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x02);
        SetPalette(gime, 0, 0x01);
        bus.Ram.Fill(0x00);
        Video(machine).Reset();
        bus.Tick((30 * CocoTiming.UnitsPerLine) + unit);
        bus.Write(0xFF98, 0xA0);
        bus.Tick((CocoTiming.UnitsPerLine * 2) - unit);
        uint[] frame = Render(machine);
        At(frame, 64, 34).Should().Be(Abgr(0x004C00));
        At(frame, 575, 34).Should().Be(Abgr(0x004C00));
        At(frame, 64, 35).Should().Be(Abgr(0x5A0E5A));
    }

    /// <summary>
    ///  A write that leaves its value as it was is not kept, as gime.cpp flushes only for a change, so a line that
    ///  rewrites a palette entry many times still shows a later change at its dot.
    /// </summary>
    [TestMethod]
    public void WritesThatChangeNothingAreNotKept()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x02);
        SetPalette(gime, 0, 0x00);
        bus.Ram.Fill(0x00);
        Video(machine).Reset();
        bus.Tick(30 * CocoTiming.UnitsPerLine);
        for (int write = 0; write < 40; write++) { bus.Write(0xFFB0, 0x00); }
        bus.Tick(60);
        bus.Write(0xFFB0, 0x3F);
        bus.Tick(CocoTiming.UnitsPerLine);
        uint[] frame = Render(machine);
        int x = (62 * 8) - 88 - 32;
        At(frame, x - 1, 34).Should().Be(Rgb(0x00));
        At(frame, x, 34).Should().Be(Rgb(0x3F));
    }

    /// <summary>
    ///  In the compatible mode, the VDG's mode bits other than the color set take effect at the line's picture, 33 VDG
    ///  clocks (16.5 units) after HS rises: a write whose cycle ends by then changes the line, its border too, and a
    ///  later one the next line. Here PMODE 4 turns to text, whose border is black. MAME's gime.cpp takes these bits
    ///  as each recording of the line finds them; taking them at the picture's start is Retrocore's simplification.
    /// </summary>
    /// <param name="unit">The unit the write's slow cycle starts at.</param>
    /// <param name="thisLine">Whether the write is in time for the line's picture.</param>
    [TestMethod]
    [DataRow(10, true)]
    [DataRow(14, true)]
    [DataRow(15, false)]
    [DataRow(40, false)]
    public void CompatibleModeBitsTakeEffectAtThePicturesStart(int unit, bool thisLine)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF90, 0x80);
        SetPalette(gime, 8, 0x12, 0x00);
        SetPalette(gime, 12, 0x24, 0x09);
        SetVdgMode(bus, 0xF0);
        SetSamMode(bus, 6);
        bus.Ram.Fill(0x00);
        Video(machine).Reset();
        bus.Tick((30 * CocoTiming.UnitsPerLine) + unit);
        bus.Write(0xFF22, 0x00);
        bus.Tick((CocoTiming.UnitsPerLine * 2) - unit);
        uint[] frame = Render(machine);
        if (thisLine)
        {
            At(frame, 64, 34).Should().NotBe(Rgb(0x12), "text from the picture's start");
            At(frame, -1, 34).Should().Be(Rgb(0x00), "the text border, black");
            At(frame, 640, 34).Should().Be(Rgb(0x00), "the text border, black");
        }
        else
        {
            At(frame, 64, 34).Should().Be(Rgb(0x12), "still PMODE 4's dark color");
            At(frame, 575, 34).Should().Be(Rgb(0x12), "still PMODE 4's dark color");
            At(frame, 640, 34).Should().Be(Rgb(0x12), "still the graphics border");
        }

        At(frame, 640, 35).Should().Be(Rgb(0x00), "the text border, black, on the next line");
    }

    /// <summary>
    ///  $FF99's resolution takes effect at the line's picture, as in gime.cpp, which records the line before a later
    ///  change to it: 46 VDG clocks (23 units) after HS rises in the narrow modes, 30 (15 units) in the wide ones. A
    ///  write whose cycle ends by then changes the line; a later one, the next line. The narrow 2-color mode leaves
    ///  the picture's first 64 dots to the border, where the wide one shows its dots.
    /// </summary>
    /// <param name="from">$FF99 as the line starts.</param>
    /// <param name="to">$FF99 written.</param>
    /// <param name="unit">The unit the write's slow cycle starts at.</param>
    /// <param name="thisLine">Whether the write is in time for the line's picture.</param>
    [TestMethod]
    [DataRow(0x00, 0x04, 20, true)]
    [DataRow(0x00, 0x04, 21, true)]
    [DataRow(0x00, 0x04, 22, false)]
    [DataRow(0x04, 0x00, 12, true)]
    [DataRow(0x04, 0x00, 13, true)]
    [DataRow(0x04, 0x00, 14, false)]
    public void AResolutionWriteTakesEffectAtThePicturesStart(int from, int to, int unit, bool thisLine)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, (byte)from);
        gime.Write(0xFF9A, 0x09);
        SetPalette(gime, 0, 0x00, 0x3F);
        bus.Ram.Fill(0xFF);
        Video(machine).Reset();
        bus.Tick((30 * CocoTiming.UnitsPerLine) + unit);
        bus.Write(0xFF99, (byte)to);
        bus.Tick((CocoTiming.UnitsPerLine * 2) - unit);
        uint[] frame = Render(machine);
        uint Edge(int resolution) => (resolution & 0x04) != 0 ? Rgb(0x3F) : Rgb(0x09);
        At(frame, 10, 34).Should().Be(Edge(thisLine ? to : from));
        At(frame, 10, 35).Should().Be(Edge(to), "the next line");
    }

    /// <summary>
    ///  $FF9F's horizontal offset takes effect at the line's picture, 23 units after HS rises in the narrow modes, as
    ///  gime.cpp, recording the line before a later change, takes it there; a later write shows from the next line.
    /// </summary>
    /// <param name="unit">The unit the write's slow cycle starts at.</param>
    /// <param name="thisLine">Whether the write is in time for the line's picture.</param>
    [TestMethod]
    [DataRow(5, true)]
    [DataRow(21, true)]
    [DataRow(22, false)]
    [DataRow(60, false)]
    public void AHorizontalOffsetWriteTakesEffectAtThePicturesStart(int unit, bool thisLine)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x00);
        SetPalette(gime, 0, 0x00, 0x3F);
        bus.Ram.Fill(0x00);
        for (int row = 0; row < 192; row++) { bus.Ram[(row * 16) + 2] = 0xFF; }
        Video(machine).Reset();
        bus.Tick((30 * CocoTiming.UnitsPerLine) + unit);
        bus.Write(0xFF9F, 0x01);
        bus.Tick((CocoTiming.UnitsPerLine * 2) - unit);
        uint[] frame = Render(machine);
        At(frame, 64, 33).Should().Be(Rgb(0x00), "the line before");
        At(frame, 64, 34).Should().Be(thisLine ? Rgb(0x3F) : Rgb(0x00));
        At(frame, 64, 35).Should().Be(Rgb(0x3F), "the next line");
    }

    /// <summary>
    ///  $FF98's lines per row take effect at the line's picture, when the row advances: eight-line rows cut to one
    ///  before the picture start the second row on this line and the third on the next; after it, the second row on
    ///  the next line. MAME's gime.cpp takes them as its first recording of the line's picture finds them; this is
    ///  Retrocore's simplification.
    /// </summary>
    /// <param name="unit">The unit the write's slow cycle starts at.</param>
    /// <param name="thisLine">Whether the write is in time for the line's picture.</param>
    [TestMethod]
    [DataRow(19, true)]
    [DataRow(21, true)]
    [DataRow(22, false)]
    public void ALinesPerRowWriteTakesEffectAtThePicturesStart(int unit, bool thisLine)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x83);
        gime.Write(0xFF99, 0x00);
        SetPalette(gime, 0, 0x00, 0x3F);
        bus.Ram.Fill(0x00);
        bus.Ram.Slice(16, 16).Fill(0xFF);
        Video(machine).Reset();
        bus.Tick((27 * CocoTiming.UnitsPerLine) + unit);
        bus.Write(0xFF98, 0x80);
        bus.Tick((CocoTiming.UnitsPerLine * 2) - unit);
        uint[] frame = Render(machine);
        int row = Video(machine).FirstActiveRow + 2;
        At(frame, 64, row - 1).Should().Be(Rgb(0x00), "the first row's second line");
        At(frame, 64, row).Should().Be(thisLine ? Rgb(0x3F) : Rgb(0x00));
        At(frame, 64, row + 1).Should().Be(thisLine ? Rgb(0x00) : Rgb(0x3F), "the third row, or the second");
    }

    /// <summary>
    ///  $FF98's graphics bit takes effect at the line's picture too: text written before it changes the line.
    /// </summary>
    /// <param name="unit">The unit the write's slow cycle starts at.</param>
    /// <param name="thisLine">Whether the write is in time for the line's picture.</param>
    [TestMethod]
    [DataRow(21, true)]
    [DataRow(22, false)]
    public void AGraphicsBitWriteTakesEffectAtThePicturesStart(int unit, bool thisLine)
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x00);
        SetPalette(gime, 0, 0x09, 0x3F);

        // Spaces in text, the background; in two-color graphics, the third dot of each byte lit.
        bus.Ram.Fill(0x20);
        Video(machine).Reset();
        bus.Tick((30 * CocoTiming.UnitsPerLine) + unit);
        bus.Write(0xFF98, 0x00);
        bus.Tick((CocoTiming.UnitsPerLine * 2) - unit);
        uint[] frame = Render(machine);
        int x = 64 + (2 * 4) + 1;
        At(frame, x, 33).Should().Be(Rgb(0x3F), "graphics, the line before");
        At(frame, x, 34).Should().Be(thisLine ? Rgb(0x09) : Rgb(0x3F));
        At(frame, x, 35).Should().Be(Rgb(0x09), "text, the next line");
    }

    /// <summary>
    ///  $FF9D-$FF9E's video base is latched as each field starts, as gime.cpp's new_frame latches it: a write within a
    ///  field moves the picture at the next field.
    /// </summary>
    [TestMethod]
    public void AVideoBaseWriteTakesEffectAtTheNextField()
    {
        CocoMachine machine = Machine();
        CocoGime gime = Gime(machine);
        CocoBus bus = machine.Bus;
        gime.Write(0xFF98, 0x80);
        gime.Write(0xFF99, 0x00);
        SetPalette(gime, 0, 0x00, 0x3F);
        bus.Ram.Fill(0x00);
        bus.Ram.Slice(0x800, 0x1000).Fill(0xFF);
        Video(machine).Reset();
        bus.Tick(30 * CocoTiming.UnitsPerLine);
        bus.Write(0xFF9D, 0x01);
        bus.Tick(10 * CocoTiming.UnitsPerLine);
        At(Render(machine), 64, 43).Should().Be(Rgb(0x00), "the field the write is in");
        bus.Tick((CocoTiming.Coco3LinesPerField - 10) * CocoTiming.UnitsPerLine);
        At(Render(machine), 64, 33).Should().Be(Rgb(0x3F), "the next field");
    }

    private static CocoMachine Machine(bool rgb = true, CocoArtifactColors artifacts = CocoArtifactColors.BlueRed) =>
        new(
            new() { Model = CocoModel.Coco3, RgbMonitor = rgb, ArtifactColors = artifacts },
            CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size]));

    private static CocoGime Gime(CocoMachine machine) =>
        machine.Bus.Gime ?? throw new AssertFailedException("A CoCo 3 has a GIME.");

    private static Coco3Video Video(CocoMachine machine) => machine.Bus.RequireCoco3Video();

    // Scans a field from its start to a line, then renders it.
    private static uint[] Field(CocoMachine machine, int lines)
    {
        Video(machine).Reset();
        machine.Bus.Tick(lines * CocoTiming.UnitsPerLine);
        return Render(machine);
    }

    private static void SetPalette(CocoGime gime, int first, params byte[] colors)
    {
        for (int index = 0; index < colors.Length; index++)
        {
            gime.Write((ushort)(0xFFB0 + first + index), colors[index]);
        }
    }

    private static void SetVdgMode(CocoBus bus, byte mode)
    {
        bus.Pia1.Write(3, 0);
        bus.Pia1.Write(2, 0xF8);
        bus.Pia1.Write(3, 4);
        bus.Pia1.Write(2, mode);
    }

    private static void SetSamMode(CocoBus bus, int mode)
    {
        for (int bit = 0; bit < 3; bit++)
        {
            bus.Sam.Write((ushort)(0xFFC0 + (bit * 2) + ((mode >> bit) & 1)));
        }
    }

    // A frame's color for 0xRRGGBB.
    private static uint Abgr(int rgb) =>
        0xFF000000 | (uint)((rgb & 0xFF) << 16) | (uint)(rgb & 0xFF00) | (uint)((rgb >> 16) & 0xFF);

    // A frame's pixel: x from the 640-dot picture's left, row from the frame's top.
    private static uint At(uint[] frame, int x, int row) => frame[(row * Width) + BorderX + x];

    // The 192-line body starts on the frame's row 29, line 25.
    private static uint Pixel(uint[] frame, int x, int line) => frame[((29 + line) * Width) + BorderX + x];

    private static CocoMachine Boot()
    {
        CocoMachine machine = new(
            new() { Model = CocoModel.Coco3, RgbMonitor = true },
            CocoTestRoms.Load(CocoModel.Coco3));

        machine.Run(3 * (ulong)CocoTiming.ClockHertz);
        return machine;
    }

    private static uint[] Render(CocoMachine machine, bool scanned = true)
    {
        Coco3Video video = machine.Bus.RequireCoco3Video();
        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned);
        return MemoryMarshal.Cast<byte, uint>(pixels).ToArray();
    }

    // The RGB monitor's color for a 6-bit value: bits 5 and 2 red, 4 and 1 green, 3 and 0 blue.
    private static uint Rgb(byte color)
    {
        int red = (((color >> 4) & 2) | ((color >> 2) & 1)) * 0x55;
        int green = (((color >> 3) & 2) | ((color >> 1) & 1)) * 0x55;
        int blue = (((color >> 2) & 2) | (color & 1)) * 0x55;
        return 0xFF000000 | (uint)(blue << 16) | (uint)(green << 8) | (uint)red;
    }
}
