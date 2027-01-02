// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using System.Buffers.Binary;
using System.Numerics;

namespace Retrocore.Media;

/// <summary>
///  Lays out a track of an Apple 3.5-inch GCR disk, a 400K or 800K Sony disk as the Lisa and the Macintosh write
///  it, as the bits a drive reads: a 1 is a flux transition, a 0 none, one each 2-microsecond bit cell.
/// </summary>
/// <remarks>
///  <para>
///   The fields are MAME's (<c>build_mac_track_gcr</c> in <c>src/lib/formats/flopimg.cpp</c>, BSD-3-Clause), and the
///   Lisa hardware manual (6.3.3-6.3.4) gives the same fields: self-sync bytes (eight 1s and two 0s); an address field
///   <c>D5 AA 96</c>, the track's low 6 bits, the sector, the side and the track's 7th bit, the format byte and their
///   exclusive or, <c>DE AA</c>; more self-sync; and a data field <c>D5 AA AD</c>, the sector, the 12 tag and 512 data
///   bytes three at a time as four nibbles each (699 nibbles), a 3-byte checksum as four, <c>DE AA</c>. Each byte of a
///   group is folded into running checksums before it is written, as MAME does.
///  </para>
///  <para>
///   A track is as long as the drive makes a revolution, which the caller gives. Each sector starts with 20 self-sync
///   bytes, where MAME's start with 384 bits of sync (32 self-sync bytes and eight bytes of 1s), so that a sector fits
///   the Lisa's shorter tracks (<c>LisaSonyDrive.BitCount</c>); the rest of the track is self-sync before the first
///   sector, or shared between them all, as a formatted disk has it. Its sectors are interleaved 2:1, as MAME's are.
///  </para>
///  <para>
///   A formatted disk's tracks don't start at one angle, as the disk turns between the writing of one and the next.
///   The Apple IIgs's ROM 01 and 03 leave the first sector of side 1 about 2.6 sectors after that of side 0, and
///   that of the next track in the same speed zone about 5.2 after that. Where the sectors share the spare bits, each
///   of these is made a whole number of sectors, 3 and 5, so a program that reads a disk in order has time to change
///   the side or the track.
///  </para>
/// </remarks>
public static class SonyGcrTrack
{
    // A sector: 20 self-sync bytes, then its fields.
    private const int SectorSyncBytes = 20;
    private const int SectorBits = (SectorSyncBytes * 10) + 5_824;

    /// <summary>
    ///  The nibbles of a data field, after its mark and sector: 699 of the tags and data, and four of the checksum.
    /// </summary>
    internal const int DataNibbles = 703;

    // How many sectors further round a formatted disk's first sector is on side 1 than on side 0, and on the next
    // track than on side 1.
    private const int SideSkew = 3;
    private const int TrackSkew = 5;

    // Four self-sync bytes and a byte of 1s.
    private const ulong SyncPattern = 0xFF3FCF_F3FCFF;

    private static readonly sbyte[] s_decode = CreateDecodeTable();

    /// <summary>
    ///  Gets the 256-entry inverse lookup table for <see cref="SectorDiskConverter.Gcr"/> (<c>-1</c> for invalid
    ///  bytes).
    /// </summary>
    internal static ReadOnlySpan<sbyte> GcrDecode => s_decode;

    /// <summary>
    ///  Gets how fast a drive turns a disk with the head on a track, slower where the track is longer.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <returns>394 revolutions a minute on tracks 0-15, up to 590 on tracks 64-79.</returns>
    public static int SpeedOn(int track) => ZoneSpeeds[12 - DiskCopyImage.SectorsOnTrack(track)];

    private static ReadOnlySpan<int> ZoneSpeeds => [394, 429, 472, 525, 590];

