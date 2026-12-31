// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  Checks scanner boundaries and lookup graphics without requiring Apple firmware.
/// </summary>
[TestClass]
public class Apple2VideoTests
{
    /// <summary>
    ///  Checks repeated HBL bytes, visible addressing, VBL offsets and the six repeated final lines.
    /// </summary>
    /// <param name="row">The scanline.</param>
    /// <param name="column">The column clock.</param>
    /// <param name="address">The expected fetch address.</param>
    [TestMethod]
    [DataRow(0, 0, 0x468)]
    [DataRow(0, 1, 0x468)]
    [DataRow(0, 24, 0x47F)]
    [DataRow(0, 25, 0x400)]
    [DataRow(0, 64, 0x427)]
    [DataRow(8, 25, 0x480)]
    [DataRow(64, 25, 0x428)]
    [DataRow(128, 25, 0x450)]
    [DataRow(191, 64, 0x7F7)]
    [DataRow(192, 25, 0x478)]
    [DataRow(255, 25, 0x7F8)]
    [DataRow(256, 25, 0x7F8)]
    [DataRow(261, 25, 0x7F8)]
    public void ScannerFetchesBlankingAndVisibleMemory(int row, int column, int address)
    {
        Apple2Bus bus = Bus();
        Advance(bus, row * 65 + column);
        bus.Video.FetchAddress.Should().Be((ushort)address);
        bus.SetRam(auxiliary: false, (ushort)address, value: 0x5A);
        bus.Read(0xC020).Should().Be(0x5A);
        ulong cycles = bus.CycleCount;
        bus.Peek(0xC020).Should().Be(0x5A);
        bus.CycleCount.Should().Be(cycles);
    }

    /// <summary>
    ///  Checks visible HGR addressing on every line, page selection and mixed-mode text fetches.
    /// </summary>
    [TestMethod]
    public void HiresScannerUsesInterleavedRowsAndMixedText()
    {
        Apple2Bus bus = Bus();
        bus.Read(0xC050);
        bus.Read(0xC057);
        Advance(bus, cycles: 25);
        for (int row = 0; row < 192; row++)
        {
            int address = 0x2000 + (row % 8) * 1024 + ((row / 8) % 8) * 128 + (row / 64) * 40;
            bus.Video.FetchAddress.Should().Be((ushort)address);
            bus.Read(0xC055);
            bus.Video.FetchAddress.Should().Be((ushort)(address + 0x2000));
            bus.Write(0xC001, value: 0);
            bus.Video.FetchAddress.Should().Be((ushort)address);
            bus.Write(0xC000, value: 0);
            bus.Read(0xC054);
            bus.Read(0xC053);
            bus.Video.FetchAddress.Should().Be(row < 160 ? (ushort)address : (ushort)(address - 0x2000 - (row % 8) * 1024 + 0x400));
            bus.Read(0xC052);
            Advance(bus, cycles: 65);
        }
    }

    /// <summary>
    ///  Checks exact beam wraparound and inverted VBL status.
    /// </summary>
    [TestMethod]
    public void BeamAndVerticalBlankUseAnExactFrameBudget()
    {
        Apple2Bus bus = Bus();
        bus.Video.Beam.HorizontalBlank.Should().BeTrue();
        Advance(bus, cycles: 25);
        bus.Video.Beam.HorizontalBlank.Should().BeFalse();
        Advance(bus, 192 * 65 - 25);
        bus.Video.Beam.VerticalBlank.Should().BeTrue();
        (bus.Read(0xC019) & 128).Should().Be(0);
        Advance(bus, 70 * 65);
        bus.Video.Beam.Should().Be(new Apple2Beam(0, 0, 0));
        (bus.Read(0xC019) & 128).Should().Be(128);
    }

