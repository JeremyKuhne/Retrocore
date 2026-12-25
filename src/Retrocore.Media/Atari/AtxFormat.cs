// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Atari;

/// <summary>
///  The ATX image of an Atari 8-bit disk: each track's sectors as a drive's controller finds them, with where each is on
///  the track and how it reads, which copy protection depends on.
/// </summary>
/// <remarks>
///  <para>
///   The format is a8preservation.com's (its ATX guide). A 48-byte header is followed by records, one for each track,
///   each a header, a list of the sectors with their place on the track and their status, their data, and a chunk for
///   each sector that is weakly recorded or longer than the density's. All of it is little-endian.
///  </para>
///  <para>
///   The guide counts a track header's size and a sector's data from the track header and from the data's own chunk; the
///   images found count both from the record's start, as this does.
///  </para>
///  <para>
///   An ID field's track and side numbers aren't in an image, so each is taken to be its track's; a data mark is either
///   normal or deleted; and only the first 128 bytes of a long sector are there. This writes all of a long sector, which
///   the format leaves room for, and reads the rest of one when its data goes on into bytes no other sector has.
///  </para>
/// </remarks>
internal static class AtxFormat
{
    private const int HeaderSize = 48;
    private const int RecordHeaderSize = 8;
    private const int TrackHeaderSize = 24;
    private const int ChunkHeaderSize = 8;
    private const int SectorHeaderSize = 8;
    private const int MaximumTracks = 80;
    private const int MaximumSectors = 256;

    // A sector's place is in 8 µs units of a turn at 288 rpm.
    private const int TurnUnits = 26042;

    // The header's fields.
    private const int VersionOffset = 4;
    private const int MinimumVersionOffset = 6;
    private const int DensityOffset = 18;
    private const int StartOffset = 28;
    private const int EndOffset = 32;

    // A track header's fields, from its record's start.
    private const int TrackNumberOffset = 8;
    private const int SectorCountOffset = 10;
    private const int FlagsOffset = 16;
    private const int HeaderSizeOffset = 20;

    private const byte SingleDensity = 0;
    private const byte MediumDensity = 1;
    private const byte DoubleDensity = 2;
    private const ushort TrackRecord = 0;
    private const uint MfmTrack = 0x0002;

    // The chunks.
    private const byte SectorDataChunk = 0x00;
    private const byte SectorListChunk = 0x01;
    private const byte WeakChunk = 0x10;
    private const byte ExtendedChunk = 0x11;

    // A sector's status, whose bits 3 to 5 are the FD1771's.
    private const byte StatusExtended = 0x40;
    private const byte StatusDeleted = 0x20;
    private const byte StatusMissing = 0x10;
    private const byte StatusCrcError = 0x08;

    private const byte NormalMark = 0xFB;
    private const byte DeletedMark = 0xF8;

    /// <summary>
    ///  Gets whether an image starts with an ATX header.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it is an ATX.</returns>
    public static bool IsAtx(ReadOnlySpan<byte> image) => image.StartsWith("AT8X"u8);

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk's tracks.</returns>
    /// <exception cref="InvalidDataException">The image isn't an ATX, or is damaged.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        if (!IsAtx(image) || image.Length < HeaderSize) { throw new InvalidDataException("The image isn't an ATX."); }
        if (BinaryPrimitives.ReadUInt16LittleEndian(image[MinimumVersionOffset..]) > 1)
        {
            throw new InvalidDataException("The ATX is of a later version than 1.");
        }

        byte density = image[DensityOffset];
        FloppyDisk disk = new();
        List<(int Track, Range Record)> tracks = [];
        bool flagged = false;
        uint start = BinaryPrimitives.ReadUInt32LittleEndian(image[StartOffset..]);
        if (start < HeaderSize || start > image.Length) { throw Damaged("its first record is outside it"); }
        int position = (int)start;
        while (image.Length - position >= RecordHeaderSize)
        {
            uint length = BinaryPrimitives.ReadUInt32LittleEndian(image[position..]);
            if (length == 0) { break; }
            if (length < RecordHeaderSize || length > image.Length - position)
            {
                throw Damaged("a record goes past its end");
            }

            ReadOnlySpan<byte> record = image.Slice(position, (int)length);
            if (BinaryPrimitives.ReadUInt16LittleEndian(record[4..]) == TrackRecord)
            {
                if (record.Length < RecordHeaderSize + TrackHeaderSize) { throw Damaged("a track has no header"); }
                int track = record[TrackNumberOffset];
                if (track >= MaximumTracks || tracks.Any(other => other.Track == track))
                {
                    throw Damaged($"track {track} is twice in it or not on a disk");
                }

                tracks.Add((track, position..(position + (int)length)));
                flagged |= (BinaryPrimitives.ReadUInt32LittleEndian(record[FlagsOffset..]) & MfmTrack) != 0;
            }

            position += (int)length;
        }

