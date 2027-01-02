// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Partitions;

/// <summary>
///  The cylinders, heads and sectors of an IBM PC's fixed disk, by which its partition table places partitions.
/// </summary>
/// <param name="Cylinders">The cylinders.</param>
/// <param name="Heads">The heads.</param>
/// <param name="SectorsPerTrack">The sectors on a track.</param>
/// <remarks>
///  <para>
///   The BIOSes know a drive by a table of cylinders and heads, each with 17 sectors a track: the AT's from the
///   <em>IBM Personal Computer AT Technical Reference</em> (1502494, 1984), the WD1002S-WX2 adapter's at address
///   <c>38h</c> of its ROM, and that of IBM's adapter for the PC XT at <c>3E7h</c> of its own. A disk is of the entry
///   whose size it has, or the largest that it has the sectors for, or the first when it is smaller than all,
///   as <c>Retrocore.Machines.Pc.PcFixedDisk</c> chooses. On the 286 clone with Retrocore's own BIOS a disk has its own
///   shape, which <see cref="Find"/> gives.
///  </para>
/// </remarks>
public readonly record struct PcDiskGeometry(int Cylinders, int Heads, int SectorsPerTrack)
{
    /// <summary>
    ///  The sectors on a track of every drive in the BIOSes' tables.
    /// </summary>
    internal const int Track = 17;

    // The highest cylinder that a partition table's three bytes, and INT 13H, can give.
    private const int LastCylinder = 1023;

    // The sectors on a track and the fewest heads of a disk that no table has: as many sectors as INT 13H can name, and the
    // heads that an AT's controller can. A disk too large for them has twice the heads, and so on.
    private const int OwnTrack = 63;
    private const int LeastOwnHeads = 16;
    private const int MostHeads = 255;

    /// <summary>
    ///  Gets the cylinders and heads of the AT BIOS's types 1 to 14.
    /// </summary>
    internal static IReadOnlyList<(int Cylinders, int Heads)> AtTypes { get; } =
    [
        (306, 4), (615, 4), (615, 6), (940, 8), (940, 6), (615, 4), (462, 8),
        (733, 5), (900, 15), (820, 3), (855, 5), (855, 7), (306, 8), (733, 7)
    ];

    /// <summary>
    ///  Gets the cylinders and heads of the WD1002S-WX2's drive table.
    /// </summary>
    internal static IReadOnlyList<(int Cylinders, int Heads)> TandyTypes { get; } =
    [
        (612, 4), (615, 6), (977, 5), (615, 4)
    ];

    /// <summary>
    ///  Gets the cylinders and heads of the drive table of IBM's Fixed Disk Adapter of 1982.
    /// </summary>
    internal static IReadOnlyList<(int Cylinders, int Heads)> XtTypes { get; } =
    [
        (306, 2), (375, 8), (306, 6), (306, 4)
    ];

    /// <summary>
    ///  Gets the sectors in a cylinder.
    /// </summary>
    internal int CylinderSectors => Heads * SectorsPerTrack;

    /// <summary>
    ///  Gets the sectors that the BIOS reaches.
    /// </summary>
    internal long Sectors => (long)Cylinders * CylinderSectors;

    /// <summary>
    ///  Gets the drive that a BIOS takes a disk of some size for.
    /// </summary>
    /// <param name="blocks">The disk's sectors.</param>
    /// <param name="table">The BIOS's table.</param>
    /// <returns>The geometry.</returns>
    internal static PcDiskGeometry For(long blocks, PcDriveTable table)
    {
        if (table == PcDriveTable.Any) { return Own(blocks); }
        IReadOnlyList<(int Cylinders, int Heads)> types = table switch
        {
            PcDriveTable.At => AtTypes,
            PcDriveTable.Xt => XtTypes,
            _ => TandyTypes
        };

        (int Cylinders, int Heads) best = types[0];
        foreach ((int Cylinders, int Heads) type in types.Skip(1))
        {
            long size = (long)type.Cylinders * type.Heads * Track;
            if (size <= blocks && size > (long)best.Cylinders * best.Heads * Track) { best = type; }
        }

        return new(best.Cylinders, best.Heads, Track);
    }

    /// <summary>
    ///  Gets a disk's own cylinders, heads and sectors: those that its partition table was made for, or without one those
    ///  of the AT BIOS's drive of just its size. Others have 63 sectors to a track, as many whole cylinders as fit, up to
    ///  INT 13H's 1,024, and 16 heads, or if those don't reach all of it the first of 32, 64, 128 and 255 that do.
    /// </summary>
    /// <param name="first">The disk's first sector.</param>
    /// <param name="blocks">The disk's sectors.</param>
    /// <returns>The geometry.</returns>
    public static PcDiskGeometry Find(ReadOnlySpan<byte> first, long blocks) =>
        PcMasterBoot.DrivesOf(first) is { } drives
            ? For(blocks, drives)
            : PcPartitionTable.ShapeOf(first, blocks) ?? Own(blocks);

    private static PcDiskGeometry Own(long blocks)
    {
        foreach ((int Cylinders, int Heads) type in AtTypes)
        {
            if ((long)type.Cylinders * type.Heads * Track == blocks) { return new(type.Cylinders, type.Heads, Track); }
        }

        int heads = LeastOwnHeads;
        while (heads < MostHeads && blocks > (long)(LastCylinder + 1) * heads * OwnTrack)
        {
            heads = Math.Min(heads * 2, MostHeads);
        }

        // INT 13H keeps the last cylinder for tests, so there are at least two.
        return new((int)Math.Clamp(blocks / (heads * OwnTrack), 2, LastCylinder + 1), heads, OwnTrack);
    }

    /// <summary>
    ///  Gets the drive of a disk whose heads and sectors its partition table says: as many cylinders as the disk has, or
    ///  as the largest drive of those heads in the BIOSes' tables that it has the sectors for, and at most 1,024.
    /// </summary>
    /// <param name="blocks">The disk's sectors.</param>
    /// <param name="heads">The heads.</param>
    /// <param name="sectorsPerTrack">The sectors on a track.</param>
    /// <returns>The geometry.</returns>
    internal static PcDiskGeometry Of(long blocks, int heads, int sectorsPerTrack)
    {
        long cylinders = blocks / (heads * sectorsPerTrack);
        if (sectorsPerTrack == Track)
        {
            IEnumerable<int> fits = AtTypes.Concat(TandyTypes).Concat(XtTypes)
                .Where(type => type.Heads == heads && type.Cylinders <= cylinders)
                .Select(type => type.Cylinders);

            if (fits.Any()) { cylinders = fits.Max(); }
        }

        return new((int)Math.Min(cylinders, LastCylinder + 1), heads, sectorsPerTrack);
    }

    /// <summary>
    ///  Gets a sector's place as a partition table gives it: its head, its number with the two high bits of its cylinder,
    ///  and the cylinder's low eight bits. A sector past cylinder 1023 is given as the last of that cylinder.
    /// </summary>
    /// <param name="sector">The sector, from 0.</param>
    /// <returns>The three bytes.</returns>
    internal (byte Head, byte Sector, byte Cylinder) Place(long sector)
    {
        long cylinder = sector / CylinderSectors;
        int head = (int)(sector % CylinderSectors / SectorsPerTrack);
        int number = (int)(sector % SectorsPerTrack) + 1;
        if (cylinder > LastCylinder) { (cylinder, head, number) = (LastCylinder, Heads - 1, SectorsPerTrack); }
        return ((byte)head, (byte)(number | (int)((cylinder >> 2) & 0xC0)), (byte)cylinder);
    }
}
