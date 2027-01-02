// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Media;

/// <summary>
///  Lays out a 720K or 1440K disk's track as the MFM clock and data bits a drive reads, and finds the sectors on one.
/// </summary>
/// <remarks>
///  <para>
///   The format is IBM's: 80 bytes of $4E, a sync field of 12 zeros, the index mark, three $C2s and $FC, and 50 more
///   $4Es; then for each sector 12 zeros, the address mark, three $A1s and $FE, the track, side, sector from 1 and size
///   code 2, a CRC, 22 $4Es, 12 zeros, the data mark, three $A1s and $FB, 512 bytes, a CRC, and a gap of $4Es; and
///   more of them to the track's end [1, "MFM Track Format"]. The $A1s and $C2s lack a clock bit, which no other byte
///   does. The CRC is CCITT's, of the three marks and all after them.
///  </para>
///  <para>
///   Reference: [1] <em>SWIM Chip User's Reference</em>, revision 1.5 (Apple, January 1988).
///  </para>
/// </remarks>
public static class Mfm35Track
{
    private const int SectorSize = 512;
    private const byte Gap = 0x4E;
    private const byte AddressMark = 0xFE;
    private const byte DataMark = 0xFB;
    private const byte SizeCode = 2;

    // The bytes from the end of an address field to a data field that a controller will still take as its own.
    private const int DataFieldLimit = 60;

    // The bits of a field's three marks.
    private const int MarkBits = 3 * 16;

    /// <summary>
    ///  Gets the clock and data bits in a revolution, of a microsecond each on a 1440K disk at 300 rpm.
    /// </summary>
    /// <param name="format">The kind of disk, 720K or 1440K.</param>
    /// <returns>200,000 for a 1440K disk, or half that.</returns>
    public static int BitsOn(Disk35Format format) => format == Disk35Format.Mfm1440 ? 200_000 : 100_000;

    /// <summary>
    ///  Lays out one side of a track.
    /// </summary>
    /// <param name="disk">The disk, 720K or 1440K.</param>
    /// <param name="track">The track, 0-79.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <returns>The track's bits, <see cref="BitsOn"/>, most significant bit of each byte first.</returns>
    public static byte[] Build(Disk35Disk disk, int track, int side)
    {
        ArgumentNullException.ThrowIfNull(disk);
        int sectors = SectorsOn(disk);
        byte[] bits = new byte[BitsOn(disk.Format) / 8];
        MfmBitWriter writer = new(bits);
        writer.Fill(count: 80, Gap);
        writer.Fill(count: 12, value: 0);
        for (int i = 0; i < 3; i++) { writer.IndexSyncMark(); }
        writer.Byte(0xFC);
        writer.Fill(count: 50, Gap);
        Span<byte> address = [AddressMark, (byte)track, (byte)side, 0, SizeCode];
        Span<byte> data = stackalloc byte[SectorSize + 1];
        data[0] = DataMark;
        for (int sector = 0; sector < sectors; sector++)
        {
            address[3] = (byte)(sector + 1);
            WriteField(ref writer, address);
            writer.Fill(count: 22, Gap);
            disk.ReadBlock((uint)((((track * 2) + side) * sectors) + sector), data[1..]);
            WriteField(ref writer, data);
            writer.Fill(disk.IsHighDensity ? 101 : 84, Gap);
        }

        while (!writer.IsFull) { writer.Byte(Gap); }
        return bits;
    }

    /// <summary>
    ///  Finds the sectors on a track's bits, as a controller reading it would, and puts those that differ on a disk.
    /// </summary>
    /// <param name="bits">The track's bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">The bits in a revolution.</param>
    /// <param name="disk">The disk, 720K or 1440K, not write-protected.</param>
    /// <param name="track">The track the bits are on, 0-79.</param>
    /// <param name="side">The side the bits are on, 0 or 1.</param>
    /// <returns>The sectors found: those with this track, side and a good CRC in both fields.</returns>
    public static int ReadSectors(ReadOnlySpan<byte> bits, int bitCount, Disk35Disk disk, int track, int side) =>
        BitOperations.PopCount(FindSectors(bits, bitCount, disk, track, side, places: null));

    /// <summary>
    ///  Finds the sectors on a track's bits, puts those that differ on a disk, and gives where each is.
    /// </summary>
    /// <param name="bits">The track's bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">The bits in a revolution.</param>
    /// <param name="disk">The disk, 720K or 1440K, not write-protected.</param>
    /// <param name="track">The track the bits are on, 0-79.</param>
    /// <param name="side">The side the bits are on, 0 or 1.</param>
    /// <param name="places">
    ///  Receives every copy the track has of a sector that reads, by the bit after its data field's three marks, or null.
    /// </param>
    /// <returns>A bit for each sector found.</returns>
    internal static uint FindSectors(
        ReadOnlySpan<byte> bits,
        int bitCount,
        Disk35Disk disk,
        int track,
        int side,
        List<(int Sector, int Start)>? places)
    {
        ArgumentNullException.ThrowIfNull(disk);
        int sectors = SectorsOn(disk);
        MfmBitReader reader = new(bits, bitCount);
        Span<byte> address = stackalloc byte[7];
        Span<byte> data = stackalloc byte[SectorSize + 3];
        Span<byte> old = stackalloc byte[SectorSize];
        uint found = 0;
        int sector = -1;
        int addressEnd = 0;
        while (reader.FindSyncMarks())
        {
            int start = reader.Position;
            reader.Read(address);
            if (address[0] == AddressMark)
            {
                bool isGood = Crc(address) == 0 && address[1] == track && address[2] == side && address[4] == SizeCode;
                sector = isGood ? address[3] - 1 : -1;
                addressEnd = reader.Position;
                continue;
            }

            reader.Position = start;
            if (address[0] != DataMark || (uint)sector >= (uint)sectors) { continue; }
            if (start - addressEnd > DataFieldLimit * 16) { continue; }
            reader.Read(data);
            reader.Position = start;
            if (Crc(data) == 0)
            {
                uint block = (uint)((((track * 2) + side) * sectors) + sector);
                ReadOnlySpan<byte> read = data.Slice(1, SectorSize);
                disk.ReadBlock(block, old);
                if (!read.SequenceEqual(old)) { disk.WriteBlock(block, read); }
                found |= 1u << sector;
                if (places?.Contains((sector, start % bitCount)) == false) { places.Add((sector, start % bitCount)); }
            }

            sector = -1;
        }

        return found;
    }

