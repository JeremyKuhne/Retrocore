// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  The MSX's clocks: the Z80 at 3.579545 MHz, which on the SVI-728 is the video display processor's 10.738635 MHz
///  crystal divided by three, and the sound chip at half the Z80's.
/// </summary>
public static class MsxTiming
{
    /// <summary>
    ///  The Z80's clock in whole hertz (the standard's 3.579545 MHz, the NTSC color carrier).
    /// </summary>
    public const int ClockHertz = 3_579_545;

    /// <summary>
    ///  The clock of the FS-A1ST's R800, twice the Z80's, which that machine's time is counted in.
    /// </summary>
    public const int R800ClockHertz = 2 * ClockHertz;

    /// <summary>
    ///  The video display processor's clocks to each of the Z80's.
    /// </summary>
    public const int VideoClocksPerCycle = 3;

    /// <summary>
    ///  The clocks of an MSX2's V9938 to each of the Z80's, which the chip itself divides from its 21.47727 MHz crystal.
    /// </summary>
    public const int V9938ClocksPerCycle = 6;
}
