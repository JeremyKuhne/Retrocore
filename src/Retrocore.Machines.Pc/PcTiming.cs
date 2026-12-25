// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The IBM PC's clocks, all divided from its 14.31818 MHz crystal.
/// </summary>
public static class PcTiming
{
    /// <summary>
    ///  The crystal's cycles, which are the color/graphics adapter's dots, in a clock of the processor.
    /// </summary>
    public const int DotsPerClock = 3;

    /// <summary>
    ///  The processor's clocks in one of the timer's, which makes that 1.193182 MHz.
    /// </summary>
    public const int ClocksPerTimerClock = 4;

    /// <summary>
    ///  The processor's clock to the nearest hertz.
    /// </summary>
    public const int ClockHertz = 4_772_727;

    /// <summary>
    ///  Gets the crystal's rate, which is 315/22 MHz.
    /// </summary>
    public static ClockRate Dots { get; } = new(157_500_000, 11);

    /// <summary>
    ///  Gets the processor's clock, a third of the crystal's.
    /// </summary>
    public static ClockRate Clock { get; } = new(52_500_000, 11);
}
