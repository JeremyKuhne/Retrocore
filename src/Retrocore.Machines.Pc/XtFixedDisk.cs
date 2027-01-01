// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A fixed disk drive on the <see cref="XtFixedDiskAdapter"/>.
/// </summary>
public sealed class XtFixedDisk : PcFixedDisk
{
    /// <summary>
    ///  Creates the place, with no drive.
    /// </summary>
    /// <param name="number">The drive, 0 or 1.</param>
    /// <param name="bios">The adapter's BIOS.</param>
    /// <param name="clocksPerSecond">The rate of the clock.</param>
    /// <param name="now">Gets the clock.</param>
    internal XtFixedDisk(int number, XtFixedDiskBios bios, ulong clocksPerSecond, Func<ulong> now)
        : base(
            number,
            bios.Controller,
            bios.Table,
            bios.Blanks,
            static entry => $"The adapter's drive table {entry}",
            clocksPerSecond,
            now)
    {
    }

    /// <summary>
    ///  Gets the two switches that choose the drive's table, both off without a drive.
    /// </summary>
    internal int Switches => IsConnected ? Entry : 3;
}
