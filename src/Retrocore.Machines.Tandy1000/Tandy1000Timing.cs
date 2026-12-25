// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  The Tandy 1000's clocks, all divided from its 28.63636 MHz crystal.
/// </summary>
internal static class Tandy1000Timing
{
    /// <summary>
    ///  The dots of a scan line, 910 of which NTSC has and 912 of which the BIOS's 6845 tables make.
    /// </summary>
    public const int DotsPerLine = 912;

    /// <summary>
    ///  The scan lines of a frame, from the BIOS's 6845 tables.
    /// </summary>
    public const int LinesPerFrame = 262;

    /// <summary>
    ///  The dots of a CPU clock at 4.77 MHz.
    /// </summary>
    public const int DotsPerSlowClock = 3;

    /// <summary>
    ///  The dots of a CPU clock at the 1000 SX's 7.16 MHz.
    /// </summary>
    public const int DotsPerFastClock = 2;

    /// <summary>
    ///  Gets the dot clock, half the crystal: 14.31818 MHz, which is 315/22 MHz.
    /// </summary>
    public static ClockRate Dots { get; } = new(157_500_000, 11);
}
