// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Partitions;

namespace Retrocore.Machines.Pc;

/// <summary>
///  A fixed disk drive of the IBM Personal Computer AT.
/// </summary>
/// <remarks>
///  <para>
///   The BIOS's table numbers its drives' types from 1. Connecting a drive writes its type to the battery's memory, as
///   IBM's Setup would, and the BIOS uses it from the next start.
///  </para>
///  <para>
///   For Retrocore's own BIOS the drive is of no such type, but has its image's own cylinders, heads and sectors
///   (<see cref="PcDiskGeometry.Find"/>), which are written there too.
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

    /// <summary>
    ///  The type of a drive with its image's own shape. Makers of BIOSes for clones used it so; IBM's table ends at 23 here.
    /// </summary>
    internal const int OwnType = 47;

    /// <summary>
    ///  The largest blank disk of any size, in megabytes: all that 16 heads and 63 sectors reach.
    /// </summary>
    internal const int MostMegabytes = 504;

    private const string AnySize = "MB";
    private const int SectorSize = 512;

    // The blocks of a cylinder of a disk of 63 sectors and 16 heads, as a new disk of any size has.
    private const int CylinderBlocks = 63 * 16;

    private readonly Action<AtFixedDisk> _connected;

    /// <summary>
    ///  Creates the place, with no drive.
    /// </summary>
    /// <param name="number">The drive, 0 or 1.</param>
    /// <param name="now">Gets the clock of <see cref="PcTiming"/>.</param>
    /// <param name="connected">What to do with the drive when its image is another.</param>
    /// <param name="hasOwnShape">Whether the drive has its image's own shape, and no type of IBM's.</param>
    internal AtFixedDisk(int number, Func<ulong> now, Action<AtFixedDisk> connected, bool hasOwnShape = false)
        : base(
            number,
            "Fixed Disk and Diskette Drive Adapter",
            s_types,
            s_blanks,
            static entry => $"The BIOS's type {entry + 1}",
            PcTiming.ClockHertz,
            now,
            hasOwnShape ? [OfAnySize] : [])
    {
        _connected = connected;
        HasOwnShape = hasOwnShape;
    }

    /// <summary>
    ///  Gets the drive's type in the BIOS's table, <see cref="OwnType"/> for a drive with its image's own shape, or 0 when
    ///  there is no drive.
    /// </summary>
    public int Type => HasOwnShape && IsConnected ? OwnType : Entry + 1;

    /// <summary>
    ///  Gets whether the drive has its image's own shape, and takes sectors by their number in the whole disk too.
    /// </summary>
    internal bool HasOwnShape { get; }

    private static BlankMedium OfAnySize => new()
    {
        Id = AnySize,
        Label = "Other size...",
        Description = $"Whole megabytes, from 1 to {MostMegabytes}",
        Formats = BlockFormats,
        Size = new()
        {
            Unit = "MB",
            Minimum = 1,
            Maximum = MostMegabytes,
            Default = 200
        }
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A disk of any size has as many whole cylinders as hold its megabytes.
    ///  </para>
    /// </remarks>
    public override IMedium CreateBlank(string kind, int? size)
    {
        if (!HasOwnShape || kind != AnySize) { return base.CreateBlank(kind, size); }
        if (size is not (>= 1 and <= MostMegabytes))
        {
            throw new ArgumentException(
                string.Create(CultureInfo.InvariantCulture, $"A blank {kind} disk is not of size {size}."),
                nameof(size));
        }

        int blocks = size.Value * (1024 * 1024 / SectorSize);
        int cylinders = (blocks + CylinderBlocks - 1) / CylinderBlocks;
        return new MemoryBlockDevice(new byte[cylinders * CylinderBlocks * SectorSize], isReadOnly: false);
    }

    /// <inheritdoc/>
    private protected override (int Cylinders, int Heads, int Sectors) ShapeOf(IBlockDevice blocks)
    {
        if (!HasOwnShape) { return base.ShapeOf(blocks); }
        byte[] first = new byte[SectorSize];
        blocks.ReadBlock(0, first);
        PcDiskGeometry shape = PcDiskGeometry.Find(first, blocks.BlockCount);
        return (shape.Cylinders, shape.Heads, shape.SectorsPerTrack);
    }

    /// <inheritdoc/>
    private protected override void OnConnected() => _connected(this);
}
