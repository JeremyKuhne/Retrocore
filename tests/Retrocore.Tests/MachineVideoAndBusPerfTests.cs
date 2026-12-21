// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple3;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  Exactness, pixel-for-pixel reference parity, snapshot synchronization, and zero-allocation regression tests for
///  the optimized <see cref="Trs80Video"/>, <see cref="Trs80Model3Video"/>, <see cref="Coco3Video"/>,
///  <see cref="CocoBus"/>, <see cref="Apple3Video"/>, and <see cref="Apple3Bus"/> hot paths.
/// </summary>
[TestClass]
public sealed class MachineVideoAndBusPerfTests
{
    private static readonly ushort[] s_apple3Palette =
    [
        0x000, 0x505, 0x009, 0xD2D, 0x072, 0xAAA, 0x22F, 0x6AF,
        0x850, 0xF60, 0x555, 0xF9F, 0x1D0, 0xEE0, 0x4ED, 0xFFF,
        0x000, 0xD03, 0x009, 0xD2D, 0x072, 0x555, 0x22F, 0x6AF,
        0x850, 0xF60, 0xAAA, 0xF98, 0x1D0, 0xFF0, 0x4F9, 0xFFF,
    ];

    /// <summary>
    ///  Verifies <see cref="Trs80Video"/> incremental beam counters (including mid-frame snapshot capture/restore and
    ///  CPU snow disturbance) and <see cref="Trs80Model3Video"/> cell-level rendering across all 256 codes and Model
    ///  3/4 modes against <see cref="Trs80Model3Video.IsLit"/> with zero heap allocations.
    /// </summary>
    [TestMethod]
    public void Trs80VideosPreserveExactPixelsAndSnapshotsWithZeroAllocations()
    {
        Random random = new(1977);
        byte[] cg1 = new byte[Trs80Roms.CharacterGeneratorSize];
        random.NextBytes(cg1);
        Trs80Video model1Video = new(cg1, lowercase: true) { Snow = true };
        for (int i = 0; i < 0x400; i++)
        {
            model1Video.Write(i, (byte)i);
        }

        // Put blank 2x3 graphics block (0x80 = all dark) at cell (row = 1, col = 17) so snow byte 0xBF (all lit) on
        // visible scanline 14 (row 1, lineInRow 2), column 17 stands out cleanly against scanline 13.
        model1Video.Write(Trs80Video.Columns + 17, 0x80);

        // Advance to mid-visible scanline (frame line 50 = visible line 14, column 17), capture snapshot, advance
        // further, restore snapshot, inject snow, and verify exact scanned snow pixels and frame completion timing.
        int targetTick = ((36 + 14) * Trs80Timing.CyclesPerLine) + 17;
        for (int tick = 0; tick < targetTick; tick++)
        {
            model1Video.Tick();
        }

        model1Video.CycleInFrame.Should().Be(targetTick);
        Trs80Video.Snapshot midSnapshot = model1Video.CaptureState();

        for (int tick = targetTick; tick < Trs80Timing.CyclesPerFrame; tick++)
        {
            model1Video.Tick();
        }

        model1Video.CycleInFrame.Should().Be(0);
        model1Video.Frames.Should().Be(1UL);

        // Restore mid-frame snapshot and verify _scanLine / _cycleInLine resynchronized cleanly.
        model1Video.RestoreState(midSnapshot);
        model1Video.CpuWrite(1, 0xBF); // Disturbs (visible line = 14, column = 17) at restored beam position
        for (int tick = targetTick; tick < Trs80Timing.CyclesPerFrame; tick++)
        {
            model1Video.Tick();
        }

        model1Video.CycleInFrame.Should().Be(0);
        model1Video.Frames.Should().Be(1UL);

        byte[] model1Pixels = new byte[model1Video.Width * model1Video.Height * 4];
        model1Video.WideCharacters = false;
        model1Video.Render(model1Pixels, scanned: true);
        int snowOffset = ((14 * model1Video.Width) + (17 * Trs80Video.PixelsPerCharacter)) * 4;
        int cleanAboveOffset = ((13 * model1Video.Width) + (17 * Trs80Video.PixelsPerCharacter)) * 4;
        model1Pixels[snowOffset].Should().Be(0xF0, "snow byte 0xBF lights visible scanline 14, column 17");
        model1Pixels[cleanAboveOffset].Should().Be(0x10, "scanline 13, column 17 keeps dark 0x80 cell");
        foreach (bool wide in (ReadOnlySpan<bool>)[false, true])
        {
            model1Video.WideCharacters = wide;
            model1Video.Render(model1Pixels, scanned: false);
            int step = wide ? 2 : 1;
            for (int row = 0; row < Trs80Video.Rows; row++)
            {
                for (int col = 0; col < Trs80Video.Columns; col += step)
                {
                    byte code = model1Video.Read((row * Trs80Video.Columns) + col);
                    for (int line = 0; line < Trs80Video.LinesPerRow; line++)
                    {
                        for (int px = 0; px < Trs80Video.PixelsPerCharacter; px++)
                        {
                            bool lit = model1Video.IsLit(code, line, px, flashed: false);
                            byte expected = lit ? (byte)0xF0 : (byte)0x10;
                            int x = (col * Trs80Video.PixelsPerCharacter) + (wide ? px * 2 : px);
                            int offset = ((((row * Trs80Video.LinesPerRow) + line) * model1Video.Width) + x) * 4;
                            model1Pixels[offset].Should().Be(expected);
                            if (wide)
                            {
                                model1Pixels[offset + 4].Should().Be(expected);
                            }
                        }
                    }
                }
            }
        }

        // Model 4 (both 64x16 and 80x24, normal/wide, alternate/standard, inverse/normal, CRTC StartAddress != 0).
        byte[] cg3 = new byte[Trs80Model3Roms.CharacterGeneratorSize];
        random.NextBytes(cg3);
        Trs80Model3Video model4Video = new(cg3, model4: true);
        for (int i = 0; i < 0x800; i++)
        {
            model4Video.Write(i, (byte)((i * 7) ^ (i >> 3)));
        }

        model4Video.CrtcWrite(data: false, 12);
        model4Video.CrtcWrite(data: true, 0x01);
        model4Video.CrtcWrite(data: false, 13);
        model4Video.CrtcWrite(data: true, 0x23);

        byte[] model4Pixels = new byte[model4Video.Width * model4Video.Height * 4];
        foreach (bool eighty in (ReadOnlySpan<bool>)[false, true])
        {
            foreach (bool wide in (ReadOnlySpan<bool>)[false, true])
            {
                foreach (bool alternate in (ReadOnlySpan<bool>)[false, true])
                {
                    foreach (bool inverse in (ReadOnlySpan<bool>)[false, true])
                    {
                        model4Video.Eighty = eighty;
                        model4Video.WideCharacters = wide;
                        model4Video.AlternateCharacters = alternate;
                        model4Video.Inverse = inverse;
                        model4Video.Render(model4Pixels, scanned: false);

                        int cols = eighty ? 80 : 64;
                        int rows = eighty ? 24 : 16;
                        int lines = eighty ? 10 : 12;
                        int left = (model4Video.Width - (cols * Trs80Model3Video.PixelsPerCharacter)) / 2;
                        int top = (model4Video.Height - (rows * lines)) / 2;
                        int step = wide ? 2 : 1;

                        for (int row = 0; row < rows; row++)
                        {
                            for (int col = 0; col < cols; col += step)
                            {
                                byte code = model4Video.Displayed(row, col);
                                for (int line = 0; line < lines; line++)
                                {
                                    for (int px = 0; px < 8; px++)
                                    {
                                        bool lit = model4Video.IsLit(code, line, px, flashed: false);
                                        byte expected = lit ? (byte)0xF0 : (byte)0x10;
                                        int x = left + (col * 8) + (wide ? px * 2 : px);
                                        int y = top + (row * lines) + line;
                                        int offset = ((y * model4Video.Width) + x) * 4;
                                        model4Pixels[offset].Should().Be(expected);
                                        if (wide)
                                        {
                                            model4Pixels[offset + 4].Should().Be(expected);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        void RenderTrs80Frames()
        {
            for (int tick = 0; tick < Trs80Model3Timing.CyclesPerFrame; tick++)
            {
                model4Video.Tick();
            }

            model1Video.Render(model1Pixels, scanned: true);
            model4Video.Render(model4Pixels, scanned: true);
        }

        RenderTrs80Frames();
        Allocations.During(RenderTrs80Frames).Should().Be(0);
    }

    /// <summary>
    ///  Verifies <see cref="Coco3Video"/> color tables (RGB, composite, inverted-phase, monochrome gray), specialized
    ///  graphics rendering (16-color 320px, 2-color 640px, 4-color 640px), coalesced HSYNC-burst and mid-line palette
    ///  writes in <c>DrawWrites</c>, and <see cref="CocoBus"/> <c>PicturePending</c> write capture with zero heap
    ///  allocations.
    /// </summary>
    [TestMethod]
    public void Coco3VideoAndBusPreserveColorModesSplitsAndZeroAllocations()
    {
        foreach (bool rgb in (ReadOnlySpan<bool>)[false, true])
        {
            CocoMachine coco = new(
                new CocoConfiguration
                {
                    Model = CocoModel.Coco3,
                    RgbMonitor = rgb,
                    ArtifactColors = CocoArtifactColors.None,
                },
                CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size]));

            new Random(6809).NextBytes(coco.Bus.Ram);
            CocoGime gime = coco.Bus.Gime ?? throw new InvalidOperationException("Missing GIME.");
            Coco3Video video = coco.Bus.Coco3Video ?? throw new InvalidOperationException("Missing Coco3Video.");
            byte[] frame = new byte[video.Width * video.Height * 4];

            gime.Write(0xFF90, 0x00);
            for (int i = 0; i < 16; i++)
            {
                gime.Write((ushort)(0xFFB0 + i), (byte)((i * 4) + 1));
            }

            // Exercise normal ($80), monochrome ($90), phase-inverted ($A0), and both ($B0) across 16-color (0x7E),
            // 2-color (0x74), and 4-color (0x7D), verifying exact pixel colors at the start of the first active line.
            coco.Bus.Ram[0] = 0xB4; // 1011_0100: 4bpp=(11,4), 2bpp=(2,3,1,0), 1bpp=(1,0,1,1,0,1,0,0)
            foreach (byte modeFlags in (ReadOnlySpan<byte>)[0x80, 0x90, 0xA0, 0xB0])
            {
                foreach (byte res in (ReadOnlySpan<byte>)[0x7E, 0x74, 0x7D])
                {
                    gime.Write(0xFF98, modeFlags);
                    gime.Write(0xFF99, res);
                    video.Render(frame, scanned: false);

                    // Top border = 8 lines, FirstRowLine = -4 -> first active row is rowIndex 12, x = BorderX (32).
                    int rowStart = ((12 * video.Width) + 32) * 4;
                    if (res == 0x7E)
                    {
                        byte p11 = (byte)((11 * 4) + 1);
                        byte p4 = (byte)((4 * 4) + 1);
                        AssertCocoPixel(frame, rowStart, rgb, modeFlags, p11);
                        AssertCocoPixel(frame, rowStart + 4, rgb, modeFlags, p11);
                        AssertCocoPixel(frame, rowStart + 8, rgb, modeFlags, p4);
                        AssertCocoPixel(frame, rowStart + 12, rgb, modeFlags, p4);
                    }
                    else if (res == 0x74)
                    {
                        ReadOnlySpan<byte> expectedEntries = [1, 0, 1, 1, 0, 1, 0, 0];
                        for (int bit = 0; bit < 8; bit++)
                        {
                            byte rawColor = (byte)((expectedEntries[bit] * 4) + 1);
                            AssertCocoPixel(frame, rowStart + (bit * 4), rgb, modeFlags, rawColor);
                        }
                    }
                    else
                    {
                        ReadOnlySpan<byte> expectedEntries = [2, 3, 1, 0];
                        for (int crumb = 0; crumb < 4; crumb++)
                        {
                            byte rawColor = (byte)((expectedEntries[crumb] * 4) + 1);
                            AssertCocoPixel(frame, rowStart + (crumb * 4), rgb, modeFlags, rawColor);
                        }
                    }
                }
            }

            // Verify coalesced same-dot HSYNC burst palette writes (at unit 2 -> x clamped to 0) plus mid-line split
            // (at unit 60 -> x = 392) and CocoBus PicturePending mid-cycle write capture on active line 40 (rowIndex 44).
            gime.Write(0xFF90, 0x40); // Enable MMU (compatible mode off)
            gime.Write(0xFFA0, 0x00); // Map CPU $0000-$1FFF -> physical $00000-$01FFF
            gime.Write(0xFFA1, 0x01); // Map CPU $2000-$3FFF -> physical $02000-$03FFF
            gime.Write(0xFF98, 0x80);
            gime.Write(0xFF99, 0x7E); // 320x225 16-color (top border = 8 lines, wide mode PictureStartUnit = 15)
            coco.Bus.Ram.Slice(0, 40_000).Fill(0x00); // Every pixel starts with palette entry 0
            gime.Write(0xFFB0, 0x01);
            gime.Write(0xFFBF, 0x24); // Palette entry 15 = 0x24 (distinct from 0x15 and 0x3F)
            video.Reset();

            for (int line = 0; line < CocoTiming.Coco3LinesPerField; line++)
            {
                // Three consecutive writes during HSYNC/left border (all clamp to x == 0): last value 0x15 must win!
                coco.Bus.Tick(2);
                coco.Bus.Write(0xFFB0, 0x05);
                coco.Bus.Write(0xFFB0, 0x0A);
                coco.Bus.Write(0xFFB0, 0x15);

                if (line == 40)
                {
                    // Advance to unit 14 (2 + 12): in slow mode CycleUnits() == 2, so 14 + 2 = 16 > PictureStartUnit (15).
                    // CocoBus.WriteCoco3 sees PicturePending == true, captures line 40 BEFORE writing 0xFF to VRAM row 32,
                    // so line 40 renders pre-write 0x00 (entry 0) while line 41 renders post-write 0xFF (entry 15).
                    coco.Bus.Tick(12);
                    coco.Bus.Write(32 * 160, 0xFF);
                    coco.Bus.Write(33 * 160, 0xFF);
                    coco.Bus.Tick(46);
                }
                else
                {
                    coco.Bus.Tick(58);
                }

                // Mid-line write at unit 60 changes entry 0 to 0x3F from x = 392 to end of scanline.
                coco.Bus.Write(0xFFB0, 0x3F);
                coco.Bus.Tick(CocoTiming.UnitsPerLine - 60);
            }

            video.Render(frame, scanned: true);
            int line40Row = 40 + 4; // FirstRowLine = -4
            int line41Row = 41 + 4;
            int leftPixelOffset = ((line40Row * video.Width) + 32) * 4;
            int rightPixelOffset = ((line40Row * video.Width) + 500) * 4;
            int nextLineLeftOffset = ((line41Row * video.Width) + 32) * 4;

            // Left active pixel of line 40 uses pre-write entry 0 with coalesced HSYNC color 0x15; right uses 0x3F;
            // line 41 left active pixel uses post-write entry 15 (0x24)!
            AssertCocoPixel(frame, leftPixelOffset, rgb, 0x80, 0x15);
            AssertCocoPixel(frame, rightPixelOffset, rgb, 0x80, 0x3F);
            AssertCocoPixel(frame, nextLineLeftOffset, rgb, 0x80, 0x24);

            void ScanAndRenderCoco3()
            {
                for (int unit = 0; unit < CocoTiming.UnitsPerLine * CocoTiming.Coco3LinesPerField; unit++)
                {
                    coco.Bus.Write(0x1000, (byte)unit);
                    coco.Bus.Tick(1);
                }

                video.Render(frame, scanned: true);
            }

            ScanAndRenderCoco3();
            Allocations.During(ScanAndRenderCoco3).Should().Be(0);
        }
    }

    /// <summary>
    ///  Verifies <see cref="Apple3Video"/> pre-unpacked <see cref="uint"/> RGBA rendering across all text and graphics
    ///  modes (40-col B&amp;W/color text, 80-col text, 280x192 B&amp;W/color, 560x192 B&amp;W, 140x192 16-color, and
    ///  video disabled) against the exact 12-bit palette specification, plus <see cref="Apple3Bus"/> DAC/paddle advance
    ///  with zero steady-state allocations.
    /// </summary>
    [TestMethod]
    public void Apple3VideoAndBusMatchExactPaletteAcrossAllModesWithZeroAllocations()
    {
        byte[] boot = new byte[0x1000];
        boot[0] = 0xE6; // INC $10
        boot[1] = 0x10;
        boot[2] = 0x4C; // JMP $F000
        boot[3] = 0x00;
        boot[4] = 0xF0;
        boot[0xFFC] = 0x00;
        boot[0xFFD] = 0xF0;

        Apple3Machine apple3 = new(new Apple3Roms(boot, new byte[256]));
        Random random = new(1980);
        random.NextBytes(apple3.Bus.Ram);
        random.NextBytes(apple3.Video.CharacterRam);

        byte[] actual = new byte[apple3.Video.Width * apple3.Video.Height * 4];
        byte[] expected = new byte[actual.Length];

        // Test every switch combination 0..15 (40-col text, color text, 80-col text, 280 B&W/color, 560 B&W, 140 16-color, page1/page2).
        for (int switches = 0; switches < 16; switches++)
        {
            for (int bit = 0; bit < 4; bit++)
            {
                ushort addr = (ushort)(0xC050 + (bit * 2) + ((switches >> bit) & 1));
                apple3.Bus.Read(addr);
            }

            apple3.Video.Render(actual, scanned: false);
            ReferenceApple3Render(apple3, expected);
            actual.Should().Equal(expected, $"Apple III mode switches=0x{switches:X}");
        }

        // Also verify flashOn == true (after 16 frames) and VideoEnable == 0 against ReferenceApple3Render.
        for (int f = 0; f < 16; f++)
        {
            apple3.Video.EndVerticalBlank();
        }

        for (int switches = 0; switches < 8; switches++)
        {
            for (int bit = 0; bit < 4; bit++)
            {
                ushort addr = (ushort)(0xC050 + (bit * 2) + ((switches >> bit) & 1));
                apple3.Bus.Read(addr);
            }

            apple3.Video.Render(actual, scanned: false);
            ReferenceApple3Render(apple3, expected);
            actual.Should().Equal(expected, $"Apple III flashed text switches=0x{switches:X}");
        }

        byte savedEnvironment = apple3.Bus.Environment;
        apple3.Bus.Via0.Write(0x03, 0xFF);
        apple3.Bus.Via0.Write(0x01, (byte)(savedEnvironment & ~Apple3Bus.VideoEnable));
        apple3.Video.Render(actual, scanned: false);
        ReferenceApple3Render(apple3, expected);
        actual.Should().Equal(expected, "Apple III VideoEnable cleared blanks frame");
        apple3.Bus.Via0.Write(0x01, savedEnvironment);

        // Verify VIA-clocked joystick A/D converter ramp timing across non-multiple Advance chunks.
        const int ViaPeriod = 14_000;
        const int CenteredRampTicks = Apple3JoystickPorts.RampOffset + (Apple3JoystickPorts.RampStep * 128);
        apple3.Bus.Read(0xC059); // Select analog input 1 (joystick 0 X, centered at 128)
        apple3.Bus.Read(0xC05C); // Charge capacitor
        apple3.Bus.Advance(10_000);
        apple3.Bus.Advance(10_000);
        apple3.Bus.Advance((ViaPeriod * Apple3JoystickPorts.ChargeTime) - 20_000);
        apple3.Bus.Read(0xC05D); // Start ramp (1,384 VIA ticks)
        apple3.Bus.Advance(ViaPeriod * (CenteredRampTicks - 1));
        (apple3.Bus.Peek(0xC066) & 0x80).Should().Be(0x80, "ramp stays active through tick 1383");
        apple3.Bus.Advance(ViaPeriod);
        (apple3.Bus.Peek(0xC066) & 0x80).Should().Be(0x00, "ramp expires cleanly on tick 1384");

        void StepAndRenderApple3()
        {
            apple3.Run(2_000);
            apple3.Video.Render(actual, scanned: false);
        }

        StepAndRenderApple3();
        Allocations.During(StepAndRenderApple3).Should().Be(0);

        // Also verify Apple II emulation mode (all 16 switch combinations: text, lo-res, hi-res, mixed, page1/page2).
        apple3.Bus.Write(0xFFE3, 0xFF);
        apple3.Bus.Write(0xFFEF, 0x00);
        for (int switches = 0; switches < 16; switches++)
        {
            for (int bit = 0; bit < 4; bit++)
            {
                ushort addr = (ushort)(0xC050 + (bit * 2) + ((switches >> bit) & 1));
                apple3.Bus.Read(addr);
            }

            apple3.Video.Render(actual, scanned: false);
            ReferenceApple3Render(apple3, expected);
            actual.Should().Equal(expected, $"Apple III in Apple II mode switches=0x{switches:X}");
        }
    }

    private static void ReferenceApple3Render(Apple3Machine machine, Span<byte> pixels)
    {
        if ((machine.Bus.Environment & Apple3Bus.VideoEnable) == 0)
        {
            pixels.Clear();
            return;
        }

        byte switches = machine.Bus.VideoSwitches;
        bool gr = (switches & 1) != 0;
        bool mix = (switches & 2) != 0;
        bool page2 = (switches & 4) != 0;
        bool hires = (switches & 8) != 0;
        bool appleII = machine.Bus.AppleIIMode;
        byte scroll = (byte)(machine.Bus.SmoothScroll ? machine.Bus.ScrollOffset : 0);
        bool flashOn = ((machine.Video.Frames >> 4) & 1) != 0;
        ReadOnlySpan<byte> ram = machine.Bus.Ram;
        ReadOnlySpan<byte> chars = machine.Video.CharacterRam;

        for (int y = 0; y < 192; y++)
        {
            Span<byte> line = pixels.Slice(y * 560 * 4, 560 * 4);
            if (appleII)
            {
                bool textMode = gr || (mix && y >= 160);
                if (textMode || !hires)
                {
                    int textOffset = ram.Length - 0x8000 + (((y >> 3) & 7) << 7) + (((y >> 3) >> 3) * 40) + (page2 ? 0x800 : 0x400);
                    for (int x = 0; x < 40; x++)
                    {
                        if (textMode)
                        {
                            PutGlyph(line, chars, x * 14, ram[textOffset + x], y & 7, flashOn, wide: true, 15, 0);
                        }
                        else
                        {
                            int color = 16 + ((ram[textOffset + x] >> (y & 4)) & 0x0F);
                            for (int i = 0; i < 14; i++) { PutPixel(line, (x * 14) + i, color); }
                        }
                    }

                    continue;
                }

                int scrolled = (y & ~7) | (((y & 7) + scroll) & 7);
                int hiresOffset = (((scrolled & 7) << 10) + (((scrolled >> 3) & 7) << 7) + ((scrolled >> 6) * 40)) + (page2 ? 0x2000 : 0);
                ReadOnlySpan<byte> rowBytes = ram.Slice(hiresOffset, 40);
                for (int x = 0; x < 560; x++)
                {
                    int column = x / 14;
                    bool delayed = (rowBytes[column] & 0x80) != 0;
                    int within = (x % 14) - (delayed ? 1 : 0);
                    int dot = within < 0 ? (column * 7) - 1 : (column * 7) + (within / 2);
                    if (!Lit(rowBytes, dot))
                    {
                        PutPixel(line, x, 0);
                    }
                    else if (Lit(rowBytes, dot - 1) || Lit(rowBytes, dot + 1))
                    {
                        PutPixel(line, x, 15);
                    }
                    else
                    {
                        bool even = (dot & 1) == 0;
                        int colorIndex = (rowBytes[dot / 7] & 0x80) != 0
                            ? (even ? 16 + 6 : 16 + 9)
                            : (even ? 16 + 3 : 16 + 12);

                        PutPixel(line, x, colorIndex);
                    }
                }

                continue;
            }

            if (!hires)
            {
                int system = ram.Length - 0x8000;
                int text = system + (((y >> 3) & 7) << 7) + (((y >> 3) >> 3) * 40);
                int glyphRow = y & 7;
                int primary = text + (page2 ? 0x800 : 0x400);
                int secondary = text + (page2 ? 0x400 : 0x800);
                if (mix)
                {
                    for (int x = 0; x < 40; x++)
                    {
                        PutGlyph(line, chars, x * 14, ram[primary + x], glyphRow, flashOn, wide: false, 15, 0);
                        PutGlyph(line, chars, (x * 14) + 7, ram[secondary + x], glyphRow, flashOn, wide: false, 15, 0);
                    }
                }
                else
                {
                    for (int x = 0; x < 40; x++)
                    {
                        byte colors = gr ? ram[secondary + x] : (byte)0xF0;
                        PutGlyph(line, chars, x * 14, ram[primary + x], glyphRow, flashOn, wide: true, colors >> 4, colors & 0x0F);
                    }
                }

                continue;
            }

            int ly = (y & ~7) | (((y & 7) + scroll) & 7);
            int row = ((ly & 7) << 10) + (((ly >> 3) & 7) << 7) + ((ly >> 6) * 40);
            if (!mix)
            {
                int dots = row + (page2 ? (gr ? 0x4000 : 0x2000) : 0);
                int colors = dots + 0x2000;
                for (int x = 0; x < 40; x++)
                {
                    byte b = ram[dots + x];
                    int on = gr ? 16 + (ram[colors + x] >> 4) : 15;
                    int off = gr ? 16 + (ram[colors + x] & 0x0F) : 0;
                    for (int bit = 0; bit < 7; bit++)
                    {
                        int idx = ((b >> bit) & 1) != 0 ? on : off;
                        PutPixel(line, (x * 14) + (bit * 2), idx);
                        PutPixel(line, (x * 14) + (bit * 2) + 1, idx);
                    }
                }

                continue;
            }

            int first = row + (page2 ? 0x4000 : 0);
            int second = row + (page2 ? 0x6000 : 0x2000);
            if (!gr)
            {
                for (int x = 0; x < 40; x++)
                {
                    for (int bit = 0; bit < 7; bit++)
                    {
                        PutPixel(line, (x * 14) + bit, ((ram[first + x] >> bit) & 1) != 0 ? 15 : 0);
                        PutPixel(line, (x * 14) + 7 + bit, ((ram[second + x] >> bit) & 1) != 0 ? 15 : 0);
                    }
                }

                continue;
            }

            for (int x = 0; x < 20; x++)
            {
                int bits = (ram[first + (2 * x)] & 0x7F)
                    | ((ram[second + (2 * x)] & 0x7F) << 7)
                    | ((ram[first + (2 * x) + 1] & 0x7F) << 14)
                    | ((ram[second + (2 * x) + 1] & 0x7F) << 21);

                for (int dot = 0; dot < 7; dot++)
                {
                    int idx = 16 + ((bits >> (dot * 4)) & 0x0F);
                    for (int i = 0; i < 4; i++)
                    {
                        PutPixel(line, (x * 28) + (dot * 4) + i, idx);
                    }
                }
            }
        }

        static bool Lit(ReadOnlySpan<byte> rowBytes, int dot) =>
            dot is >= 0 and < 280 && ((rowBytes[dot / 7] >> (dot % 7)) & 1) != 0;

        static void PutGlyph(
            Span<byte> line,
            ReadOnlySpan<byte> chars,
            int x,
            byte character,
            int glyphRow,
            bool flashOn,
            bool wide,
            int fg,
            int bg)
        {
            byte dots = chars[((character & 0x7F) * 8) + glyphRow];
            bool inverse = (character & 0x80) == 0 && ((dots & 0x80) == 0 || flashOn);
            for (int bit = 0; bit < 7; bit++)
            {
                bool lit = ((dots >> bit) & 1) != 0;
                int idx = lit != inverse ? fg : bg;
                if (wide)
                {
                    PutPixel(line, x + (bit * 2), idx);
                    PutPixel(line, x + (bit * 2) + 1, idx);
                }
                else
                {
                    PutPixel(line, x + bit, idx);
                }
            }
        }

        static void PutPixel(Span<byte> line, int x, int index)
        {
            ushort color = s_apple3Palette[index];
            int offset = x * 4;
            line[offset] = (byte)(((color >> 8) & 0x0F) * 17);
            line[offset + 1] = (byte)(((color >> 4) & 0x0F) * 17);
            line[offset + 2] = (byte)((color & 0x0F) * 17);
            line[offset + 3] = 0xFF;
        }
    }

    private static void AssertCocoPixel(byte[] frame, int offset, bool rgb, byte mode, byte color)
    {
        int index = color & 0x3F;
        byte r;
        byte g;
        byte b;
        if (rgb)
        {
            r = (byte)((((index >> 4) & 2) | ((index >> 2) & 1)) * 0x55);
            g = (byte)((((index >> 3) & 2) | ((index >> 1) & 1)) * 0x55);
            b = (byte)((((index >> 2) & 2) | (index & 1)) * 0x55);
        }
        else
        {
            ReadOnlySpan<uint> composite =
            [
                0x000000, 0x004c00, 0x004300, 0x0a3100, 0x2f1b00, 0x550100, 0x6c0000, 0x770006,
                0x71004b, 0x5c008b, 0x3b00b8, 0x1100ca, 0x001499, 0x002c62, 0x004011, 0x004b00,
                0x2d2d2d, 0x069800, 0x288f00, 0x537d00, 0x786700, 0xa04c00, 0xb63402, 0xc3224c,
                0xbd1693, 0xa814d5, 0x881cfe, 0x5e2cff, 0x105ee9, 0x0076b2, 0x008b60, 0x009618,
                0x747474, 0x41d714, 0x62cf00, 0x8ebd00, 0xb4a700, 0xdd8c01, 0xf5733a, 0xfe6085,
                0xfd53ce, 0xe950ff, 0xc958ff, 0x9e67ff, 0x4e9aff, 0x36b3f7, 0x26c9a3, 0x2bd558,
                0xfdfdfe, 0x88e85a, 0xa1e03f, 0xbed238, 0xd8c342, 0xf1b161, 0xfea08d, 0xfe95bf,
                0xfd8ef1, 0xef8eff, 0xd895ff, 0xb9a1ff, 0x86c4ff, 0x78d4f2, 0x71e2b6, 0xffffff,
            ];

            ReadOnlySpan<uint> compositeInverted =
            [
                0x000000, 0x5a0e5a, 0x4f0c4f, 0x360f40, 0x0d213c, 0x003334, 0x004141, 0x004943,
                0x005409, 0x005600, 0x114c00, 0x263700, 0x392500, 0x491d00, 0x4f0f3e, 0x590e59,
                0x2d2d2d, 0xb11fb7, 0x9932c1, 0x7248c5, 0x4a5bc2, 0x1a6eba, 0x0077a9, 0x008c62,
                0x009619, 0x039700, 0x238f00, 0x467800, 0x9c4e00, 0xb23c00, 0xb92e59, 0xb6209e,
                0x747474, 0xe852ff, 0xcd60ff, 0xa677ff, 0x7d8aff, 0x4d9eff, 0x32b4ed, 0x29c7a2,
                0x2ad459, 0x39d223, 0x50c11a, 0x72a911, 0xcf831e, 0xf47733, 0xff5f85, 0xfe54d1,
                0xfdfdfc, 0xef8fff, 0xd697ff, 0xb8a4ff, 0x9eb3ff, 0x86c6ff, 0x76d4e7, 0x74ddb3,
                0x77e683, 0x80e170, 0x92d56b, 0xacc466, 0xeaac71, 0xffa385, 0xff95c1, 0xffffff,
            ];

            uint raw = (mode & 0x20) != 0 ? compositeInverted[index] : composite[index];
            if ((mode & 0x10) != 0)
            {
                byte gray = (byte)((((raw >> 16) & 0xFF) + ((raw >> 8) & 0xFF) + (raw & 0xFF)) / 3);
                r = gray;
                g = gray;
                b = gray;
            }
            else
            {
                r = (byte)(raw >> 16);
                g = (byte)(raw >> 8);
                b = (byte)raw;
            }
        }

        frame[offset].Should().Be(r);
        frame[offset + 1].Should().Be(g);
        frame[offset + 2].Should().Be(b);
        frame[offset + 3].Should().Be(0xFF);
    }
}
