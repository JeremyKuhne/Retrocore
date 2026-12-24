// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Commodore;

/// <summary>
///  Reads and writes G64 images, VICE's GCR format: <c>GCR-1541</c>, a version byte, the half-track count, the
///  largest track's size, then for each half-track the offset of its data and its speed zone, and each track as a
///  length and its bytes, first cell in bit 7.
/// </summary>
/// <remarks>
///  <para>
///   A double-sided disk is a G71 image, the same format signed <c>GCR-1571</c>, its first 84 half-tracks the first
///   side and the next 84 the second (the VICE manual, 17.3.2).
///  </para>
///  <para>
///   A G64 image holds every cell, so a disk written back is the disk read. A speed entry over 3 points to a table of
///   zones by byte; a track whose bytes all have one zone reads at that zone, and one that mixes zones is refused,
///   since a disk keeps one zone a track and the rest of its timing would be lost.
///  </para>
/// </remarks>
public static class G64Format
{
    private const int HeaderSize = 12;
    private static ReadOnlySpan<byte> Signature => "GCR-1541"u8;
    private static ReadOnlySpan<byte> DoubleSidedSignature => "GCR-1571"u8;

    /// <summary>
    ///  Gets whether bytes start as a G64 image does.
    /// </summary>
    /// <param name="image">The bytes.</param>
    /// <returns>Whether they have the signature.</returns>
    public static bool IsG64(ReadOnlySpan<byte> image) => image.StartsWith(Signature);

    /// <summary>
    ///  Gets whether bytes start as a G71 image, a double-sided G64, does.
    /// </summary>
    /// <param name="image">The bytes.</param>
    /// <returns>Whether they have the signature.</returns>
    public static bool IsG71(ReadOnlySpan<byte> image) => image.StartsWith(DoubleSidedSignature);

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not a G64 or G71 image, is cut short, or has a track that mixes speed zones.
    /// </exception>
    public static CommodoreDisk Read(ReadOnlySpan<byte> image)
    {
        bool doubleSided = IsG71(image);
        if (image.Length < HeaderSize || !(doubleSided || IsG64(image)))
        {
            throw new InvalidDataException("The file is not a G64 or G71 image: it does not start GCR-1541 or GCR-1571.");
        }

        int count = image[9];
        int most = doubleSided ? CommodoreDisk.Positions * 2 : CommodoreDisk.Positions;
        if (count > most)
        {
            throw new InvalidDataException(
                $"The {(doubleSided ? "G71" : "G64")} image has {count} half-tracks; a {(doubleSided ? "double-sided " : "")}35-track disk holds at most {most}.");
        }

        if (image.Length < HeaderSize + (count * 8))
        {
            throw new InvalidDataException("The G64 image's track tables are cut short.");
        }

        CommodoreDisk disk = new();
        CommodoreDisk? back = doubleSided ? disk.AttachBack() : null;
        for (int position = 0; position < count; position++)
        {
            uint offset = BinaryPrimitives.ReadUInt32LittleEndian(image[(HeaderSize + (position * 4))..]);
            uint speed = BinaryPrimitives.ReadUInt32LittleEndian(image[(HeaderSize + (image[9] * 4) + (position * 4))..]);
            // Only a zero offset is an absent track; one past the file's end is a file cut short.
            if (offset == 0) { continue; }
            if ((long)offset + 2 > image.Length)
            {
                throw new InvalidDataException($"The G64 image's half-track {position} starts past its end.");
            }

            int length = BinaryPrimitives.ReadUInt16LittleEndian(image[(int)offset..]);
            if (offset + 2 + length > image.Length)
            {
                throw new InvalidDataException($"The G64 image's half-track {position} runs past its end.");
            }

            int zone = speed <= 3 ? (int)speed : SpeedOf(image, speed, length, position);
            CommodoreDisk side = position < CommodoreDisk.Positions || back is null ? disk : back;
            side.SetTrack(position % CommodoreDisk.Positions, image.Slice((int)offset + 2, length), length * 8, zone);
        }

        // Setting the tracks is reading the image, not a change to the disk.
        disk.MarkSaved();
        return disk;
    }

    /// <summary>
    ///  Writes a disk as a version 0 image: a G64 of 84 half-tracks, or for a disk with something written on its
    ///  second side a G71 of 168, so a second side only looked at leaves the image as it was.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image.</returns>
    public static byte[] Write(CommodoreDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        return Write(disk, both: disk.Back is { HasWriting: true });
    }

    /// <summary>
    ///  Writes a disk as a version 0 image of one side or both.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="both">
    ///  Whether to write a G71 of both sides, a second side the disk does not have holding nothing, rather than a G64
    ///  of the first.
    /// </param>
    /// <returns>The image.</returns>
    internal static byte[] Write(CommodoreDisk disk, bool both)
    {
        CommodoreDisk? back = both ? disk.Back ?? new CommodoreDisk() : null;
        int positions = back is null ? CommodoreDisk.Positions : CommodoreDisk.Positions * 2;
        int largest = 7928;
        for (int position = 0; position < positions; position++)
        {
            (CommodoreDisk side, int at) = Place(disk, back, position);
            largest = Math.Max(largest, (side.BitCount(at) + 7) / 8);
        }

        List<byte> tracks = [];
        byte[] header = new byte[HeaderSize + (positions * 8)];
        (back is null ? Signature : DoubleSidedSignature).CopyTo(header);
        header[8] = 0;
        header[9] = (byte)positions;
        BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(10), (ushort)largest);
        for (int position = 0; position < positions; position++)
        {
            (CommodoreDisk side, int at) = Place(disk, back, position);
            int bits = side.BitCount(at);
            if (bits == 0) { continue; }
            int offset = header.Length + tracks.Count;
            BinaryPrimitives.WriteUInt32LittleEndian(header.AsSpan(HeaderSize + (position * 4)), (uint)offset);
            BinaryPrimitives.WriteUInt32LittleEndian(header.AsSpan(HeaderSize + (positions * 4) + (position * 4)), (uint)side.Zone(at));

            // A track's bytes, and its slot padded to the largest track's, as VICE writes them.
            int length = (bits + 7) / 8;
            tracks.Add((byte)length);
            tracks.Add((byte)(length >> 8));
            tracks.AddRange(side.Track(at)[..length]);
            for (int pad = length; pad < largest; pad++) { tracks.Add(0); }
        }

