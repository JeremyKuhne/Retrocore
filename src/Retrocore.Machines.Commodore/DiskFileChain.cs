// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Commodore;

namespace Retrocore.Machines.Commodore;

/// <summary>
///  The blocks of a file on a disk as a drive's DOS chains them, read without running the drive.
/// </summary>
internal static class DiskFileChain
{
    private const int SectorSize = GcrLayout.SectorSize;

    /// <summary>
    ///  Reads the bytes a DOS has left to send of a file, from the block in its buffer on.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="id">The disk's ID as the DOS has it, which it checks each header against.</param>
    /// <param name="block">The DOS's buffer with the block it sends from.</param>
    /// <param name="track">The block's track.</param>
    /// <param name="sector">The block's sector.</param>
    /// <param name="position">The place in the block of the byte after the one that is ready.</param>
    /// <param name="ready">The byte the DOS has ready, which comes first.</param>
    /// <returns>
    ///  The bytes, or null if the buffer isn't the disk's block, or the disk has a block of the file that the DOS could
    ///  not read, or not surely.
    /// </returns>
    internal static byte[]? Rest(
        CommodoreDisk disk,
        ReadOnlySpan<byte> id,
        ReadOnlySpan<byte> block,
        int track,
        int sector,
        int position,
        byte ready)
    {
        // The buffer must be a block of this disk, as it is now: one the DOS or a program made itself is not.
        Dictionary<int, byte[]?[]> tracks = [];
        if (position < 3
            || block[position - 1] != ready
            || Sector(disk, tracks, id, track, sector) is not { } original
            || !block.SequenceEqual(original))
        {
            return null;
        }

        // Each block starts with the track and sector of the next, or 0 and the place of its last byte.
        List<byte> rest = [ready];
        HashSet<(int, int)> seen = [];
        while (true)
        {
            int next = block[0];
            int last = next == 0 ? block[1] : SectorSize - 1;
            if (last < position) { return null; }
            rest.AddRange(block[position..(last + 1)]);
            if (next == 0) { return [.. rest]; }
            if (!seen.Add((next, block[1])) || Sector(disk, tracks, id, next, block[1]) is not { } following)
            {
                return null;
            }

            block = following;
            position = 2;
        }
    }

    private static byte[]? Sector(
        CommodoreDisk disk,
        Dictionary<int, byte[]?[]> tracks,
        ReadOnlySpan<byte> id,
        int track,
        int sector)
    {
        if (track is < 1 or > GcrLayout.Tracks || sector >= GcrLayout.SectorsOn(track)) { return null; }
        int place = (track - 1) * 2;

        // The DOS sets the density by the track's number, so it can't read one written at another.
        if (disk.Zone(place) != GcrLayout.Zone(track)) { return null; }
        if (!tracks.TryGetValue(track, out byte[]?[]? sectors))
        {
            sectors = GcrLayout.ReadSectors(disk.Track(place), disk.BitCount(place), track, GcrLayout.SectorsOn(track), id);
            tracks[track] = sectors;
        }

        return sectors[sector];
    }
}
