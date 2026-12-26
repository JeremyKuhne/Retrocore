// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The Amstrad CPC's disks as volumes, AMSDOS's and CP/M's, which are the same, a volume for each side.
/// </summary>
/// <remarks>
///  <para>
///   The computer has three formats, and tells them by the number of a track's first sector (<i>DDI-1 Firmware</i>, SOFT
///   158A, 2.11): <c>$41</c> on a system disk, <c>$C1</c> on a data only one, and 1 on one in IBM's format. A drive
///   reads one side of the 3-inch disk at a time, so each side has files of its own.
///  </para>
///  <para>
///   AMSDOS doesn't check a directory, and games' makers put drawings in theirs, in names of control codes that move the
///   cursor. CP/M can't have such an entry, and a change here could give its blocks away, so a disk with one is only
///   read, and the entry left out.
///  </para>
/// </remarks>
internal static class CpcVolumes
{
    private const string Machine = "Amstrad CPC";
    private const int Tracks = 40;
    private const int SectorSize = 512;
    private const int EntryBytes = 32;
    private const int NameBytes = 11;
    private const byte Unused = 0xE5;
    private const byte LastUser = 15;

    /// <summary>
    ///  Reads the sides of a disk that are in the system or the data only format.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="make">Makes the image of the disk with a change, or null when the image is only read.</param>
    /// <returns>A volume for each such side.</returns>
    internal static IEnumerable<IMediaVolume> Read(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make) =>
        Enumerable.Range(0, disk.Sides)
            .Select(side => Side(disk, side, $"{Machine} data", CpmGeometry.CpcData, firstSector: 0xC1, make)
                ?? Side(disk, side, $"{Machine} system", CpmGeometry.CpcSystem, firstSector: 0x41, make))
            .OfType<IMediaVolume>();

    /// <summary>
    ///  Reads the sides of a disk that are in IBM's format, whose sectors' numbers are other systems' too.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="make">Makes the image of the disk with a change, or null when the image is only read.</param>
    /// <returns>A volume for each such side.</returns>
    internal static IEnumerable<IMediaVolume> ReadIbm(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make) =>
        Enumerable.Range(0, disk.Sides)
            .Where(side => disk.Track(CpmGeometry.CpcIbm.ReservedTracks, side).Count == PerTrack(CpmGeometry.CpcIbm))
            .Select(side => Side(disk, side, $"{Machine} IBM", CpmGeometry.CpcIbm, firstSector: 1, make))
            .OfType<IMediaVolume>();

    /// <summary>
    ///  Gets whether a volume is one of these.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Is(IMediaVolume volume) => volume.FileSystem.Contains(Machine, StringComparison.Ordinal);

    private static IMediaVolume? Side(
        FloppyDisk disk,
        int side,
        string format,
        CpmGeometry geometry,
        int firstSector,
        Func<Action<FloppyDisk>, byte[]>? make)
    {
        int count = Tracks * PerTrack(geometry);
        FloppySector?[] sectors = [.. Enumerable.Range(0, count).Select(index => Find(disk, side, index))];
        int start = geometry.ReservedTracks * geometry.TrackBytes;
        int directoryBytes = geometry.DirectoryEntries * EntryBytes;
        if (sectors.AsSpan(start / SectorSize, directoryBytes / SectorSize).Contains(value: null)) { return null; }

        // A sector that isn't there is as a formatted one.
        byte[] records = new byte[count * SectorSize];
        records.AsSpan().Fill(Unused);
        for (int index = 0; index < count; index++) { sectors[index]?.Data.CopyTo(records.AsSpan(index * SectorSize)); }

        // The entries that CP/M can't have.
        bool isAltered = false;
        for (int offset = start; offset < start + directoryBytes; offset += EntryBytes)
        {
            Span<byte> entry = records.AsSpan(offset, EntryBytes);
            if (entry[0] == Unused || IsEntry(entry, geometry)) { continue; }
            entry.Fill(Unused);
            isAltered = true;
        }

        return CpmVolumes.Read(
            format,
            records,
            geometry,
            make is null || isAltered ? null : changed => make(target => Write(target, changed)),
            outside: null,
            IsBad);

        FloppySector? Find(FloppyDisk from, int fromSide, int index)
        {
            (int track, int number) = Math.DivRem(index, PerTrack(geometry));
            return from.Track(track, fromSide).FirstOrDefault(sector => sector.Sector == firstSector + number
                && sector.Track == track
                && sector is { DoubleDensity: true, HasData: true, IdCrcError: false, Data.Length: SectorSize });
        }

        // A protected disk lacks sectors, or has ones that don't read.
        bool IsBad(int block) => Enumerable
            .Range((start + (block * geometry.BlockSize)) / SectorSize, geometry.BlockSize / SectorSize)
            .Any(index => sectors[index] is null or { CrcError: true });

        void Write(FloppyDisk target, byte[] changed)
        {
            for (int index = 0; index < count; index++)
            {
                ReadOnlySpan<byte> data = changed.AsSpan(index * SectorSize, SectorSize);
                if (data.SequenceEqual(records.AsSpan(index * SectorSize, SectorSize))) { continue; }
                FloppySector sector = Find(target, side, index)
                    ?? throw new InvalidDataException($"The disk lacks a sector of track {index / PerTrack(geometry)} that the change needs.");

                target.Write(sector, data, sector.DataAddressMark);
            }
        }
    }

    private static int PerTrack(CpmGeometry geometry) => geometry.TrackBytes / SectorSize;

    // Whether an entry is a file's: its user, its name's characters, its count of records, and its blocks.
    private static bool IsEntry(ReadOnlySpan<byte> entry, CpmGeometry geometry)
    {
        if (entry[0] > LastUser || entry[15] > 0x80) { return false; }
        foreach (byte character in entry.Slice(1, NameBytes))
        {
            if ((character & 0x7F) is < 0x20 or 0x7F) { return false; }
        }

        return !entry[(EntryBytes / 2)..].ContainsAnyExceptInRange((byte)0, (byte)(geometry.Blocks - 1));
    }
}
