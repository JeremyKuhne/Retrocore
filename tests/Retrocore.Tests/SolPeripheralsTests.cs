// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.Sol;

namespace Retrocore.Tests;

/// <summary>
///  Unit tests for the Sol-20 and Sol-10 configuration, character generator patterns, video display section, and
///  capacitive keyboard (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, Table 7-4, §8.3–§8.6; schematics
///  <c>102002</c> Sheet 4 and <c>104002</c>).
/// </summary>
[TestClass]
public sealed class SolPeripheralsTests
{
    private static readonly uint s_pixelOn = 0xFFF0F0F0u;
    private static readonly uint s_pixelOff = 0xFF101010u;

    /// <summary>
    ///  Verifies <see cref="SolConfiguration"/> defaults and model validation for Sol-20 (0–48 KB, 5 slots) and Sol-10
    ///  (0 KB S-100 RAM, 0 slots).
    /// </summary>
    /// <param name="ramKilobytes">An out-of-range Sol-20 S-100 RAM size in kilobytes.</param>
    [TestMethod]
    [DataRow(-1)]
    [DataRow(49)]
    [DataRow(64)]
    public void ConfigurationValidatesModelAndRamRanges(int ramKilobytes)
    {
        SolConfiguration sol20Default = new();
        sol20Default.Model.Should().Be(SolModel.Sol20);
        sol20Default.EffectiveRamKilobytes.Should().Be(48);
        sol20Default.SlotCount.Should().Be(5);
        sol20Default.Validate();

        SolConfiguration sol10Default = new() { Model = SolModel.Sol10 };
        sol10Default.EffectiveRamKilobytes.Should().Be(0);
        sol10Default.SlotCount.Should().Be(0);
        sol10Default.Validate();

        Action badSol20 = () => new SolConfiguration { Model = SolModel.Sol20, RamKilobytes = ramKilobytes }.Validate();
        badSol20.Should().Throw<ArgumentException>();

        Action badSol10 = () => new SolConfiguration { Model = SolModel.Sol10, RamKilobytes = 16 }.Validate();
        badSol10.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Verifies <c>MCM6574</c> and <c>MCM6575</c> share identical glyphs for <c>$20</c>–<c>$7F</c> and differ on
    ///  control codes <c>$00</c>–<c>$1F</c> (Figures 8-5 and 8-6, pp. VIII-30..31).
    /// </summary>
    [TestMethod]
    public void CharacterPatternsMcm6574AndMcm6575MatchOnPrintableAndDifferOnControl()
    {
        SolCharacterPatterns.Mcm6574.Length.Should().Be(SolCharacterPatterns.RomSize);
        SolCharacterPatterns.Mcm6575.Length.Should().Be(SolCharacterPatterns.RomSize);

        SolCharacterPatterns.Mcm6574[0x200..].SequenceEqual(SolCharacterPatterns.Mcm6575[0x200..]).Should().BeTrue();
        SolCharacterPatterns.Mcm6574[..0x200].SequenceEqual(SolCharacterPatterns.Mcm6575[..0x200]).Should().BeFalse();

        SolCharacterPatterns.Mcm6574.Slice(16, 16).SequenceEqual(
            SolCharacterPatterns.Mcm6575.Slice(16, 16)).Should().BeFalse();
    }

    /// <summary>
    ///  When <c>RETROCORE_SOL_ROMS</c> contains <c>6574.bin</c>, <c>6575.bin</c>, and <c>keyboard.bin</c>, verifies
    ///  exact character generator equality and all 608 (<c>76 keys × 8 modifier states</c>) <c>U18</c> PROM lookups.
    /// </summary>
    [TestMethod]
    public void CharacterAndKeyboardRomsMatchOptionalDumps()
    {
        byte[] rom6574 = File.ReadAllBytes(GetOptionalRomPath("6574.bin"));
        byte[] rom6575 = File.ReadAllBytes(GetOptionalRomPath("6575.bin"));
        byte[] keyboardProm = File.ReadAllBytes(GetOptionalRomPath("keyboard.bin"));

        SolCharacterPatterns.Mcm6574.ToArray().Should().Equal(rom6574);
        SolCharacterPatterns.Mcm6575.ToArray().Should().Equal(rom6575);
        keyboardProm.Length.Should().Be(256, "U18 (8574) is a 256x4-bit upper-nibble encoder PROM");
        keyboardProm.AsSpan(0x80).ToArray().Should().OnlyContain(static b => b == 0x0F, "A7 is grounded on 104002 U18");

        SolKeyboard keyboard = new(SolModel.Sol20);
        foreach (SolKey key in Enum.GetValues<SolKey>())
        {
            if (IsNonEncodingKey(key))
            {
                continue;
            }

            (int column, int lowNibble) = GetMatrixAddress(key);
            for (int mask = 0; mask < 8; mask++)
            {
                bool control = (mask & 4) != 0;
                bool upperCase = (mask & 2) != 0;
                bool shift = (mask & 1) != 0;

                keyboard.PowerOnReset();
                keyboard.UpperCase = upperCase;
                if (control)
                {
                    keyboard.Press(SolKey.Control);
                }

                if (shift)
                {
                    keyboard.Press(SolKey.Shift);
                }

                keyboard.Press(key);

                int promAddress = ((control ? 1 : 0) << 6)
                    | ((upperCase ? 0 : 1) << 5)
                    | ((shift ? 1 : 0) << 4)
                    | column;

                byte expectedCode = (byte)((keyboardProm[promAddress] << 4) | lowNibble);
                keyboard.Data.Should().Be(
                    expectedCode,
                    $"{key} (ctrl={control}, upper={upperCase}, shift={shift}) at U18[${promAddress:X2}]");
            }
        }
    }

    /// <summary>
    ///  Verifies all seven descenders (<c>,</c>, <c>;</c>, <c>g</c>, <c>j</c>, <c>p</c>, <c>q</c>, <c>y</c>) are
    ///  shifted down 3 scanlines, non-descenders stay in <c>dy = 1..9</c>, and spacer columns <c>dx = 7, 8</c> are
    ///  blank unless inverted (§8.5.4 p. VIII-29; <c>102002</c> Sheet 4).
    /// </summary>
    [TestMethod]
    public void DisplayDescenderShiftAndSpacerColumns()
    {
        SolDisplay display = CreateDisplay();

        byte[] descenders = [(byte)',', (byte)';', (byte)'g', (byte)'j', (byte)'p', (byte)'q', (byte)'y'];
        foreach (byte code in descenders)
        {
            SolCharacterPatterns.IsDescender(code).Should().BeTrue();
            for (int dy = 0; dy <= 3; dy++)
            {
                for (int dx = 0; dx < SolTiming.DotsPerCharacter; dx++)
                {
                    display.IsLit(code, dy, dx, flashed: false)
                        .Should().BeFalse($"descender '{(char)code}' dy={dy}");
                }
            }

            bool lowerLit = false;
            for (int dy = 10; dy <= 12; dy++)
            {
                for (int dx = 0; dx < 7; dx++)
                {
                    lowerLit |= display.IsLit(code, dy, dx, flashed: false);
                }
            }

            lowerLit.Should().BeTrue($"descender '{(char)code}' must have lit pixels in dy=10..12");
        }

        foreach (byte code in (byte[])[(byte)'A', (byte)'M'])
        {
            SolCharacterPatterns.IsDescender(code).Should().BeFalse();
            for (int dx = 0; dx < SolTiming.DotsPerCharacter; dx++)
            {
                display.IsLit(code, 0, dx, flashed: false).Should().BeFalse();
                for (int dy = 10; dy <= 12; dy++)
                {
                    display.IsLit(code, dy, dx, flashed: false).Should().BeFalse();
                }
            }

            bool bodyLit = false;
            for (int dy = 1; dy <= 9; dy++)
            {
                for (int dx = 0; dx < 7; dx++)
                {
                    bodyLit |= display.IsLit(code, dy, dx, flashed: false);
                }
            }

            bodyLit.Should().BeTrue();
        }

        for (int code = 0; code < 128; code++)
        {
            for (int dy = 0; dy < SolTiming.LinesPerRow; dy++)
            {
                display.IsLit((byte)code, dy, 7, flashed: false).Should().BeFalse();
                display.IsLit((byte)code, dy, 8, flashed: false).Should().BeFalse();
            }
        }

        display.IsLit((byte)('A' | 0x80), 0, 7, flashed: false).Should().BeTrue("cursor inverts spacer dots");
        display.IsLit((byte)('A' | 0x80), 0, 8, flashed: false).Should().BeTrue("cursor inverts spacer dots");
    }

    /// <summary>
    ///  Verifies <c>BlankControlCharacters</c>, <c>ReverseVideo</c>, and <c>Solid</c>/<c>None</c>/<c>Blinking</c>
    ///  cursor modes across frame boundaries (§8.5.4 p. VIII-32; <c>102002</c> Sheet 4).
    /// </summary>
    [TestMethod]
    public void DisplayControlBlankingReverseVideoAndCursorModes()
    {
        SolDisplay display = CreateDisplay(
            new SolConfiguration
            {
                BlankControlCharacters = true,
                Cursor = SolCursorMode.Solid,
                CharacterSet = SolCharacterSet.Mcm6574,
            });

        display.PokeRam(0, 0x00);
        display.PokeRam(1, 0x80);
        display.PokeRam(2, (byte)'A');

        byte[] frame = new byte[display.Width * display.Height * 4];
        display.Render(frame, scanned: false);
        Span<uint> pixels = MemoryMarshal.Cast<byte, uint>(frame);

        CellHasAnyPixel(pixels, 0, 0, s_pixelOn).Should().BeFalse("blanked control glyph must be dark");
        CellAllPixelsEqual(pixels, 1, 0, s_pixelOn).Should().BeTrue("cursor bit inverts blanked control cell");
        CellHasAnyPixel(pixels, 2, 0, s_pixelOn).Should().BeTrue("printable glyphs remain visible");

        display.ReverseVideo = true;
        display.Render(frame, scanned: false);
        CellAllPixelsEqual(pixels, 1, 0, s_pixelOff).Should().BeTrue("reverse video inverts solid cursor cell");
        display.ReverseVideo = false;

        display.BlankControlCharacters = false;
        display.Render(frame, scanned: false);
        CellHasAnyPixel(pixels, 0, 0, s_pixelOn).Should().BeTrue("control glyph renders when unblanked");

        display.PokeRam(0, 0xA0);
        display.Cursor = SolCursorMode.None;
        display.Render(frame, scanned: false);
        CellAllPixelsEqual(pixels, 0, 0, s_pixelOff).Should().BeTrue("None cursor never inverts");

        display.Cursor = SolCursorMode.Blinking;
        display.Render(frame, scanned: false);
        CellAllPixelsEqual(pixels, 0, 0, s_pixelOn).Should().BeTrue("frame 0: blinking cursor is on");

        AdvanceToFrame(display, 14);
        display.Render(frame, scanned: false);
        CellAllPixelsEqual(pixels, 0, 0, s_pixelOn).Should().BeTrue("frame 14: blinking cursor is still on");

        AdvanceToFrame(display, 15);
        display.Render(frame, scanned: false);
        CellAllPixelsEqual(pixels, 0, 0, s_pixelOff).Should().BeTrue("frame 15: blinking cursor turns off");

        AdvanceToFrame(display, 29);
        display.Render(frame, scanned: false);
        CellAllPixelsEqual(pixels, 0, 0, s_pixelOff).Should().BeTrue("frame 29: blinking cursor stays off");

        AdvanceToFrame(display, 30);
        display.Render(frame, scanned: false);
        CellAllPixelsEqual(pixels, 0, 0, s_pixelOn).Should().BeTrue("frame 30: blinking cursor turns back on");

        AdvanceToFrame(display, 44);
        display.Render(frame, scanned: false);
        CellAllPixelsEqual(pixels, 0, 0, s_pixelOn).Should().BeTrue("frame 44: blinking cursor stays on");
    }

    /// <summary>
    ///  Verifies hardware scrolling and <c>PRE BLANK</c> top-row blanking via <c>OUT $FE</c> (<c>U1/U2/U11/U13</c>,
    ///  §8.5.4 p. VIII-32; <c>102002</c> Sheet 4, p. X-17).
    /// </summary>
    [TestMethod]
    public void DisplayScrollAndPreBlankMapRowsCorrectly()
    {
        SolDisplay display = CreateDisplay();

        for (int row = 0; row < SolTiming.ActiveRows; row++)
        {
            byte marker = (byte)('A' + row);
            display.PokeRam(row * SolTiming.ActiveColumns, marker);
        }

        display.WriteControl(0x05);
        display.TopRow.Should().Be(5);
        display.FirstDisplayedRow.Should().Be(0);
        display.RowText(0)[0].Should().Be('F');
        display.RowText(10)[0].Should().Be('P');
        display.RowText(11)[0].Should().Be('A');
        display.RowText(15)[0].Should().Be('E');

        display.WriteControl(0x32);
        display.FirstDisplayedRow.Should().Be(3);
        display.TopRow.Should().Be(2);

        for (int row = 0; row < 3; row++)
        {
            display.RowText(row).Trim().Should().BeEmpty();
        }

        display.RowText(3)[0].Should().Be('C');
        display.RowText(4)[0].Should().Be('D');
        display.RowText(15)[0].Should().Be('O');

        byte[] frame = new byte[display.Width * display.Height * 4];
        display.Render(frame, scanned: false);
        Span<uint> pixels = MemoryMarshal.Cast<byte, uint>(frame);
        for (int row = 0; row < 3; row++)
        {
            CellAllPixelsEqual(pixels, 0, row, s_pixelOff).Should().BeTrue();
        }

        CellHasAnyPixel(pixels, 0, 3, s_pixelOn).Should().BeTrue();
    }

    /// <summary>
    ///  Verifies the 250 ms scroll timer (<c>IN $FE</c> bit 0) runs for <see cref="SolTiming.ScrollTimerCycles"/>
    ///  cycles, retriggers on subsequent writes, and clears on <see cref="SolDisplay.Reset"/> (§8.5.4 p. VIII-33).
    /// </summary>
    [TestMethod]
    public void DisplayScrollTimerRunsRetriggersAndResets()
    {
        SolDisplay display = CreateDisplay();

        display.ScrollTimerRunning.Should().BeFalse();
        (display.Status & 0x01).Should().Be(0);

        display.WriteControl(0x00);
        display.ScrollTimerRunning.Should().BeTrue();
        (display.Status & 0x01).Should().Be(1);

        ClockDisplay(display, SolTiming.ScrollTimerCycles - 1);
        display.ScrollTimerRunning.Should().BeTrue();
        (display.Status & 0x01).Should().Be(1);

        ClockDisplay(display, 1);
        display.ScrollTimerRunning.Should().BeFalse();
        (display.Status & 0x01).Should().Be(0);

        display.WriteControl(0x01);
        ClockDisplay(display, 200_000);
        display.ScrollTimerRunning.Should().BeTrue();

        display.WriteControl(0x02);
        ClockDisplay(display, SolTiming.ScrollTimerCycles - 1);
        display.ScrollTimerRunning.Should().BeTrue();

        ClockDisplay(display, 1);
        display.ScrollTimerRunning.Should().BeFalse();

        display.WriteControl(0x03);
        display.ScrollTimerRunning.Should().BeTrue();
        display.Reset();
        display.ScrollTimerRunning.Should().BeFalse();
        (display.Status & 0x01).Should().Be(0);
    }

    /// <summary>
    ///  Verifies horizontal <c>SCAN ADV</c> (<c>IN $FE</c> bit 1) is <c>0</c> for dots <c>0</c>–<c>692</c> and
    ///  <c>1</c> for dots <c>693</c>–<c>917</c>, with bits <c>2</c>–<c>7</c> fixed at <c>$FC</c> (<c>102002</c>
    ///  Sheet 4, <c>U33</c> pin 11, p. X-17).
    /// </summary>
    [TestMethod]
    public void DisplayScanAdvanceBoundariesAndUpperBits()
    {
        SolDisplay display = CreateDisplay();

        (display.Status & 0xFC).Should().Be(0xFC);
        display.IsScanAdvance.Should().BeFalse();
        (display.Status & 0x02).Should().Be(0);

        ClockDisplay(display, 98);
        display.DotInFrame.Should().Be(686);
        display.IsScanAdvance.Should().BeFalse();
        display.Status.Should().Be(0xFC);

        ClockDisplay(display, 1);
        display.DotInFrame.Should().Be(693);
        display.IsScanAdvance.Should().BeTrue();
        display.Status.Should().Be(0xFE);

        ClockDisplay(display, 32);
        display.DotInFrame.Should().Be(917);
        display.IsScanAdvance.Should().BeTrue();
        display.Status.Should().Be(0xFE);

        ClockDisplay(display, 1);
        display.DotInFrame.Should().Be(924);
        display.IsScanAdvance.Should().BeFalse();
        display.Status.Should().Be(0xFC);

        // Advancing CyclesPerFrame whole CPU cycles from power-on crosses the 238,680-dot frame boundary.
        SolDisplay frameBoundary = CreateDisplay();
        SolTiming.CyclesPerFrame.Should().Be(34_098);
        ClockDisplay(frameBoundary, SolTiming.CyclesPerFrame - 1);
        frameBoundary.Frames.Should().Be(0);
        ClockDisplay(frameBoundary, 1);
        frameBoundary.Frames.Should().Be(1);
    }

    /// <summary>
    ///  Verifies <see cref="SolDisplay.ReadRam"/>/<see cref="SolDisplay.WriteRam"/> 28-dot <c>MEM GO</c> contention
    ///  against an independent uncontended control display (active-column accesses blanking cells, left-blanking
    ///  accesses completing before dot 117 blanking none, and late left-blanking accesses overlapping dot 117 blanking
    ///  the overlapped columns), together with cycle-by-cycle versus burst on-demand scanout parity
    ///  (§8.5.4 p. VIII-28; <c>102002</c> Sheet 4, p. X-17; <c>docs/OnDemandDevices.md</c>).
    /// </summary>
    [TestMethod]
    public void DisplayContentionAndOnDemandParity()
    {
        SolDisplay perCycle = CreateDisplay();
        SolDisplay burst = CreateDisplay();
        SolDisplay control = CreateDisplay();
        control.ShowContention = false;

        // Fill display RAM with '#' (0x23): glyph rows dy = 4, 6, and 8 have foreground dots dx = 1..5 lit.
        for (int index = 0; index < SolDisplay.RamSize; index++)
        {
            perCycle.PokeRam(index, (byte)'#');
            burst.PokeRam(index, (byte)'#');
            control.PokeRam(index, (byte)'#');
        }

        byte[] frameA = new byte[perCycle.Width * perCycle.Height * 4];
        byte[] frameB = new byte[burst.Width * burst.Height * 4];
        byte[] frameControl = new byte[control.Width * control.Height * 4];

        // Choose exact cycle offsets in frame 1 (after frame 0 at 34,098 cycles = 238,686 dots, dotInFrame = 6):
        // - Scanline 4 (starts at frameDot 3,672): cycle 34,098 + 542 -> frameDot = 6 + 3,794 = 3,800
        //   (dotInLine = 128, inside active columns; MEM GO 128..156 blanks columns 2, 3, 4 at dots 135, 144, 153).
        // - Scanline 5 (starts at frameDot 4,590): cycle 34,098 + 680 -> frameDot = 6 + 4,760 = 4,766
        //   (dotInLine = 176, inside active columns; ReadRam MEM GO 176..204 blanks columns 7, 8, 9 at dots 180, 189, 198).
        // - Scanline 6 (starts at frameDot 5,508): cycle 34,098 + 788 -> frameDot = 6 + 5,516 = 5,522
        //   (dotInLine = 14, MEM GO 14..42 finishes well before dot 117 -> 0 columns blanked).
        // - Scanline 8 (starts at frameDot 7,344): cycle 34,098 + 1,064 -> frameDot = 6 + 7,448 = 7,454
        //   (dotInLine = 110, MEM GO 110..138 starts in left blanking and overlaps column 0..2 LOAD CLOCKs at 117, 126, 135).
        const int Frame1StartCycle = 34_098;
        const int ActiveWriteCycle = Frame1StartCycle + 542;
        const int ActiveReadCycle = Frame1StartCycle + 680;
        const int PureLeftBlankReadCycle = Frame1StartCycle + 788;
        const int OverlappingLeftBlankWriteCycle = Frame1StartCycle + 1_064;

        // Run through the end of frame 1 so frame 1 is latched into _completedFrame without scrolling overwriting it.
        int[] steps = [17, 137, 509, 1999, 5003];
        int totalCycles = 2 * SolTiming.CyclesPerFrame;
        int cycle = 0;
        int stepIndex = 0;

        while (cycle < totalCycles)
        {
            int chunk = Math.Min(steps[stepIndex++ % steps.Length], totalCycles - cycle);
            for (int c = 0; c < chunk; c++)
            {
                int current = cycle + c;
                ApplyEvent(perCycle, current);
                perCycle.Clock();
                perCycle.Render(frameA, scanned: true);
                _ = perCycle.Status;

                ApplyEvent(control, current);
                control.Clock();
            }

            for (int c = 0; c < chunk; c++)
            {
                int current = cycle + c;
                ApplyEvent(burst, current);
                burst.Clock();
            }

            cycle += chunk;
        }

        burst.Render(frameB, scanned: true);
        control.Render(frameControl, scanned: true);

        frameB.SequenceEqual(frameA).Should().BeTrue("deferred scanout must match cycle-by-cycle scanout byte for byte");
        frameA.SequenceEqual(frameControl).Should().BeFalse("contended frame must differ from the uncontended control");
        burst.Status.Should().Be(perCycle.Status);

        Span<uint> contendedPixels = MemoryMarshal.Cast<byte, uint>(frameA);
        Span<uint> controlPixels = MemoryMarshal.Cast<byte, uint>(frameControl);

        // Scanline 4 (active WriteRam at dotInLine 128..156): columns 2..4 blanked, columns 0..1 and 5+ unblanked.
        CountBlankedColumnsOnScanline(contendedPixels, controlPixels, scanline: 4).Should().Equal([2, 3, 4]);

        // Scanline 5 (active ReadRam at dotInLine 176..204): columns 7..9 blanked (dy=5 of '#' has dx=1 lit).
        CountBlankedColumnsOnScanline(contendedPixels, controlPixels, scanline: 5).Should().Equal([7, 8, 9]);

        // Scanline 6 (left-blanking ReadRam at dotInLine 14..42 < 117): 0 columns blanked.
        CountBlankedColumnsOnScanline(contendedPixels, controlPixels, scanline: 6).Should().BeEmpty();

        // Scanline 8 (late left-blanking WriteRam at dotInLine 110..138 overlapping dot 117): columns 0..2 blanked.
        CountBlankedColumnsOnScanline(contendedPixels, controlPixels, scanline: 8).Should().Equal([0, 1, 2]);

        static void ApplyEvent(SolDisplay display, int currentCycle)
        {
            if (currentCycle == ActiveWriteCycle)
            {
                display.WriteRam(0, (byte)'#');
            }
            else if (currentCycle == ActiveReadCycle)
            {
                _ = display.ReadRam(10);
            }
            else if (currentCycle == PureLeftBlankReadCycle)
            {
                _ = display.ReadRam(20);
            }
            else if (currentCycle == OverlappingLeftBlankWriteCycle)
            {
                display.WriteRam(30, (byte)'#');
            }
        }

        static List<int> CountBlankedColumnsOnScanline(
            ReadOnlySpan<uint> contended,
            ReadOnlySpan<uint> uncontended,
            int scanline)
        {
            List<int> blanked = [];
            int rowStart = scanline * SolTiming.ActiveWidth;
            for (int column = 0; column < SolTiming.ActiveColumns; column++)
            {
                int cellStart = rowStart + (column * SolTiming.DotsPerCharacter);
                bool controlHadLit = false;
                bool contendedHasLit = false;
                for (int dx = 0; dx < SolTiming.DotsPerCharacter; dx++)
                {
                    controlHadLit |= uncontended[cellStart + dx] == s_pixelOn;
                    contendedHasLit |= contended[cellStart + dx] == s_pixelOn;
                }

                controlHadLit.Should().BeTrue($"control '#' glyph should have lit pixels on scanline {scanline}");
                if (!contendedHasLit)
                {
                    blanked.Add(column);
                }
            }

            return blanked;
        }
    }

    /// <summary>
    ///  Verifies Table 7-4 encodings across Normal, Shift, <c>ShiftLock</c>, <c>UpperCase</c>, and <c>Control</c>,
    ///  plus held-key deduplication (pp. VII-18..21, §8.6.2 pp. VIII-38..45).
    /// </summary>
    [TestMethod]
    public void KeyboardTable74EncodingsAndModifiers()
    {
        SolKeyboard kb = new(SolModel.Sol20);

        (SolKey Key, byte Normal, byte Shifted, byte Controlled)[] triplets =
        [
            (SolKey.D1, 0x31, 0x21, 0x01),
            (SolKey.D2, 0x32, 0x22, 0x02),
            (SolKey.D3, 0x33, 0x23, 0x03),
            (SolKey.D4, 0x34, 0x24, 0x04),
            (SolKey.D5, 0x35, 0x25, 0x05),
            (SolKey.D6, 0x36, 0x26, 0x06),
            (SolKey.D7, 0x37, 0x27, 0x07),
            (SolKey.D8, 0x38, 0x28, 0x08),
            (SolKey.D9, 0x39, 0x29, 0x09),
            (SolKey.D0, 0x30, 0x20, 0x00),
            (SolKey.Minus, 0x2D, 0x3D, 0x0D),
            (SolKey.Caret, 0x5E, 0x7E, 0x1E),
            (SolKey.Backslash, 0x5C, 0x7C, 0x1C),
            (SolKey.Delete, 0x7F, 0x5F, 0x1F),
            (SolKey.At, 0x40, 0x60, 0x00),
            (SolKey.LeftBracket, 0x5B, 0x7B, 0x1B),
            (SolKey.Semicolon, 0x3B, 0x2B, 0x0B),
            (SolKey.Colon, 0x3A, 0x2A, 0x0A),
            (SolKey.RightBracket, 0x5D, 0x7D, 0x1D),
            (SolKey.Comma, 0x2C, 0x3C, 0x0C),
            (SolKey.Period, 0x2E, 0x3E, 0x0E),
            (SolKey.Slash, 0x2F, 0x3F, 0x0F),
            (SolKey.A, 0x61, 0x41, 0x01),
            (SolKey.M, 0x6D, 0x4D, 0x0D),
            (SolKey.Z, 0x7A, 0x5A, 0x1A),
        ];

        foreach ((SolKey key, byte normal, byte shifted, byte controlled) in triplets)
        {
            AssertKeyTriplet(kb, key, normal, shifted, controlled);
        }

        kb.PowerOnReset();
        kb.Press(SolKey.A).Should().BeTrue();
        kb.ReadData().Should().Be(0x61);
        kb.KeyReady.Should().BeFalse();
        kb.Press(SolKey.A).Should().BeTrue();
        kb.KeyReady.Should().BeFalse("holding an already-depressed key does not strobe a second time");
        kb.Release(SolKey.A);
        kb.Press(SolKey.A).Should().BeTrue();
        kb.KeyReady.Should().BeTrue();

        kb.PowerOnReset();
        kb.Press(SolKey.RightShift);
        kb.Press(SolKey.D0);
        kb.Data.Should().Be(0x20);

        kb.PowerOnReset();
        kb.Press(SolKey.RightControl);
        kb.Press(SolKey.Shift);
        kb.Press(SolKey.M);
        kb.Data.Should().Be(0x0D, "Control overrides Shift");

        kb.PowerOnReset();
        kb.Press(SolKey.ShiftLock);
        kb.ShiftLock.Should().BeTrue();
        kb.Press(SolKey.A);
        kb.Data.Should().Be(0x41);
        kb.Release(SolKey.A);
        kb.Press(SolKey.Shift);
        kb.ShiftLock.Should().BeFalse();
        kb.Release(SolKey.Shift);
        kb.Press(SolKey.A);
        kb.Data.Should().Be(0x61);

        kb.Press(SolKey.ShiftLock);
        kb.ShiftLock.Should().BeTrue();
        kb.Press(SolKey.RightShift);
        kb.ShiftLock.Should().BeFalse();

        kb.PowerOnReset();
        kb.Press(SolKey.UpperCase);
        kb.UpperCase.Should().BeTrue();
        kb.Press(SolKey.M);
        kb.Data.Should().Be(0x4D);
        kb.Release(SolKey.M);
        kb.Press(SolKey.D0);
        kb.Data.Should().Be(0x30);
        kb.Press(SolKey.Semicolon);
        kb.Data.Should().Be(0x3B);
        kb.Press(SolKey.LeftBracket);
        kb.Data.Should().Be(0x5B);
        kb.Press(SolKey.Control);
        kb.Press(SolKey.M);
        kb.Data.Should().Be(0x0D);

        (SolKey Key, byte Code)[] specials =
        [
            (SolKey.ModeSelect, 0x80),
            (SolKey.Left, 0x81),
            (SolKey.Clear, 0x8B),
            (SolKey.Load, 0x8C),
            (SolKey.Home, 0x8E),
            (SolKey.Right, 0x93),
            (SolKey.Up, 0x97),
            (SolKey.Down, 0x9A),
        ];

        foreach ((SolKey key, byte expected) in specials)
        {
            kb.PowerOnReset();
            kb.Press(key);
            kb.Data.Should().Be(expected);
            kb.Release(key);

            kb.Press(SolKey.Shift);
            kb.Press(SolKey.UpperCase);
            kb.Press(SolKey.Control);
            kb.Press(key);
            kb.Data.Should().Be(expected);
        }
    }

    /// <summary>
    ///  Verifies the 85-key Sol-20 keypad vs 70-key Sol-10, 2,048-cycle queued delivery gap, ~15 Hz <c>REPEAT</c>,
    ///  warm <c>POC*</c> reset vs power-on reset, and the <c>UPPER CASE + REPEAT</c> restart chord.
    /// </summary>
    [TestMethod]
    public void KeyboardKeypadGapRepeatAndRestartChord()
    {
        SolKeyboard sol20 = new(SolModel.Sol20);
        SolKeyboard sol10 = new(SolModel.Sol10);

        for (SolKey key = SolKey.KeypadMinus; key <= SolKey.KeypadPlus; key++)
        {
            sol20.HasKey(key).Should().BeTrue();
            sol20.Press(key).Should().BeTrue();
            sol20.Release(key);

            sol10.HasKey(key).Should().BeFalse();
            sol10.Press(key).Should().BeFalse();
        }

        // Queued delivery gap (2,048 cycles).
        sol20.PowerOnReset();
        sol20.Type('A').Should().BeTrue();
        sol20.Type('B').Should().BeTrue();
        sol20.PeekData().Should().Be((byte)'A');
        sol20.KeyReady.Should().BeTrue();
        sol20.ReadData().Should().Be((byte)'A');
        sol20.KeyReady.Should().BeFalse();

        TickKeyboard(sol20, 2047);
        sol20.KeyReady.Should().BeFalse();
        TickKeyboard(sol20, 1);
        sol20.KeyReady.Should().BeTrue();
        sol20.ReadData().Should().Be((byte)'B');

        // ~15 Hz auto-repeat while REPEAT and a character key remain held.
        sol20.PowerOnReset();
        sol20.Press(SolKey.A).Should().BeTrue();
        sol20.Press(SolKey.Repeat).Should().BeTrue();
        sol20.ReadData().Should().Be((byte)'a');
        TickKeyboard(sol20, SolTiming.RepeatIntervalCycles - 1);
        sol20.KeyReady.Should().BeFalse();
        TickKeyboard(sol20, 1);
        sol20.KeyReady.Should().BeTrue();
        sol20.ReadData().Should().Be((byte)'a');
        sol20.Release(SolKey.A);
        TickKeyboard(sol20, SolTiming.RepeatIntervalCycles + 10);
        sol20.KeyReady.Should().BeFalse();

        // Active REPEAT must not overwrite an unread or same-tick dequeued software-typed byte.
        sol20.PowerOnReset();
        sol20.Press(SolKey.A).Should().BeTrue();
        sol20.Press(SolKey.Repeat).Should().BeTrue();
        sol20.ReadData().Should().Be((byte)'a');
        TickKeyboard(sol20, SolTiming.RepeatIntervalCycles - 2048);
        sol20.Type('X').Should().BeTrue();
        sol20.Type('Y').Should().BeTrue();
        sol20.ReadData().Should().Be((byte)'X');
        // After 2,048 ticks, _deliveryGap hits 0 ('Y' dequeues) on the exact same tick _repeatRemaining hits 0.
        TickKeyboard(sol20, 2048);
        sol20.KeyReady.Should().BeTrue();
        sol20.ReadData().Should().Be((byte)'Y', "REPEAT must not overwrite a newly dequeued typed byte");
        // Once the typed queue has drained, the next REPEAT interval resumes auto-repeating 'a'.
        TickKeyboard(sol20, SolTiming.RepeatIntervalCycles);
        sol20.KeyReady.Should().BeTrue();
        sol20.ReadData().Should().Be((byte)'a');
        sol20.Release(SolKey.A);
        sol20.Release(SolKey.Repeat);

        // Warm Reset() preserves keyboard latches and held keys while clearing KeyReady; PowerOnReset() clears all.
        int restarts = 0;
        sol20.RestartRequested = () =>
        {
            restarts++;
            sol20.Reset();
        };

        sol20.PowerOnReset();
        sol20.Press(SolKey.ShiftLock);
        sol20.Press(SolKey.UpperCase);
        sol20.Press(SolKey.Repeat);
        restarts.Should().Be(1);
        sol20.ShiftLock.Should().BeTrue();
        sol20.UpperCase.Should().BeTrue();

        sol20.Release(SolKey.Repeat);
        sol20.Press(SolKey.Repeat);
        restarts.Should().Be(2);

        sol20.PowerOnReset();
        sol20.ShiftLock.Should().BeFalse();
        sol20.UpperCase.Should().BeFalse();
    }

    private static SolDisplay CreateDisplay(SolConfiguration? configuration = null)
    {
        SolConfiguration config = configuration ?? new SolConfiguration();
        return new(config, SolCharacterPatterns.For(config.CharacterSet));
    }

    private static void ClockDisplay(SolDisplay display, int cycles)
    {
        for (int index = 0; index < cycles; index++)
        {
            display.Clock();
        }
    }

    private static void AdvanceToFrame(SolDisplay display, ulong targetFrame)
    {
        while (display.Frames < targetFrame)
        {
            int cycles = Math.Max(
                1,
                (SolTiming.DotsPerFrame - display.DotInFrame + SolTiming.DotsPerCpuCycle - 1) / SolTiming.DotsPerCpuCycle);

            ClockDisplay(display, cycles);
        }
    }

    private static void TickKeyboard(SolKeyboard keyboard, int cycles)
    {
        for (int index = 0; index < cycles; index++)
        {
            if (keyboard.IsActive)
            {
                keyboard.Tick();
            }
        }
    }

    private static bool CellHasAnyPixel(ReadOnlySpan<uint> pixels, int column, int row, uint color)
    {
        int baseX = column * SolTiming.DotsPerCharacter;
        int baseY = row * SolTiming.LinesPerRow;
        for (int dy = 0; dy < SolTiming.LinesPerRow; dy++)
        {
            int lineOffset = (baseY + dy) * SolTiming.ActiveWidth + baseX;
            for (int dx = 0; dx < SolTiming.DotsPerCharacter; dx++)
            {
                if (pixels[lineOffset + dx] == color)
                {
                    return true;
                }
            }
        }

        return false;
    }

    private static bool CellAllPixelsEqual(ReadOnlySpan<uint> pixels, int column, int row, uint color)
    {
        int baseX = column * SolTiming.DotsPerCharacter;
        int baseY = row * SolTiming.LinesPerRow;
        for (int dy = 0; dy < SolTiming.LinesPerRow; dy++)
        {
            int lineOffset = (baseY + dy) * SolTiming.ActiveWidth + baseX;
            for (int dx = 0; dx < SolTiming.DotsPerCharacter; dx++)
            {
                if (pixels[lineOffset + dx] != color)
                {
                    return false;
                }
            }
        }

        return true;
    }

    private static void AssertKeyTriplet(
        SolKeyboard keyboard,
        SolKey key,
        byte normal,
        byte shifted,
        byte controlled)
    {
        keyboard.PowerOnReset();
        keyboard.Press(key);
        keyboard.Data.Should().Be(normal, $"normal {key}");

        keyboard.PowerOnReset();
        keyboard.Press(SolKey.Shift);
        keyboard.Press(key);
        keyboard.Data.Should().Be(shifted, $"shifted {key}");

        keyboard.PowerOnReset();
        keyboard.Press(SolKey.Control);
        keyboard.Press(key);
        keyboard.Data.Should().Be(controlled, $"controlled {key}");
    }

    private static string GetOptionalRomPath(string fileName)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_SOL_ROMS");
        if (string.IsNullOrEmpty(folder))
        {
            Assert.Inconclusive($"Set RETROCORE_SOL_ROMS to the folder with {fileName}.");
        }

        string path = Path.Join(folder, fileName);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"Missing {fileName} in RETROCORE_SOL_ROMS ({folder}).");
        }

        return path;
    }

    private static bool IsNonEncodingKey(SolKey key) => key switch
    {
        SolKey.Shift => true,
        SolKey.RightShift => true,
        SolKey.ShiftLock => true,
        SolKey.Control => true,
        SolKey.RightControl => true,
        SolKey.UpperCase => true,
        SolKey.Repeat => true,
        SolKey.Local => true,
        SolKey.Break => true,
        _ => false,
    };

    private static (int Column, int LowNibble) GetMatrixAddress(SolKey key) => key switch
    {
        SolKey.Escape => (0x1, 0xB),
        SolKey.D0 => (0x2, 0x0),
        SolKey.D1 => (0x2, 0x1),
        SolKey.D2 => (0x2, 0x2),
        SolKey.D3 => (0x2, 0x3),
        SolKey.D4 => (0x2, 0x4),
        SolKey.D5 => (0x2, 0x5),
        SolKey.D6 => (0x2, 0x6),
        SolKey.D7 => (0x2, 0x7),
        SolKey.D8 => (0x2, 0x8),
        SolKey.D9 => (0x2, 0x9),
        SolKey.Colon => (0x2, 0xA),
        SolKey.Semicolon => (0x2, 0xB),
        SolKey.Space => (0x4, 0x0),
        SolKey.KeypadAsterisk => (0x4, 0xA),
        SolKey.KeypadPlus => (0x4, 0xB),
        SolKey.KeypadMinus => (0x4, 0xD),
        SolKey.KeypadPeriod => (0x4, 0xE),
        SolKey.KeypadSlash => (0x4, 0xF),
        SolKey.Tab => (0x5, 0x9),
        SolKey.LineFeed => (0x5, 0xA),
        SolKey.Return => (0x5, 0xD),
        SolKey.Comma => (0x6, 0xC),
        SolKey.Minus => (0x6, 0xD),
        SolKey.Period => (0x6, 0xE),
        SolKey.Slash => (0x6, 0xF),
        SolKey.Right => (0x8, 0x3),
        SolKey.Up => (0x8, 0x7),
        SolKey.Down => (0x8, 0xA),
        SolKey.At => (0x9, 0x0),
        SolKey.A => (0xA, 0x1),
        SolKey.B => (0xA, 0x2),
        SolKey.C => (0xA, 0x3),
        SolKey.D => (0xA, 0x4),
        SolKey.E => (0xA, 0x5),
        SolKey.F => (0xA, 0x6),
        SolKey.G => (0xA, 0x7),
        SolKey.H => (0xA, 0x8),
        SolKey.I => (0xA, 0x9),
        SolKey.J => (0xA, 0xA),
        SolKey.K => (0xA, 0xB),
        SolKey.L => (0xA, 0xC),
        SolKey.M => (0xA, 0xD),
        SolKey.N => (0xA, 0xE),
        SolKey.O => (0xA, 0xF),
        SolKey.P => (0xB, 0x0),
        SolKey.Q => (0xB, 0x1),
        SolKey.R => (0xB, 0x2),
        SolKey.S => (0xB, 0x3),
        SolKey.T => (0xB, 0x4),
        SolKey.U => (0xB, 0x5),
        SolKey.V => (0xB, 0x6),
        SolKey.W => (0xB, 0x7),
        SolKey.X => (0xB, 0x8),
        SolKey.Y => (0xB, 0x9),
        SolKey.Z => (0xB, 0xA),
        SolKey.ModeSelect => (0xC, 0x0),
        SolKey.Left => (0xC, 0x1),
        SolKey.Clear => (0xC, 0xB),
        SolKey.Load => (0xC, 0xC),
        SolKey.Home => (0xC, 0xE),
        SolKey.Delete => (0xD, 0xF),
        SolKey.Keypad0 => (0xE, 0x0),
        SolKey.Keypad1 => (0xE, 0x1),
        SolKey.Keypad2 => (0xE, 0x2),
        SolKey.Keypad3 => (0xE, 0x3),
        SolKey.Keypad4 => (0xE, 0x4),
        SolKey.Keypad5 => (0xE, 0x5),
        SolKey.Keypad6 => (0xE, 0x6),
        SolKey.Keypad7 => (0xE, 0x7),
        SolKey.Keypad8 => (0xE, 0x8),
        SolKey.Keypad9 => (0xE, 0x9),
        SolKey.LeftBracket => (0xF, 0xB),
        SolKey.Backslash => (0xF, 0xC),
        SolKey.RightBracket => (0xF, 0xD),
        SolKey.Caret => (0xF, 0xE),
        _ => throw new ArgumentOutOfRangeException(nameof(key), key, "Not an encoding key."),
    };
}
