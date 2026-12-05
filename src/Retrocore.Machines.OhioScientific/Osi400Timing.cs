// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.OhioScientific;

/// <summary>
///  The 412A's nominal CPU clock and its external terminal's timing.
/// </summary>
public static class Osi400Timing
{
    /// <summary>
    ///  The nominal 6502 clock, in hertz.
    /// </summary>
    public const int ClockHertz = 1_000_000;

    /// <summary>
    ///  The CPU cycles in a 60 Hz terminal frame.
    /// </summary>
    public const int CyclesPerFrame = ClockHertz / 60;

    /// <summary>
    ///  Gets the CPU cycles for a ten-bit serial character.
    /// </summary>
    /// <param name="baud">The baud rate.</param>
    /// <returns>The cycles.</returns>
    public static int CyclesPerCharacter(int baud)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(baud);
        return ClockHertz * 10 / baud;
    }
}
