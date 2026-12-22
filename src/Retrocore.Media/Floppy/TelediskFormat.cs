// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Teledisk (TD0), Sydex's format, in which some disks are kept that are not in IMD, such as TRSDOS-II 4.2 for the
///  Model 16: a 12-byte header, an optional comment, then each track as its sector count, cylinder and head, and each
///  sector as its ID, flags and data. It is read, not written; a disk read from one saves in another format, such as
///  IMD.
/// </summary>
/// <remarks>
///  <para>
///   The header starts <c>TD</c>, or <c>td</c> when everything after it is packed with Teledisk 2's "advanced
///   compression" (<see cref="TelediskLzhuf"/>); byte 4 is the version, 21 for 2.1; byte 5 the data rate (0 for 250
///   kbps, 1 for 300 and 2 for 500), with bit 7 for a disk all in single density; byte 7 bit 7 says a comment follows;
///   and bytes 10-11 are a CRC of the 10 before them. The comment is a CRC, its length, its date and time, and lines
///   of text each ended by a zero byte. A track's head byte has bit 7 for a track in single density, and a sector
///   count of <c>$FF</c> ends the image.
///  </para>
///  <para>
///   A sector's flags say it was duplicated on its track (<c>$01</c>), read with a CRC error (<c>$02</c>) or with a
///   deleted data mark (<c>$04</c>), skipped as unused by its DOS (<c>$10</c>), or found with no data field
///   (<c>$20</c>). A sector with neither of the last two has a data block: its length, then raw data (encoding 0), a
///   count of a 2-byte pattern (1), or runs (2), each a literal (0, a length, the bytes) or a fragment of 2 to the
///   power of its first byte bytes, repeated by its second.
///  </para>
///  <para>
///   Every CRC is Teledisk's CRC-16 (polynomial <c>$A097</c>, starting at 0); a track header keeps the low byte of
///   the CRC of its 3 bytes and a sector header the low byte of its data's. The CRCs are checked, so a damaged image
///   or one decompressed wrong is refused rather than read as a disk; MAME does not check them. Encodings must fill
///   their sector exactly, where MAME fills a short pattern with zeros and cuts long runs short.
///  </para>
/// </remarks>
public static class TelediskFormat
{
    private const int HeaderLength = 12;
    private const int CommentHeaderLength = 10;
    private const byte EndOfImage = 0xFF;

    private const byte Duplicated = 0x01;
    private const byte CrcError = 0x02;
    private const byte DeletedData = 0x04;
    private const byte Skipped = 0x10;
    private const byte NoData = 0x20;

    // Teledisk 1.x packed with another scheme, which this does not read.
    private const byte FirstLzhufVersion = 20;

    private static readonly ushort[] s_crcTable = CreateCrcTable();

