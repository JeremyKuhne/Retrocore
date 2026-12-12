// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
///   sector. Its sectors are interleaved 2:1, as MAME's are.
///  </para>
/// </remarks>
public static class SonyGcrTrack
{
    // A sector: 20 self-sync bytes, then its fields.
    private const int SectorSyncBytes = 20;
    private const int SectorBits = (SectorSyncBytes * 10) + 5_824;

    // Four self-sync bytes and a byte of 1s.
    private const ulong SyncPattern = 0xFF3FCF_F3FCFF;

    /// <summary>
    ///  Lays out one side of a track.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="track">The track, 0-79.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="bits">The bits in a revolution, enough for the track's sectors.</param>
    /// <returns>The track's bits, most significant bit of each byte first.</returns>
    public static byte[] Build(DiskCopyImage disk, int track, int side, int bits)
    {
        ArgumentNullException.ThrowIfNull(disk);
        ArgumentOutOfRangeException.ThrowIfNegative(side);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(side, disk.Sides);
        int sectors = DiskCopyImage.SectorsOnTrack(track);
        ArgumentOutOfRangeException.ThrowIfLessThan(bits, SectorBits * sectors);
        byte[] data = new byte[(bits + 7) / 8];
        DiskBitWriter writer = new(data);

        int gap = bits - (SectorBits * sectors);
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
        for (int sector = 0, slot = 0; sector < sectors; sector++)
        {
            order[slot] = sector;
            slot = (slot + 2) % sectors;
            if (slot == 0)
            {
                slot = 1;
            }
        }

        for (int slot = 0; slot < sectors; slot++)
        {
            WriteSector(ref writer, disk, track, side, order[slot]);
        }

        Debug.Assert(writer.Position == bits, "A track's sectors and gap fill a revolution.");
        return data;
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

        Span<byte> bytes = stackalloc byte[DiskCopyImage.TagSize + DiskCopyImage.SectorSize + 1];
        disk.SectorTags(track, side, sector).CopyTo(bytes);
        disk.SectorData(track, side, sector).CopyTo(bytes[DiskCopyImage.TagSize..]);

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
            uint nibbles = Encode(va, vb, vc);
            if (i != 174)
            {
                Write(ref writer, 32, nibbles);
            }
            else
            {
                Write(ref writer, 24, nibbles >> 8);
            }
        }

        Write(ref writer, 32, Encode(ca, cb, cc));
        Write(ref writer, 32, 0xDEAAFFFF);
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
