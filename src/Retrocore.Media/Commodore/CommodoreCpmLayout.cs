// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Commodore;

/// <summary>
///  Where a CP/M disk for the Commodore 64 or 128 has its records, among the sectors of a Commodore drive's disk.
/// </summary>
/// <remarks>
///  <para>
///   The disks are laid out for the drive's own sectors of 256 bytes, and leave out those its DOS needs. The 128's are
///   described in the <i>Commodore 128 Programmer's Reference Guide</i>, chapter 14, and the 1581's in Commodore's
///   <c>CXDISK.ASM</c>, which is on its CP/M Plus disk of that size; the rest was read off the machines' own disks.
///  </para>
///  <para>
///   The 128's Z80 finds a disk's kind in its first sector, which starts with <c>CBM</c>, the mark by which the
///   8502's kernal starts a disk too, and ends with <c>$FF</c> on a disk of two sides.
///  </para>
/// </remarks>
internal sealed class CommodoreCpmLayout
{
    private const int SectorSize = GcrLayout.SectorSize;
    private const byte Blank = 0xE5;
    private const byte OneSide = 0x00;
    private const byte TwoSides = 0xFF;

    // The one kind of disk whose sectors CP/M takes in steps, and how many.
    private const int C128Step = 5;

    // The 1581's 20 sectors that CP/M leaves to the drive: the first half of the directory's track.
    private const int Drive1581Kept = 20;

    // RTS, on the 8502.
    private const byte Return = 0x60;

    private readonly int[] _sectors;
    private readonly int[] _system;
    private readonly Action<CommodoreCpmLayout, byte[]> _format;

    private CommodoreCpmLayout(
        string machine,
        CpmGeometry geometry,
        CommodoreLayout disk,
        IEnumerable<int> sectors,
        IEnumerable<int> system,
        Action<CommodoreCpmLayout, byte[]> format)
    {
        Machine = machine;
        Geometry = geometry;
        Disk = disk;
        _sectors = [.. sectors];
        _system = [.. system];
        _format = format;
    }

    /// <summary>
    ///  Gets the Commodore 64's, for its CP/M 2.2 cartridge: the first seventeen sectors of each track but the
    ///  directory's, of which the first two tracks have the system. The Commodore directory has the program that loads it.
    /// </summary>
    internal static CommodoreCpmLayout C64 { get; } = new(
        "Commodore 64",
        CpmGeometry.Commodore64,
        GcrDiskLayout.Dos2,
        from track in Enumerable.Range(1, GcrLayout.Tracks)
        where track != CbmDosDisk.DirectoryTrack
        from sector in Enumerable.Range(0, GcrLayout.SectorsOn(GcrLayout.Tracks))
        select GcrDiskLayout.Dos2.IndexOf(track, sector),
        from sector in Enumerable.Range(0, GcrLayout.SectorsOn(CbmDosDisk.DirectoryTrack))
        select GcrDiskLayout.Dos2.IndexOf(CbmDosDisk.DirectoryTrack, sector),
        (layout, sectors) => layout.FormatGcr(sectors, "CP/M DISK", link: CbmDosDisk.DirectoryTrack));

    /// <summary>
    ///  Gets the Commodore 128's on one side: every fifth sector of each track, less two of the first and the
    ///  directory's header.
    /// </summary>
    internal static CommodoreCpmLayout C128 { get; } = Make128(CpmGeometry.C128, GcrDiskLayout.Dos2, OneSide);

    /// <summary>
    ///  Gets the Commodore 128's on both sides of a 1571's disk, the second's sectors after the first's and like them.
    /// </summary>
    internal static CommodoreCpmLayout C128DoubleSided { get; } = Make128(
        CpmGeometry.C128DoubleSided,
        GcrDiskLayout.Drive1571,
        TwoSides);

    /// <summary>
    ///  Gets the Commodore 128's on a 1581's disk: its sectors in order, but for the first half of the directory's track.
    /// </summary>
    internal static CommodoreCpmLayout Drive1581 { get; } = new(
        "C128",
        CpmGeometry.Drive1581,
        Drive1581Layout.Disk,
        Enumerable.Range(0, Drive1581Layout.Disk.Sectors).Where(static index => !Is1581System(index)),
        Enumerable.Range(0, Drive1581Layout.Disk.Sectors).Where(Is1581System),
        static (_, sectors) => Format1581(sectors));

