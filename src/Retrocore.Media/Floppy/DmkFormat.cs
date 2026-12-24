// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  DMK, David Keil's format: a 16-byte header, then each track's raw bytes as the controller reads them, led by a
///  table of the offsets of its ID address marks.
/// </summary>
/// <remarks>
///  <para>
///   The header is the write protect byte (<c>$FF</c> protected), the tracks, the track length (with its 128-byte
///   table) and options: bit 4 single-sided, bit 6 single density only, bit 7 ignore density. Each of a track's 64
///   table entries is an offset into the track, bit 15 set for a double-density ID mark, ending at 0. Unless the
///   image is single density only, a single-density byte is stored twice. Sides alternate within a cylinder.
///   A sector whose data field's stored CRC does not match its bytes reads with a CRC error, as on the disk.
///  </para>
///  <para>
///   DMK holds everything a <see cref="FloppyDisk"/> does, so it is the floppies' snapshot. <see cref="Write"/> lays
///   each track out as a controller formats it, with IBM gaps, or with no gaps for a track too full for them, and
///   makes every track as long as the longest, at least <c>$1900</c> bytes, a 5¼-inch double-density track's. A disk
///   read from DMK is written back in its image's layout instead
///   (<see cref="Encode(FloppyDisk, ReadOnlySpan{byte})"/>).
///  </para>
/// </remarks>
public static class DmkFormat
{
    /// <summary>
    ///  The kind of a floppy disk's <see cref="MediumSnapshot"/>: a DMK image.
    /// </summary>
    public const string SnapshotKind = "dmk";

    /// <summary>
    ///  The most sectors a track holds: the entries in its table of ID marks.
    /// </summary>
    public const int MaximumSectors = TableEntries;

    private const int HeaderSize = 16;
    private const int TableEntries = 64;
    private const int TableSize = TableEntries * 2;
    private const byte IdMark = 0xFE;
    private const int StandardTrackLength = 0x1900;

    private const ushort DoubleDensitySyncCrc = 0xCDB4;

    private static readonly ushort[] s_crcTable = CreateCrcTable();

    // An ID mark's offset is 14 bits, and MAME takes a track of at most $3FFF bytes.
    private const int MaximumTrackLength = 0x3FFF;

    // The largest sector a DMK reader elsewhere sizes right: they take a size code's low two bits.
    private const int LargestPortableSector = 1024;

    /// <summary>
    ///  Gets whether an image looks like DMK: a write protect byte of 0 or <c>$FF</c>, a track length that divides
    ///  the rest of the image, and no undefined option bits.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it is DMK.</returns>
    public static bool IsDmk(ReadOnlySpan<byte> image)
    {
        if (image.Length < HeaderSize || image[0] is not (0 or 0xFF) || (image[4] & 0x2F) != 0) { return false; }
        int length = image[2] | (image[3] << 8);
        int tracks = image[1] * ((image[4] & 0x10) != 0 ? 1 : 2);
        return length > TableEntries * 2 && tracks > 0 && image.Length >= HeaderSize + (length * tracks);
    }

    /// <summary>
    ///  Gets the length a DMK image's header gives it: the header and its tracks.
    /// </summary>
    /// <param name="image">The file's bytes, at least the header.</param>
    /// <returns>The length.</returns>
    public static int ImageLength(ReadOnlySpan<byte> image) =>
        HeaderSize + ((image[2] | (image[3] << 8)) * image[1] * ((image[4] & 0x10) != 0 ? 1 : 2));

    /// <summary>
    ///  Reads an image from a file, sizing sectors as a WD controller does, by their size code's low two bits.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not DMK.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image) => Read(image, exactSizes: false);

    /// <summary>
    ///  Reads a snapshot, an image <see cref="Write"/> made, whose size codes are exact: 0 to 7 for 128 to 16384
    ///  bytes, so no size is guessed.
    /// </summary>
    /// <param name="image">The snapshot's bytes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not DMK.</exception>
    public static FloppyDisk ReadSnapshot(ReadOnlySpan<byte> image) => Read(image, exactSizes: true);

