// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A fixed disk drive of the IBM Personal Computer AT.
/// </summary>
/// <remarks>
///  <para>
///   The BIOS's table numbers its drives' types from 1. Connecting a drive writes its type to the battery's memory, as
///   IBM's Setup would, and the BIOS uses it from the next start.
///  </para>
/// </remarks>
public sealed class AtFixedDisk : PcFixedDisk
{
    // The cylinders and heads of types 1 to 14 in the BIOS's table, from the Technical Reference.
    private static readonly (int Cylinders, int Heads)[] s_types =
    [
        (306, 4), (615, 4), (615, 6), (940, 8), (940, 6), (615, 4), (462, 8),
        (733, 5), (900, 15), (820, 3), (855, 5), (855, 7), (306, 8), (733, 7)
    ];

    private static readonly (int Megabytes, int Entry)[] s_blanks = [(10, 0), (20, 1), (30, 7), (44, 13), (117, 8)];

    private readonly Action<AtFixedDisk> _connected;

    /// <summary>
    ///  Creates the place, with no drive.
    /// </summary>
    /// <param name="number">The drive, 0 or 1.</param>
    /// <param name="now">Gets the clock of <see cref="PcTiming"/>.</param>
    /// <param name="connected">What to do with the drive when its image is another.</param>
    internal AtFixedDisk(int number, Func<ulong> now, Action<AtFixedDisk> connected)
        : base(
            number,
            "Fixed Disk and Diskette Drive Adapter",
            s_types,
            s_blanks,
            static entry => $"The BIOS's type {entry + 1}",
            PcTiming.ClockHertz,
            now) => _connected = connected;

    /// <summary>
    ///  Gets the drive's type in the BIOS's table, or 0 when there is no drive.
    /// </summary>
    public int Type => Entry + 1;

    /// <inheritdoc/>
    private protected override void OnConnected() => _connected(this);
}
