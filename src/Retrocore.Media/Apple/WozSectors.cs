// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media;

/// <summary>
///  Writes changed sectors into a WOZ image's tracks.
/// </summary>
/// <remarks>
///  <para>
///   Only the 343 nibbles of a changed sector's data field are written, over the old ones, so everything else in the
///   file stays as it is: the address fields, the gaps, the other sectors and the other chunks. The file's checksum is
///   figured again when it has one. A sector is written in every copy the track has of it, and in a quarter or half
///   track beside it that has one of its own. See
///   <see href="https://applesaucefdc.com/woz/reference2/">the WOZ 2 reference</see> for the file, and
///   <c>docs/DiskII.md</c> for the tracks.
///  </para>
/// </remarks>
internal static class WozSectors
{
    private const int SectorSize = DosDisk.SectorSize;
    private const int SectorsPerTrack = 16;
    private const int HeaderSize = 12;
    private const int QuarterTracks = 160;
    private const int DataNibbles = 343;
    private const int AddressNibbles = 11;
    private const byte NoTrack = 0xFF;

    // How far past its address a sector's data is looked for, as SectorDiskReader does.
    private const int DataReach = 60;

    /// <summary>
    ///  Writes the sectors that changed.
    /// </summary>
    /// <param name="image">The WOZ file, which <see cref="WozDisk.Load"/> reads.</param>
    /// <param name="before">Its sectors in DOS's order, as <see cref="SectorDiskReader.Decode"/> gives them.</param>
    /// <param name="after">The changed sectors, in the same order.</param>
    /// <returns>The new file.</returns>
    /// <exception cref="InvalidDataException">A changed sector is not one that can be written over.</exception>
    /// <exception cref="IOException">The image is write-protected.</exception>
    internal static byte[] Replace(ReadOnlySpan<byte> image, ReadOnlySpan<byte> before, ReadOnlySpan<byte> after)
    {
        byte[] file = image.ToArray();
        if (WozDisk.Load(image, writable: true).IsWriteProtected)
        {
            throw new IOException("The WOZ image is write-protected, so it is not changed.");
        }

        (int map, int tracks) = Chunks(file);
        for (int track = 0; track < after.Length / (SectorsPerTrack * SectorSize); track++)
        {
            int changed = 0;
            for (int physical = 0; physical < SectorsPerTrack; physical++)
            {
                int at = Place(track, physical);
                if (!before.Slice(at, SectorSize).SequenceEqual(after.Slice(at, SectorSize)))
                {
                    changed |= 1 << physical;
                }

            }

            if (changed != 0) { WriteTrack(file, map, tracks, track, changed, after); }
        }

        if (BinaryPrimitives.ReadUInt32LittleEndian(file.AsSpan(8)) != 0)
        {
            BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(8), WozCrc.Compute(file.AsSpan(HeaderSize)));
        }