    /// <summary>
    ///  Checks lo-res nibbles, page selection, 80STORE and auxiliary colour phase.
    /// </summary>
    [TestMethod]
    public void LoresAndDoubleLoresSelectPhysicalVideoMemory()
    {
        Apple2Bus bus = Bus();
        bus.Read(0xC050);
        bus.SetRam(auxiliary: false, address: 0x400, value: 0xF1);
        bus.SetRam(auxiliary: true, address: 0x400, value: 0xF1);
        byte[] pixels = bus.Video.RenderBitmap();
        Pixel(pixels, x: 0, y: 0).Should().Equal(221, 0, 51, 255);
        Pixel(pixels, x: 0, y: 4).Should().Equal(255, 255, 255, 255);
        bus.Read(0xC055);
        Pixel(bus.Video.RenderBitmap(), x: 0, y: 0).Should().Equal(0, 0, 0, 255);
        bus.Write(0xC001, value: 0);
        bus.Write(0xC00D, value: 0);
        bus.Peek(0xC05E);
        bus.Switches.Should().NotHaveFlag(Apple2Switches.DoubleHiRes);
        bus.Read(0xC05E);
        pixels = bus.Video.RenderBitmap();
        Pixel(pixels, x: 0, y: 0).Should().Equal(0, 0, 153, 255);
        Pixel(pixels, x: 7, y: 0).Should().Equal(221, 0, 51, 255);
        bus.Write(0xC05F, value: 0);
        bus.Switches.Should().NotHaveFlag(Apple2Switches.DoubleHiRes);
    }

    /// <summary>
    ///  Checks mixed text, 80-column character ordering and flash phase against current RAM.
    /// </summary>
    [TestMethod]
    public void MixedGraphicsRetainTextAndFlash()
    {
        byte[] characters = new byte[4096];
        Array.Fill(characters, (byte)255);
        characters[0x81 * 8] = 254;
        characters[1 * 8] = 255;
        Apple2Bus bus = new(new Apple2Roms(new byte[16384], characters));
        bus.Read(0xC050);
        bus.Read(0xC053);
        bus.SetRam(auxiliary: false, address: 0x650, value: 0x41);
        Pixel(bus.Video.RenderBitmap(), x: 0, y: 160).Should().Equal(182, 243, 182, 255);
        Advance(bus, 65 * 4203);
        Pixel(bus.Video.RenderBitmap(), x: 0, y: 160).Should().Equal(16, 21, 16, 255);
        bus.Write(0xC00F, value: 0);
        Pixel(bus.Video.RenderBitmap(), x: 0, y: 160).Should().Equal(16, 21, 16, 255);
    }

    /// <summary>
    ///  Checks captured fetches are not retroactively changed by RAM writes or page switches.
    /// </summary>
    [TestMethod]
    public void ScannedFrameRetainsMidLineMemoryAndModeChanges()
    {
        Apple2Bus bus = Bus();
        bus.Read(0xC050);
        bus.SetRam(auxiliary: false, address: 0x400, value: 1);
        bus.SetRam(auxiliary: false, address: 0x801, value: 15);
        Advance(bus, cycles: 25);
        bus.Video.ScanCycle();
        bus.Tick();
        bus.SetRam(auxiliary: false, address: 0x400, value: 0);
        bus.Read(0xC055);
        bus.Video.ScanCycle();
        byte[] pixels = bus.Video.RenderScannedBitmap();
        Pixel(pixels, x: 0, y: 0).Should().Equal(221, 0, 51, 255);
        Pixel(pixels, x: 14, y: 0).Should().Equal(255, 255, 255, 255);
        Pixel(bus.Video.RenderBitmap(), x: 0, y: 0).Should().Equal(0, 0, 0, 255);
    }