        return [.. header, .. tracks];
    }

    /// <summary>
    ///  Changes sectors of a G64 or G71 image where they are on its tracks, as the drive writes them, and nothing else.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="before">The disk's sectors in order, as <see cref="GcrSectors"/> reads them.</param>
    /// <param name="after">The sectors as they are to be.</param>
    /// <param name="layout">How the sectors are numbered.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="InvalidDataException">
    ///  A sector that is to change is not on its track, or what is written there does not read, or takes another's place.
    /// </exception>
    internal static byte[] WithSectors(ReadOnlySpan<byte> image, ReadOnlySpan<byte> before, ReadOnlySpan<byte> after, CommodoreLayout layout)
    {
        byte[] changed = image.ToArray();
        byte[] read = new byte[21 * GcrLayout.SectorSize];
        for (int named = 1; named <= layout.Tracks; named++)
        {
            int sectors = layout.SectorsOn(named);
            int first = layout.IndexOf(named, 0);
            Range all = (first * GcrLayout.SectorSize)..((first + sectors) * GcrLayout.SectorSize);
            ReadOnlySpan<byte> old = before[all];
            ReadOnlySpan<byte> next = after[all];
            if (old.SequenceEqual(next)) { continue; }

            // Tracks are two half-tracks apart, a side's after the other's. One that the image does not have has no cells.
            (int side, int onSide) = Math.DivRem(named - 1, GcrLayout.Tracks);
            int track = onSide + 1;
            int position = (side * CommodoreDisk.Positions) + (onSide * 2);
            int offset = position < image[9] ? BinaryPrimitives.ReadInt32LittleEndian(image[(HeaderSize + (position * 4))..]) : 0;
            Span<byte> bits = offset == 0
                ? []
                : changed.AsSpan(offset + 2, BinaryPrimitives.ReadUInt16LittleEndian(image[offset..]));

            bool[] found = GcrLayout.ReadTrack(bits, bits.Length * 8, track, read, layout.Dos, side);
            for (int sector = 0; sector < sectors; sector++)
            {
                Range bytes = (sector * GcrLayout.SectorSize)..((sector + 1) * GcrLayout.SectorSize);
                if (old[bytes].SequenceEqual(next[bytes])) { continue; }
                found[sector] = true;
                if (bits.IsEmpty || !GcrLayout.WriteSector(bits, bits.Length * 8, named, sector, next[bytes], layout.Dos))
                {
                    throw NotThere(named, sector);
                }
            }

            // A sector that was cut short, or that a protection wrote over another, takes its neighbour's place too.
            bool[] still = GcrLayout.ReadTrack(bits, bits.Length * 8, track, read, layout.Dos, side);
            for (int sector = 0; sector < sectors; sector++)
            {
                Range bytes = (sector * GcrLayout.SectorSize)..((sector + 1) * GcrLayout.SectorSize);
                if (still[sector] != found[sector] || (still[sector] && !read.AsSpan(bytes).SequenceEqual(next[bytes])))
                {
                    throw NotThere(named, sector);
                }
            }
        }

        return changed;

        static InvalidDataException NotThere(int track, int sector) =>
            new($"Track {track}, sector {sector} does not read on the disk, or would not once the track is changed, so it is not changed.");
    }

    // The side and position on it of an image's half-track: the first 84 the disk's, the rest its second side's.
    private static (CommodoreDisk Side, int Position) Place(CommodoreDisk disk, CommodoreDisk? back, int position) =>
        position < CommodoreDisk.Positions || back is null ? (disk, position) : (back, position - CommodoreDisk.Positions);

    // The zone of a track's bytes, from a speed table of a zone for each byte, four to a byte; all must share one.
    private static int SpeedOf(ReadOnlySpan<byte> image, uint offset, int length, int position)
    {
        // Checked as a long, so a table offset past the file, however large, is a file cut short.
        if (offset + (long)((length + 3) / 4) > image.Length)
        {
            throw new InvalidDataException($"The G64 image's speed table for half-track {position} runs past its end.");
        }

        int table = (int)offset;
        int zone = -1;
        for (int index = 0; index < length; index++)
        {
            int at = (image[table + (index / 4)] >> (6 - (2 * (index % 4)))) & 3;
            if (zone >= 0 && at != zone)
            {
                throw new InvalidDataException(
                    $"The G64 image's half-track {position} mixes speed zones {zone} and {at}, which Retrocore cannot keep; "
                        + "a disk holds one zone a track.");
            }

            zone = at;
        }

        return Math.Max(zone, 0);
    }
}
