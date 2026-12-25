// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  What an IBM PC has.
/// </summary>
public sealed record PcOptions
{
    /// <summary>
    ///  Gets the RAM in kilobytes: 16, 32, 48, or 64 to 640 in steps of 32.
    /// </summary>
    public int RamKilobytes { get; init; } = 640;

    /// <summary>
    ///  Gets the diskette drives, 0 to 4, double-sided with 40 tracks.
    /// </summary>
    public int DriveCount { get; init; } = 2;

    /// <summary>
    ///  Gets the display the switches name.
    /// </summary>
    public PcDisplay Display { get; init; } = PcDisplay.Color80;
}