    /// <summary>
    ///  Lays out one side of a track.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="track">The track, 0-79.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="bits">The bits in a revolution, enough for the track's sectors.</param>
    /// <param name="spread">
    ///  Whether to lay the track out as on a formatted disk: the sectors share the spare bits, rather than the first
    ///  having them all, and the first sector's angle changes from track to track.
    /// </param>
    /// <returns>The track's bits, most significant bit of each byte first.</returns>
    public static byte[] Build(DiskCopyImage disk, int track, int side, int bits, bool spread = false)
    {
        ArgumentNullException.ThrowIfNull(disk);
        ArgumentOutOfRangeException.ThrowIfNegative(side);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(side, disk.Sides);
        int sectors = DiskCopyImage.SectorsOnTrack(track);
        ArgumentOutOfRangeException.ThrowIfLessThan(bits, SectorBits * sectors);
        byte[] data = new byte[(bits + 7) / 8];
        DiskBitWriter writer = new(data);

        // Whole patterns of 48 bits, so that every sector's self-sync goes on from them.
        int gap = bits - (SectorBits * sectors);
        int share = spread ? gap / sectors / 48 : 0;
        gap -= share * 48 * sectors;
        int partial = gap % 48;
        if (partial >= 24)
        {
            Write(ref writer, partial - 24, 0xFF3FCF);
            Write(ref writer, 24, 0xF3FCFF);
        }
        else
        {
            Write(ref writer, partial, 0xF3FCFF);
        }

        for (int i = 0; i < gap / 48; i++)
        {
            Write(ref writer, 48, SyncPattern);
        }

        // Physical slot n holds the sector whose 2:1 interleave places it there.
        Span<int> order = stackalloc int[sectors];
        int first = spread ? ((track * (SideSkew + TrackSkew)) + (side * SideSkew)) % sectors : 0;
        for (int sector = 0, slot = 0; sector < sectors; sector++)
        {
            order[(first + slot) % sectors] = sector;
            slot = (slot + 2) % sectors;
            if (slot == 0)
            {
                slot = 1;
            }
        }

        for (int slot = 0; slot < sectors; slot++)
        {
            for (int i = 0; i < share; i++) { Write(ref writer, 48, SyncPattern); }
            WriteSector(ref writer, disk, track, side, order[slot]);
        }

        Debug.Assert(writer.Position == bits, "A track's sectors and gap fill a revolution.");
        return data;
    }

    /// <summary>
    ///  Reads the sectors on a track's bits back into a disk, as a controller reading the track would find them.
    /// </summary>
    /// <param name="bits">The track's bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">The bits in a revolution.</param>
    /// <param name="disk">The disk to write the sectors to.</param>
    /// <param name="track">The track the bits are on, 0-79.</param>
    /// <param name="side">The side the bits are on, 0 or 1.</param>
    /// <returns>
    ///  The sectors read: those whose address field names this track and side and whose fields check out.
    /// </returns>
    /// <remarks>
    ///  <para>
    ///   The bits are read twice around, so that a sector across the track's start is found, into bytes as the
    ///   Lisa's state machine and the Macintosh's IWM read them: a byte starts at a 1 and ends after 8 bits. A
    ///   sector's address field must be followed, within 64 bytes, by its data field, and both checksums must match.
    ///  </para>
    /// </remarks>
    public static int ReadSectors(ReadOnlySpan<byte> bits, int bitCount, DiskCopyImage disk, int track, int side) =>
        BitOperations.PopCount(FindSectors(bits, bitCount, disk, track, side, places: null));

