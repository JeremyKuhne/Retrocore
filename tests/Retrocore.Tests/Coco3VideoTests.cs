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
        bus.Tick(25 * CocoTiming.UnitsPerLine);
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
        int top = 12 + ((225 - machine.Bus.RequireCoco3Video().ActiveLines) / 2);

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
        int top = 12 + ((225 - machine.Bus.RequireCoco3Video().ActiveLines) / 2);
        frame[((top + 100) * Width) + BorderX + 320].Should().Be(Rgb(36));
        gime.Palette(5).Should().Be(36);
    }

    /// <summary>
    ///  Palette writes affect the next captured line, never dots or lines already captured.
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
        bus.Tick(25 * CocoTiming.UnitsPerLine);
        int x = mode == 2 ? 64 : 0;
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

    private static uint Pixel(uint[] frame, int x, int line) => frame[((28 + line) * Width) + BorderX + x];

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
