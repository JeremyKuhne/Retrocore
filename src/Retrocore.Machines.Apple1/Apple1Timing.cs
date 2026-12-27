// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple1;

/// <summary>
///  The Apple-1's clocks, in cycles of its character clock, which drives the 6502 but for the RAM's refresh.
/// </summary>
/// <remarks>
///  <para>
///   Four cycles of a scanline's 65 refresh the RAM, with the 6502 held in phase 1, which leaves it 0.960 MHz (Apple-1
///   Operation Manual, specifications and page 8). They come where the terminal's horizontal counter has its units at
///   nine (<c>H10</c>) and <c>H6</c> high (schematic 00101, sheets 1 and 2): the 10th, 20th, 30th and 40th characters.
///  </para>
/// </remarks>
public static class Apple1Timing
{
    /// <summary>
    ///  Cycles per second: the 14.31818 MHz crystal divided by fourteen.
    /// </summary>
    public const int ClockHertz = 1_022_727;

    /// <summary>
    ///  Cycles per scanline.
    /// </summary>
    public const int CyclesPerLine = 65;

    /// <summary>
    ///  Scanlines per frame, at 60 frames a second.
    /// </summary>
    public const int LinesPerFrame = 262;

    /// <summary>
    ///  Cycles per frame: the most a character can wait for the terminal to take it.
    /// </summary>
    public const int CyclesPerFrame = CyclesPerLine * LinesPerFrame;

    /// <summary>
    ///  Cycles per millisecond.
    /// </summary>
    public const int CyclesPerMillisecond = ClockHertz / 1000;
}