    /// <summary>
    ///  Gets the machine whose disk it is.
    /// </summary>
    internal string Machine { get; }

    /// <summary>
    ///  Gets the disk's geometry.
    /// </summary>
    internal CpmGeometry Geometry { get; }

    /// <summary>
    ///  Gets the drive's sectors.
    /// </summary>
    internal CommodoreLayout Disk { get; }

    /// <summary>
    ///  Gets the only one a disk's sectors could be of, if they are CP/M's.
    /// </summary>
    /// <param name="sectors">The disk's sectors.</param>
    /// <param name="disk">The drive's.</param>
    /// <returns>The layout, or null when CP/M has none for the drive.</returns>
    internal static CommodoreCpmLayout? Of(ReadOnlySpan<byte> sectors, CommodoreLayout disk)
    {
        if (disk == Drive1581Layout.Disk) { return Drive1581; }
        if (disk != GcrDiskLayout.Dos2 && disk != GcrDiskLayout.Drive1571) { return null; }
        if (!sectors.StartsWith("CBM"u8)) { return C64; }
        if (sectors[SectorSize - 1] != TwoSides) { return C128; }
        return disk == GcrDiskLayout.Drive1571 ? C128DoubleSided : null;
    }

    /// <summary>
    ///  Gets the sectors that a block is in.
    /// </summary>
    /// <param name="block">The block.</param>
    /// <returns>Their places among the disk's sectors.</returns>
    internal ArraySegment<int> SectorsOf(int block) =>
        new(_sectors, Geometry.BlockOffset(block) / SectorSize, Geometry.BlockSize / SectorSize);

    /// <summary>
    ///  Gets a disk's records, in CP/M's order.
    /// </summary>
    /// <param name="sectors">The disk's sectors.</param>
    /// <returns>The records.</returns>
    internal byte[] Records(ReadOnlySpan<byte> sectors) => Gather(sectors, _sectors);

    /// <summary>
    ///  Gets what a disk has outside the records to start its system.
    /// </summary>
    /// <param name="sectors">The disk's sectors.</param>
    /// <returns>Its bytes.</returns>
    internal byte[] System(ReadOnlySpan<byte> sectors) => Gather(sectors, _system);

    /// <summary>
    ///  Makes a disk's sectors with other records.
    /// </summary>
    /// <param name="sectors">The disk's sectors, which are not changed.</param>
    /// <param name="records">Its records.</param>
    /// <param name="system">
    ///  What it has outside them, as <see cref="System"/> gives it, or null for what it had.
    /// </param>
    /// <returns>The new sectors.</returns>
    internal byte[] With(ReadOnlySpan<byte> sectors, ReadOnlySpan<byte> records, byte[]? system)
    {
        byte[] changed = sectors.ToArray();
        Scatter(records, _sectors, changed);
        if (system is null) { return changed; }
        if (system.Length == _system.Length * SectorSize)
        {
            Scatter(system, _system, changed);
        }
        else
        {
            // The first sector's program, but not its mark, starts a disk of one side or two.
            system.AsSpan(0, SectorSize - 1).CopyTo(changed);
        }

        return changed;
    }

    /// <summary>
    ///  Gets whether what another disk has outside its records starts one of this kind too: that of its own kind, or
    ///  of the 128's with another count of sides.
    /// </summary>
    /// <param name="system">The other's bytes, as <see cref="System"/> gives them.</param>
    /// <returns>Whether it does.</returns>
    internal bool TakesSystem(byte[] system) => system.Length == _system.Length * SectorSize
        || (this == C128 && system.Length == C128DoubleSided._system.Length * SectorSize)
        || (this == C128DoubleSided && system.Length == C128._system.Length * SectorSize);

    /// <summary>
    ///  Makes the sectors of a formatted disk.
    /// </summary>
    /// <returns>The sectors.</returns>
    internal byte[] Format()
    {
        byte[] sectors = new byte[Disk.Size];
        sectors.AsSpan().Fill(Blank);
        _format(this, sectors);
        return sectors;
    }