        return SectorDiskReader.Decode(WozDisk.Load(file), proDosOrder: false).Bytes.AsSpan().SequenceEqual(after)
            ? file
            : throw new InvalidDataException("The WOZ image's tracks do not read back as they were written, so it is not changed.");
    }

    // Where a track's physical sector is among sectors in DOS's order.
    private static int Place(int track, int physical)
    {
        int logical = physical == 15 ? 15 : physical * 7 % 15;
        return ((track * SectorsPerTrack) + logical) * SectorSize;
    }

    // Where the contents of the TMAP and TRKS chunks start.
    private static (int Map, int Tracks) Chunks(ReadOnlySpan<byte> file)
    {
        (int map, int tracks) = (0, 0);
        for (int offset = HeaderSize; offset < file.Length;)
        {
            ReadOnlySpan<byte> id = file.Slice(offset, 4);
            if (id.SequenceEqual("TMAP"u8)) { map = offset + 8; }
            if (id.SequenceEqual("TRKS"u8)) { tracks = offset + 8; }
            offset += 8 + BinaryPrimitives.ReadInt32LittleEndian(file[(offset + 4)..]);
        }

        return (map, tracks);
    }

    // Writes a track's changed sectors, a bit for each physical one.
    private static void WriteTrack(byte[] file, int map, int tracks, int track, int changed, ReadOnlySpan<byte> sectors)
    {
        int written = 0;
        HashSet<int> done = [];
        for (int quarter = Math.Max(0, (track * 4) - 2); quarter <= Math.Min(QuarterTracks - 1, (track * 4) + 2); quarter++)
        {
            int index = file[map + quarter];
            if (index == NoTrack || !done.Add(index)) { continue; }
            (int start, int bitCount) = Bits(file, tracks, index);
            int found = WriteSectors(file.AsSpan(start, (bitCount + 7) / 8), bitCount, track, changed, sectors);
            if (index == file[map + (track * 4)]) { written = found; }
        }

        for (int physical = 0; physical < SectorsPerTrack; physical++)
        {
            if ((changed & ~written & (1 << physical)) != 0)
            {
                throw new InvalidDataException($"Track {track}, sector {physical} does not read, so it cannot be written, and the WOZ image is not changed.");
            }
        }
    }

    // Where a track's bits start in the file, and how many there are: a WOZ 2 file has a list of its tracks, and a WOZ 1
    // file a record of one size for each.
    private static (int Start, int BitCount) Bits(ReadOnlySpan<byte> file, int tracks, int index)
    {
        const int Record = 6656;
        const int Block = 512;
        if (file[3] == '1')
        {
            int record = tracks + (index * Record);
            return (record, BinaryPrimitives.ReadUInt16LittleEndian(file[(record + 6648)..]));
        }

        ReadOnlySpan<byte> entry = file[(tracks + (index * 8))..];
        return (BinaryPrimitives.ReadUInt16LittleEndian(entry) * Block, BinaryPrimitives.ReadInt32LittleEndian(entry[4..]));
    }

    // Writes over the data of the changed sectors a stream of bits has. Gives a bit for each one found.
    private static int WriteSectors(Span<byte> bits, int bitCount, int track, int changed, ReadOnlySpan<byte> sectors)
    {
        (byte Value, int Start)[] nibbles = Nibbles(bits, bitCount);
        Span<byte> encoded = stackalloc byte[DataNibbles];
        int written = 0;
        for (int index = 0; index + AddressNibbles < nibbles.Length; index++)
        {
            if (!IsMark(nibbles, index, third: 0x96)) { continue; }
            int volume = FourAndFour(nibbles, index + 3);
            int number = FourAndFour(nibbles, index + 5);
            int physical = FourAndFour(nibbles, index + 7);
            bool ours = (volume ^ number ^ physical ^ FourAndFour(nibbles, index + 9)) == 0
                && number == track
                && physical < SectorsPerTrack
                && (changed & (1 << physical)) != 0;

            if (!ours) { continue; }
            int data = index + AddressNibbles;
            while (data < index + DataReach && data + 3 + DataNibbles <= nibbles.Length && !IsMark(nibbles, data, third: 0xAD))
            {
                data++;
            }

            if (data + 3 + DataNibbles > nibbles.Length || !IsMark(nibbles, data, third: 0xAD)) { continue; }

            // The new nibbles take the old ones' places only when those are eight bits each. A copy left as it was would
            // be read again.
            int start = nibbles[data + 3].Start;
            if (nibbles[data + 3 + DataNibbles - 1].Start - start != (DataNibbles - 1) * 8)
            {
                throw new InvalidDataException($"The data of track {track}, sector {physical} has bits between its nibbles, so it cannot be written over, and the WOZ image is not changed.");
            }

            SectorDiskConverter.EncodeSector(sectors.Slice(Place(track, physical), SectorSize), encoded);
            for (int bit = 0; bit < DataNibbles * 8; bit++)
            {
                int at = (start + bit) % bitCount;
                byte mask = (byte)(0x80 >> (at & 7));
                bool one = (encoded[bit >> 3] & (0x80 >> (bit & 7))) != 0;
                bits[at >> 3] = (byte)(one ? bits[at >> 3] | mask : bits[at >> 3] & ~mask);
            }

            written |= 1 << physical;
        }

        return written;
    }

    // The nibbles of three turns of the disk, and where each starts. The first turn brings the reader into step, as the
    // controller's sequencer comes into it, and the last finishes a sector that crosses the end of the bits.
    private static (byte Value, int Start)[] Nibbles(ReadOnlySpan<byte> bits, int bitCount)
    {
        List<(byte, int)> nibbles = [with(bitCount * 3 / 8)];
        int shift = 0;
        int start = 0;
        for (int bit = 0; bit < bitCount * 3; bit++)
        {
            int at = bit % bitCount;
            if (shift == 0) { start = bit; }
            shift = (shift << 1) | ((bits[at >> 3] >> (7 - (at & 7))) & 1);
            if ((shift & 0x80) == 0) { continue; }
            if (start >= bitCount) { nibbles.Add(((byte)shift, start)); }
            shift = 0;
        }

        return [.. nibbles];
    }

    private static bool IsMark((byte Value, int Start)[] nibbles, int index, byte third) =>
        nibbles[index].Value == 0xD5 && nibbles[index + 1].Value == 0xAA && nibbles[index + 2].Value == third;

    private static int FourAndFour((byte Value, int Start)[] nibbles, int index) =>
        ((nibbles[index].Value << 1) | 1) & nibbles[index + 1].Value;
}
