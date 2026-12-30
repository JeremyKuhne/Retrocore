// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  The Sol's clocks and video timing (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §8.3.2 pp. VIII-8..11,
///  §8.5.4 pp. VIII-28..33; schematics <c>102002</c> and <c>104002</c>).
/// </summary>
public static class SolTiming
{
    /// <summary>
    ///  The 14.31818 MHz master dot crystal (4 × NTSC colorburst = 157,500,000 / 11 Hz).
    /// </summary>
    public static ClockRate CrystalRate { get; } = new(157_500_000, 11);

    /// <summary>
    ///  The standard CPU clock divisor jumpered on the Sol-PC board (÷7; ÷6 and ÷5 are optional, pp. VIII-8..11).
    /// </summary>
    public const int ClockDivisor = 7;

    /// <summary>
    ///  The 8080A's exact clock rate: 22,500,000 / 11 Hz (~2.045454 MHz).
    /// </summary>
    public static ClockRate ClockRate { get; } = new(22_500_000, 11);

    /// <summary>
    ///  The 8080A's nearest integer clock rate in hertz (2,045,455 Hz).
    /// </summary>
    public const int ClockHertz = 2_045_455;

    /// <summary>
    ///  Dot clocks per 8080A clock state with the standard ÷7 divisor.
    /// </summary>
    public const int DotsPerCpuCycle = 7;

    /// <summary>
    ///  Dot clocks per character cell width.
    /// </summary>
    public const int DotsPerCharacter = 9;

    /// <summary>
    ///  Raster scanlines per character row.
    /// </summary>
    public const int LinesPerRow = 13;

    /// <summary>
    ///  Visible character columns per line.
    /// </summary>
    public const int ActiveColumns = 64;

    /// <summary>
    ///  Total character columns per horizontal line, including blanking and sync.
    /// </summary>
    public const int TotalColumns = 102;

    /// <summary>
    ///  Horizontal character column at which the 64 active character cells begin after 13 columns of left blanking,
    ///  so active columns <c>13</c>–<c>76</c> (<c>U33:U31</c> counts <c>$40</c>–<c>$7F</c>, dots <c>117</c>–<c>692</c>)
    ///  immediately precede <see cref="ScanAdvanceColumn"/> (Figure 8-4, pp. VIII-25..27; schematic <c>102002</c>,
    ///  Sheet 4, p. X-17).
    /// </summary>
    public const int FirstActiveColumn = 13;

    /// <summary>
    ///  Character column at which the horizontal scan counter (<c>U33</c> pin 11 <c>QD</c>, count <c>$80</c>) asserts
    ///  <c>SCAN ADV</c> and advances the row address (schematic <c>102002</c>, Sheet 4, p. X-17).
    /// </summary>
    public const int ScanAdvanceColumn = 77;

    /// <summary>
    ///  Total dot clocks per horizontal line (102 × 9 = 918).
    /// </summary>
    public const int DotsPerLine = TotalColumns * DotsPerCharacter;

    /// <summary>
    ///  Visible horizontal resolution in dots (64 × 9 = 576).
    /// </summary>
    public const int ActiveWidth = ActiveColumns * DotsPerCharacter;

    /// <summary>
    ///  Visible character rows per frame.
    /// </summary>
    public const int ActiveRows = 16;

    /// <summary>
    ///  Total character rows per frame, including vertical blanking and sync.
    /// </summary>
    public const int TotalRows = 20;

    /// <summary>
    ///  Total raster scanlines per frame (20 × 13 = 260).
    /// </summary>
    public const int LinesPerFrame = TotalRows * LinesPerRow;

    /// <summary>
    ///  Visible vertical resolution in scanlines (16 × 13 = 208).
    /// </summary>
    public const int ActiveHeight = ActiveRows * LinesPerRow;

    /// <summary>
    ///  Total dot clocks per frame (918 × 260 = 238,680; ~59.99 Hz field rate).
    /// </summary>
    public const int DotsPerFrame = DotsPerLine * LinesPerFrame;

    /// <summary>
    ///  Whole CPU clock states required to span one full <see cref="DotsPerFrame"/> video frame from frame start
    ///  (<c>ceil(238,680 / 7) = 34,098</c>; exact frame length is <c>34,097 + 1/7</c> states, or <c>238,680</c> states
    ///  every 7 frames).
    /// </summary>
    public const int CyclesPerFrame = (DotsPerFrame + DotsPerCpuCycle - 1) / DotsPerCpuCycle;

    /// <summary>
    ///  The 250 ms scroll-timer one-shot duration in CPU cycles after writing port <c>$FE</c> (p. VIII-33).
    /// </summary>
    public const int ScrollTimerCycles = 511_364;

    /// <summary>
    ///  The 250 ms scroll-timer one-shot duration in dot clocks.
    /// </summary>
    public const ulong ScrollTimerDots = (ulong)ScrollTimerCycles * DotsPerCpuCycle;

    /// <summary>
    ///  Half-period of the blinking cursor in video frames (~0.25 s on, ~0.25 s off, ~2 Hz).
    /// </summary>
    public const int CursorBlinkHalfPeriodFrames = 15;

    /// <summary>
    ///  CPU clock states between auto-repeated key strobes while <c>REPEAT</c> is held (~15 Hz).
    /// </summary>
    public const int RepeatIntervalCycles = 136_364;
}
