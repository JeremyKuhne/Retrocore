// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  The layout of a 1581's 3.5-inch disk, of 80 tracks of 40 sectors, or of a partition of one that has a directory of its
///  own.
/// </summary>
/// <remarks>
///  <para>
///   Track 40 has the header in sector 0, the table of what is free in sectors 1 and 2, for tracks 1 to 40 and 41 to 80,
///   six bytes a track from <c>$10</c>, and the directory from sector 3. A partition's directory has the same on its first
///   track, and its table says that every sector outside of it is in use. These are as the 1581 User's Guide's appendix C
///   and VICE's manual (section 17.8) have them, and a new disk is as the drive's ROM (318045-02, <c>$B348</c>) writes it.
///  </para>
/// </remarks>
internal sealed class Drive1581Layout : CommodoreLayout
{
    private const int TrackCount = 80;
    private const int TrackSectors = 40;
    private const int RootDirectory = 40;

    // The sectors that the smallest partition with a directory has.
    private const int SmallestDirectory = 120;

    private readonly int _first;
    private readonly int _last;

    private Drive1581Layout(int first, int last, int directory)
    {
        _first = first;
        _last = last;
        DirectoryTrack = directory;
    }

    /// <summary>
    ///  Gets the layout of a whole disk.
    /// </summary>
    internal static Drive1581Layout Disk { get; } = new(1, TrackCount, RootDirectory);

    /// <inheritdoc/>
    internal override int Tracks => TrackCount;

    /// <inheritdoc/>
    internal override int FirstTrack => _first;

    /// <inheritdoc/>
    internal override string System => "Commodore 1581 DOS";

    /// <inheritdoc/>
    internal override int DirectoryTrack { get; }

    /// <inheritdoc/>
    internal override int DirectorySector => 3;

    /// <inheritdoc/>
    internal override byte Mark => (byte)'D';

    /// <inheritdoc/>
    internal override int NameOffset => 4;

    /// <inheritdoc/>
    internal override int MapBytes => 5;

    /// <inheritdoc/>
    internal override bool HasSideGroups => true;

    /// <inheritdoc/>
    internal override bool HasPartitions => true;

    /// <inheritdoc/>
    internal override int SectorsOn(int track) => TrackSectors;

    /// <inheritdoc/>
    internal override int IndexOf(int track, int sector) => ((track - 1) * TrackSectors) + sector;

    /// <inheritdoc/>
    internal override int LastTrack(ReadOnlySpan<byte> sectors) => _last;

    /// <inheritdoc/>
    internal override (int Count, int Bits) MapOf(int track)
    {
        (int half, int place) = Math.DivRem(track - 1, TrackCount / 2);
        int count = OffsetOf(DirectoryTrack, 1 + half) + 0x10 + (6 * place);
        return (count, count + 1);
    }

    /// <inheritdoc/>
    internal override IReadOnlyList<int> SystemSectors(ReadOnlySpan<byte> sectors) =>
        [IndexOf(DirectoryTrack, 0), IndexOf(DirectoryTrack, 1), IndexOf(DirectoryTrack, 2)];

    /// <inheritdoc/>
    internal override void Format(Span<byte> sectors, ReadOnlySpan<byte> id)
    {
        Span<byte> header = sectors.Slice(OffsetOf(DirectoryTrack, 0), SectorSize);
        header[0] = (byte)DirectoryTrack;
        header[1] = (byte)DirectorySector;
        header[2] = Mark;
        header.Slice(NameOffset, 0x19).Fill(CbmDosDisk.Padding);
        header[0x19] = (byte)'3';
        header[0x1A] = Mark;

        // Byte 6 has the drive verify what it writes, and check the sectors' headers.
        for (int half = 0; half < 2; half++)
        {
            Span<byte> map = sectors.Slice(OffsetOf(DirectoryTrack, 1 + half), SectorSize);
            ReadOnlySpan<byte> link = half == 0 ? [(byte)DirectoryTrack, 2] : [0, 0xFF];
            link.CopyTo(map);
            map[2] = Mark;
            map[3] = unchecked((byte)~Mark);
            id.CopyTo(map[4..]);
            map[6] = 0xC0;
        }
    }

    /// <inheritdoc/>
    internal override bool HasHeader(ReadOnlySpan<byte> sectors)
    {
        ReadOnlySpan<byte> header = sectors[OffsetOf(DirectoryTrack, 0)..];
        return header[0] == DirectoryTrack && header[2] == Mark;
    }

    /// <summary>
    ///  Gets the layout of a partition that can have a directory: one of whole tracks, three or more, that are all in this
    ///  and not its directory's.
    /// </summary>
    /// <param name="file">The partition.</param>
    /// <returns>
    ///  The layout, or null when the partition is another kind. Only one that was formatted has a header.
    /// </returns>
    internal Drive1581Layout? Partition(CbmDosFile file)
    {
        int last = file.Track + (file.Blocks / TrackSectors) - 1;
        return file.IsPartition
            && file.Sector == 0
            && file.Blocks >= SmallestDirectory
            && file.Blocks % TrackSectors == 0
            && file.Track >= _first
            && last <= _last
            && (last < DirectoryTrack || file.Track > DirectoryTrack)
                ? new(file.Track, last, file.Track)
                : null;
    }
}