        foreach ((int track, Range range) in tracks)
        {
            ReadOnlySpan<byte> record = image[range];

            // The tracks' flags tell their densities when any is set, as they can differ, and else the header does.
            bool mfm = flagged
                ? (BinaryPrimitives.ReadUInt32LittleEndian(record[FlagsOffset..]) & MfmTrack) != 0
                : density != SingleDensity;

            foreach (FloppySector sector in ReadTrack(record, track, mfm, density == DoubleDensity ? 256 : 128))
            {
                disk.Add(track, 0, sector);
            }
        }

        return disk.Cylinders == 0 ? throw new InvalidDataException("The ATX has no sectors.") : disk;
    }

    private static IEnumerable<FloppySector> ReadTrack(ReadOnlySpan<byte> record, int track, bool mfm, int usual)
    {
        int count = BinaryPrimitives.ReadUInt16LittleEndian(record[SectorCountOffset..]);
        uint header = BinaryPrimitives.ReadUInt32LittleEndian(record[HeaderSizeOffset..]);

        // The header's size, from the record's start or from its own.
        if (header == TrackHeaderSize) { header += RecordHeaderSize; }
        if (header < RecordHeaderSize + TrackHeaderSize || header > record.Length)
        {
            throw Damaged($"track {track}'s chunks are outside it");
        }

        if (count > MaximumSectors) { throw Damaged($"track {track} has {count} sectors"); }
        ReadOnlySpan<byte> list = default;
        int dataEnd = 0;
        int?[] weak = new int?[count];
        int[] sizes = [.. Enumerable.Repeat(usual, count)];
        int position = (int)header;
        while (record.Length - position >= ChunkHeaderSize)
        {
            uint length = BinaryPrimitives.ReadUInt32LittleEndian(record[position..]);
            if (length == 0) { break; }
            if (length < ChunkHeaderSize || length > record.Length - position)
            {
                throw Damaged($"a chunk goes past track {track}'s end");
            }

            int index = record[position + 5];
            ushort value = BinaryPrimitives.ReadUInt16LittleEndian(record[(position + 6)..]);
            switch (record[position + 4])
            {
                case SectorDataChunk:
                    dataEnd = position + (int)length;
                    break;
                case SectorListChunk:
                    list = record.Slice(position + ChunkHeaderSize, (int)length - ChunkHeaderSize);
                    break;
                case WeakChunk when index < count:
                    weak[index] = value;
                    break;
                case ExtendedChunk when index < count:
                    sizes[index] = 128 << (value & 3);
                    break;
            }

            position += (int)length;
        }

        if (list.Length < count * SectorHeaderSize) { throw Damaged($"track {track}'s sector list is short"); }
        List<FloppySector> sectors = [];
        for (int index = 0; index < count; index++)
        {
            ReadOnlySpan<byte> entry = list.Slice(index * SectorHeaderSize, SectorHeaderSize);
            byte status = entry[1];
            bool missing = (status & StatusMissing) != 0;
            bool crcError = (status & StatusCrcError) != 0;
            byte[] data = new byte[(status & StatusExtended) != 0 ? sizes[index] : usual];
            if (!missing)
            {
                uint start = Start(list, index);
                if (start > dataEnd || dataEnd - start < Math.Min(usual, data.Length))
                {
                    throw Damaged($"track {track}'s sector {entry[0]} has its data outside it");
                }

                int stored = Math.Min(usual, data.Length);
                bool whole = data.Length <= dataEnd - start && !Taken(list, count, start, data.Length);
                if (whole) { stored = data.Length; }
                record.Slice((int)start, stored).CopyTo(data);
            }

            // A controller that finds only an ID field with a bad CRC reports both of its errors.
            sectors.Add(new((byte)track, 0, entry[0], data, mfm, (status & StatusDeleted) != 0 ? DeletedMark : NormalMark)
            {
                Angle = (double)(BinaryPrimitives.ReadUInt16LittleEndian(entry[2..]) % TurnUnits) / TurnUnits,
                HasData = !missing,
                CrcError = !missing && crcError,
                IdCrcError = missing && crcError,
                WeakOffset = !missing && weak[index] is { } first && first < data.Length ? first : null
            });
        }

        return sectors.OrderBy(sector => sector.Angle);
    }

    // Where a sector's data starts in its track's record.
    private static uint Start(ReadOnlySpan<byte> list, int index) =>
        BinaryPrimitives.ReadUInt32LittleEndian(list[((index * SectorHeaderSize) + 4)..]);

    // Whether another sector's data starts in a sector's bytes.
    private static bool Taken(ReadOnlySpan<byte> list, int count, uint start, int length)
    {
        for (int index = 0; index < count; index++)
        {
            uint other = Start(list, index);
            bool missing = (list[(index * SectorHeaderSize) + 1] & StatusMissing) != 0;
            if (!missing && other > start && other < start + length) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Writes an image.
    /// </summary>
    /// <param name="disk">The disk's tracks.</param>
    /// <param name="sectorSize">The disk's sector size: 128, or 256 for double density.</param>
    /// <returns>The image.</returns>
    public static byte[] Write(FloppyDisk disk, int sectorSize)
    {
        bool mfm = disk.Tracks().All(track => track.Sectors.All(sector => sector.DoubleDensity));
        List<byte> image = [.. new byte[HeaderSize]];
        for (int track = 0; track < disk.Cylinders; track++)
        {
            image.AddRange(WriteTrack(disk.Track(track, 0), track, sectorSize));
        }

        byte[] bytes = [.. image];
        "AT8X"u8.CopyTo(bytes);
        BinaryPrimitives.WriteUInt16LittleEndian(bytes.AsSpan(VersionOffset), 1);
        BinaryPrimitives.WriteUInt16LittleEndian(bytes.AsSpan(MinimumVersionOffset), 1);
        bytes[DensityOffset] = sectorSize == 256 ? DoubleDensity : mfm ? MediumDensity : SingleDensity;
        BinaryPrimitives.WriteUInt32LittleEndian(bytes.AsSpan(StartOffset), HeaderSize);
        BinaryPrimitives.WriteUInt32LittleEndian(bytes.AsSpan(EndOffset), (uint)bytes.Length);
        return bytes;
    }

    /// <summary>
    ///  Lists what a disk has that an image of it won't.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>A sentence for each.</returns>
    internal static IEnumerable<string> Losses(FloppyDisk disk)
    {
        (int Cylinder, int, IReadOnlyList<FloppySector> Sectors)[] tracks = [.. disk.Tracks()];
        int[] marks =
        [
            .. from track in tracks
               where track.Sectors.Any(sector => sector.HasData && sector.DataAddressMark is not (NormalMark or DeletedMark))
               select track.Cylinder
        ];

        if (marks.Length != 0)
        {
            yield return $"The data address marks $F9 and $FA on tracks {string.Join(", ", marks)}, which become deleted data's $F8.";
        }

        int[] mixed =
        [
            .. from track in tracks
               where track.Sectors.Any(sector => sector.DoubleDensity != track.Sectors[0].DoubleDensity)
               select track.Cylinder
        ];

        if (mixed.Length != 0)
        {
            yield return $"The density of some sectors of tracks {string.Join(", ", mixed)}, which have both and become their first sector's.";
        }
    }

    private static byte[] WriteTrack(IReadOnlyList<FloppySector> sectors, int track, int usual)
    {
        int listStart = RecordHeaderSize + TrackHeaderSize;
        int dataStart = listStart + ChunkHeaderSize + (sectors.Count * SectorHeaderSize);
        List<byte> list = [];
        List<byte> data = [];
        List<byte> extra = [];
        for (int index = 0; index < sectors.Count; index++)
        {
            FloppySector sector = sectors[index];
            bool extended = sector.Data.Length != usual;
            int status = (sector.HasData ? 0 : StatusMissing)
                | (sector.CrcError || sector.IdCrcError ? StatusCrcError : 0)
                | (sector.DataAddressMark == NormalMark ? 0 : StatusDeleted)
                | (extended ? StatusExtended : 0);

            // A track formatted since the image was read has its sectors spread evenly.
            double angle = sector.Angle ?? (double)index / sectors.Count;
            list.AddRange([sector.Sector, (byte)status]);
            list.AddRange(Word((int)Math.Round(angle * TurnUnits)));
            list.AddRange(Long(dataStart + ChunkHeaderSize + data.Count));
            if (sector.WeakOffset is { } weak)
            {
                extra.AddRange([.. Long(ChunkHeaderSize), WeakChunk, (byte)index, .. Word(weak)]);
            }

            if (extended)
            {
                extra.AddRange([.. Long(ChunkHeaderSize), ExtendedChunk, (byte)index, .. Word(sector.SizeCode)]);
            }

            if (sector.HasData) { data.AddRange(sector.Data); }
        }

        int length = dataStart + ChunkHeaderSize + data.Count + extra.Count + ChunkHeaderSize;
        uint flags = sectors.Count != 0 && sectors[0].DoubleDensity ? MfmTrack : 0;
        List<byte> record = [.. Long(length), 0, 0, 0, 0];
        record.AddRange([(byte)track, 0, .. Word(sectors.Count), 0, 0, 0, 0, .. Long((int)flags), .. Long(listStart)]);
        record.AddRange(new byte[8]);
        record.AddRange([.. Long(ChunkHeaderSize + list.Count), SectorListChunk, 0, 0, 0, .. list]);
        record.AddRange([.. Long(ChunkHeaderSize + data.Count), SectorDataChunk, 0, 0, 0, .. data]);
        record.AddRange(extra);
        record.AddRange(new byte[ChunkHeaderSize]);
        return [.. record];
    }

    private static byte[] Word(int value) => [(byte)value, (byte)(value >> 8)];

    private static byte[] Long(int value) => [.. Word(value), .. Word(value >> 16)];

    private static InvalidDataException Damaged(string reason) => new($"The ATX is damaged: {reason}.");
}
