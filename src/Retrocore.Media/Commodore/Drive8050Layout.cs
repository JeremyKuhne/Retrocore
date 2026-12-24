// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  The layout of an 8050's disk, of 77 tracks, or an 8250's, which has 77 more on its second side.
/// </summary>
/// <remarks>
///  <para>
///   A side's tracks have 29, 27, 25 and 23 sectors. Track 39 has the header in sector 0 and the directory from sector 1.
///   The table of what is free is on track 38, in sector 0 and every third one after it, each with 50 tracks, five bytes a
///   track from byte 6: two sectors of it for an 8050's disk and four for an 8250's. The header leads to the first, each to
///   the next, and the last to the directory. The rest of track 38 is for files. These are as Commodore's Disk Reference
///   Manual for the D9090 to 2031 (from page 44) and the 8250's addendum (8250003) have them. The manual says that a byte's
///   high bit is its lowest sector, but real disks have the low bit there, as on the other drives.
///  </para>
/// </remarks>
/// <param name="sides">The sides, 1 for an 8050's disk or 2 for an 8250's.</param>
internal sealed class Drive8050Layout(int sides) : CommodoreLayout
{
    /// <summary>
    ///  The tracks on a side.
    /// </summary>
    internal const int SideTracks = 77;

    private const int MapTrack = 38;
    private const int MapTracks = 50;
    private const int MapInterleave = 3;
    private const int MostMaps = 4;

    // The place of each track's first sector, by track.
    private static readonly int[] s_first = FirstSectors();

    /// <summary>
    ///  Gets the layout of an 8050's disk.
    /// </summary>
    internal static Drive8050Layout Drive8050 { get; } = new(sides: 1);

    /// <summary>
    ///  Gets the layout of an 8250's disk, and an SFD-1001's.
    /// </summary>
    internal static Drive8050Layout Drive8250 { get; } = new(sides: 2);

    /// <inheritdoc/>
    internal override int Tracks => SideTracks * sides;

    /// <inheritdoc/>
    internal override string System => sides == 1 ? "Commodore 8050 DOS" : "Commodore 8250 DOS";

    /// <inheritdoc/>
    internal override int DirectoryTrack => 39;

    /// <inheritdoc/>
    internal override byte Mark => (byte)'C';

    /// <inheritdoc/>
    internal override int NameOffset => 6;

    /// <inheritdoc/>
    internal override int MapBytes => 4;

    /// <inheritdoc/>
    internal override bool HasSideGroups => sides == 2;

    /// <inheritdoc/>
    internal override int SectorsOn(int track) => SectorsOnTrack(track);

    /// <inheritdoc/>
    internal override int IndexOf(int track, int sector) => s_first[track] + sector;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The second sector of an 8050's table says that it ends before track 78.
    ///  </para>
    /// </remarks>
    internal override int LastTrack(ReadOnlySpan<byte> sectors) =>
        sectors[OffsetOf(MapTrack, MapInterleave) + 5] > SideTracks + 1 ? Tracks : SideTracks;

    /// <inheritdoc/>
    internal override (int Count, int Bits) MapOf(int track)
    {
        (int map, int place) = Math.DivRem(track - 1, MapTracks);
        int count = OffsetOf(MapTrack, map * MapInterleave) + 6 + (5 * place);
        return (count, count + 1);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The first side of a disk that an 8250 formatted has all four sectors of the table, so they are followed.
    ///  </para>
    /// </remarks>
    internal override IReadOnlyList<int> SystemSectors(ReadOnlySpan<byte> sectors)
    {
        List<int> places = [IndexOf(DirectoryTrack, 0), IndexOf(MapTrack, 0), IndexOf(MapTrack, MapInterleave)];
        if (LastTrack(sectors) > SideTracks)
        {
            // These are where the drive's DOS has them, wherever a damaged disk leads.
            return [.. places, IndexOf(MapTrack, 2 * MapInterleave), IndexOf(MapTrack, 3 * MapInterleave)];
        }

        while (places.Count <= MostMaps)
        {
            ReadOnlySpan<byte> last = sectors[(places[^1] * SectorSize)..];
            if (last[0] != MapTrack || last[1] >= SectorsOn(MapTrack) || places.Contains(IndexOf(MapTrack, last[1])))
            {
                break;
            }

            places.Add(IndexOf(MapTrack, last[1]));
        }

        return places;
    }

    /// <inheritdoc/>
    internal override void Format(Span<byte> sectors, ReadOnlySpan<byte> id)
    {
        Span<byte> header = sectors.Slice(OffsetOf(DirectoryTrack, 0), SectorSize);
        header[0] = MapTrack;
        header[2] = Mark;
        header.Slice(NameOffset, 0x1B).Fill(CbmDosDisk.Padding);
        header[0x1B] = (byte)'2';
        header[0x1C] = Mark;

        int maps = 2 * sides;
        for (int map = 0; map < maps; map++)
        {
            Span<byte> table = sectors.Slice(OffsetOf(MapTrack, map * MapInterleave), SectorSize);
            ReadOnlySpan<byte> link = map == maps - 1
                ? [(byte)DirectoryTrack, (byte)DirectorySector]
                : [MapTrack, (byte)((map + 1) * MapInterleave)];

            link.CopyTo(table);
            table[2] = Mark;
            table[4] = (byte)((map * MapTracks) + 1);
            table[5] = (byte)Math.Min(((map + 1) * MapTracks) + 1, Tracks + 1);
        }
    }

    /// <inheritdoc/>
    internal override bool HasHeader(ReadOnlySpan<byte> sectors)
    {
        ReadOnlySpan<byte> header = sectors[OffsetOf(DirectoryTrack, 0)..];
        ReadOnlySpan<byte> map = sectors[OffsetOf(MapTrack, 0)..];
        return header[0] == MapTrack && header[2] == Mark && map[2] == Mark && map[4] == 1;
    }

    private static int SectorsOnTrack(int track) => (((track - 1) % SideTracks) + 1) switch
    {
        <= 39 => 29,
        <= 53 => 27,
        <= 64 => 25,
        _ => 23
    };

    private static int[] FirstSectors()
    {
        int[] first = new int[(2 * SideTracks) + 1];
        for (int track = 2; track < first.Length; track++)
        {
            first[track] = first[track - 1] + SectorsOnTrack(track - 1);
        }

        return first;
    }
}
