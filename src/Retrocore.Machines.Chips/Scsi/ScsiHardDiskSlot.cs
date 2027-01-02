// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Chips.Scsi;

/// <summary>
///  A machine's place for a SCSI hard disk. A write to a locked one fails with the Data Protect sense key.
/// </summary>
[Stateful]
public sealed partial class ScsiHardDiskSlot : HardDiskSlot
{
    /// <summary>
    ///  Creates the place, with no disk.
    /// </summary>
    /// <param name="scsiId">The drive's SCSI ID.</param>
    /// <param name="id">The device's id, such as <c>scsi0</c>.</param>
    /// <param name="name">Its name, such as <c>SCSI disk 0</c>.</param>
    /// <param name="description">What it is.</param>
    /// <param name="controller">The controller it is on.</param>
    /// <param name="commonSize">What a blank 20 MB disk is, for a host's menu.</param>
    /// <param name="clocksPerSecond">The rate of <paramref name="now"/>'s clock.</param>
    /// <param name="now">Gets the machine's clock.</param>
    /// <param name="alsoNamed">The other extensions that images for the machine have, such as <c>po</c>.</param>
    public ScsiHardDiskSlot(
        int scsiId,
        string id,
        string name,
        string description,
        string controller,
        string commonSize,
        ulong clocksPerSecond,
        Func<ulong> now,
        params IEnumerable<string> alsoNamed)
        : base(id, name, description, controller, Sizes(commonSize), clocksPerSecond, now, alsoNamed)
    {
        Drive = new(scsiId) { BlockMoved = Touch };
    }

    /// <summary>
    ///  Gets the drive on the bus.
    /// </summary>
    public ScsiHardDisk Drive { get; }

    /// <inheritdoc/>
    protected override IBlockDevice? Blocks
    {
        get => Drive.Blocks;
        set => Drive.Blocks = value;
    }
}