    /// <summary>
    ///  Checks that the cells captured late are those that a scanner reads on each cycle, and the floating bus too, with
    ///  random writes to the display's pages and beside them, by the processor and the debugger, and random switches.
    /// </summary>
    /// <param name="seed">The random numbers' seed.</param>
    /// <param name="spacing">The cycles between accesses, on average.</param>
    [TestMethod]
    [DataRow(1, 3)]
    [DataRow(2, 40)]
    [DataRow(3, 3000)]
    [DataRow(4, 60_000)]
    public void CellsCapturedLateAreThoseOfEachCycle(int seed, int spacing)
    {
        Random random = new(seed);
        Apple2Bus bus = Bus();
        byte[] main = new byte[40 * Apple2Video.Height];
        byte[] auxiliary = new byte[main.Length];
        Apple2Switches[] switches = new Apple2Switches[main.Length];
        bool[] flash = new bool[main.Length];
        int accesses = 0;
        int cycles = Math.Max(4 * Apple2Video.CyclesPerFrame, 40 * spacing);
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            int line = cycle / 65 % 262;
            int cell = (cycle % 65) - 25;
            ushort address = ScannedAddress(line, cycle % 65, bus.Switches);
            byte fetched = bus.MainMemory[address];
            if (line < Apple2Video.Height && cell >= 0)
            {
                int index = (line * 40) + cell;
                main[index] = fetched;
                auxiliary[index] = bus.AuxiliaryMemory[address];
                switches[index] = bus.Switches;
                flash[index] = cycle / (65 * 4203) % 2 != 0;
            }

            bus.Video.ScanCycle();
            if (random.Next(spacing) == 0)
            {
                accesses++;
                int place = random.Next(0x6000);
                byte value = (byte)random.Next(256);
                switch (random.Next(8))
                {
                    case 0 or 1 or 2:
                        bus.Write((ushort)place, value);
                        break;
                    case 3:
                        bus.SetRam(random.Next(2) == 0, (ushort)place, value);
                        break;
                    case 4:
                        bus.PokeArea(s_ramAreas[random.Next(2)], (ushort)place, value);
                        break;
                    case 5:
                        bus.Write((ushort)(0xC000 + random.Next(16)), value);
                        break;
                    default:
                        bus.Read((ushort)(0xC050 + random.Next(8))).Should().Be(fetched, $"cycle {cycle}");
                        break;
                }

                bus.Video.FloatingBus.Should().Be(fetched, $"cycle {cycle}");
                bus.Video.FetchAddress.Should().Be(address, $"cycle {cycle}");
            }

            bus.Tick();
            if (cycle % 9973 == 0 || cycle == cycles - 1)
            {
                Apple2Video.Snapshot scanned = bus.Video.CaptureState();
                scanned.Main.AsSpan().SequenceEqual(main).Should().BeTrue($"main memory by cycle {cycle}");
                scanned.Auxiliary.AsSpan().SequenceEqual(auxiliary).Should().BeTrue($"auxiliary memory by cycle {cycle}");
                scanned.Switches.AsSpan().SequenceEqual(switches).Should().BeTrue($"the switches by cycle {cycle}");
                scanned.Flash.AsSpan().SequenceEqual(flash).Should().BeTrue($"the flash by cycle {cycle}");
            }
        }

