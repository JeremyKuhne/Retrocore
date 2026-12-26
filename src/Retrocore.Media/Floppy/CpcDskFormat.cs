// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads and writes the <c>.dsk</c> disk images of Amstrad CPC emulators, which ZX Spectrum +3 disks have too: the
///  standard ones, and the extended ones, which hold copy-protected disks.
/// </summary>
/// <remarks>
///  <para>
///   An image is a block of 256 bytes about the disk, and then each track, side 0 before side 1 if there are two. A
///   track is a block of 256 bytes about it, with a list of its sectors, and their data. The list has each sector's ID
///   and the controller's status registers 1 and 2 after reading it. An extended image has the length of each track, 0
///   for one that isn't formatted, and of each sector's data: a shorter one than the ID says is what could be read, and
///   a multiple of it is several readings of a sector that doesn't read the same twice (<i>Extended DSK image
///   definition</i>, revision 5, with John Elliott's and Simon Owen's extensions).
///  </para>
///  <para>
///   A standard image has one length for all its tracks, and each track one for all its sectors; its 8K sectors take
///   <c>$1800</c> bytes, as that definition says of them. A disk that it writes is always an extended image; one
///   that it patches stays what it is.
///  </para>
///  <para>
///   A sector of 8K or more is longer than its track, so it has its data as <see cref="FloppySector.LongData"/>, and
///   the start of it as its own. So do 2K and 4K ones of a track whose sectors together are longer than it.
///   Past what the image has of a sector come bytes of a gap, <c>$4E</c>. The definition has no field for a sector's
///   place on the track. The sectors have none here either, but on a track with more of them than a disk holds one
///   after another: those overlap, and are spread over it evenly.
///  </para>
/// </remarks>
public static class CpcDskFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "EDSK";

    private const int BlockSize = 0x100;
    private const int MostTracks = BlockSize - TrackSizesOffset;
    private const int MostTrackData = (byte.MaxValue - 1) * BlockSize;
    private const int MostSectors = (BlockSize - SectorListOffset) / SectorEntrySize;

    // The disk's block.
    private const int CreatorOffset = 0x22;
    private const int TracksOffset = 0x30;
    private const int SidesOffset = 0x31;
    private const int TrackSizeOffset = 0x32;
    private const int TrackSizesOffset = 0x34;

    // A track's block.
    private const int TrackNumberOffset = 0x10;
    private const int SideNumberOffset = 0x11;
    private const int DataRateOffset = 0x12;
    private const int RecordingModeOffset = 0x13;
    private const int SizeOffset = 0x14;
    private const int SectorCountOffset = 0x15;
    private const int GapOffset = 0x16;
    private const int FillerOffset = 0x17;
    private const int SectorListOffset = 0x18;
    private const int SectorEntrySize = 8;

    private const byte DoubleDensityRate = 1;
    private const byte HighDensityRate = 2;
    private const byte Fm = 1;
    private const byte Mfm = 2;

    // Status registers 1 and 2.
    private const byte MissingAddressMark = 0x01;
    private const byte DataError = 0x20;
    private const byte MissingDataMark = 0x01;
    private const byte DataErrorInData = 0x20;
    private const byte ControlMark = 0x40;

    private const byte GapByte = 0x4E;
    private const byte FillerByte = 0xE5;
    private const byte NormalMark = 0xFB;
    private const byte DeletedMark = 0xF8;

    // Sectors of this size code, 8K, and up are longer than a track. Ones from 2K up overlap others if a track's sectors
    // are together longer than it.
    private const int FirstLongSize = 6;
    private const int FirstOverlappingSize = 4;

    // The bytes of a track, and a quarter more, which only a high-density track's sectors have without overlapping.
    private const int TrackLength = 6250;
    private const int MostDoubleDensityData = TrackLength * 5 / 4;

    // A track with more double-density data than this, or half of it in single density, has its sectors placed, as a
    // disk has no room for them one after another.
    private const int MostUnplacedData = 14_000;

    // How far from its even place, in turns, a sector can be and be there still.
    private const double EvenPlace = 0.0002;

    // What a standard image has of an 8K sector.
    private const int StandardLongLength = 0x1800;

    private const string PlaceLoss =
        "Where each sector is on its track and how long it takes to read, which copy protection can depend on.";

    private static ReadOnlySpan<byte> StandardMark => "MV - CPC"u8;
    private static ReadOnlySpan<byte> ExtendedMark => "EXTENDED"u8;
    private static ReadOnlySpan<byte> ExtendedHeader => "EXTENDED CPC DSK File\r\nDisk-Info\r\n"u8;
    private static ReadOnlySpan<byte> TrackMark => "Track-Info"u8;
    private static ReadOnlySpan<byte> TrackHeader => "Track-Info\r\n"u8;
    private static ReadOnlySpan<byte> Creator => "Retrocore"u8;

    /// <summary>
    ///  Gets whether an image starts as one of these does.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it does.</returns>
    public static bool IsImage(ReadOnlySpan<byte> image) =>
        image.Length >= BlockSize && (image.StartsWith(StandardMark) || image.StartsWith(ExtendedMark));

    /// <summary>
    ///  Reads an image, standard or extended.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image isn't one of these, or is cut short or damaged.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        if (!IsImage(image)) { throw new InvalidDataException("The image isn't a CPC or Spectrum +3 .dsk file."); }
        bool isExtended = image.StartsWith(ExtendedMark);
        int tracks = image[TracksOffset];
        int sides = image[SidesOffset];
        if (sides is not (1 or 2) || tracks == 0 || (isExtended && tracks * sides > MostTracks))
        {
            throw new InvalidDataException($"The .dsk image's header has {tracks} tracks and {sides} sides.");
        }

        FloppyDisk disk = new();
        int position = BlockSize;
        for (int index = 0; index < tracks * sides; index++)
        {
            int length = isExtended ? image[TrackSizesOffset + index] * BlockSize : Word(image, TrackSizeOffset);
            if (length == 0) { continue; }
            (int cylinder, int side) = (index / sides, index % sides);
            if (length < BlockSize
                || length > image.Length - position
                || !image[position..].StartsWith(TrackMark)
                || !ReadTrack(disk, cylinder, side, image.Slice(position, length), isExtended))
            {
                throw new InvalidDataException($"The .dsk image's track {cylinder}, side {side}, is damaged.");
            }

            position += length;
        }

        return disk;
    }

    /// <summary>
    ///  Puts the sectors of a disk that differ from an image's in it, and leaves the rest of the image as it is.
    /// </summary>
    /// <param name="disk">The disk, read from the image and changed.</param>
    /// <param name="image">The image, which is not changed.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="InvalidDataException">
    ///  A sector that differs is one of <see cref="ProtectedSectors"/>, or the disk lacks one of the image's.
    /// </exception>
    internal static byte[] Patch(FloppyDisk disk, byte[] image)
    {
        byte[] changed = [.. image];
        foreach ((int cylinder, int side, int index, FloppySector old, int entry, int data, bool isProtected) in Places(image))
        {
            FloppySector sector = disk.Track(cylinder, side).ElementAtOrDefault(index)
                ?? throw new InvalidDataException("The disk has other sectors than its .dsk image.");

            if (sector.Data.SequenceEqual(old.Data)
                && sector.CrcError == old.CrcError
                && sector.DataAddressMark == old.DataAddressMark)
            {
                continue;
            }

            if (isProtected || sector.Data.Length != old.Data.Length)
            {
                throw new InvalidDataException(
                    $"Sector {sector.Sector} of track {cylinder} is a copy protection's in the .dsk image, so it is not changed.");
            }

            sector.Data.CopyTo(changed.AsSpan(data));
            ref byte status1 = ref changed[entry + 4];
            ref byte status2 = ref changed[entry + 5];
            if (!sector.CrcError)
            {
                status1 &= DataError ^ 0xFF;
                status2 &= DataErrorInData ^ 0xFF;
            }

            status2 = (byte)((status2 & ~ControlMark) | (sector.DataAddressMark == NormalMark ? 0 : ControlMark));
        }

        return changed;
    }

    /// <summary>
    ///  Gets the sectors that <see cref="Patch"/> doesn't change: those that the image has with another length than their
    ///  own, as with several readings, without data, or with an ID that doesn't read.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Each one's cylinder, side and number.</returns>
    internal static HashSet<(int Cylinder, int Side, int Sector)> ProtectedSectors(byte[] image) =>
        [.. Places(image).Where(place => place.IsProtected).Select(place => (place.Cylinder, place.Side, (int)place.Sector.Sector))];

    // Each sector of an image that reads, with where its entry and its data are.
    private static IEnumerable<(int Cylinder, int Side, int Index, FloppySector Sector, int Entry, int Data, bool IsProtected)> Places(
        byte[] image)
    {
        FloppyDisk disk = Read(image);
        bool isExtended = image.AsSpan().StartsWith(ExtendedMark);
        int sides = image[SidesOffset];
        int position = BlockSize;
        for (int track = 0; track < image[TracksOffset] * sides; track++)
        {
            int length = isExtended ? image[TrackSizesOffset + track] * BlockSize : Word(image, TrackSizeOffset);
            if (length == 0) { continue; }
            (int cylinder, int side) = (track / sides, track % sides);
            int data = position + BlockSize;
            foreach ((int index, FloppySector sector) in disk.Track(cylinder, side).Index())
            {
                int entry = position + SectorListOffset + (index * SectorEntrySize);
                int stored = isExtended ? Word(image, entry + 6) : Stored(image[position + SizeOffset]);
                bool isProtected = stored != sector.Data.Length
                    || !sector.LongData.IsEmpty
                    || sector is { IdCrcError: true } or { HasData: false };

                yield return (cylinder, side, index, sector, entry, data, isProtected);
                data += stored;
            }

            position += length;
        }
    }

    // The bytes a standard image has of each sector of a track, by the track's size code.
    private static int Stored(byte size) => (size & 7) == FirstLongSize ? StandardLongLength : Size(size);

    private static bool ReadTrack(FloppyDisk disk, int cylinder, int side, ReadOnlySpan<byte> track, bool isExtended)
    {
        int count = track[SectorCountOffset];
        if (count > MostSectors) { return false; }
        bool isMfm = track[RecordingModeOffset] != Fm;
        int total = 0;
        for (int index = 0; index < count; index++)
        {
            total += Size(track[SectorListOffset + (index * SectorEntrySize) + 3]);
        }

        int firstLong = total > TrackLength ? FirstOverlappingSize : FirstLongSize;
        bool overlap = total > (isMfm ? MostUnplacedData : MostUnplacedData / 2);
        ReadOnlySpan<byte> rest = track[BlockSize..];
        for (int index = 0; index < count; index++)
        {
            ReadOnlySpan<byte> entry = track.Slice(SectorListOffset + (index * SectorEntrySize), SectorEntrySize);
            int stored = isExtended ? Word(entry, 6) : Stored(track[SizeOffset]);

            if (stored > rest.Length) { return false; }
            double? angle = overlap ? (double)index / count : null;
            // A standard image's sector can have more than its own length, but only an extended one's more readings.
            ReadOnlySpan<byte> data = rest[..(isExtended ? stored : Math.Min(stored, Size(entry[3])))];
            disk.Add(cylinder, side, ReadSector(entry, data, (entry[3] & 7) >= firstLong, isMfm, angle));
            rest = rest[stored..];
        }

        return true;
    }

    private static FloppySector ReadSector(
        ReadOnlySpan<byte> entry,
        ReadOnlySpan<byte> stored,
        bool isLong,
        bool isMfm,
        double? angle)
    {
        int size = Size(entry[3]);
        (byte status1, byte status2) = (entry[4], entry[5]);
        bool isBad = (status1 & DataError) != 0 || (status2 & DataErrorInData) != 0;
        bool isIdBad = isBad && (status2 & DataErrorInData) == 0;
        byte[] data = new byte[isLong ? Size((byte)(entry[3] & 3)) : size];
        Fill(data, stored);

        // The bits that are not the same in all the readings.
        byte[] random = [];
        if (!isLong && stored.Length >= size * 2 && stored.Length % size == 0)
        {
            random = new byte[size];
            for (int offset = size; offset < stored.Length; offset++)
            {
                random[offset % size] |= (byte)(stored[offset] ^ stored[offset % size]);
            }

            if (random.AsSpan().IndexOfAnyExcept((byte)0) < 0) { random = []; }
        }

        byte[] whole = [];
        if (isLong && stored.Length > data.Length)
        {
            whole = new byte[size];
            Fill(whole, stored);
        }

        return new(entry[0], entry[1], entry[2], data, isMfm, (status2 & ControlMark) != 0 ? DeletedMark : NormalMark)
        {
            Angle = angle,
            SizeCode = entry[3],
            HasData = !stored.IsEmpty && (status2 & MissingDataMark) == 0,
            IdCrcError = isIdBad,
            CrcError = isBad && !isIdBad,
            RandomBits = random,
            LongData = whole,
            LongCrcError = isBad && !isIdBad
        };
    }

    private static void Fill(Span<byte> data, ReadOnlySpan<byte> stored)
    {
        data.Fill(GapByte);
        stored[..Math.Min(stored.Length, data.Length)].CopyTo(data);
    }

    /// <summary>
    ///  Writes a disk as an extended image, listing what it cannot hold.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        FloppyLosses losses = new();
        int sides = disk.Sides;
        int cylinders = Math.Min(disk.Cylinders, MostTracks / sides);
        if (cylinders < disk.Cylinders) { losses.Add($"Tracks past {cylinders - 1}", disk.Cylinders - 1); }

        // A disk with nothing on it still has a track that isn't formatted.
        cylinders = Math.Max(cylinders, 1);
        byte[] header = new byte[BlockSize];
        ExtendedHeader.CopyTo(header);
        Creator.CopyTo(header.AsSpan(CreatorOffset));
        header[TracksOffset] = (byte)cylinders;
        header[SidesOffset] = (byte)sides;
        if (disk.TrackImages.Any()) { losses.Add(PlaceLoss); }

        List<byte> image = [];
        for (int index = 0; index < cylinders * sides; index++)
        {
            (int cylinder, int side) = (index / sides, index % sides);
            byte[] track = WriteTrack(disk.Track(cylinder, side), cylinder, side, losses);
            header[TrackSizesOffset + index] = (byte)(track.Length / BlockSize);
            image.AddRange(track);
        }

        return new([.. header, .. image], losses.ToList());
    }

    private static byte[] WriteTrack(IReadOnlyList<FloppySector> sectors, int cylinder, int side, FloppyLosses losses)
    {
        if (sectors.Count == 0) { return []; }
        bool isMfm = sectors[0].DoubleDensity;
        byte[] block = new byte[BlockSize];
        TrackHeader.CopyTo(block);
        block[TrackNumberOffset] = (byte)cylinder;
        block[SideNumberOffset] = (byte)side;
        bool isHighDensity = sectors.All(sector => sector.DoubleDensity && sector.Angle is null && sector.LongData.IsEmpty)
            && sectors.Sum(sector => sector.Data.Length) > MostDoubleDensityData;

        block[DataRateOffset] = isHighDensity ? HighDensityRate : DoubleDensityRate;
        block[RecordingModeOffset] = isMfm ? Mfm : Fm;
        block[SizeOffset] = sectors[0].SizeCode;
        block[GapOffset] = GapByte;
        block[FillerOffset] = FillerByte;
        List<byte> data = [];
        int count = 0;

        // A track that would be longer than the format allows has only the first turn of its longest sectors.
        bool isCut = sectors.Sum(sector => Stored(sector).Length) > MostTrackData;
        foreach (FloppySector sector in sectors)
        {
            byte[] stored = Stored(sector);
            if (isCut && !sector.LongData.IsEmpty && stored.Length > StandardLongLength)
            {
                stored = stored[..StandardLongLength];
                losses.Add("The ends of the longest sectors", cylinder);
            }

            if (count == MostSectors || data.Count + stored.Length > MostTrackData)
            {
                losses.Add("The last sectors of tracks with too many", cylinder);
                break;
            }

            if (sector.Angle is { } angle && Math.Abs(angle - ((double)count / sectors.Count)) > EvenPlace)
            {
                losses.Add(PlaceLoss);
            }

            AddLosses(sector, isMfm, cylinder, losses);
            bool isBad = sector.LongData.IsEmpty ? sector.CrcError : sector.LongCrcError;
            Span<byte> entry = block.AsSpan(SectorListOffset + (count * SectorEntrySize), SectorEntrySize);
            entry[0] = sector.Track;
            entry[1] = sector.Side;
            entry[2] = sector.Sector;
            entry[3] = sector.SizeCode;
            entry[4] = (byte)((isBad || sector.IdCrcError ? DataError : 0) | (sector.HasData ? 0 : MissingAddressMark));
            int mark = sector.DataAddressMark == NormalMark ? 0 : ControlMark;
            entry[5] = (byte)(mark | (isBad ? DataErrorInData : 0) | (sector.HasData ? 0 : MissingDataMark));

            BinaryPrimitives.WriteUInt16LittleEndian(entry[6..], (ushort)stored.Length);
            data.AddRange(stored);
            count++;
        }

        block[SectorCountOffset] = (byte)count;
        int padding = (BlockSize - (data.Count % BlockSize)) % BlockSize;
        return [.. block, .. data, .. new byte[padding]];
    }

    // What an image has of a sector: all of it, or two readings of one that has bits that read at random.
    private static byte[] Stored(FloppySector sector)
    {
        if (!sector.HasData) { return []; }
        if (!sector.LongData.IsEmpty) { return sector.LongData.ToArray(); }
        if (sector.RandomBits.IsEmpty) { return sector.Data.ToArray(); }
        byte[] other = sector.Data.ToArray();
        ReadOnlySpan<byte> random = sector.RandomBits.Span;
        for (int index = 0; index < other.Length; index++) { other[index] ^= random[index]; }
        return [.. sector.Data, .. other];
    }

    private static void AddLosses(FloppySector sector, bool isMfm, int cylinder, FloppyLosses losses)
    {
        if (sector.ReadTime is not null || !sector.BlockTimes.IsEmpty) { losses.Add(PlaceLoss); }

        if (sector.DoubleDensity != isMfm) { losses.Add("The density of sectors on tracks that have both", cylinder); }
        if (sector.DataAddressMark is not (NormalMark or DeletedMark))
        {
            losses.Add("Data address marks other than $FB and $F8", cylinder);
        }

        if (sector.WeakOffset is not null || (!sector.RandomBits.IsEmpty && !sector.LongData.IsEmpty))
        {
            losses.Add("Bits that read at random", cylinder);
        }

        bool isIdLost = sector.IdCrcError && (sector.LongData.IsEmpty ? sector.CrcError : sector.LongCrcError);
        if (isIdLost) { losses.Add("That IDs don't read, of sectors whose data doesn't either", cylinder); }
    }

    private static int Size(byte code) => 128 << (code & 7);

    private static int Word(ReadOnlySpan<byte> bytes, int offset) => BinaryPrimitives.ReadUInt16LittleEndian(bytes[offset..]);
}
