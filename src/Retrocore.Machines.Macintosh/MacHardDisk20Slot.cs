// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Media;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  A place for Apple's Hard Disk 20 on the Macintosh's external drive port. Without an image there is no disk.
/// </summary>
public sealed class MacHardDisk20Slot : HardDiskSlot
{
    private readonly MacDrives _drives;

    /// <summary>
    ///  Creates the place, with no disk.
    /// </summary>
    /// <param name="drives">The drives it is among.</param>
    /// <param name="number">Its place in the chain, from 0.</param>
    /// <param name="cell">The clocks of a bit on the line, of the IWM's FCLK input.</param>
    /// <param name="clocksPerSecond">The rate of <paramref name="now"/>'s clock.</param>
    /// <param name="now">Gets the IWM's clock.</param>
    internal MacHardDisk20Slot(MacDrives drives, int number, int cell, ulong clocksPerSecond, Func<ulong> now)
        : base(
            DeviceId(number),
            number == 0 ? "Hard Disk 20" : $"Hard Disk 20 {number + 1}",
            "Apple Hard Disk 20, on the external drive port",
            drives.Controller,
            Sizes("For the Finder to initialize, as the size of Apple's Hard Disk 20"),
            clocksPerSecond,
            now)
    {
        _drives = drives;
        Drive = new(cell) { BlockMoved = Touch };
    }

    /// <summary>
    ///  Gets a place's device identifier.
    /// </summary>
    /// <param name="number">Its place in the chain, from 0.</param>
    /// <returns>The identifier, such as <c>hd20-0</c>.</returns>
    public static string DeviceId(int number) => $"hd20-{number}";

    /// <summary>
    ///  Gets the disk's end of the connection.
    /// </summary>
    internal MacHardDisk20 Drive { get; }

    /// <inheritdoc/>
    protected override IBlockDevice? Blocks
    {
        get => Drive.Blocks;
        set => _drives.Change(() => Drive.Blocks = value);
    }
}