        accesses.Should().BeGreaterThan(10);
    }

    private static readonly Apple2MemoryArea[] s_ramAreas = [Apple2MemoryArea.MainRam, Apple2MemoryArea.AuxiliaryRam];

    // Where the scanner reads, worked out apart from the video's table.
    private static ushort ScannedAddress(int line, int clock, Apple2Switches switches)
    {
        bool blank = line >= Apple2Video.Height;
        int vertical = line >= 256 ? line - 198 : blank ? line - 192 : line;
        int horizontal = (clock == 0 ? 1 : clock) - 25 - (blank ? 8 : 0);
        int start = (((vertical >> 3) & 7) * 128) + ((vertical >> 6) * 40);
        int low = (start & ~127) | ((start + horizontal) & 127);
        bool mixed = (switches & Apple2Switches.Mixed) != 0 && vertical >= 160 && vertical < 192;
        bool text = mixed || (switches & Apple2Switches.Text) != 0;
        bool hires = (switches & Apple2Switches.HiRes) != 0 && !text;
        int page = (switches & Apple2Switches.Page2) != 0 && (switches & Apple2Switches.Store80) == 0 ? 2 : 1;
        return (ushort)(hires ? (page * 0x2000) + low + ((vertical & 7) * 1024) : (page * 0x400) + low);
    }

    /// <summary>
    ///  Checks a CPU soft-switch access cannot replace the byte already fetched on its clock.
    /// </summary>
    [TestMethod]
    public void FloatingBusRetainsThePreCpuFetchOnAModeSwitch()
    {
        Apple2Bus bus = Bus();
        bus.Read(0xC057);
        bus.SetRam(auxiliary: false, address: 0x400, value: 0x11);
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x22);
        Advance(bus, cycles: 25);
        bus.Video.ScanCycle();
        bus.Read(0xC050).Should().Be(0x11);
        bus.Video.FetchAddress.Should().Be(0x400);
        bus.Tick();
        bus.Video.FetchAddress.Should().Be(0x2001);
    }

    /// <summary>
    ///  Captures a flash transition on its first visible clock without changing cells not yet scanned.
    /// </summary>
    [TestMethod]
    public void ScannedFlashChangesOnTheFirstFetchAfterItsClockBoundary()
    {
        byte[] characters = new byte[4096];
        Array.Fill(characters, (byte)255);
        characters[0x81 * 8 + 3] = 254;
        Apple2Bus bus = new(new Apple2Roms(new byte[16384], characters));
        bus.SetRam(auxiliary: false, address: 0x480, value: 0x41);
        bus.SetRam(auxiliary: false, address: 0x481, value: 0x41);
        Advance(bus, 65 * 4203 + 25);
        Pixel(bus.Video.RenderScannedBitmap(), x: 0, y: 11).Should().Equal(182, 243, 182, 255);
        bus.Video.ScanCycle();
        byte[] pixels = bus.Video.RenderScannedBitmap();
        Pixel(pixels, x: 0, y: 11).Should().Equal(16, 21, 16, 255);
        Pixel(pixels, x: 14, y: 11).Should().Equal(182, 243, 182, 255);
        bus.Tick();
        bus.Video.ScanCycle();
        Pixel(bus.Video.RenderScannedBitmap(), x: 14, y: 11).Should().Equal(16, 21, 16, 255);
    }

    /// <summary>
    ///  Checks HGR phase colours, adjacent white bits and a half-dot high-bit delay.
    /// </summary>
    [TestMethod]
    public void HiresUsesParityDelayAndAdjacentWhitePixels()
    {
        Apple2Bus bus = Bus();
        bus.Read(0xC050);
        bus.Read(0xC057);
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x81);
        byte[] pixels = bus.Video.RenderBitmap();
        Pixel(pixels, x: 0, y: 0).Should().Equal(0, 0, 0, 255);
        Pixel(pixels, x: 1, y: 0).Should().Equal(1, 150, 255, 255);
        bus.SetRam(auxiliary: false, address: 0x2000, value: 3);
        Pixel(bus.Video.RenderBitmap(), x: 0, y: 0).Should().Equal(255, 255, 255, 255);
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0xC0);
        Pixel(bus.Video.RenderBitmap(), x: 14, y: 0).Should().Equal(0, 0, 0, 255);
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x40);
        bus.SetRam(auxiliary: false, address: 0x2001, value: 0x80);
        Pixel(bus.Video.RenderBitmap(), x: 14, y: 0).Should().Equal(255, 1, 255, 255);
    }

    /// <summary>
    ///  Checks that where a scanned line changes from text to hi-res partway, the RGB monitor's first hi-res dot keeps
    ///  its color: the text column's byte is not read as hi-res dots.
    /// </summary>
    [TestMethod]
    public void RgbHiresStartsCleanAfterMidLineText()
    {
        Apple2Bus bus = Bus();
        bus.Video.Monitor = Apple2Monitor.ColorRgb;
        bus.Read(0xC051);
        bus.Read(0xC057);

        // Column 0 is fetched as text, a character code with bit 6 set; column 1 as hi-res, its lone dot 7 lit.
        bus.SetRam(auxiliary: false, address: 0x400, value: 0xC0);
        bus.SetRam(auxiliary: false, address: 0x2001, value: 0x01);
        Advance(bus, cycles: 25);
        bus.Video.ScanCycle();
        bus.Tick();
        bus.Read(0xC050);
        bus.Video.ScanCycle();

        byte[] pixels = bus.Video.RenderScannedBitmap();
        Pixel(pixels, x: 14, y: 0).Should().Equal(17, 221, 0, 255);
        Pixel(pixels, x: 15, y: 0).Should().Equal(17, 221, 0, 255);
    }

    /// <summary>
    ///  Checks that where a scanned line changes from hi-res to text partway, the RGB monitor's last hi-res dot keeps
    ///  its color: the text column's byte is not read as hi-res dots.
    /// </summary>
    [TestMethod]
    public void RgbHiresEndsCleanBeforeMidLineText()
    {
        Apple2Bus bus = Bus();
        bus.Video.Monitor = Apple2Monitor.ColorRgb;
        bus.Read(0xC050);
        bus.Read(0xC057);

        // Column 0 is fetched as hi-res, its lone dot 6 lit; column 1 as text, a character code with bit 0 set.
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x40);
        bus.SetRam(auxiliary: false, address: 0x401, value: 0x01);
        Advance(bus, cycles: 25);
        bus.Video.ScanCycle();
        bus.Tick();
        bus.Read(0xC051);
        bus.Video.ScanCycle();

        byte[] pixels = bus.Video.RenderScannedBitmap();
        Pixel(pixels, x: 12, y: 0).Should().Equal(221, 34, 221, 255);
        Pixel(pixels, x: 13, y: 0).Should().Equal(221, 34, 221, 255);
    }

    /// <summary>
    ///  Checks that where a scanned line changes between text and hi-res partway, the composite monitor reads only
    ///  hi-res columns as hi-res dots: the boundary dots keep their colors, and a delayed byte carries over no dot from
    ///  a text column before it.
    /// </summary>
    [TestMethod]
    public void CompositeHiresIgnoresMidLineTextNeighbours()
    {
        byte[] green = [1, 255, 1, 255];
        byte[] violet = [255, 1, 255, 255];
        byte[] black = [0, 0, 0, 255];

        // Text, a character code with bit 6 set, then hi-res with its lone dot 7 lit: green, not white.
        byte[] pixels = ScanModeChange(textFirst: true, (0x400, 0xC0), (0x2001, 0x01));
        Pixel(pixels, x: 14, y: 0).Should().Equal(green);
        Pixel(pixels, x: 15, y: 0).Should().Equal(green);

        // Text, bit 6 set, then a delayed hi-res byte with no dots: no dot carried over into its first half dot.
        pixels = ScanModeChange(textFirst: true, (0x400, 0x40), (0x2001, 0x80));
        Pixel(pixels, x: 14, y: 0).Should().Equal(black);

        // Hi-res with its lone dot 6 lit, then text, a character code with bit 0 set: violet, not white.
        pixels = ScanModeChange(textFirst: false, (0x2000, 0x40), (0x401, 0x01));
        Pixel(pixels, x: 12, y: 0).Should().Equal(violet);
        Pixel(pixels, x: 13, y: 0).Should().Equal(violet);
    }

    /// <summary>
    ///  Checks that where a scanned line changes from text to hi-res partway, a monochrome monitor's delayed hi-res byte
    ///  carries over no dot from the text column before it, while one after a hi-res column does.
    /// </summary>
    [TestMethod]
    public void MonochromeHiresCarriesNoDotFromMidLineText()
    {
        byte[] white = [240, 240, 240, 255];
        byte[] black = [0, 0, 0, 255];

        // Text, a character code with bit 6 set, then a delayed hi-res byte with no dots: its first half dot is dark.
        byte[] pixels = ScanModeChange(textFirst: true, Apple2Monitor.White, (0x400, 0x40), (0x2001, 0x80));
        Pixel(pixels, x: 14, y: 0).Should().Equal(black);

        // Both columns hi-res: the previous column's dot 6 carries over into the delayed byte's first half dot.
        Apple2Bus bus = Bus();
        bus.Video.Monitor = Apple2Monitor.White;
        bus.Read(0xC050);
        bus.Read(0xC057);
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x40);
        bus.SetRam(auxiliary: false, address: 0x2001, value: 0x80);
        Pixel(bus.Video.RenderBitmap(), x: 14, y: 0).Should().Equal(white);
    }

    // Scans line 0's first column in one mode and its second in the other, text and hi-res, after writing the given
    // main memory bytes.
    private static byte[] ScanModeChange(bool textFirst, params (ushort Address, byte Value)[] memory) =>
        ScanModeChange(textFirst, Apple2Monitor.Color, memory);

    private static byte[] ScanModeChange(
        bool textFirst,
        Apple2Monitor monitor,
        params (ushort Address, byte Value)[] memory)
    {
        Apple2Bus bus = Bus();
        bus.Video.Monitor = monitor;
        foreach ((ushort address, byte value) in memory)
        {
            bus.SetRam(auxiliary: false, address, value);
        }

        bus.Read(0xC057);
        bus.Read(textFirst ? (ushort)0xC051 : (ushort)0xC050);
        Advance(bus, cycles: 25);
        bus.Video.ScanCycle();
        bus.Tick();
        bus.Read(textFirst ? (ushort)0xC050 : (ushort)0xC051);
        bus.Video.ScanCycle();
        return bus.Video.RenderScannedBitmap();
    }

    /// <summary>
    ///  Checks the RGB monitor's hi-res has no fringing: a run of lit dots is white to its exact edges, alternate dots
    ///  fill solid with their color, a lone dot is its color, a gap between white runs is black, there is no half-dot
    ///  delay, and text is white.
    /// </summary>
    [TestMethod]
    public void RgbHiresDrawsWithoutFringing()
    {
        Apple2Bus bus = Bus();
        bus.Video.Monitor = Apple2Monitor.ColorRgb;
        bus.Read(0xC050);
        bus.Read(0xC057);
        byte[] violet = [221, 34, 221, 255];
        byte[] white = [255, 255, 255, 255];
        byte[] black = [0, 0, 0, 255];

        // Bit 0 alone: a violet dot at x 0 and 1, and black after.
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x01);
        byte[] pixels = bus.Video.RenderBitmap();
        Pixel(pixels, x: 0, y: 0).Should().Equal(violet);
        Pixel(pixels, x: 1, y: 0).Should().Equal(violet);
        Pixel(pixels, x: 2, y: 0).Should().Equal(black);

        // Bit 7 makes it blue, still from x 0: no half-dot delay.
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x81);
        Pixel(bus.Video.RenderBitmap(), x: 0, y: 0).Should().Equal(34, 34, 255, 255);

        // HCOLOR=2's alternate dots fill solid violet, with no black stripes, and stop where they end.
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x55);
        pixels = bus.Video.RenderBitmap();
        for (int x = 0; x < 14; x++)
        {
            Pixel(pixels, x, y: 0).Should().Equal(violet, "x {0} is inside the violet run", x);
        }

        Pixel(pixels, x: 14, y: 0).Should().Equal(black);

        // A run of lit dots is white to its edges, with no colored dot at either end: dots 0 to 7, x 0 to 15.
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x7F);
        bus.SetRam(auxiliary: false, address: 0x2001, value: 0x01);
        pixels = bus.Video.RenderBitmap();
        for (int x = 0; x < 16; x++)
        {
            Pixel(pixels, x, y: 0).Should().Equal(white, "x {0} is inside the white run", x);
        }

        Pixel(pixels, x: 16, y: 0).Should().Equal(black);

        // Two neighbouring dots are white even across a pair's boundary.
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x06);
        bus.SetRam(auxiliary: false, address: 0x2001, value: 0x00);
        pixels = bus.Video.RenderBitmap();
        Pixel(pixels, x: 1, y: 0).Should().Equal(black);
        Pixel(pixels, x: 2, y: 0).Should().Equal(white);
        Pixel(pixels, x: 5, y: 0).Should().Equal(white);
        Pixel(pixels, x: 6, y: 0).Should().Equal(black);

        // The dark dot between two white runs (11011) stays black; only a gap between lone dots takes their color.
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x1B);
        pixels = bus.Video.RenderBitmap();
        Pixel(pixels, x: 2, y: 0).Should().Equal(white);
        Pixel(pixels, x: 4, y: 0).Should().Equal(black);
        Pixel(pixels, x: 5, y: 0).Should().Equal(black);
        Pixel(pixels, x: 6, y: 0).Should().Equal(white);

        // A lone odd dot is green, or orange with bit 7 of its own byte.
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x02);
        Pixel(bus.Video.RenderBitmap(), x: 2, y: 0).Should().Equal(17, 221, 0, 255);
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x00);
        bus.SetRam(auxiliary: false, address: 0x2001, value: 0x81);
        Pixel(bus.Video.RenderBitmap(), x: 14, y: 0).Should().Equal(255, 102, 0, 255);

        // Text is white, not the composite monitor's phosphor; the blank test ROM lights every dot.
        bus.Read(0xC051);
        Pixel(bus.Video.RenderBitmap(), x: 0, y: 0).Should().Equal(255, 255, 255, 255);
    }

    /// <summary>
    ///  Checks reusable host buffers produce identical output with no frame allocation.
    /// </summary>
    [TestMethod]
    public void CallerOwnedFramesAreIdenticalAndAllocationFree()
    {
        Apple2Bus bus = Bus();
        bus.Read(0xC050);
        bus.Read(0xC057);
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0x81);
        byte[] pixels = new byte[560 * 192 * 4];
        bus.Video.RenderBitmap(pixels);
        pixels.Should().Equal(bus.Video.RenderBitmap());
        bus.Video.RenderScannedBitmap(pixels);
        pixels.Should().Equal(bus.Video.RenderScannedBitmap());
        Allocations.During(Render).Should().Be(0);
        Action invalid = () => bus.Video.RenderBitmap(new byte[1]);
        invalid.Should().Throw<ArgumentException>();

        void Render()
        {
            for (int pass = 0; pass < 2; pass++)
            {
                bus.Video.RenderBitmap(pixels);
                bus.Video.RenderScannedBitmap(pixels);
            }
        }
    }

    /// <summary>
    ///  A monochrome monitor shows double hi-res one dot per bit, the auxiliary byte's seven then the main byte's, lit in
    ///  its phosphor's color, where a color monitor groups four dots into one color.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    /// <param name="red">The phosphor's red.</param>
    /// <param name="green">Its green.</param>
    /// <param name="blue">Its blue.</param>
    [TestMethod]
    [DataRow(Apple2Monitor.White, 240, 240, 240)]
    [DataRow(Apple2Monitor.Green, 51, 255, 102)]
    [DataRow(Apple2Monitor.Amber, 255, 176, 0)]
    public void MonochromeShowsEveryDoubleHiresDot(Apple2Monitor monitor, int red, int green, int blue)
    {
        Apple2Bus bus = Bus();
        foreach (ushort address in (ReadOnlySpan<ushort>)[0xC050, 0xC057, 0xC05E]) { bus.Read(address); }
        bus.Write(0xC00D, value: 0);                                  // 80 columns, for double hi-res
        bus.SetRam(auxiliary: true, address: 0x2000, value: 0b0000101);   // dots 0 and 2
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0b1000000);  // dot 13
        bus.Video.Monitor = monitor;
        byte[] pixels = bus.Video.RenderBitmap();
        byte[] lit = [(byte)red, (byte)green, (byte)blue, 255];
        byte[] dark = [0, 0, 0, 255];
        for (int dot = 0; dot < 14; dot++)
        {
            Pixel(pixels, dot, y: 0).Should().Equal(dot is 0 or 2 or 13 ? lit : dark, $"dot {dot}");
        }
    }

    /// <summary>
    ///  A solid double lo-res color is one pattern of four dots right along the line, as in double hi-res: the main memory's
    ///  seven go on from the auxiliary memory's, whose color has its bits turned one place. a2audit shows the two alike.
    /// </summary>
    [TestMethod]
    public void MonochromeShowsDoubleLoresAsOnePattern()
    {
        Apple2Bus bus = Bus();
        foreach (ushort address in (ReadOnlySpan<ushort>)[0xC050, 0xC056, 0xC05E]) { bus.Read(address); }
        bus.Write(0xC00D, value: 0);
        bus.Video.Monitor = Apple2Monitor.White;
        for (int color = 0; color < 16; color++)
        {
            int turned = (color >> 1) | ((color & 1) << 3);
            for (ushort address = 0x400; address < 0x428; address++)
            {
                bus.SetRam(auxiliary: true, address, value: (byte)turned);
                bus.SetRam(auxiliary: false, address, value: (byte)color);
            }

            byte[] pixels = bus.Video.RenderBitmap();
            for (int dot = 0; dot < Apple2Video.Width; dot++)
            {
                (Pixel(pixels, dot, y: 0)[0] != 0).Should().Be(((turned >> (dot & 3)) & 1) != 0, $"color {color}, dot {dot}");
            }
        }
    }

    /// <summary>
    ///  On a monochrome monitor a hi-res bit is two dots, a half bit later with the byte's high bit set.
    /// </summary>
    [TestMethod]
    public void MonochromeShowsHiresBitsAsDotPairs()
    {
        Apple2Bus bus = Bus();
        bus.Read(0xC050);
        bus.Read(0xC057);
        bus.SetRam(auxiliary: false, address: 0x2000, value: 0b0000001);
        bus.SetRam(auxiliary: false, address: 0x2001, value: 0b1000_0001);
        bus.Video.Monitor = Apple2Monitor.White;
        byte[] pixels = bus.Video.RenderBitmap();
        bool Lit(int x) => Pixel(pixels, x, y: 0)[0] != 0;
        Enumerable.Range(0, 4).Select(Lit).Should().Equal(true, true, false, false);
        Enumerable.Range(14, 4).Select(Lit).Should().Equal(false, true, true, false);
    }

    /// <summary>
    ///  A solid area is the same color on every color monitor, lo-res and hi-res.
    /// </summary>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow(Apple2Monitor.Composite)]
    [DataRow(Apple2Monitor.Television)]
    public void CompositeKeepsSolidColors(Apple2Monitor monitor)
    {
        Apple2Bus bus = Bus();
        bus.Read(0xC050);
        for (int color = 0; color < 16; color++)
        {
            for (int column = 0; column < 40; column++)
            {
                bus.SetRam(auxiliary: false, (ushort)(0x400 + column), (byte)(color * 0x11));
            }

            bus.Video.Monitor = Apple2Monitor.Color;
            byte[] plain = Pixel(bus.Video.RenderBitmap(), x: 280, y: 0);
            bus.Video.Monitor = monitor;
            Near(Pixel(bus.Video.RenderBitmap(), x: 280, y: 0), plain, $"lo-res {color}");
        }

        // Every other dot, which Color shows as lit and dark stripes.
        bus.Read(0xC057);
        foreach ((byte even, byte odd) in ((byte, byte)[])[(0x55, 0x2A), (0x2A, 0x55), (0xD5, 0xAA), (0xAA, 0xD5)])
        {
            for (int column = 0; column < 40; column++)
            {
                bus.SetRam(auxiliary: false, (ushort)(0x2000 + column), (column & 1) == 0 ? even : odd);
            }

            bus.Video.Monitor = Apple2Monitor.Color;
            byte[] striped = bus.Video.RenderBitmap();
            byte[] lit = Enumerable.Range(280, 4)
                .Select(x => Pixel(striped, x, y: 0))
                .First(pixel => !pixel.SequenceEqual((byte[])[0, 0, 0, 255]));

            bus.Video.Monitor = monitor;
            byte[] solid = bus.Video.RenderBitmap();
            for (int x = 280; x < 300; x++) { Near(Pixel(solid, x, y: 0), lit, $"hi-res {even:X2}, dot {x}"); }
        }

        static void Near(byte[] pixel, byte[] expected, string because)
        {
            for (int part = 0; part < 4; part++)
            {
                ((int)pixel[part]).Should().BeInRange(expected[part] - 1, expected[part] + 1, because);
            }
        }
    }

    /// <summary>
    ///  The composite monitor leaves text, lone dots and white as they are on a color monitor. A television does so for
    ///  a screen of text, which has no color burst, but not on a revision 0 board or for mixed mode's text.
    /// </summary>
    [TestMethod]
    public void OnlyTelevisionFringesText()
    {
        Apple2Bus bus = Bus();
        bus.SetRam(auxiliary: false, address: 0x2001, value: 0x01);
        bus.SetRam(auxiliary: false, address: 0x2003, value: 0x7F);
        bus.SetRam(auxiliary: false, address: 0x2005, value: 0x15);
        byte[] Shown(Apple2Monitor monitor)
        {
            bus.Video.Monitor = monitor;
            return bus.Video.RenderBitmap();
        }

        Shown(Apple2Monitor.Composite).Should().Equal(Shown(Apple2Monitor.Color));
        byte[] text = Shown(Apple2Monitor.Color);
        byte[] television = Shown(Apple2Monitor.Television);
        television.Zip(text).Should().OnlyContain(pair => Math.Abs(pair.First - pair.Second) <= 1);
        bus.Video.Revision0 = true;
        Shown(Apple2Monitor.Television).Should().NotEqual(television);
        Shown(Apple2Monitor.Composite).Should().Equal(text);
        bus.Video.Revision0 = false;

        foreach (ushort address in (ReadOnlySpan<ushort>)[0xC050, 0xC053, 0xC057]) { bus.Read(address); }
        byte[] mixed = Shown(Apple2Monitor.Color);
        Shown(Apple2Monitor.Composite).Should().Equal(mixed);
        const int textStart = 160 * Apple2Video.Width * 4;
        Shown(Apple2Monitor.Television)[textStart..].Should().NotEqual(television[textStart..]);
    }

    /// <summary>
    ///  The monitor is one of those there are.
    /// </summary>
    [TestMethod]
    public void MonitorRejectsAnUnknownValue()
    {
        Action set = () => Bus().Video.Monitor = (Apple2Monitor)9;
        set.Should().Throw<ArgumentOutOfRangeException>();
    }

    private static byte[] Pixel(byte[] pixels, int x, int y)
    {
        int start = (y * 560 + x) * 4;
        return pixels[start..(start + 4)];
    }

    private static Apple2Bus Bus() => new(new Apple2Roms(new byte[16384], new byte[4096]));
    private static void Advance(Apple2Bus bus, int cycles)
    {
        for (int i = 0; i < cycles; i++) { bus.Tick(); }
    }
}
