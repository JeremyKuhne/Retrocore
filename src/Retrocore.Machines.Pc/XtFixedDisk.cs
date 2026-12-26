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
    ///  The cylinders and heads of the drives that the adapter's BIOS has in the table at its address <c>38h</c>.
    /// </summary>
    internal static readonly (int Cylinders, int Heads)[] s_table = [(612, 4), (615, 6), (977, 5), (615, 4)];

    private static readonly (int Megabytes, int Entry)[] s_blanks = [(20, 3), (32, 1), (42, 2)];

    /// <summary>
    ///  Creates the place, with no drive.
    /// </summary>
    /// <param name="number">The drive, 0 or 1.</param>
    /// <param name="clocksPerSecond">The rate of the clock.</param>
    /// <param name="now">Gets the clock.</param>
    internal XtFixedDisk(int number, ulong clocksPerSecond, Func<ulong> now)
        : base(
            number,
            "Western Digital WD1002S-WX2",
            s_table,
            s_blanks,
            static entry => $"The adapter's drive table {entry}",
            clocksPerSecond,
            now)
    {
    }

    /// <summary>
    ///  Gets the two jumpers that choose the drive's table, both off without a drive.
    /// </summary>
    internal int Jumpers => IsConnected ? Entry : 3;
}