    /// <summary>
    ///  Finds the next address field on a track, whatever it says.
    /// </summary>
    /// <param name="bits">The track's bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">The bits in a revolution.</param>
    /// <param name="position">The bit to look from.</param>
    /// <returns>How many bits on its first mark starts, or -1 if there is none.</returns>
    internal static int FindAddress(ReadOnlySpan<byte> bits, int bitCount, int position)
    {
        MfmBitReader reader = new(bits, bitCount) { Position = position };
        Span<byte> mark = stackalloc byte[1];
        while (reader.FindSyncMarks())
        {
            int start = reader.Position - MarkBits - position;
            reader.Read(mark);
            if (mark[0] == AddressMark) { return start; }
        }

        return -1;
    }

    /// <summary>
    ///  Reads the data field that comes next on a track, if its clock bits and its CRC are right.
    /// </summary>
    /// <param name="bits">The track's bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">The bits in a revolution.</param>
    /// <param name="position">The bit to look from.</param>
    /// <param name="field">Receives the field: its mark, the 512 data bytes and the CRC.</param>
    /// <returns>How many bits on the field ends, or -1 if none reads.</returns>
    internal static int ReadData(ReadOnlySpan<byte> bits, int bitCount, int position, Span<byte> field)
    {
        MfmBitReader reader = new(bits, bitCount) { Position = position };
        if (!reader.FindSyncMarks() || reader.Position - position > DataFieldLimit * 16) { return -1; }
        bool isClocked = reader.Read(field);
        return isClocked && field[0] == DataMark && Crc(field) == 0 ? reader.Position - position : -1;
    }

    /// <summary>
    ///  Writes a sector's data and its CRC over what is there.
    /// </summary>
    /// <param name="bits">The track's bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">The bits in a revolution.</param>
    /// <param name="start">The bit after the three marks of its data field.</param>
    /// <param name="data">The 512 bytes.</param>
    internal static void WriteData(Span<byte> bits, int bitCount, int start, ReadOnlySpan<byte> data)
    {
        Span<byte> field = [DataMark, .. data];
        Span<byte> packed = stackalloc byte[(3 + field.Length + 2 + 1) * 2];
        MfmBitWriter writer = new(packed);
        WriteMarked(ref writer, field);

        // The clock of the bit after the field goes by the field's last one too.
        int length = (field.Length + 2) * 16;
        int next = (start + length + 1) % bitCount;
        bool isNextSet = (bits[next >> 3] & (0x80 >> (next & 7))) != 0;
        writer.Byte(isNextSet ? (byte)0x80 : (byte)0);
        for (int bit = 0; bit <= length; bit++)
        {
            int from = (3 * 16) + bit;
            int at = (start + bit) % bitCount;
            byte mask = (byte)(0x80 >> (at & 7));
            bool isSet = (packed[from >> 3] & (0x80 >> (from & 7))) != 0;
            bits[at >> 3] = isSet ? (byte)(bits[at >> 3] | mask) : (byte)(bits[at >> 3] & ~mask);
        }
    }

    private static int SectorsOn(Disk35Disk disk) => disk.Format switch
    {
        Disk35Format.Mfm720 => 9,
        Disk35Format.Mfm1440 => 18,
        _ => throw new ArgumentException("The disk is not an MFM one.", nameof(disk))
    };

    // A sync field, three marks, the field and its CRC.
    private static void WriteField(ref MfmBitWriter writer, scoped ReadOnlySpan<byte> field)
    {
        writer.Fill(count: 12, value: 0);
        WriteMarked(ref writer, field);
    }

    private static void WriteMarked(ref MfmBitWriter writer, scoped ReadOnlySpan<byte> field)
    {
        for (int i = 0; i < 3; i++) { writer.SyncMark(); }
        foreach (byte value in field) { writer.Byte(value); }
        ushort crc = Crc(field);
        writer.Byte((byte)(crc >> 8));
        writer.Byte((byte)crc);
    }

    // The CRC of a field with its three marks before it: 0 if the field ends with a good one.
    private static ushort Crc(ReadOnlySpan<byte> field)
    {
        ushort crc = 0xCDB4;
        foreach (byte value in field)
        {
            crc ^= (ushort)(value << 8);
            for (int bit = 0; bit < 8; bit++) { crc = (ushort)((crc << 1) ^ ((crc & 0x8000) != 0 ? 0x1021 : 0)); }
        }

        return crc;
    }
}