    /// <summary>
    ///  Gets whether an image looks like Teledisk: it starts with <c>TD</c> or <c>td</c> and its header's CRC holds.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it is Teledisk.</returns>
    public static bool IsTeledisk(ReadOnlySpan<byte> image) =>
        image.Length >= HeaderLength
            && (image.StartsWith("TD"u8) || image.StartsWith("td"u8))
            && Crc(image[..10]) == (image[10] | (image[11] << 8));

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A sector skipped as unused or with no data field is left off its track, as IMD's sectors with no data are, and
    ///   as MAME, which writes its ID with no data, reads it: the controller finds no such sector. A sector Teledisk
    ///   flags as duplicated is kept each time it was recorded. Teledisk can list a track over more than one turn, as
    ///   it did cylinder 72 side 1 of TRSDOS-II 4.2's image: an unflagged sector the same as one before it on its
    ///   track, by ID, density, mark, CRC status and data, is that sector read again and is kept once, while one that
    ///   read differently is kept too, and a track that then holds more than a track can is refused.
    ///  </para>
    /// </remarks>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not Teledisk, is truncated or damaged, or is packed by Teledisk 1.
    /// </exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        byte[] body = Body(image, out bool allSingleDensity);
        int offset = CommentEnd(image, body);
        FloppyDisk disk = new();
        while (true)
        {
            Need(body, offset, 1);
            int count = body[offset];
            if (count == EndOfImage) { break; }
            Need(body, offset, 4);
            byte cylinder = body[offset + 1];
            byte head = body[offset + 2];
            if ((byte)Crc(body.AsSpan(offset, 3)) != body[offset + 3])
            {
                throw new InvalidDataException($"The Teledisk image's header for cylinder {cylinder} head {head & 1} fails its CRC.");
            }

            if (cylinder >= FloppyDisk.MaximumCylinders)
            {
                throw new InvalidDataException($"A disk has cylinders 0-{FloppyDisk.MaximumCylinders - 1}, not cylinder {cylinder}.");
            }

            offset += 4;
            bool doubleDensity = !allSingleDensity && (head & 0x80) == 0;
            for (int index = 0; index < count; index++)
            {
                Need(body, offset, 6);
                ReadOnlySpan<byte> id = body.AsSpan(offset, 6);
                offset += 6;
                byte flags = id[4];
                if ((flags & (Skipped | NoData)) != 0)
                {
                    disk.AddWithoutData(cylinder, head & 1, id[2]);
                    continue;
                }

                if (id[3] > 7)
                {
                    throw new InvalidDataException($"A Teledisk sector's size code is {id[3]}; sectors hold at most 16384 bytes.");
                }

                byte[] data = Sector(body, ref offset, 128 << id[3]);
                if ((byte)Crc(data) != id[5])
                {
                    throw new InvalidDataException(
                        $"Sector {id[2]} on cylinder {cylinder} head {head & 1} of the Teledisk image fails its CRC.");
                }

                FloppySector sector = new(id[0], id[1], id[2], data, doubleDensity, (flags & DeletedData) != 0 ? (byte)0xF8 : (byte)0xFB)
                {
                    CrcError = (flags & CrcError) != 0
                };

                // Teledisk can list a track over more than one turn of the disk, reading its sectors again; a sector it
                // found twice on the track it flags.
                if ((flags & Duplicated) == 0 && disk.Track(cylinder, head & 1).Any(earlier => SameRead(earlier, sector)))
                {
                    continue;
                }

                disk.Add(cylinder, head & 1, sector);
            }
        }

