// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Imsai;

/// <summary>
///  The IMSAI 8080's clocks.
/// </summary>
public static class ImsaiTiming
{
    /// <summary>
    ///  The 8080's clock: 2 MHz, an 18 MHz crystal divided by 9.
    /// </summary>
    public const int ClockHertz = 2_000_000;

    /// <summary>
    ///  The CPU cycles in one 60 Hz terminal frame.
    /// </summary>
    public const int CyclesPerFrame = ClockHertz / 60;
}
