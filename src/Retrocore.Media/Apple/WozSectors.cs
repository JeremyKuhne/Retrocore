// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media;

/// <summary>
///  Writes changed sectors, or another volume number, into a WOZ image's tracks.
/// </summary>
/// <remarks>
///  <para>
///   For a sector, only the nibbles of its data field are written, over the old ones, so everything else in the file
///   stays as it is: the address fields, the gaps, the other sectors and the other chunks. There are 343 of them on a
///   disk of 16 sectors a track, and 411 on one of 13. The file's checksum is
///   figured again when it has one. For the volume, only the number and the checksum in the address fields are. A sector is written in every copy the track has of it, and in a quarter or half
///   track beside it that has one of its own. See
///   <see href="https://applesaucefdc.com/woz/reference2/">the WOZ 2 reference</see> for the file, and
///   <c>docs/DiskII.md</c> for the tracks.
///  </para>
/// </remarks>
internal static class WozSectors
{
    private const int SectorSize = DosDisk.SectorSize;
    private const int HeaderSize = 12;
    private const int QuarterTracks = 160;
    private const int AddressNibbles = 11;
    private const byte NoTrack = 0xFF;

    // How far past its address a sector's data is looked for, as SectorDiskReader does.
    private const int DataReach = 60;

    /// <summary>
    ///  Writes the sectors that changed.
    /// </summary>
    /// <param name="image">The WOZ file, which <see cref="WozDisk.Load"/> reads.</param>
    /// <param name="before">
    ///  Its sectors in DOS's order, as <see cref="SectorDiskReader.Decode"/> or
    ///  <see cref="SectorDiskReader.DecodeThirteenSector"/> gives them.
    /// </param>
    /// <param name="after">The changed sectors, in the same order.</param>
    /// <param name="sectorsPerTrack">The sectors on each track, 13 or 16.</param>
    /// <returns>The new file.</returns>
    /// <exception cref="InvalidDataException">A changed sector is not one that can be written over.</exception>
    /// <exception cref="IOException">The image is write-protected.</exception>
    internal static byte[] Replace(ReadOnlySpan<byte> image, ReadOnlySpan<byte> before, ReadOnlySpan<byte> after, int sectorsPerTrack = 16)
    {
        byte[] file = image.ToArray();
        if (WozDisk.Load(image, writable: true).IsWriteProtected)
        {
            throw new IOException("The WOZ image is write-protected, so it is not changed.");
        }

        (int map, int tracks) = Chunks(file);
        for (int track = 0; track < after.Length / (sectorsPerTrack * SectorSize); track++)
        {
            int changed = 0;
            for (int physical = 0; physical < sectorsPerTrack; physical++)
            {
                int at = Place(track, physical, sectorsPerTrack);
                if (!before.Slice(at, SectorSize).SequenceEqual(after.Slice(at, SectorSize)))
                {
                    changed |= 1 << physical;
                }

            }

            if (changed != 0) { WriteTrack(file, map, tracks, track, changed, after, sectorsPerTrack); }
        }

        if (BinaryPrimitives.ReadUInt32LittleEndian(file.AsSpan(8)) != 0)
        {
            BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(8), WozCrc.Compute(file.AsSpan(HeaderSize)));
        }

        WozDisk written = WozDisk.Load(file);
        SectorImage read = sectorsPerTrack == 13
            ? SectorDiskReader.DecodeThirteenSector(written)
            : SectorDiskReader.Decode(written, proDosOrder: false);