    /// <summary>
    ///  Writes a disk as a DMK file, listing what other DMK readers would not read back: sectors over 1024 bytes,
    ///  which they size by their size code's low two bits.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        return new(Write(disk), Losses(disk));
    }

    // What other DMK readers would not read back: sectors over 1024 bytes.
    private static List<string> Losses(FloppyDisk disk)
    {
        FloppyLosses losses = new();
        foreach ((int cylinder, _, IReadOnlyList<FloppySector> track) in disk.Tracks())
        {
            if (track.Any(sector => sector.Data.Length > LargestPortableSector))
            {
                losses.Add($"Sectors of more than {LargestPortableSector} bytes, which other DMK readers size wrongly", cylinder);
            }
        }

        return [.. losses.ToList()];
    }

    /// <summary>
    ///  Gets an image's layout, which <see cref="Encode(FloppyDisk, ReadOnlySpan{byte})"/> writes a disk back to: the
    ///  image with the data of each sector it reads zeroed, so its header, track length, ID marks and their offsets,
    ///  gaps, CRCs and fields it cannot read stay.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The layout, itself a DMK image.</returns>
    /// <exception cref="InvalidDataException">The image is not DMK.</exception>
    public static byte[] Layout(ReadOnlySpan<byte> image)
    {
        if (!IsDmk(image)) { throw new InvalidDataException("The image is not DMK."); }
        // Bytes after the tracks, which some tools leave, stay as they are.
        byte[] layout = image.ToArray();
        (int cylinders, int sides, int length, bool singleOnly) = Geometry(layout);
        for (int index = 0; index < cylinders * sides; index++)
        {
            Span<byte> track = layout.AsSpan(HeaderSize + (index * length), length);
            // A data field can run over another sector's ID or data mark, as on some protected disks: those, and each
            // field's CRC, stay, so the layout still finds every sector.
            List<DmkField> fields = Locate(track, singleOnly, exactSizes: false);
            HashSet<int> kept = [];
            foreach (DmkField field in fields)
            {
                int crc = field.Data + ((field.Sector.Data.Length + 1) * field.Step);
                foreach ((int from, int count) in (ReadOnlySpan<(int, int)>)[(field.Id, 7), (field.Data, 1), (crc, 2)])
                {
                    for (int offset = from; offset < from + (count * field.Step); offset++) { kept.Add(offset); }
                }
            }

            foreach (DmkField field in fields)
            {
                for (int offset = field.Data + field.Step; offset < field.Data + ((field.Sector.Data.Length + 1) * field.Step); offset++)
                {
                    if (offset < track.Length && !kept.Contains(offset)) { track[offset] = 0; }
                }
            }
        }

        return layout;
    }

    /// <summary>
    ///  Writes a disk as DMK in the layout of the image it was read from (<see cref="Layout"/>), listing what other
    ///  DMK readers would not read back.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A track whose sectors are still the layout's, by ID, size and density, keeps its bytes, and only its sectors'
    ///   data marks, data and CRCs are written, where they were; a sector that reads with a CRC error keeps the CRC it
    ///   had when that still does not match. A track whose sectors differ from the layout's is laid out as
    ///   <see cref="Write"/> lays it out, except that in a single-density-only image its single-density bytes are not
    ///   doubled; so is one whose sectors no longer read back as the disk has them once written in place, as when one
    ///   sector's data runs over another's ID, or once padded to a longer track length, as when it completes a field
    ///   the old length cut short. A track formatted again with the same sectors in the same order is
    ///   written in place, so its gaps and any ID fields with no data stay. Bytes after the tracks stay. The header
    ///   keeps its options and track length, growing for a longer track, and its cylinders and sides, growing for more.
    ///   An unchanged disk writes the image it was read from.
    ///  </para>
    ///  <para>
    ///   A single-density-only image holds no double-density sector, so a disk given one is written as
    ///   <see cref="Write"/> writes it.
    ///  </para>
    /// </remarks>
    /// <param name="disk">The disk.</param>
    /// <param name="layout">The layout.</param>
    /// <returns>The image and its losses.</returns>
    /// <exception cref="InvalidDataException">The layout is not DMK.</exception>
    public static EncodedImage Encode(FloppyDisk disk, ReadOnlySpan<byte> layout)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (!IsDmk(layout)) { throw new InvalidDataException("The layout is not DMK."); }
        (int oldCylinders, int oldSides, int oldLength, bool singleOnly) = Geometry(layout);
        int cylinders = Math.Max(oldCylinders, disk.Cylinders);
        int sides = Math.Max(oldSides, disk.Sides);
        List<(byte[] Bytes, byte Gap, bool Kept)> tracks = [];
        List<IReadOnlyList<FloppySector>> sectorsOf = [];
        for (int cylinder = 0; cylinder < cylinders; cylinder++)
        {
            for (int side = 0; side < sides; side++)
            {
                IReadOnlyList<FloppySector> sectors = disk.Track(cylinder, side);
                sectorsOf.Add(sectors);
                if (cylinder < oldCylinders && side < oldSides)
                {
                    ReadOnlySpan<byte> old = layout.Slice(HeaderSize + (((cylinder * oldSides) + side) * oldLength), oldLength);
                    if (Patched(old, sectors, singleOnly) is { } patched)
                    {
                        tracks.Add((patched, old[^1], true));
                        continue;
                    }
                }

                if (singleOnly && sectors.Any(sector => sector.DoubleDensity)) { return Encode(disk); }
                (byte[] bytes, byte gap) = Track(sectors, singleOnly);
                tracks.Add((bytes, gap, false));
            }
        }

        // A kept track grows with the image, padded with its last byte, which can complete a field the old length cut
        // short; one that then no longer reads as the disk has it is laid out again, which can grow the image again.
        int length;
        bool again;
        do
        {
            length = Math.Max(oldLength, tracks.Max(track => track.Bytes.Length));
            again = false;
            for (int index = 0; index < tracks.Count; index++)
            {
                (byte[] bytes, byte gap, bool kept) = tracks[index];
                if (!kept || bytes.Length == length) { continue; }
                byte[] padded = new byte[length];
                bytes.CopyTo(padded, 0);
                padded.AsSpan(bytes.Length).Fill(gap);
                if (ReadsAs(padded, sectorsOf[index], singleOnly)) { continue; }
                if (singleOnly && sectorsOf[index].Any(sector => sector.DoubleDensity)) { return Encode(disk); }
                (byte[] laid, byte laidGap) = Track(sectorsOf[index], singleOnly);
                tracks[index] = (laid, laidGap, false);
                again |= laid.Length > length;
            }
        }
        while (again);

        ReadOnlySpan<byte> after = layout[ImageLength(layout)..];
        byte[] image = new byte[HeaderSize + (length * tracks.Count) + after.Length];
        after.CopyTo(image.AsSpan(image.Length - after.Length));
        layout[..HeaderSize].CopyTo(image);
        image[0] = disk.IsWriteProtected ? (byte)0xFF : (byte)0;
        image[1] = (byte)cylinders;
        image[2] = (byte)length;
        image[3] = (byte)(length >> 8);
        image[4] = (byte)((image[4] & ~0x10) | (sides == 1 ? 0x10 : 0));
        for (int index = 0; index < tracks.Count; index++)
        {
            (byte[] bytes, byte gap, _) = tracks[index];
            Span<byte> track = image.AsSpan(HeaderSize + (index * length), length);
            bytes.CopyTo(track);
            track[bytes.Length..].Fill(gap);
        }

        return new(image, Losses(disk));
    }

    /// <summary>
    ///  Patches only changed sector fields, keeping the original DMK gaps, headers and trailer.
    /// </summary>
    /// <param name="disk">The disk with changed sectors.</param>
    /// <param name="image">The original image.</param>
    /// <param name="mends">Whether a sector with a bad checksum may become one with a good one, with new data.</param>
    /// <returns>The patched image.</returns>
    /// <exception cref="InvalidDataException">A sector is ambiguous, truncated or cannot be patched safely.</exception>
    public static byte[] Patch(FloppyDisk disk, ReadOnlySpan<byte> image, bool mends = false)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (!IsDmk(image)) { throw new InvalidDataException("The image is not DMK."); }
        (int cylinders, int sides, int length, bool singleOnly) = Geometry(image);
        if (disk.Cylinders > cylinders || disk.Sides > sides)
        {
            throw new InvalidDataException("The DMK disk's geometry changed.");
        }

        byte[] result = image.ToArray();
        for (int cylinder = 0; cylinder < cylinders; cylinder++)
        {
            for (int side = 0; side < sides; side++)
            {
                Span<byte> track = result.AsSpan(HeaderSize + (((cylinder * sides) + side) * length), length);
                List<DmkField> fields = Locate(track, singleOnly, exactSizes: false);
                IReadOnlyList<FloppySector> sectors = disk.Track(cylinder, side);
                if (fields.Count != sectors.Count)
                {
                    throw new InvalidDataException($"DMK track {cylinder}, side {side} changed identity.");
                }

                HashSet<(int Track, int Side, int Sector)> identities = [];
                foreach (DmkField field in fields)
                {
                    FloppySector sector = field.Sector;
                    if (!identities.Add((sector.Track, sector.Side, sector.Sector)))
                    {
                        throw new InvalidDataException($"DMK sector {sector.Track}:{sector.Side}:{sector.Sector} is ambiguous.");
                    }

                    int crc = field.Data + ((sector.Data.Length + 1) * field.Step);
                    if (crc + field.Step >= track.Length)
                    {
                        throw new InvalidDataException($"DMK sector {sector.Track}:{sector.Side}:{sector.Sector} has a truncated CRC.");
                    }
                }

                HashSet<(int Track, int Side, int Sector)> diskIdentities = [];
                foreach (FloppySector sector in sectors)
                {
                    if (!diskIdentities.Add((sector.Track, sector.Side, sector.Sector)))
                    {
                        throw new InvalidDataException($"DMK sector {sector.Track}:{sector.Side}:{sector.Sector} is ambiguous.");
                    }
                }

                bool changed = false;
                for (int index = 0; index < fields.Count; index++)
                {
                    DmkField field = fields[index];
                    FloppySector was = field.Sector;
                    FloppySector now = sectors[index];
                    if (was.Track != now.Track
                        || was.Side != now.Side
                        || was.Sector != now.Sector
                        || was.Data.Length != now.Data.Length
                        || was.DoubleDensity != now.DoubleDensity)
                    {
                        throw new InvalidDataException($"DMK track {cylinder}, side {side} changed sector identity.");
                    }

                    bool mended = mends && was.CrcError && !now.CrcError;
                    if (was.CrcError != now.CrcError && !mended)
                    {
                        throw new InvalidDataException($"DMK sector {cylinder}:{side}:{now.Sector} changes its CRC error flag.");
                    }

                    bool isSame = was.Data.SequenceEqual(now.Data) && was.DataAddressMark == now.DataAddressMark;
                    if (isSame && !mended) { continue; }
                    if (was.CrcError && !mended)
                    {
                        throw new InvalidDataException($"DMK sector {cylinder}:{side}:{now.Sector} has a CRC error and cannot be overwritten.");
                    }

                    changed = true;
                    if (was.DataAddressMark != now.DataAddressMark)
                    {
                        Put(track, field.Data, now.DataAddressMark, field.Step);
                    }

                    for (int at = 0; at < now.Data.Length; at++)
                    {
                        if (was.Data[at] == now.Data[at]) { continue; }
                        Put(track, field.Data + ((at + 1) * field.Step), now.Data[at], field.Step);
                    }

                    int crcAt = field.Data + ((now.Data.Length + 1) * field.Step);
                    ushort crc = DataCrc(now.DataAddressMark, now.Data, now.DoubleDensity);
                    Put(track, crcAt, (byte)(crc >> 8), field.Step);
                    Put(track, crcAt + field.Step, (byte)crc, field.Step);
                }

                if (changed && !ReadsAs(track, sectors, singleOnly))
                {
                    throw new InvalidDataException($"DMK track {cylinder}, side {side} has overlapping sectors and cannot be patched safely.");
                }
            }
        }

        return result;
    }

    // A layout's track with a disk's sectors written in, or null when the sectors are not the ones the track holds.
    private static byte[]? Patched(ReadOnlySpan<byte> old, IReadOnlyList<FloppySector> sectors, bool singleOnly)
    {
        List<DmkField> fields = Locate(old, singleOnly, exactSizes: false);
        if (fields.Count != sectors.Count) { return null; }
        for (int index = 0; index < fields.Count; index++)
        {
            FloppySector was = fields[index].Sector;
            FloppySector now = sectors[index];
            if (was.Track != now.Track
                || was.Side != now.Side
                || was.Sector != now.Sector
                || was.Data.Length != now.Data.Length
                || was.DoubleDensity != now.DoubleDensity)
            {
                return null;
            }
        }

        byte[] track = old.ToArray();
        for (int index = 0; index < fields.Count; index++)
        {
            (_, _, int data, int step) = fields[index];
            FloppySector sector = sectors[index];
            Put(track, data, sector.DataAddressMark, step);
            for (int position = 0; position < sector.Data.Length; position++)
            {
                Put(track, data + ((position + 1) * step), sector.Data[position], step);
            }

            // The CRC, unless the track ends before it, as the reader takes it then; a sector that reads with a CRC
            // error keeps its own while that still does not match.
            int crcAt = data + ((sector.Data.Length + 1) * step);
            if (crcAt + step >= track.Length) { continue; }
            ushort good = DataCrc(sector.DataAddressMark, sector.Data, sector.DoubleDensity);
            ushort stored = (ushort)((track[crcAt] << 8) | track[crcAt + step]);
            ushort crc = !sector.CrcError ? good : stored != good ? stored : (ushort)~good;
            Put(track, crcAt, (byte)(crc >> 8), step);
            Put(track, crcAt + step, (byte)crc, step);
        }

        // A field that runs over another's, as on some protected disks, can leave a sector that no longer reads as the
        // disk has it; such a track is laid out again.
        return ReadsAs(track, sectors, singleOnly) ? track : null;
    }

    // Whether a track reads as exactly these sectors.
    private static bool ReadsAs(ReadOnlySpan<byte> track, IReadOnlyList<FloppySector> sectors, bool singleOnly)
    {
        List<DmkField> read = Locate(track, singleOnly, exactSizes: false);
        if (read.Count != sectors.Count) { return false; }
        for (int index = 0; index < sectors.Count; index++)
        {
            if (!Same(read[index].Sector, sectors[index])) { return false; }
        }

        return true;
    }

    private static bool Same(FloppySector read, FloppySector sector)
    {
        var was = (read.Track, read.Side, read.Sector, read.DoubleDensity, read.DataAddressMark, read.CrcError);
        var now = (sector.Track, sector.Side, sector.Sector, sector.DoubleDensity, sector.DataAddressMark, sector.CrcError);
        return was == now && read.Data.SequenceEqual(sector.Data);
    }

    // A byte of a field, written as many times as a single-density byte is stored.
    private static void Put(Span<byte> track, int offset, byte value, int step)
    {
        for (int copy = 0; copy < step && offset + copy < track.Length; copy++) { track[offset + copy] = value; }
    }

    // An image's cylinders, sides, track length and whether it is single density only.
    private static (int Cylinders, int Sides, int Length, bool SingleOnly) Geometry(ReadOnlySpan<byte> image) =>
        (image[1], (image[4] & 0x10) != 0 ? 1 : 2, image[2] | (image[3] << 8), (image[4] & 0x40) != 0);

    private static FloppyDisk Read(ReadOnlySpan<byte> image, bool exactSizes)
    {
        if (!IsDmk(image)) { throw new InvalidDataException("The image is not DMK."); }
        int length = image[2] | (image[3] << 8);
        bool singleSided = (image[4] & 0x10) != 0;
        bool singleOnly = (image[4] & 0x40) != 0;
        FloppyDisk disk = new() { IsWriteProtected = image[0] == 0xFF };
        int sides = singleSided ? 1 : 2;
        for (int cylinder = 0; cylinder < image[1]; cylinder++)
        {
            for (int side = 0; side < sides; side++)
            {
                ReadOnlySpan<byte> track = image.Slice(HeaderSize + (((cylinder * sides) + side) * length), length);
                ReadTrack(disk, cylinder, side, track, singleOnly, exactSizes);
            }
        }

        return disk;
    }

    /// <summary>
    ///  Writes a disk as DMK, which holds all of it.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The file's bytes.</returns>
    public static byte[] Write(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);

        // A disk with no sectors is one empty track, as DMK has at least one.
        int cylinders = Math.Max(1, disk.Cylinders);
        int sides = disk.Sides;
        List<(byte[] Bytes, byte Gap)> tracks = [];
        for (int cylinder = 0; cylinder < cylinders; cylinder++)
        {
            for (int side = 0; side < sides; side++) { tracks.Add(Track(disk.Track(cylinder, side))); }
        }

        int length = Math.Max(StandardTrackLength, tracks.Max(track => track.Bytes.Length));
        byte[] image = new byte[HeaderSize + (length * tracks.Count)];
        image[0] = disk.IsWriteProtected ? (byte)0xFF : (byte)0;
        image[1] = (byte)cylinders;
        image[2] = (byte)length;
        image[3] = (byte)(length >> 8);
        image[4] = sides == 1 ? (byte)0x10 : (byte)0;
        for (int index = 0; index < tracks.Count; index++)
        {
            (byte[] bytes, byte gap) = tracks[index];
            Span<byte> track = image.AsSpan(HeaderSize + (index * length), length);
            bytes.CopyTo(track);

            // The rest of the track is gap, as the drive leaves it after the last sector.
            track[bytes.Length..].Fill(gap);
        }

        return image;
    }

    /// <summary>
    ///  Gets whether a track's sectors fit in a DMK track: at most 64, in at most 16 KB with no gaps.
    /// </summary>
    /// <param name="sectors">The sectors in rotational order.</param>
    /// <returns>True when they fit.</returns>
    internal static bool Fits(IReadOnlyList<FloppySector> sectors) =>
        sectors.Count <= TableEntries && Length(sectors, gaps: false) <= MaximumTrackLength;

    // A track's bytes, its table first, with IBM gaps when they fit and none otherwise, and the gap byte after them.
    private static (byte[] Bytes, byte Gap) Track(IReadOnlyList<FloppySector> sectors, bool singleOnly = false)
    {
        int single = singleOnly ? 1 : 2;
        bool gaps = Length(sectors, gaps: true, single) <= MaximumTrackLength;
        List<byte> track = [.. new byte[TableSize]];
        bool firstDouble = sectors.Count == 0 || sectors[0].DoubleDensity;
        if (gaps)
        {
            // Gap 4a, the index mark and gap 1.
            int step = firstDouble ? 1 : single;
            byte gap = Gap(firstDouble);
            Emit(track, gap, 40, step);
            Emit(track, 0x00, firstDouble ? 12 : 6, step);
            if (firstDouble) { Emit(track, 0xC2, 3, step); }
            Emit(track, 0xFC, 1, step);
            Emit(track, gap, firstDouble ? 32 : 26, step);
        }

        byte[] table = new byte[TableSize];
        for (int index = 0; index < sectors.Count; index++)
        {
            FloppySector sector = sectors[index];
            bool dd = sector.DoubleDensity;
            int step = dd ? 1 : single;
            if (gaps) { Emit(track, 0x00, dd ? 12 : 6, step); }
            if (dd) { Emit(track, 0xA1, 3, step); }
            int pointer = track.Count | (dd ? 0x8000 : 0);
            table[index * 2] = (byte)pointer;
            table[(index * 2) + 1] = (byte)(pointer >> 8);
            ushort idCrc = IdCrc(sector);
            Emit(track, [IdMark, sector.Track, sector.Side, sector.Sector, sector.SizeCode, (byte)(idCrc >> 8), (byte)idCrc], step);
            if (gaps)
            {
                Emit(track, Gap(dd), dd ? 22 : 11, step);
                Emit(track, 0x00, dd ? 12 : 6, step);
            }

            if (dd) { Emit(track, 0xA1, 3, step); }
            Emit(track, [sector.DataAddressMark], step);
            Emit(track, sector.Data, step);

            // A sector that reads with a CRC error keeps a CRC that does not match.
            ushort crc = DataCrc(sector.DataAddressMark, sector.Data, dd);
            if (sector.CrcError) { crc = (ushort)~crc; }
            Emit(track, [(byte)(crc >> 8), (byte)crc], step);
            if (gaps) { Emit(track, Gap(dd), dd ? 24 : 12, step); }
        }

        byte[] bytes = [.. track];
        table.CopyTo(bytes, 0);
        return (bytes, Gap(sectors.Count == 0 || sectors[^1].DoubleDensity));
    }

    // A track's length: its table, and each field, a single-density byte twice unless single is 1.
    private static int Length(IReadOnlyList<FloppySector> sectors, bool gaps, int single = 2)
    {
        int length = TableSize;
        if (gaps)
        {
            length += sectors.Count == 0 || sectors[0].DoubleDensity ? 40 + 12 + 4 + 32 : (40 + 6 + 1 + 26) * single;
        }

        foreach (FloppySector sector in sectors)
        {
            bool dd = sector.DoubleDensity;

            // The ID field and its CRC, the mark, the data and its CRC, and the A1 syncs of double density.
            int bytes = 7 + 1 + sector.Data.Length + 2 + (dd ? 6 : 0);
            if (gaps) { bytes += dd ? 12 + 22 + 12 + 24 : 6 + 11 + 6 + 12; }
            length += bytes * (dd ? 1 : single);
        }

        return length;
    }

    private static void Emit(List<byte> track, byte value, int count, int step)
    {
        for (int index = 0; index < count * step; index++) { track.Add(value); }
    }

    private static void Emit(List<byte> track, ReadOnlySpan<byte> bytes, int step)
    {
        foreach (byte value in bytes) { Emit(track, value, 1, step); }
    }

    private static byte Gap(bool doubleDensity) => doubleDensity ? (byte)0x4E : (byte)0xFF;

    private static ushort IdCrc(FloppySector sector)
    {
        ushort crc = sector.DoubleDensity ? DoubleDensitySyncCrc : (ushort)0xFFFF;
        crc = CrcByte(crc, IdMark);
        crc = CrcByte(crc, sector.Track);
        crc = CrcByte(crc, sector.Side);
        crc = CrcByte(crc, sector.Sector);
        return CrcByte(crc, sector.SizeCode);
    }

    private static void ReadTrack(
        FloppyDisk disk,
        int cylinder,
        int side,
        ReadOnlySpan<byte> track,
        bool singleOnly,
        bool exactSizes)
    {
        foreach (DmkField field in Locate(track, singleOnly, exactSizes, number => disk.AddWithoutData(cylinder, side, number)))
        {
            disk.Add(cylinder, side, field.Sector);
        }
    }

    // The sectors a track's table finds, each with where its data mark is and how far apart its bytes are;
    // and is told of each ID that has no data.
    private static List<DmkField> Locate(ReadOnlySpan<byte> track, bool singleOnly, bool exactSizes, Action<byte>? withoutData = null)
    {
        List<DmkField> fields = [];
        for (int entry = 0; entry < TableEntries; entry++)
        {
            int pointer = track[entry * 2] | (track[(entry * 2) + 1] << 8);
            if (pointer == 0) { break; }
            bool doubleDensity = (pointer & 0x8000) != 0;
            int offset = pointer & 0x3FFF;

            // A single-density byte is doubled, except in a single-density-only image.
            int step = doubleDensity || singleOnly ? 1 : 2;
            if (offset + (7 * step) > track.Length || track[offset] != IdMark) { continue; }
            byte trackNumber = track[offset + step];
            byte sideNumber = track[offset + (2 * step)];
            byte sectorNumber = track[offset + (3 * step)];
            byte sizeCode = track[offset + (4 * step)];

            // The data mark follows within the gap after the ID field and its CRC.
            int data = offset + (7 * step);
            int limit = Math.Min(track.Length, data + (60 * step));
            while (data < limit && track[data] is not (>= 0xF8 and <= 0xFB)) { data += step; }
            if (data >= limit)
            {
                withoutData?.Invoke(sectorNumber);
                continue;
            }

            byte mark = track[data];

            // A snapshot, which this writer made, has exact size codes, 0 to 7 for 128 to 16384 bytes. A file is read
            // as a WD controller reads it, by the code's low two bits: only the TRS-80, CoCo and Kaypro load DMK files.
            int size = 128 << (sizeCode & (exactSizes ? 7 : 3));

            if (ReadData(track, data, size, step, mark, doubleDensity) is not (byte[] bytes, bool crcError))
            {
                withoutData?.Invoke(sectorNumber);
                continue;
            }

            FloppySector sector = new(trackNumber, sideNumber, sectorNumber, bytes, doubleDensity, mark)
            {
                CrcError = crcError
            };

            fields.Add(new(sector, offset, data, step));
        }

        return fields;
    }

    // A data field's bytes after its mark, and whether its CRC, which follows high byte first, is wrong; a track cut
    // short before the CRC is taken as good. Null when the bytes are not all on the track.
    private static (byte[] Bytes, bool CrcError)? ReadData(
        ReadOnlySpan<byte> track,
        int data,
        int size,
        int step,
        byte mark,
        bool doubleDensity)
    {
        if (data + ((size + 1) * step) > track.Length) { return null; }
        byte[] bytes = new byte[size];
        for (int index = 0; index < size; index++) { bytes[index] = track[data + ((index + 1) * step)]; }
        int crcAt = data + ((size + 1) * step);
        bool crcError = crcAt + step < track.Length
            && ((track[crcAt] << 8) | track[crcAt + step]) != DataCrc(mark, bytes, doubleDensity);

        return (bytes, crcError);
    }

    // CRC-CCITT of a data field: double density includes the three A1 sync bytes before the mark.
    private static ushort DataCrc(byte mark, ReadOnlySpan<byte> data, bool doubleDensity)
    {
        ushort crc = doubleDensity ? DoubleDensitySyncCrc : (ushort)0xFFFF;
        crc = CrcByte(crc, mark);
        return Crc(crc, data);
    }

    private static ushort CrcByte(ushort crc, byte value) =>
        (ushort)((crc << 8) ^ s_crcTable[(crc >> 8) ^ value]);

    /// <summary>
    ///  Computes the MSB-first CRC-16 (polynomial <c>$1021</c>) from an initial register value.
    /// </summary>
    /// <param name="crc">The initial CRC register value.</param>
    /// <param name="bytes">The bytes to fold into the CRC.</param>
    /// <returns>The updated 16-bit CRC.</returns>
    internal static ushort Crc(ushort crc, ReadOnlySpan<byte> bytes)
    {
        ushort[] table = s_crcTable;
        for (int index = 0; index < bytes.Length; index++)
        {
            crc = (ushort)((crc << 8) ^ table[(crc >> 8) ^ bytes[index]]);
        }

        return crc;
    }

    private static ushort[] CreateCrcTable()
    {
        ushort[] table = new ushort[256];
        for (int entry = 0; entry < table.Length; entry++)
        {
            ushort crc = (ushort)(entry << 8);
            for (int bit = 0; bit < 8; bit++)
            {
                crc = (crc & 0x8000) != 0 ? (ushort)((crc << 1) ^ 0x1021) : (ushort)(crc << 1);
            }

            table[entry] = crc;
        }

        return table;
    }

}
