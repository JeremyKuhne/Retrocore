// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  How a Commodore disk's sectors are numbered, and where its DOS keeps the directory and the table of what is free.
/// </summary>
/// <remarks>
///  <para>
///   Every DOS has files as chains of 256-byte sectors, eight directory entries of one shape to a sector, and for each
///   track a count of its free sectors and a bit for each, set where the sector is free, sector 0 in the first byte's
///   bit 0. They differ in the sectors on a track and in where these are.
///  </para>
/// </remarks>
internal abstract class CommodoreLayout
{
    /// <summary>
    ///  A sector's bytes.
    /// </summary>
    internal const int SectorSize = GcrLayout.SectorSize;

    /// <summary>
    ///  Gets the tracks of all of its sides.
    /// </summary>
    internal abstract int Tracks { get; }

    /// <summary>
    ///  Gets the first track that is the file system's own.
    /// </summary>
    internal virtual int FirstTrack => 1;

    /// <summary>
    ///  Gets its sectors.
    /// </summary>
    internal int Sectors => IndexOf(Tracks, 0) + SectorsOn(Tracks);

    /// <summary>
    ///  Gets the bytes that its sectors hold.
    /// </summary>
    internal int Size => Sectors * SectorSize;

    /// <summary>
    ///  Gets what its file system is called.
    /// </summary>
    internal abstract string System { get; }

    /// <summary>
    ///  Gets the track of the header, whose sector is 0, and of the directory.
    /// </summary>
    internal abstract int DirectoryTrack { get; }

    /// <summary>
    ///  Gets the directory's first sector.
    /// </summary>
    internal virtual int DirectorySector => 1;

    /// <summary>
    ///  Gets the header's byte 2, which names the DOS's format.
    /// </summary>
    internal abstract byte Mark { get; }

    /// <summary>
    ///  Gets where the header has the disk's name.
    /// </summary>
    internal abstract int NameOffset { get; }

    /// <summary>
    ///  Gets where the header has the disk's ID, which is after the name and two bytes of padding.
    /// </summary>
    internal int IdOffset => NameOffset + CbmDosDisk.MaximumNameLength + 2;

    /// <summary>
    ///  Gets how far apart the DOS puts the directory's sectors.
    /// </summary>
    internal virtual int DirectoryInterleave => 1;

    /// <summary>
    ///  Gets the bytes of a track's bits in the table of what is free.
    /// </summary>
    internal abstract int MapBytes { get; }

    /// <summary>
    ///  Gets whether the DOS has relative files. One without them leaves whatever was in the bytes that others have for them.
    /// </summary>
    internal virtual bool HasRelative => true;

    /// <summary>
    ///  Gets whether a large relative file can have its side sectors in groups, and a sector that leads to each.
    /// </summary>
    internal virtual bool HasSideGroups => false;

    /// <summary>
    ///  Gets whether the DOS has locked files. One without them passes over the bit.
    /// </summary>
    internal virtual bool HasLocks => true;

    /// <summary>
    ///  Gets whether the DOS has partitions: runs of sectors that a directory entry keeps, which can have directories of their own.
    /// </summary>
    internal virtual bool HasPartitions => false;

    /// <summary>
    ///  Gets a track's sectors.
    /// </summary>
    /// <param name="track">The track, from 1.</param>
    /// <returns>How many.</returns>
    internal abstract int SectorsOn(int track);

    /// <summary>
    ///  Gets a sector's place in an image of the sectors in order.
    /// </summary>
    /// <param name="track">The track, from 1.</param>
    /// <param name="sector">The sector.</param>
    /// <returns>Its place, from 0.</returns>
    internal abstract int IndexOf(int track, int sector);

    /// <summary>
    ///  Finds the sector at a place.
    /// </summary>
    /// <param name="index">The place, from 0.</param>
    /// <returns>Its track, from 1, and its number.</returns>
    internal (int Track, int Sector) At(int index)
    {
        int track = 1;
        while (track < Tracks && IndexOf(track + 1, 0) <= index) { track++; }
        return (track, index - IndexOf(track, 0));
    }

    /// <summary>
    ///  Gets how far apart the DOS puts a file's sectors on a track.
    /// </summary>
    /// <param name="tracks">The file system's tracks.</param>
    /// <returns>The sectors from one to the next.</returns>
    internal virtual int FileInterleave(int tracks) => 1;

    /// <summary>
    ///  Gets the last track that the file system on a disk has, which can be on fewer sides than the disk.
    /// </summary>
    /// <param name="sectors">The disk's sectors.</param>
    /// <returns>The track.</returns>
    internal virtual int LastTrack(ReadOnlySpan<byte> sectors) => Tracks;

    /// <summary>
    ///  Gets whether the DOS keeps the whole of a track for itself.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <returns>Whether it does.</returns>
    internal virtual bool IsReserved(int track) => track == DirectoryTrack;

    /// <summary>
    ///  Finds a track in the table of what is free.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <returns>Where the disk's sectors have its count of free sectors, and the first byte of its bits.</returns>
    internal abstract (int Count, int Bits) MapOf(int track);

    /// <summary>
    ///  Gets the sectors of the header and of the table of what is free.
    /// </summary>
    /// <param name="sectors">The disk's sectors.</param>
    /// <returns>Their places.</returns>
    internal abstract IReadOnlyList<int> SystemSectors(ReadOnlySpan<byte> sectors);

    /// <summary>
    ///  Writes the header and the table of a new disk, but for its name and ID and what is free.
    /// </summary>
    /// <param name="sectors">The disk's sectors, all zeros.</param>
    /// <param name="id">The disk's ID.</param>
    internal abstract void Format(Span<byte> sectors, ReadOnlySpan<byte> id);

    /// <summary>
    ///  Gets whether a disk has the DOS's header.
    /// </summary>
    /// <param name="sectors">The disk's sectors.</param>
    /// <returns>Whether it has.</returns>
    internal abstract bool HasHeader(ReadOnlySpan<byte> sectors);

    /// <summary>
    ///  Gets where a sector's bytes are in the disk's.
    /// </summary>
    /// <param name="track">The track, from 1.</param>
    /// <param name="sector">The sector.</param>
    /// <returns>The place of its first byte.</returns>
    protected int OffsetOf(int track, int sector) => IndexOf(track, sector) * SectorSize;
}