    private static byte[] Gather(ReadOnlySpan<byte> from, int[] places)
    {
        byte[] bytes = new byte[places.Length * SectorSize];
        for (int index = 0; index < places.Length; index++)
        {
            from.Slice(places[index] * SectorSize, SectorSize).CopyTo(bytes.AsSpan(index * SectorSize));
        }

        return bytes;
    }

    private static void Scatter(ReadOnlySpan<byte> bytes, int[] places, Span<byte> to)
    {
        for (int index = 0; index < places.Length; index++)
        {
            bytes.Slice(index * SectorSize, SectorSize).CopyTo(to[(places[index] * SectorSize)..]);
        }
    }

    private static CommodoreCpmLayout Make128(CpmGeometry geometry, GcrDiskLayout disk, byte sides)
    {
        List<int> records = [];
        List<int> kept = [];
        for (int track = 1; track <= disk.Tracks; track++)
        {
            int onSide = ((track - 1) % GcrLayout.Tracks) + 1;
            int count = disk.SectorsOn(track);
            for (int step = 0; step < count; step++)
            {
                bool isKept = (onSide == 1 && step < 2) || (onSide == CbmDosDisk.DirectoryTrack && step == 0);
                (isKept ? kept : records).Add(disk.IndexOf(track, step * C128Step % count));
            }
        }

        return new("C128", geometry, disk, records, kept, (layout, sectors) =>
        {
            layout.FormatGcr(sectors, "CP/M PLUS", link: 1);

            // A disk without the system starts too, as every one of CP/M's says it does. The header's strings, for a
            // message and a program, are empty, and what follows goes back to BASIC.
            "CBM"u8.CopyTo(sectors);
            sectors[9] = Return;
            sectors[SectorSize - 1] = sides;
        });
    }

    // Leaves zeros in the sectors that are not the records', and a Commodore directory with no files and no room.
    private void FormatGcr(byte[] sectors, string name, byte link)
    {
        foreach (int index in _system) { sectors.AsSpan(index * SectorSize, SectorSize).Clear(); }
        Span<byte> header = sectors.AsSpan(Disk.OffsetOf(CbmDosDisk.DirectoryTrack, 0), SectorSize);
        Disk.Format(sectors, []);

        // The 128's link leads to CP/M's own track instead of a directory.
        bool hasDirectory = link == CbmDosDisk.DirectoryTrack;
        header[0] = link;
        header[1] = hasDirectory ? (byte)1 : (byte)C128Step;
        header[3] = hasDirectory ? (byte)0 : (byte)0x80;
        PutName(header[Disk.NameOffset..], name, "65"u8);
        if (hasDirectory) { sectors[Disk.OffsetOf(CbmDosDisk.DirectoryTrack, 1) + 1] = 0xFF; }
    }

    private static void Format1581(byte[] sectors)
    {
        Drive1581Layout disk = Drive1581Layout.Disk;
        sectors.AsSpan(disk.OffsetOf(disk.DirectoryTrack, 0), (disk.DirectorySector + 1) * SectorSize).Clear();
        disk.Format(sectors, "80"u8);
        Span<byte> header = sectors.AsSpan(disk.OffsetOf(disk.DirectoryTrack, 0), SectorSize);
        PutName(header[disk.NameOffset..], "CP/M PLUS", "80"u8);
        sectors[disk.OffsetOf(disk.DirectoryTrack, disk.DirectorySector) + 1] = 0xFF;
    }

    // A disk's name, after which two bytes on is its ID.
    private static void PutName(Span<byte> header, string name, ReadOnlySpan<byte> id)
    {
        Encoding.ASCII.GetBytes(name, header);
        id.CopyTo(header[(CbmDosDisk.MaximumNameLength + 2)..]);
    }

    private static bool Is1581System(int index) =>
        index - Drive1581Layout.Disk.IndexOf(Drive1581Layout.Disk.DirectoryTrack, 0) is >= 0 and < Drive1581Kept;
}