    /// <summary>
    ///  Reads the sectors on a track's bits back into a disk, and gives where each is.
    /// </summary>
    /// <param name="bits">The track's bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">The bits in a revolution.</param>
    /// <param name="disk">The disk to write the sectors to.</param>
    /// <param name="track">The track the bits are on, 0-79.</param>
    /// <param name="side">The side the bits are on, 0 or 1.</param>
    /// <param name="places">Receives every copy the track has of a sector that reads, or null.</param>
    /// <returns>A bit for each sector read.</returns>
    internal static uint FindSectors(
        ReadOnlySpan<byte> bits,
        int bitCount,
        DiskCopyImage disk,
        int track,
        int side,
        List<GcrSectorPlace>? places)
    {
        ArgumentNullException.ThrowIfNull(disk);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(bitCount);
        ArgumentOutOfRangeException.ThrowIfLessThan(bits.Length, (bitCount + 7) / 8, nameof(bits));
        int sectors = DiskCopyImage.SectorsOnTrack(track);
        ArgumentOutOfRangeException.ThrowIfNegative(side);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(side, disk.Sides);

        // Two revolutions, at most a byte each 8 bits.
        byte[] bytes = ArrayPool<byte>.Shared.Rent((2 * bitCount / 8) + 1);
        int[] ends = places is null ? [] : new int[bytes.Length];
        try
        {
            int count = 0;
            int register = 0;
            for (int pass = 0; pass < 2; pass++)
            {
                for (int position = 0; position < bitCount; position++)
                {
                    int bit = (bits[position >> 3] >> (7 - (position & 7))) & 1;
                    if (register == 0 && bit == 0)
                    {
                        continue;
                    }

                    register = (register << 1) | bit;
                    if ((register & 0x80) != 0)
                    {
                        if (places is not null) { ends[count] = (pass * bitCount) + position + 1; }
                        bytes[count++] = (byte)register;
                        register = 0;
                    }
                }
            }

            uint seen = 0;
            Span<byte> sector = stackalloc byte[DiskCopyImage.TagSize + DiskCopyImage.SectorSize];
            ReadOnlySpan<byte> stream = bytes.AsSpan(0, count);
            for (int i = 0; i + 10 <= stream.Length; i++)
            {
                if (stream[i] != 0xD5 || stream[i + 1] != 0xAA || stream[i + 2] != 0x96)
                {
                    continue;
                }

                if (!TryReadAddress(stream.Slice(i + 3, 5), out int addressTrack, out int number, out int addressSide))
                {
                    continue;
                }

                bool wanted = addressTrack == track && addressSide == side && number < sectors;
                bool isSeen = wanted && (seen & (1u << number)) != 0;
                if (!wanted || (isSeen && places is null))
                {
                    continue;
                }

                int data = FindDataField(stream, i + 8, number);
                if (data < 0 || !TryReadData(stream[data..], sector))
                {
                    continue;
                }

                if (places is not null)
                {
                    // The same place comes by on both revolutions.
                    int start = (ends[data] - 8) % bitCount;
                    bool isWhole = ends[data + DataNibbles - 1] - ends[data] == (DataNibbles - 1) * 8;
                    if (!places.Exists(place => place.Start == start))
                    {
                        places.Add(new(number, (byte)Decode(stream[i + 6]), start, isWhole));
                    }
                }

                if (isSeen) { continue; }
                ReadOnlySpan<byte> tags = sector[..DiskCopyImage.TagSize];
                disk.WriteSector(track, side, number, tags, sector[DiskCopyImage.TagSize..]);
                seen |= 1u << number;
            }

            return seen;
        }
        finally
        {
            ArrayPool<byte>.Shared.Return(bytes);
        }
    }

    /// <summary>
    ///  Finds the next address field on a track, whatever it says.
    /// </summary>
    /// <param name="bits">The track's bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">The bits in a revolution.</param>
    /// <param name="position">The bit to look from.</param>
    /// <returns>How many bits on its first mark starts, less than a revolution, or -1 if there is none.</returns>
    internal static int FindAddress(ReadOnlySpan<byte> bits, int bitCount, int position) =>
        FindMarks(bits, bitCount, position, 0xD5AA96, bitCount);

    /// <summary>
    ///  Finds a sector's address field on a track, by the number in it.
    /// </summary>
    /// <param name="bits">The track's bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">The bits in a revolution.</param>
    /// <param name="position">The bit to look from.</param>
    /// <param name="sector">The sector's number.</param>
    /// <returns>How many bits on its first mark starts, less than a revolution, or -1 if there is none.</returns>
    internal static int FindAddress(ReadOnlySpan<byte> bits, int bitCount, int position, int sector)
    {
        int passed = 0;
        while (FindMarks(bits, bitCount, position + passed, 0xD5AA96, bitCount - passed) is >= 0 and int next)
        {
            // The marks, the track's number and the sector's, a byte each.
            int at = position + passed + next;
            int number = 0;
            for (int bit = 32; bit < 40; bit++) { number = (number << 1) | Bit(bits, bitCount, at + bit); }
            if (Decode((byte)number) == sector) { return passed + next; }
            passed += next + 1;
        }

        return -1;
    }

    /// <summary>
    ///  Reads the data field that comes next on a track, if it is whole, with its checksum and the marks at its end.
    /// </summary>
    /// <param name="bits">The track's bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">The bits in a revolution.</param>
    /// <param name="position">The bit to look from.</param>
    /// <param name="limit">How many bits may go by before the field's first mark.</param>
    /// <param name="field">Receives the sector's number, its 12 tag bytes and its 512 data bytes.</param>
    /// <returns>How many bits on the field ends, or -1 if none reads.</returns>
    internal static int ReadData(ReadOnlySpan<byte> bits, int bitCount, int position, int limit, Span<byte> field)
    {
        int marks = FindMarks(bits, bitCount, position, 0xD5AAAD, limit);
        if (marks < 0) { return -1; }
        Span<byte> nibbles = stackalloc byte[1 + DataNibbles + 2];
        int end = marks + 24;
        foreach (ref byte nibble in nibbles)
        {
            // Each byte starts at a 1. The IWM passes over the 0s before it.
            int value = 0;
            for (int passed = 0; (value & 0x80) == 0; passed++)
            {
                if (passed == 16) { return -1; }
                value = (value << 1) | Bit(bits, bitCount, position + end++);
            }

            nibble = (byte)value;
        }

        int number = Decode(nibbles[0]);
        if (number < 0 || nibbles[^2] != 0xDE || nibbles[^1] != 0xAA || !TryReadData(nibbles[1..^2], field[1..]))
        {
            return -1;
        }

        field[0] = (byte)number;
        return end;
    }