        return disk;
    }

    /// <summary>
    ///  Gets whether an image has a comment, whatever its date.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it has one.</returns>
    /// <exception cref="InvalidDataException">The image is not Teledisk, or its comment fails its CRC.</exception>
    internal static bool HasComment(ReadOnlySpan<byte> image) => CommentEnd(image, Body(image, out _)) != 0;

    /// <summary>
    ///  Reads an image's comment.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The comment, or null for an image with none.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is not Teledisk, is truncated or damaged, or is packed by Teledisk 1.
    /// </exception>
    public static TelediskComment? ReadComment(ReadOnlySpan<byte> image)
    {
        byte[] body = Body(image, out _);
        int end = CommentEnd(image, body);
        if (end == 0) { return null; }
        ReadOnlySpan<byte> header = body.AsSpan(0, CommentHeaderLength);
        DateTime created;
        try
        {
            created = new(1900 + header[4], header[5] + 1, header[6], header[7], header[8], header[9]);
        }
        catch (ArgumentOutOfRangeException)
        {
            throw new InvalidDataException("The Teledisk image's comment has no valid date.");
        }

        // Lines each end with a zero byte.
        string text = System.Text.Encoding.Latin1.GetString(body.AsSpan(CommentHeaderLength, end - CommentHeaderLength));
        return new(created, string.Join('\n', text.TrimEnd('\0').Split('\0')));
    }

    // Whether two sectors are the same one read twice: the same ID, density, mark, CRC status and data.
    private static bool SameRead(FloppySector earlier, FloppySector sector) =>
        earlier.Track == sector.Track
            && earlier.Side == sector.Side
            && earlier.Sector == sector.Sector
            && earlier.DoubleDensity == sector.DoubleDensity
            && earlier.DataAddressMark == sector.DataAddressMark
            && earlier.CrcError == sector.CrcError
            && earlier.Data.SequenceEqual(sector.Data);

    /// <summary>
    ///  Teledisk's CRC-16: polynomial <c>$A097</c>, from 0, most significant bit first.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The CRC.</returns>
    internal static ushort Crc(ReadOnlySpan<byte> bytes)
    {
        ushort crc = 0;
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
                crc = (crc & 0x8000) != 0 ? (ushort)((crc << 1) ^ 0xA097) : (ushort)(crc << 1);
            }

            table[entry] = crc;
        }

        return table;
    }

    // Everything after the header, expanded when it is packed.
    private static byte[] Body(ReadOnlySpan<byte> image, out bool allSingleDensity)
    {
        if (!IsTeledisk(image))
        {
            throw new InvalidDataException("A Teledisk image starts with \"TD\" or \"td\" and a header whose CRC holds.");
        }

        allSingleDensity = (image[5] & 0x80) != 0;
        if (image[0] == 'T') { return image[HeaderLength..].ToArray(); }
        if (image[4] < FirstLzhufVersion)
        {
            throw new InvalidDataException(
                $"The Teledisk image is version {image[4] / 10}.{image[4] % 10}'s advanced compression, which is not supported; only Teledisk 2's is.");
        }

        return TelediskLzhuf.Expand(image[HeaderLength..]);
    }

    // The offset in the body of the first track: after the comment when there is one, checked by its CRC.
    private static int CommentEnd(ReadOnlySpan<byte> image, byte[] body)
    {
        if ((image[7] & 0x80) == 0) { return 0; }
        Need(body, 0, CommentHeaderLength);
        int end = CommentHeaderLength + (body[2] | (body[3] << 8));
        Need(body, 0, end);
        if (Crc(body.AsSpan(2, end - 2)) != (body[0] | (body[1] << 8)))
        {
            throw new InvalidDataException("The Teledisk image's comment fails its CRC.");
        }

        return end;
    }

    // A sector's data block, decoded to its size.
    private static byte[] Sector(byte[] body, ref int offset, int size)
    {
        Need(body, offset, 3);
        int length = body[offset] | (body[offset + 1] << 8);
        if (length == 0) { throw new InvalidDataException("A Teledisk sector's data block is empty."); }
        byte encoding = body[offset + 2];
        offset += 3;
        Need(body, offset, length - 1);
        ReadOnlySpan<byte> block = body.AsSpan(offset, length - 1);
        offset += length - 1;
        byte[] data = new byte[size];
        switch (encoding)
        {
            case 0:
                if (block.Length != size) { throw Damaged(); }
                block.CopyTo(data);
                break;
            case 1:
                // A count, then the pattern it repeats.
                if (block.Length != 4 || (block[0] | (block[1] << 8)) * 2 != size) { throw Damaged(); }
                for (int at = 0; at < size; at += 2)
                {
                    data[at] = block[2];
                    data[at + 1] = block[3];
                }

                break;
            case 2:
                int filled = 0;
                int read = 0;
                while (filled < size)
                {
                    if (read + 2 > block.Length) { throw Damaged(); }
                    int kind = block[read];
                    int count = block[read + 1];
                    read += 2;

                    // A literal's length, or a fragment's repeats.
                    int fragment = kind == 0 ? count : 1 << kind;
                    int repeats = kind == 0 ? 1 : count;
                    if (kind > 14 || read + fragment > block.Length || filled + (fragment * repeats) > size)
                    {
                        throw Damaged();
                    }

                    for (int repeat = 0; repeat < repeats; repeat++)
                    {
                        block.Slice(read, fragment).CopyTo(data.AsSpan(filled));
                        filled += fragment;
                    }

                    read += fragment;
                }

                if (read != block.Length) { throw Damaged(); }
                break;
            default:
                throw new InvalidDataException($"Teledisk sector encoding {encoding} is not defined.");
        }

        return data;

        static InvalidDataException Damaged() =>
            new("A Teledisk sector's data block does not fill its sector exactly.");
    }

    private static void Need(byte[] body, int offset, int length)
    {
        if (offset + length > body.Length) { throw new InvalidDataException("The Teledisk image is truncated."); }
    }
}