        return read.Bytes.AsSpan().SequenceEqual(after)
            ? file
            : throw new InvalidDataException("The WOZ image's tracks do not read back as they were written, so it is not changed.");
    }

    /// <summary>
    ///  Gives a disk's sectors another volume number, in the address field before each. Sectors with another number than
    ///  most have, as a protected disk's can, keep it.
    /// </summary>
    /// <param name="image">The WOZ file.</param>
    /// <param name="volume">The number.</param>
    /// <param name="sectorsPerTrack">The sectors on each track, 13 or 16.</param>
    /// <returns>The new file.</returns>
    /// <exception cref="InvalidDataException">An address field can't be written over.</exception>
    /// <exception cref="IOException">The image is write-protected.</exception>
    internal static byte[] SetVolume(byte[] image, byte volume, int sectorsPerTrack)
    {
        byte[] file = [.. image];
        WozDisk disk = WozDisk.Load(image, writable: true);
        if (disk.IsWriteProtected) { throw new IOException("The WOZ image is write-protected, so it is not changed."); }
        byte mark = sectorsPerTrack == 13 ? (byte)0xB5 : (byte)0x96;
        (int map, int tracks) = Chunks(file);
        List<(int Start, int BitCount, (byte Value, int Start)[] Nibbles, int At, int Volume)> fields = [];
        foreach (int index in file.AsSpan(map, QuarterTracks).ToArray().Where(index => index != NoTrack).Distinct())
        {
            (int start, int bitCount) = Bits(file, tracks, index);
            (byte Value, int Start)[] nibbles = Nibbles(file.AsSpan(start, (bitCount + 7) / 8), bitCount);
            for (int at = 0; at + AddressNibbles < nibbles.Length; at++)
            {
                if (!IsMark(nibbles, at, mark)) { continue; }
                int had = FourAndFour(nibbles, at + 3);
                int rest = FourAndFour(nibbles, at + 5) ^ FourAndFour(nibbles, at + 7);
                if ((had ^ rest) == FourAndFour(nibbles, at + 9)) { fields.Add((start, bitCount, nibbles, at, had)); }
            }
        }

        if (fields.Count == 0)
        {
            throw new InvalidDataException("The WOZ image has no sectors that read, so it is not changed.");
        }

        int most = fields.CountBy(field => field.Volume).MaxBy(counted => counted.Value).Key;
        foreach ((int start, int bitCount, (byte Value, int Start)[] nibbles, int at, _) in fields.Where(field => field.Volume == most))
        {
            Write(at + 3, volume);
            Write(at + 9, FourAndFour(nibbles, at + 5) ^ FourAndFour(nibbles, at + 7) ^ volume);

            // Two nibbles, the first with the odd bits.
            void Write(int nibble, int value)
            {
                int first = nibbles[nibble + 1].Start - nibbles[nibble].Start;
                int second = nibbles[nibble + 2].Start - nibbles[nibble + 1].Start;
                if (first != 8 || second < 8)
                {
                    throw new InvalidDataException("An address on the disk has bits between its nibbles, so it cannot be written over, and the WOZ image is not changed.");
                }

                int encoded = ((value >> 1 | 0xAA) << 8) | (value | 0xAA);
                for (int bit = 0; bit < 16; bit++)
                {
                    int place = (nibbles[nibble].Start + bit) % bitCount;
                    byte mask = (byte)(0x80 >> (place & 7));
                    ref byte held = ref file[start + (place >> 3)];
                    held = (byte)((encoded & (0x8000 >> bit)) != 0 ? held | mask : held & ~mask);
                }
            }
        }

        if (BinaryPrimitives.ReadUInt32LittleEndian(file.AsSpan(8)) != 0)
        {
            BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(8), WozCrc.Compute(file.AsSpan(HeaderSize)));
        }

        return Read(file).AsSpan().SequenceEqual(Read(image))
            ? file
            : throw new InvalidDataException("The WOZ image's tracks do not read back as they were written, so it is not changed.");

        byte[] Read(byte[] woz) => sectorsPerTrack == 13
            ? SectorDiskReader.DecodeThirteenSector(WozDisk.Load(woz)).Bytes
            : SectorDiskReader.Decode(WozDisk.Load(woz), proDosOrder: false).Bytes;
    }

    // Where a track's physical sector is among sectors in DOS's order, which is the physical one on a disk of 13.
    private static int Place(int track, int physical, int sectorsPerTrack)
    {
        int logical = sectorsPerTrack == 13 || physical == 15 ? physical : physical * 7 % 15;
        return ((track * sectorsPerTrack) + logical) * SectorSize;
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
    private static void WriteTrack(
        byte[] file,
        int map,
        int tracks,
        int track,
        int changed,
        ReadOnlySpan<byte> sectors,
        int sectorsPerTrack)
    {
        int written = 0;
        HashSet<int> done = [];
        for (int quarter = Math.Max(0, (track * 4) - 2); quarter <= Math.Min(QuarterTracks - 1, (track * 4) + 2); quarter++)
        {
            int index = file[map + quarter];
            if (index == NoTrack || !done.Add(index)) { continue; }
            (int start, int bitCount) = Bits(file, tracks, index);
            int found = WriteSectors(file.AsSpan(start, (bitCount + 7) / 8), bitCount, track, changed, sectors, sectorsPerTrack);
            if (index == file[map + (track * 4)]) { written = found; }
        }

        for (int physical = 0; physical < sectorsPerTrack; physical++)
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
    private static int WriteSectors(
        Span<byte> bits,
        int bitCount,
        int track,
        int changed,
        ReadOnlySpan<byte> sectors,
        int sectorsPerTrack)
    {
        // The third byte of the address mark tells the two kinds of disk apart.
        bool isThirteen = sectorsPerTrack == 13;
        byte mark = isThirteen ? (byte)0xB5 : (byte)0x96;
        int dataNibbles = isThirteen ? 411 : 343;
        (byte Value, int Start)[] nibbles = Nibbles(bits, bitCount);
        Span<byte> encoded = stackalloc byte[dataNibbles];
        int written = 0;
        for (int index = 0; index + AddressNibbles < nibbles.Length; index++)
        {
            if (!IsMark(nibbles, index, mark)) { continue; }
            int volume = FourAndFour(nibbles, index + 3);
            int number = FourAndFour(nibbles, index + 5);
            int physical = FourAndFour(nibbles, index + 7);
            bool ours = (volume ^ number ^ physical ^ FourAndFour(nibbles, index + 9)) == 0
                && number == track
                && physical < sectorsPerTrack
                && (changed & (1 << physical)) != 0;

            if (!ours) { continue; }
            int data = index + AddressNibbles;
            while (data < index + DataReach && data + 3 + dataNibbles <= nibbles.Length && !IsMark(nibbles, data, third: 0xAD))
            {
                data++;
            }

            if (data + 3 + dataNibbles > nibbles.Length || !IsMark(nibbles, data, third: 0xAD)) { continue; }

            // The new nibbles take the old ones' places only when those are eight bits each. A copy left as it was would
            // be read again.
            int start = nibbles[data + 3].Start;
            if (nibbles[data + 3 + dataNibbles - 1].Start - start != (dataNibbles - 1) * 8)
            {
                throw new InvalidDataException($"The data of track {track}, sector {physical} has bits between its nibbles, so it cannot be written over, and the WOZ image is not changed.");
            }

            ReadOnlySpan<byte> contents = sectors.Slice(Place(track, physical, sectorsPerTrack), SectorSize);
            if (isThirteen)
            {
                SectorDiskConverter.EncodeSectorFiveAndThree(contents, encoded);
            }
            else
            {
                SectorDiskConverter.EncodeSector(contents, encoded);
            }

            for (int bit = 0; bit < dataNibbles * 8; bit++)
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