    // How many bits on three marks start, or -1 if they don't within a number of bits.
    private static int FindMarks(ReadOnlySpan<byte> bits, int bitCount, int position, int marks, int limit)
    {
        int last = 0;
        for (int i = 0; i < limit + 24; i++)
        {
            last = ((last << 1) | Bit(bits, bitCount, position + i)) & 0xFFFFFF;
            if (last == marks) { return i - 23; }
        }

        return -1;
    }

    private static int Bit(ReadOnlySpan<byte> bits, int bitCount, int position)
    {
        int at = position % bitCount;
        return (bits[at >> 3] >> (7 - (at & 7))) & 1;
    }

    // The data field's first nibble after D5 AA AD and the sector, within 64 bytes of the address field's end.
    private static int FindDataField(ReadOnlySpan<byte> stream, int start, int sector)
    {
        int end = Math.Min(stream.Length - 4, start + 64);
        for (int i = start; i < end; i++)
        {
            if (stream[i] == 0xD5 && stream[i + 1] == 0xAA && stream[i + 2] == 0xAD)
            {
                return Decode(stream[i + 3]) == sector ? i + 4 : -1;
            }
        }

        return -1;
    }

    private static bool TryReadAddress(ReadOnlySpan<byte> field, out int track, out int sector, out int side)
    {
        int low = Decode(field[0]);
        sector = Decode(field[1]);
        int high = Decode(field[2]);
        int format = Decode(field[3]);
        int sum = Decode(field[4]);
        track = low | ((high & 1) << 6);
        side = (high & 0x20) != 0 ? 1 : 0;
        return (low | sector | high | format | sum) >= 0 && ((low ^ sector ^ high ^ format) & 0x3F) == sum;
    }

    // Undoes WriteSector's groups and checks their checksum: 699 nibbles of 524 bytes, then four of the checksum.
    private static bool TryReadData(ReadOnlySpan<byte> stream, Span<byte> sector)
    {
        if (stream.Length < DataNibbles)
        {
            return false;
        }

        int ca = 0, cb = 0, cc = 0;
        for (int i = 0; i < 175; i++)
        {
            ReadOnlySpan<byte> group = stream.Slice(4 * i, i != 174 ? 4 : 3);
            if (!TryDecodeGroup(group, out int va, out int vb, out int vc))
            {
                return false;
            }

            cc = ((cc << 1) | (cc >> 7)) & 0xFF;
            va ^= cc;
            int sumA = ca + va + (cc & 1);
            ca = sumA & 0xFF;
            vb ^= ca;
            int sumB = cb + vb + (sumA >> 8);
            cb = sumB & 0xFF;
            sector[3 * i] = (byte)va;
            sector[(3 * i) + 1] = (byte)vb;
            if (i != 174)
            {
                vc ^= cb;
                cc = (cc + vc + (sumB >> 8)) & 0xFF;
                sector[(3 * i) + 2] = (byte)vc;
            }
        }

        return TryDecodeGroup(stream.Slice(699, 4), out int a, out int b, out int c) && a == ca && b == cb && c == cc;
    }

    // Four nibbles as three bytes (three as two): the first holds their top two bits.
    private static bool TryDecodeGroup(ReadOnlySpan<byte> group, out int a, out int b, out int c)
    {
        int high = Decode(group[0]);
        a = Decode(group[1]) | ((high << 2) & 0xC0);
        b = Decode(group[2]) | ((high << 4) & 0xC0);
        c = group.Length > 3 ? Decode(group[3]) | ((high << 6) & 0xC0) : 0;
        return (high | a | b | c) >= 0;
    }

    // A nibble's 6-bit value, or -1 for a byte that isn't one.
    private static int Decode(byte nibble) => s_decode[nibble];

