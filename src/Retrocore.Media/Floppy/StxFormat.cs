// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads and writes the STX image of an Atari ST disk, which the Pasti tools make of a copy-protected one: each track's
///  sectors with where they are on the track, how long they take to read and which of their bits are random, and the
///  track as a read track command gives it.
/// </summary>
/// <remarks>
///  <para>
///   The format's author has not published it. This follows Jean Louis-Guérin's description, <em>Pasti File
///   Documentation</em> (version 0.5, January 2014), made from the files; fifty images agreed with it.
///  </para>
///  <para>
///   A 16-byte header is followed by a record for each track: a descriptor, a descriptor for each sector, the masks of
///   the sectors with random bits, the track's image and the sectors' data, and the times of the sectors recorded at a
///   speed that varies. All but those times is little-endian. A track of 512-byte sectors in order may have only its
///   descriptor and their data.
///  </para>
///  <para>
///   An image of revision 0 marks a sector whose speed varies without its times, which are then those of the one
///   protection its tool knew, Speedlock's. Other revisions than 0 and 2 exist, so this goes by whether the times are there.
///  </para>
///  <para>
///   This writes every sector's data by itself, which the format allows, where Pasti's tools leave out what the track's
///   image has. An ID field with a bad CRC gets another bad one, as a <see cref="FloppySector"/> has only that it is bad,
///   and no data, as the format can't say that it has any.
///  </para>
/// </remarks>
public static class StxFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "STX";

    /// <summary>
    ///  The kind of the snapshots that are STX images.
    /// </summary>
    public const string SnapshotKind = "stx";

    private const int HeaderSize = 16;
    private const int DescriptorSize = 16;
    private const int PlainSectorSize = 512;
    private const ushort Version = 3;

    // The tool that made the image: the known ones are 1, on an Atari, and $CC, on a Discovery Cartridge.
    private const ushort Tool = 1;
    private const byte Revision = 2;

    // The header's fields.
    private const int VersionOffset = 4;
    private const int ToolOffset = 6;
    private const int TrackCountOffset = 10;
    private const int RevisionOffset = 11;

    // A track descriptor's fields.
    private const int MaskSizeOffset = 4;
    private const int SectorCountOffset = 8;
    private const int TrackFlagsOffset = 10;
    private const int TrackLengthOffset = 12;
    private const int TrackNumberOffset = 14;

    private const ushort HasDescriptors = 0x01;
    private const ushort HasImage = 0x40;
    private const ushort HasSyncOffset = 0x80;

    // A sector descriptor's fields.
    private const int PositionOffset = 4;
    private const int ReadTimeOffset = 6;
    private const int IdOffset = 8;
    private const int IdCrcOffset = 12;
    private const int SectorFlagsOffset = 14;

    private const byte VariableSpeed = 0x01;
    private const byte StatusCrcError = 0x08;
    private const byte StatusMissing = 0x10;
    private const byte StatusDeleted = 0x20;
    private const byte HasRandomBits = 0x80;

    // The flags word of a record of times, whose meaning isn't known.
    private const ushort TimesFlags = 5;
    private const int TimesHeaderSize = 4;

    // A sector's place is in units of 4 µs, of which a turn at 300 rpm has this many.
    private const int TurnUnits = 50000;

    // A track that is formatted again has its first sector after the index pulse's 4 ms.
    private const int IndexUnits = 1000;

    // The bytes of a track at the nominal speed, and a quarter more, which only a high-density track's sectors have.
    private const int UsualTrackLength = 6250;
    private const int MostDoubleDensityData = UsualTrackLength * 5 / 4;

    // A track's number has seven bits, and the count of both sides' tracks eight.
    private const int MaximumCylinders = 127;

    private const byte NormalMark = 0xFB;
    private const byte DeletedMark = 0xF8;

    private const string LongSectorLoss = "What a µPD765 reads of sectors longer than the track";

    // What comes after a snapshot's tracks when it has more than an STX, and the parts of each record there.
    private static ReadOnlySpan<byte> SnapshotMark => "MORE"u8;
    private const byte LongRecord = 0;
    private const byte SectorRecord = 1;
    private const int SnapshotLengthOffset = 9;
    private const int SnapshotRecordHeaderSize = SnapshotLengthOffset + 4;

    // The flags of a whole sector's record.
    private const int WholeHeaderSize = 8;
    private const byte DoubleDensityFlag = 1;
    private const byte CrcErrorFlag = 2;
    private const byte IdCrcErrorFlag = 4;
    private const byte HasDataFlag = 8;
    private const byte RandomBitsFlag = 16;
    private const byte AngleFlag = 32;
    private const byte LongCrcErrorFlag = 64;

    // The times of Speedlock's sector, by its quarters.
    private static ReadOnlySpan<byte> SpeedlockTimes => [127, 133, 121, 127];

    /// <summary>
    ///  Gets whether an image starts as an STX does.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it does.</returns>
    public static bool IsStx(ReadOnlySpan<byte> image) => image.Length >= HeaderSize && image.StartsWith("RSY\0"u8);

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image isn't an STX, or is damaged.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image) => Read(image, writeProtected: false);

    /// <summary>
    ///  Reads an image as a disk that may be write-protected, which the image doesn't say.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="writeProtected">Whether the disk is write-protected.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image isn't an STX, or is damaged.</exception>
    internal static FloppyDisk Read(ReadOnlySpan<byte> image, bool writeProtected)
    {
        if (!IsStx(image)) { throw new InvalidDataException("The image isn't an STX."); }
        int version = Word(image, VersionOffset);
        if (version != Version) { throw new InvalidDataException($"The STX is of version {version}, not {Version}."); }

        FloppyDisk disk = new() { IsWriteProtected = writeProtected };
        foreach (Range record in Records(image).Values) { ReadTrack(disk, image[record]); }
        return disk;
    }

    /// <summary>
    ///  Reads a disk's snapshot, as <see cref="WriteSnapshot"/> writes it.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    /// <param name="writeProtected">Whether the disk is write-protected.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The snapshot isn't one, or is damaged.</exception>
    public static FloppyDisk ReadSnapshot(ReadOnlySpan<byte> snapshot, bool writeProtected)
    {
        FloppyDisk disk = Read(snapshot, writeProtected);
        foreach (Range record in SnapshotRecords(snapshot).Select(record => record.Record))
        {
            ReadRecord(disk, snapshot[record]);
        }

        return disk;
    }

    /// <summary>
    ///  Finds what a snapshot has after its STX image, as <see cref="WriteSnapshot"/> writes it.
    /// </summary>
    /// <param name="snapshot">The snapshot, which starts as an STX does.</param>
    /// <returns>Where each record is, with its cylinder and side.</returns>
    /// <exception cref="InvalidDataException">The snapshot is damaged.</exception>
    public static IReadOnlyList<(int Cylinder, int Side, Range Record)> SnapshotRecords(ReadOnlySpan<byte> snapshot)
    {
        List<(int, int, Range)> records = [];
        int position = Records(snapshot).Values.Select(record => record.End.Value).DefaultIfEmpty(HeaderSize).Max();
        if (!snapshot[position..].StartsWith(SnapshotMark)) { return records; }

        position += SnapshotMark.Length;
        while (position < snapshot.Length)
        {
            ReadOnlySpan<byte> rest = snapshot[position..];
            if (rest.Length < SnapshotRecordHeaderSize) { throw Damaged("its records after the tracks end too soon"); }
            uint length = BinaryPrimitives.ReadUInt32LittleEndian(rest[SnapshotLengthOffset..]);
            if (length > rest.Length - SnapshotRecordHeaderSize) { throw Damaged("its last record is cut short"); }

            int end = position + SnapshotRecordHeaderSize + (int)length;
            records.Add((rest[1], rest[2], position..end));
            position = end;
        }

        return records;
    }

    private static void ReadRecord(FloppyDisk disk, ReadOnlySpan<byte> record)
    {
        byte[] data = [.. record[SnapshotRecordHeaderSize..]];
        int cylinder = record[1];
        int side = record[2];
        ReadOnlySpan<byte> fields = record[3..];
        if (record[0] == LongRecord)
        {
            IReadOnlyList<FloppySector> sectors = disk.Track(cylinder, side);
            int index = Word(fields, 0);
            if (index >= sectors.Count) { throw Damaged("a long sector isn't in it"); }
            sectors[index].RestoreLongData(data, crcError: fields[2] != 0);
            return;
        }

        try
        {
            byte flags = fields[5];
            int length = data.Length < WholeHeaderSize ? int.MaxValue : BinaryPrimitives.ReadInt32LittleEndian(data);
            int extra = ((flags & RandomBitsFlag) != 0 ? length : 0) + ((flags & AngleFlag) != 0 ? 8 : 0);
            if (length < 0 || length > data.Length - WholeHeaderSize || extra > data.Length - WholeHeaderSize - length)
            {
                throw Damaged("a sector's record is cut short");
            }

            int readTime = BinaryPrimitives.ReadInt32LittleEndian(data.AsSpan(4));
            ReadOnlyMemory<byte> rest = data.AsMemory(WholeHeaderSize + length);
            ReadOnlyMemory<byte> random = (flags & RandomBitsFlag) != 0 ? rest[..length] : default;
            rest = rest[random.Length..];
            double? angle = (flags & AngleFlag) != 0 ? BinaryPrimitives.ReadDoubleLittleEndian(rest.Span) : null;
            if (angle is not null) { rest = rest[8..]; }
            disk.Add(
                cylinder,
                side,
                new(
                    fields[0],
                    fields[1],
                    fields[2],
                    data.AsSpan(WholeHeaderSize, length),
                    (flags & DoubleDensityFlag) != 0,
                    fields[4])
                {
                    SizeCode = fields[3],
                    CrcError = (flags & CrcErrorFlag) != 0,
                    IdCrcError = (flags & IdCrcErrorFlag) != 0,
                    HasData = (flags & HasDataFlag) != 0,
                    RandomBits = random,
                    Angle = angle,
                    ReadTime = readTime == 0 ? null : readTime,
                    LongData = rest,
                    LongCrcError = (flags & LongCrcErrorFlag) != 0
                });
        }
        catch (ArgumentException exception)
        {
            throw new InvalidDataException("The snapshot is damaged: a sector in it can't be one.", exception);
        }
    }

    /// <summary>
    ///  Writes a disk's snapshot: its STX image, and after it what no STX has, the sectors'
    ///  <see cref="FloppySector.LongData"/>, and all the sectors of a track that has any of single density or more than
    ///  1024 bytes, which a machine other than an Atari ST can format on a disk.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Each record is a header and its data. The header is the record's kind, the cylinder and the side; then of long
    ///   data the sector's place on the track (a word) and whether its CRC fails, or of a whole sector its ID's four
    ///   bytes, its data mark and its flags; and last the length of the data (four bytes). A whole sector's data is the
    ///   length of its field and its read time or 0 (four bytes each) and the field, then, by its flags, the bits that
    ///   read at random and its angle, and last its long data. Such a sector has no times of blocks: only an STX's do.
    ///  </para>
    /// </remarks>
    /// <param name="disk">The disk.</param>
    /// <returns>The snapshot.</returns>
    internal static byte[] WriteSnapshot(FloppyDisk disk)
    {
        List<byte> records = [];
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in disk.Tracks())
        {
            if (cylinder >= MaximumCylinders) { continue; }

            bool areWritable = sectors.All(IsWhole);
            foreach ((int index, FloppySector sector) in sectors.Index())
            {
                if (!areWritable)
                {
                    int flags = (sector.DoubleDensity ? DoubleDensityFlag : 0)
                        | (sector.CrcError ? CrcErrorFlag : 0)
                        | (sector.IdCrcError ? IdCrcErrorFlag : 0)
                        | (sector.HasData ? HasDataFlag : 0)
                        | (sector.RandomBits.IsEmpty ? 0 : RandomBitsFlag)
                        | (sector.Angle is null ? 0 : AngleFlag)
                        | (sector.LongCrcError ? LongCrcErrorFlag : 0);

                    records.AddRange([SectorRecord, (byte)cylinder, (byte)side]);
                    records.AddRange([sector.Track, sector.Side, sector.Sector, sector.SizeCode]);
                    records.AddRange([sector.DataAddressMark, (byte)flags]);
                    List<byte> field =
                    [
                        .. Length(sector.Data.Length),
                        .. Length(sector.ReadTime ?? 0),
                        .. sector.Data,
                        .. sector.RandomBits.Span
                    ];

                    if (sector.Angle is { } angle)
                    {
                        byte[] bytes = new byte[8];
                        BinaryPrimitives.WriteDoubleLittleEndian(bytes, angle);
                        field.AddRange(bytes);
                    }

                    AddData([.. field, .. sector.LongData.Span]);
                    continue;
                }

                if (!sector.LongData.IsEmpty)
                {
                    records.AddRange([LongRecord, (byte)cylinder, (byte)side, (byte)index, (byte)(index >> 8)]);
                    records.AddRange([(byte)(sector.LongCrcError ? 1 : 0), 0, 0, 0]);
                    AddData(sector.LongData.Span);
                }
            }
        }

        byte[] image = Write(disk, wholeTracks: true);
        return records.Count == 0 ? image : [.. image, .. SnapshotMark, .. records];

        void AddData(ReadOnlySpan<byte> data)
        {
            records.AddRange(Length(data.Length));
            records.AddRange(data);
        }

        static byte[] Length(int length) => [.. Bytes(length), .. Bytes(length >> 16)];
    }

    /// <summary>
    ///  Finds the tracks' records in an image.
    /// </summary>
    /// <param name="image">The image, which starts as an STX does.</param>
    /// <returns>Where each track's record is, by its cylinder and side.</returns>
    /// <exception cref="InvalidDataException">The image is damaged.</exception>
    public static IReadOnlyDictionary<(int Cylinder, int Side), Range> Records(ReadOnlySpan<byte> image)
    {
        Dictionary<(int, int), Range> records = [];
        int position = HeaderSize;
        for (int index = 0; index < image[TrackCountOffset]; index++)
        {
            if (image.Length - position < DescriptorSize) { throw Damaged($"it ends after {index} tracks"); }
            uint length = BinaryPrimitives.ReadUInt32LittleEndian(image[position..]);
            if (length < DescriptorSize || length > image.Length - position)
            {
                throw Damaged("a track goes past its end");
            }

            byte number = image[position + TrackNumberOffset];
            if (!records.TryAdd((number & 0x7F, number >> 7), position..(position + (int)length)))
            {
                throw Damaged($"track {Place(image[position..])} is twice in it");
            }

            position += (int)length;
        }

        return records;
    }

    private static void ReadTrack(FloppyDisk disk, ReadOnlySpan<byte> record)
    {
        int cylinder = record[TrackNumberOffset] & 0x7F;
        int side = record[TrackNumberOffset] >> 7;
        int count = Word(record, SectorCountOffset);
        int flags = Word(record, TrackFlagsOffset);
        if ((flags & HasDescriptors) == 0)
        {
            if (record.Length < DescriptorSize + (count * PlainSectorSize)) { throw Short(record); }
            for (int index = 0; index < count; index++)
            {
                ReadOnlySpan<byte> data = record.Slice(DescriptorSize + (index * PlainSectorSize), PlainSectorSize);
                disk.Add(cylinder, side, new((byte)cylinder, (byte)side, (byte)(index + 1), data, doubleDensity: true));
            }

            return;
        }

        int masksAt = DescriptorSize + (count * DescriptorSize);
        uint maskSize = BinaryPrimitives.ReadUInt32LittleEndian(record[MaskSizeOffset..]);
        if (masksAt > record.Length || maskSize > record.Length - masksAt) { throw Short(record); }
        ReadOnlySpan<byte> descriptors = record[DescriptorSize..masksAt];
        ReadOnlySpan<byte> masks = record.Slice(masksAt, (int)maskSize);
        ReadOnlySpan<byte> area = record[(masksAt + (int)maskSize)..];

        // The track's image comes first in its data, then the sectors that aren't in it, and last the times.
        int end = 0;
        if ((flags & HasImage) != 0)
        {
            int header = (flags & HasSyncOffset) != 0 ? 4 : 2;
            if (area.Length < header) { throw Short(record); }
            end = header + Word(area, header - 2);
            if (area.Length < end) { throw Short(record); }
            disk.SetTrackImage(cylinder, side, area[header..end]);
        }

        for (int index = 0; index < count; index++)
        {
            ReadOnlySpan<byte> descriptor = descriptors.Slice(index * DescriptorSize, DescriptorSize);
            if ((descriptor[SectorFlagsOffset] & StatusMissing) != 0) { continue; }
            uint start = BinaryPrimitives.ReadUInt32LittleEndian(descriptor);
            int size = Size(descriptor);
            if (start > area.Length || area.Length - start < size) { throw Short(record); }
            end = Math.Max(end, (int)start + size);
        }

        ReadOnlySpan<byte> times = Times(area[end..]);
        List<FloppySector> sectors = [];
        for (int index = 0; index < count; index++)
        {
            sectors.Add(ReadSector(descriptors.Slice(index * DescriptorSize, DescriptorSize), area, ref masks, ref times));
        }

        // Few images have a track's sectors in another order than they pass the head.
        foreach (FloppySector sector in sectors.OrderBy(sector => sector.Angle)) { disk.Add(cylinder, side, sector); }
    }

    // A sector, which takes its random bits' mask and its times from the front of what is left of the track's.
    private static FloppySector ReadSector(
        ReadOnlySpan<byte> descriptor,
        ReadOnlySpan<byte> area,
        ref ReadOnlySpan<byte> masks,
        ref ReadOnlySpan<byte> times)
    {
        byte status = descriptor[SectorFlagsOffset];
        bool missing = (status & StatusMissing) != 0;
        bool crcError = (status & StatusCrcError) != 0;
        int size = Size(descriptor);
        byte[] data = new byte[size];
        if (!missing) { area.Slice(BinaryPrimitives.ReadInt32LittleEndian(descriptor), size).CopyTo(data); }

        // A mask has the bits that read the same set.
        byte[] randomBits = [];
        if ((status & HasRandomBits) != 0 && masks.Length >= size)
        {
            randomBits = masks[..size].ToArray();
            for (int index = 0; index < size; index++) { randomBits[index] = (byte)~randomBits[index]; }
            masks = masks[size..];
        }

        ushort[] blockTimes = [];
        if ((status & VariableSpeed) != 0)
        {
            blockTimes = new ushort[size / FloppySector.BlockLength];
            bool given = times.Length >= blockTimes.Length * 2;
            for (int block = 0; block < blockTimes.Length; block++)
            {
                blockTimes[block] = given
                    ? BinaryPrimitives.ReadUInt16BigEndian(times[(block * 2)..])
                    : SpeedlockTimes[block * SpeedlockTimes.Length / blockTimes.Length];
            }

            if (given) { times = times[(blockTimes.Length * 2)..]; }
        }

        int readTime = Word(descriptor, ReadTimeOffset);
        ReadOnlySpan<byte> id = descriptor[IdOffset..];
        byte mark = (status & StatusDeleted) != 0 ? DeletedMark : NormalMark;
        return new(id[0], id[1], id[2], data, doubleDensity: true, mark)
        {
            Angle = (double)(Word(descriptor, PositionOffset) % TurnUnits) / TurnUnits,
            SizeCode = id[3],
            HasData = !missing,
            CrcError = !missing && crcError,
            IdCrcError = missing && crcError,
            RandomBits = missing ? default : randomBits,
            ReadTime = readTime == 0 ? null : readTime,
            BlockTimes = blockTimes
        };
    }

    // The times in what follows a track's data, after a byte that can be there to make its length even.
    private static ReadOnlySpan<byte> Times(ReadOnlySpan<byte> rest)
    {
        if (rest.Length > TimesHeaderSize && Word(rest, 0) != TimesFlags) { rest = rest[1..]; }
        if (rest.Length < TimesHeaderSize || Word(rest, 0) != TimesFlags) { return []; }
        int length = Word(rest, 2);
        return length >= TimesHeaderSize && length <= rest.Length ? rest[TimesHeaderSize..length] : [];
    }

    // A sector's bytes, by the two bits of its ID field's size code that the controller uses.
    private static int Size(ReadOnlySpan<byte> descriptor) => 128 << (descriptor[IdOffset + 3] & 3);

    /// <summary>
    ///  Gets whether a disk has something that only an STX image holds, as one read from such an image does until it is
    ///  formatted again.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>Whether it has.</returns>
    internal static bool IsNeeded(FloppyDisk disk) =>
        disk.TrackImages.Any() || disk.Tracks().Any(track => track.Sectors.Any(IsProtected));

    // An Atari ST's disk has only double density. One of a CPC's .dsk can have the others' protection in single density.
    private static bool IsProtected(FloppySector sector) => !sector.DoubleDensity
        ? !sector.RandomBits.IsEmpty || !sector.LongData.IsEmpty || !sector.HasData || sector.IdCrcError
        : (sector.Angle is not null
            || !sector.HasData
            || sector.IdCrcError
            || sector.ReadTime is not null
            || !sector.RandomBits.IsEmpty
            || !sector.LongData.IsEmpty
            || !sector.BlockTimes.IsEmpty);

    /// <summary>
    ///  Writes a disk, listing what an STX can't hold.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        FloppyLosses losses = new();
        foreach ((int cylinder, _, IReadOnlyList<FloppySector> sectors) in disk.Tracks())
        {

            // Sectors with places of their own can overlap, and are always double density.
            bool isHighDensity = sectors[0].Angle is null
                && sectors.Sum(sector => sector.Data.Length) > MostDoubleDensityData;

            if (isHighDensity) { losses.Add("High-density tracks", cylinder); }
            if (cylinder >= MaximumCylinders) { losses.Add($"Tracks past {MaximumCylinders - 1}", cylinder); }
            foreach (FloppySector sector in sectors)
            {
                if (!sector.DoubleDensity) { losses.Add("Single-density sectors", cylinder); }
                if (sector.IdCrcError && sector.HasData)
                {
                    losses.Add("The data of sectors whose IDs don't read", cylinder);
                }

                if (!sector.LongData.IsEmpty) { losses.Add(LongSectorLoss, cylinder); }
                if (sector.Data.Length > 1024) { losses.Add("Sectors of more than 1024 bytes", cylinder); }
                if (sector.DataAddressMark is not (NormalMark or DeletedMark))
                {
                    losses.Add("Data address marks other than $FB and $F8", cylinder);
                }
            }
        }

        return new(Write(disk), losses.ToList());
    }

    /// <summary>
    ///  Writes a disk's double-density tracks, which may read back with their sectors in the places a controller gives
    ///  them where the disk doesn't say.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="wholeTracks">
    ///  Whether a track goes in only if an STX holds all of its sectors whole, and otherwise has none, and not just
    ///  those that it can hold.
    /// </param>
    /// <returns>The image.</returns>
    internal static byte[] Write(FloppyDisk disk, bool wholeTracks = false)
    {
        int images = disk.TrackImages.Select(track => track.Cylinder + 1).DefaultIfEmpty().Max();
        int cylinders = Math.Min(Math.Max(disk.Cylinders, images), MaximumCylinders);
        int sides = Math.Max(disk.Sides, disk.TrackImages.Select(track => track.Side + 1).DefaultIfEmpty().Max());
        List<byte> image = [.. new byte[HeaderSize]];
        for (int cylinder = 0; cylinder < cylinders; cylinder++)
        {
            for (int side = 0; side < sides; side++) { image.AddRange(WriteTrack(disk, cylinder, side, wholeTracks)); }
        }

        byte[] bytes = [.. image];
        "RSY\0"u8.CopyTo(bytes);
        SetWord(bytes, VersionOffset, Version);
        SetWord(bytes, ToolOffset, Tool);
        bytes[TrackCountOffset] = (byte)(cylinders * sides);
        bytes[RevisionOffset] = Revision;
        return bytes;
    }

    // Whether an STX can hold a sector.
    private static bool IsWritable(FloppySector sector) => sector.DoubleDensity && sector.Data.Length <= 1024;

    // Whether an STX holds all of a sector but its long data.
    private static bool IsWhole(FloppySector sector) => IsWritable(sector)
        && !(sector.IdCrcError && sector.HasData)
        && sector.DataAddressMark is (NormalMark or DeletedMark);

    private static byte[] WriteTrack(FloppyDisk disk, int cylinder, int side, bool wholeTracks)
    {
        List<FloppySector> sectors = [.. disk.Track(cylinder, side).Where(IsWritable)];
        if (wholeTracks && !disk.Track(cylinder, side).All(IsWhole)) { sectors = []; }
        ReadOnlySpan<byte> trackImage = disk.TrackImage(cylinder, side);
        bool plain = trackImage.IsEmpty && sectors.Select((sector, index) => IsPlain(sector, cylinder, side, index)).All(fits => fits);
        List<byte> masks = [];
        List<byte> times = [];
        List<byte> area = [];
        List<byte> descriptors = [];
        if (!trackImage.IsEmpty)
        {
            area.AddRange(Bytes(trackImage.Length));
            area.AddRange(trackImage);
            if (area.Count % 2 != 0) { area.Add(0); }
        }

        for (int index = 0; index < sectors.Count; index++)
        {
            FloppySector sector = sectors[index];
            if (!plain) { descriptors.AddRange(Descriptor(sector, index, sectors.Count, area.Count)); }
            if (!IsWritten(sector)) { continue; }
            area.AddRange(sector.Data);
            foreach (byte bits in sector.RandomBits.Span) { masks.Add((byte)~bits); }
            foreach (ushort time in sector.BlockTimes.Span) { times.AddRange([(byte)(time >> 8), (byte)time]); }
        }

        if (times.Count != 0) { times.InsertRange(0, [.. Bytes(TimesFlags), .. Bytes(times.Count + TimesHeaderSize)]); }
        byte[] record = [.. new byte[DescriptorSize], .. descriptors, .. masks, .. area, .. times];
        BinaryPrimitives.WriteInt32LittleEndian(record, record.Length);
        BinaryPrimitives.WriteInt32LittleEndian(record.AsSpan(MaskSizeOffset), masks.Count);
        SetWord(record, SectorCountOffset, sectors.Count);
        SetWord(record, TrackFlagsOffset, (plain ? 0 : HasDescriptors) | (trackImage.IsEmpty ? 0 : HasImage));
        SetWord(record, TrackLengthOffset, trackImage.IsEmpty ? UsualTrackLength : trackImage.Length);
        record[TrackNumberOffset] = (byte)(cylinder | (side << 7));
        return record;
    }

    // Whether a sector's data is written: in the format, an ID field with a bad CRC has none.
    private static bool IsWritten(FloppySector sector) => sector.HasData && !sector.IdCrcError;

    // Whether a sector needs no descriptor, as the next of a track's 512-byte ones with nothing else to say.
    private static bool IsPlain(FloppySector sector, int cylinder, int side, int index) => !IsProtected(sector)
        && !sector.CrcError
        && sector.Data.Length == PlainSectorSize
        && sector.DataAddressMark == NormalMark
        && (sector.Track, sector.Side, sector.Sector) == (cylinder, side, index + 1);

    private static byte[] Descriptor(FloppySector sector, int index, int count, int start)
    {
        byte[] descriptor = new byte[DescriptorSize];
        BinaryPrimitives.WriteInt32LittleEndian(descriptor, IsWritten(sector) ? start : 0);

        // A track formatted since the image was read has its sectors spread evenly after the index pulse.
        double place = sector.Angle is { } angle
            ? angle * TurnUnits
            : IndexUnits + ((double)index * (TurnUnits - IndexUnits) / count);

        SetWord(descriptor, PositionOffset, (int)Math.Round(place));
        SetWord(descriptor, ReadTimeOffset, Math.Min(sector.ReadTime ?? 0, ushort.MaxValue));
        ReadOnlySpan<byte> id = [0xFE, sector.Track, sector.Side, sector.Sector, sector.SizeCode];
        id[1..].CopyTo(descriptor.AsSpan(IdOffset));
        ushort crc = DmkFormat.Crc(DmkFormat.Crc(0xFFFF, [0xA1, 0xA1, 0xA1]), id);
        BinaryPrimitives.WriteUInt16BigEndian(descriptor.AsSpan(IdCrcOffset), sector.IdCrcError ? (ushort)~crc : crc);
        int status = sector.IdCrcError || (sector.CrcError && sector.HasData) ? StatusCrcError : 0;
        status |= IsWritten(sector)
            ? (sector.DataAddressMark == NormalMark ? 0 : StatusDeleted)
                | (sector.RandomBits.IsEmpty ? 0 : HasRandomBits)
                | (sector.BlockTimes.IsEmpty ? 0 : VariableSpeed)
            : StatusMissing;

        descriptor[SectorFlagsOffset] = (byte)status;
        return descriptor;
    }

    /// <summary>
    ///  Makes a disk of the sectors that any other format can hold, listing what they leave out.
    /// </summary>
    /// <param name="disk">The disk, which is not changed.</param>
    /// <returns>The disk and what it lacks.</returns>
    internal static (FloppyDisk Disk, IReadOnlyList<string> Losses) Plain(FloppyDisk disk)
    {
        FloppyLosses losses = new();
        losses.Add(
            "Where each sector is on its track, and what reading a whole track gives, which copy protection can depend on.");

        FloppyDisk plain = new() { IsWriteProtected = disk.IsWriteProtected };
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in disk.Tracks())
        {
            List<FloppySector> kept = [];
            foreach (FloppySector sector in sectors)
            {
                if (!sector.HasData || sector.IdCrcError)
                {
                    losses.Add("Sector IDs with no data, or that don't read", cylinder);
                    continue;
                }

                if (!sector.RandomBits.IsEmpty) { losses.Add("Bits that read at random", cylinder); }
                if (!sector.BlockTimes.IsEmpty || sector.ReadTime is not null)
                {
                    losses.Add("The time that sectors take to read", cylinder);
                }

                if (!sector.LongData.IsEmpty) { losses.Add(LongSectorLoss, cylinder); }
                FloppySector copy = new(
                    sector.Track,
                    sector.Side,
                    sector.Sector,
                    sector.Data,
                    sector.DoubleDensity,
                    sector.DataAddressMark)
                {
                    CrcError = sector.CrcError
                };

                if (!DmkFormat.Fits([.. kept, copy]))
                {
                    losses.Add("Sectors that share their place with others", cylinder);
                    continue;
                }

                kept.Add(copy);
                plain.Add(cylinder, side, copy);
            }
        }

        return (plain, losses.ToList());
    }

    private static int Word(ReadOnlySpan<byte> bytes, int offset) => BinaryPrimitives.ReadUInt16LittleEndian(bytes[offset..]);

    private static void SetWord(Span<byte> bytes, int offset, int value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(bytes[offset..], (ushort)value);

    private static byte[] Bytes(int word) => [(byte)word, (byte)(word >> 8)];

    private static string Place(ReadOnlySpan<byte> record) =>
        $"{record[TrackNumberOffset] & 0x7F}, side {record[TrackNumberOffset] >> 7},";

    private static InvalidDataException Short(ReadOnlySpan<byte> record) =>
        Damaged($"track {Place(record)} has data outside its record");

    private static InvalidDataException Damaged(string reason) => new($"The STX is damaged: {reason}.");
}