    private static sbyte[] CreateDecodeTable()
    {
        sbyte[] table = new sbyte[256];
        Array.Fill(table, (sbyte)-1);
        ReadOnlySpan<byte> gcr = SectorDiskConverter.Gcr;
        for (int index = 0; index < gcr.Length; index++)
        {
            table[gcr[index]] = (sbyte)index;
        }

        return table;
    }

    private static void WriteSector(ref DiskBitWriter writer, DiskCopyImage disk, int track, int side, int sector)
    {
        ReadOnlySpan<byte> gcr = SectorDiskConverter.Gcr;
        for (int i = 0; i < SectorSyncBytes; i++)
        {
            Write(ref writer, 10, 0x3FC);
        }

        int high = ((track & 0x40) != 0 ? 1 : 0) | (side != 0 ? 0x20 : 0);
        Write(ref writer, 24, 0xD5AA96);
        Write(ref writer, 8, gcr[track & 0x3F]);
        Write(ref writer, 8, gcr[sector & 0x3F]);
        Write(ref writer, 8, gcr[high]);
        Write(ref writer, 8, gcr[disk.FormatByte & 0x3F]);
        Write(ref writer, 8, gcr[(track ^ sector ^ high ^ disk.FormatByte) & 0x3F]);
        Write(ref writer, 24, 0xDEAAFF);
        Write(ref writer, 48, SyncPattern);
        Write(ref writer, 24, 0xD5AAAD);
        Write(ref writer, 8, gcr[sector & 0x3F]);

        Span<byte> nibbles = stackalloc byte[DataNibbles];
        EncodeData(disk.SectorTags(track, side, sector), disk.SectorData(track, side, sector), nibbles);
        foreach (byte nibble in nibbles) { writer.Byte(nibble); }
        Write(ref writer, 32, 0xDEAAFFFF);
    }

    /// <summary>
    ///  Encodes a sector's tags and data, and their checksum, as the nibbles of its data field.
    /// </summary>
    /// <param name="tags">The 12 tag bytes.</param>
    /// <param name="data">The 512 data bytes.</param>
    /// <param name="nibbles">Receives the <see cref="DataNibbles"/> nibbles.</param>
    internal static void EncodeData(ReadOnlySpan<byte> tags, ReadOnlySpan<byte> data, Span<byte> nibbles)
    {
        Span<byte> bytes = stackalloc byte[DiskCopyImage.TagSize + DiskCopyImage.SectorSize + 1];
        tags.CopyTo(bytes);
        data.CopyTo(bytes[DiskCopyImage.TagSize..]);
        bytes[^1] = 0;

        int ca = 0, cb = 0, cc = 0;
        for (int i = 0; i < 175; i++)
        {
            int va = bytes[3 * i];
            int vb = bytes[(3 * i) + 1];
            int vc = i != 174 ? bytes[(3 * i) + 2] : 0;

            cc = ((cc << 1) | (cc >> 7)) & 0xFF;
            int sumA = ca + va + (cc & 1);
            ca = sumA & 0xFF;
            va ^= cc;
            int sumB = cb + vb + (sumA >> 8);
            cb = sumB & 0xFF;
            vb ^= ca;
            if (i != 174)
            {
                cc = (cc + vc + (sumB >> 8)) & 0xFF;
            }

            vc ^= cb;
            uint group = Encode(va, vb, vc);
            if (i != 174) { BinaryPrimitives.WriteUInt32BigEndian(nibbles[(4 * i)..], group); }
            else
            {
                nibbles[4 * i] = (byte)(group >> 24);
                nibbles[(4 * i) + 1] = (byte)(group >> 16);
                nibbles[(4 * i) + 2] = (byte)(group >> 8);
            }
        }

        BinaryPrimitives.WriteUInt32BigEndian(nibbles[699..], Encode(ca, cb, cc));
    }

    // Three bytes as four nibbles: their top two bits each, then their low six bits each.
    private static uint Encode(int a, int b, int c)
    {
        ReadOnlySpan<byte> gcr = SectorDiskConverter.Gcr;
        return ((uint)gcr[((a >> 2) & 0x30) | ((b >> 4) & 0x0C) | ((c >> 6) & 0x03)] << 24)
            | ((uint)gcr[a & 0x3F] << 16)
            | ((uint)gcr[b & 0x3F] << 8)
            | gcr[c & 0x3F];
    }

    // Writes the low count bits of value, most significant first.
    private static void Write(ref DiskBitWriter writer, int count, ulong value)
    {
        for (int bit = count - 1; bit >= 0; bit--)
        {
            writer.Bit(((value >> bit) & 1) != 0);
        }
    }
}
