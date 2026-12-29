// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using System.Numerics;

namespace Retrocore.Media;

/// <summary>
///  Reads a 16-sector disk's sectors back from its bits, the reverse of <see cref="SectorDiskConverter.Convert"/>, so
///  the files on a disk the machine has written can be read, and the disk saved as a sector image.
/// </summary>
/// <remarks>
///  <para>
///   Each track is read as the Disk II's sequencer reads it: bits shift in until the top bit is set, which makes a
///   nibble. An address field (<c>D5 AA 96</c>) gives the sector's volume and number in 4-and-4, and the data field
///   after it (<c>D5 AA AD</c>) its 342 6-and-2 nibbles and a checksum. The track is read twice around, so a sector
///   across the index is read whole.
///  </para>
///  <para>
///   A sector image holds 35 to 40 whole tracks of 16 sectors and nothing else, so <see cref="Decode"/> says what of
///   the disk it could not hold: a track that does not read as 16 sectors, data on a quarter or half track the whole
///   tracks do not cover, and a volume other than the 254 a sector image is read back as. A WOZ disk has no track past
///   the 40th.
///  </para>
///  <para>
///   A disk of 13 sectors a track differs in its address mark (<c>D5 AA B5</c>), its 410 5-and-3 nibbles a sector, and
///   its image, which has the sectors in the order of their numbers. DOS 3.2's INIT writes only address fields, with
///   <c>FF</c> nibbles where each data field goes (<c>Formatter.asm</c>), so a sector that nothing was written to since
///   has no data field. It holds nothing to lose, so it is zeros in the image and counted in a note.
///  </para>
/// </remarks>
public static class SectorDiskReader
{
    private const int StandardTracks = 35;
    private const int MostTracks = 40;
    private const int SectorSize = 256;
    private const int StandardVolume = 254;

    /// <summary>
    ///  Reads a disk's tracks into a sector image, failing on anything that does not read.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="proDosOrder">
    ///  Whether to write the image in ProDOS's sector order (<c>.po</c>) rather than DOS's.
    /// </param>
    /// <returns>The image: 35 tracks, 143,360 bytes, or up to 40 when the disk has them.</returns>
    /// <exception cref="InvalidDataException">A track is missing a sector, or a sector's checksum is wrong.</exception>
    public static byte[] Read(WozDisk disk, bool proDosOrder)
    {
        SectorImage image = Decode(disk, proDosOrder);
        return image.Unreadable.Count == 0 ? image.Bytes : throw new InvalidDataException(image.Unreadable[0]);
    }

    /// <summary>
    ///  Reads a disk's tracks into a sector image, saying what of the disk the image cannot hold. A sector that does not
    ///  read is left as zeros.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="proDosOrder">
    ///  Whether to write the image in ProDOS's sector order (<c>.po</c>) rather than DOS's.
    /// </param>
    /// <returns>The image, its track count, and its losses.</returns>
    public static SectorImage Decode(WozDisk disk, bool proDosOrder) => DecodeTracks(disk, proDosOrder, sectors: 16);

    /// <summary>
    ///  Reads the tracks of a disk of 13 sectors a track, as DOS 3.1 to 3.2.1 format them, into a sector image
    ///  (<c>.d13</c>), as <see cref="Decode"/> does for 16.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image, its track count, and its losses.</returns>
    public static SectorImage DecodeThirteenSector(WozDisk disk) => DecodeTracks(disk, proDosOrder: false, sectors: 13);

    /// <summary>
    ///  Counts the sectors that read from a track, of the 16 or the 13 it can have.
    /// </summary>
    /// <param name="bits">The track.</param>
    /// <param name="track">Its number, which its sectors have to give.</param>
    /// <returns>The sectors.</returns>
    internal static int Count(DiskTrack bits, int track)
    {
        byte[] sectors = new byte[16 * SectorSize];
        int sixteen = ReadTrack(bits, track, sectors, proDosOrder: false, [], [], [], [], out _);
        int thirteen = sixteen != 0 ? 0 : ReadTrack(bits, track, sectors.AsSpan(0, 13 * SectorSize), proDosOrder: false, [], [], [], [], out _);
        return BitOperations.PopCount((uint)(sixteen | thirteen));
    }

    /// <summary>
    ///  Gets whether a disk starts only from the 13-sector card: the first sector of its first track, which the card's ROM
    ///  reads, is one of 13 to a track, and none there is of 16.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>True for one that DOS 3.1 to 3.2.1 made.</returns>
    public static bool StartsAsThirteenSector(WozDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (disk.Track(0) is not { } bits) { return false; }
        byte[] sectors = new byte[16 * SectorSize];
        return ReadTrack(bits, 0, sectors, proDosOrder: false, [], [], [], [], out _) == 0
            && (ReadTrack(bits, 0, sectors.AsSpan(0, 13 * SectorSize), proDosOrder: false, [], [], [], [], out _) & 1) != 0;
    }

    private static SectorImage DecodeTracks(WozDisk disk, bool proDosOrder, int sectors)
    {
        ArgumentNullException.ThrowIfNull(disk);

        // The whole tracks a sector image can hold: 35, or up to the last the disk has, to 40.
        int tracks = StandardTracks;
        for (int track = StandardTracks; track < MostTracks; track++)
        {
            if (disk.Track(track * 4) is not null) { tracks = track + 1; }
        }

        List<string> unreadable = [];
        List<string> losses = [];
        List<string> notes = [];
        SortedSet<int> volumes = [];
        int trackSize = sectors * SectorSize;
        int[] found = new int[tracks];
        int unwritten = 0;
        byte[] image = new byte[tracks * trackSize];
        for (int track = 0; track < tracks; track++)
        {
            if (disk.Track(track * 4) is not { } bits)
            {
                int first = track;
                while (track + 1 < tracks && disk.Track((track + 1) * 4) is null) { track++; }
                unreadable.Add(first == track ? $"Track {track} is not formatted." : $"Tracks {first} to {track} are not formatted.");
                continue;
            }

            found[track] = ReadTrack(bits, track, image.AsSpan(track * trackSize, trackSize), proDosOrder, volumes, unreadable, losses, notes, out int blank);
            unwritten += blank;
        }

        if (unwritten != 0)
        {
            notes.Add($"{(unwritten == 1 ? "1 sector was" : $"{unwritten} sectors were")} never written since the disk was formatted; a sector image has zeros there.");
        }

        bool hasStrays = losses.Count != 0;
        losses.InsertRange(0, unreadable);

        // A sector image's disk maps each whole track's quarter track below it and the one above it to it, and leaves
        // the half tracks unformatted, so any other quarter or half track is a loss: one with data of its own, a half
        // track with any, or a quarter track mapped to the other whole track beside it.
        // A half track that is neither whole track beside it is one of the disk's own.
        for (int quarter = 0; quarter < 160; quarter++)
        {
            if (quarter % 4 == 0 || disk.Track(quarter) is not { } extra) { continue; }
            DiskTrack? expected = (quarter % 4) switch
            {
                1 => disk.Track(quarter - 1),
                3 when (quarter + 1) / 4 < tracks => disk.Track(quarter + 1),
                _ => null,
            };

            if (!ReferenceEquals(extra, expected))
            {
                DiskTrack? above = quarter + 2 < 160 ? disk.Track(quarter + 2) : null;
                bool isOwn = !ReferenceEquals(extra, disk.Track(quarter / 4 * 4)) && !ReferenceEquals(extra, above);
                hasStrays |= quarter % 4 == 2 && isOwn;
                losses.Add($"Track {quarter / 4}.{quarter % 4 * 25} holds data a sector image cannot put back there.");
            }
        }

        volumes.Remove(StandardVolume);
        if (volumes.Count != 0)
        {
            losses.Add($"The disk's volume is {string.Join(", ", volumes)}; a sector image is read back as volume {StandardVolume}.");
        }

        return new(image, tracks, losses, unreadable)
        {
            Notes = notes,
            SectorsRead = found.Sum(places => BitOperations.PopCount((uint)places)),
            Found = found,
            HasStrays = hasStrays
        };
    }

    // The track's nibbles three times around, and the ones that start in the second time around: the first only
    // brings the reader into step with the nibbles, as the sequencer does, and the third finishes a sector across the
    // index.
    private static int FillNibbles(DiskTrack track, Span<byte> destination, out int windowStart, out int windowEnd)
    {
        int bitCount = track.BitCount;
        ReadOnlySpan<byte> raw = track.Bits;
        int count = 0;
        windowStart = -1;
        windowEnd = 0;
        int shift = 0;
        int start = 0;
        int secondStart = bitCount;
        int thirdStart = bitCount * 2;
        for (int pass = 0, bit = 0; pass < 3; pass++)
        {
            for (int offset = 0; offset < bitCount; offset++, bit++)
            {
                if (shift == 0) { start = bit; }
                shift = (shift << 1) | ((raw[offset >> 3] >> (7 - (offset & 7))) & 1);
                if ((shift & 0x80) != 0)
                {
                    if (start >= secondStart && start < thirdStart)
                    {
                        if (windowStart < 0) { windowStart = count; }
                        windowEnd = count + 1;
                    }

                    destination[count++] = (byte)shift;
                    shift = 0;
                }
            }
        }

        if (windowStart < 0) { windowStart = 0; }
        return count;
    }

    // Reads a track's sectors into the image, 13 or 16 as it has room for. Every address field that starts in one revolution, once the reader is
    // in step, is read, so a sector found twice with other data, a sector with an ID no sector image holds, or a volume
    // on any sector, is not missed. Gives which places in the image read, a bit for each, and notes each sector's volume, the sectors that did not read, and the duplicates, and
    // counts the sectors of a 13-sector track that were formatted and never written.
    private static int ReadTrack(
        DiskTrack bits,
        int track,
        Span<byte> output,
        bool proDosOrder,
        SortedSet<int> volumes,
        List<string> unreadable,
        List<string> losses,
        List<string> notes,
        out int unwritten)
    {
        // The third byte of the address mark tells the two kinds of disk apart, as each DOS reads only its own.
        int sectors = output.Length / SectorSize;
        byte mark = sectors == 13 ? (byte)0xB5 : (byte)0x96;
        int dataLength = sectors == 13 ? 411 : 343;
        byte[] rented = ArrayPool<byte>.Shared.Rent((bits.BitCount * 3 / 8) + 1);
        int found = 0;
        int bad = 0;
        int duplicated = 0;
        int blank = 0;
        try
        {
            int nibbleCount = FillNibbles(bits, rented, out int windowStart, out int windowEnd);
            ReadOnlySpan<byte> nibbles = rented.AsSpan(0, nibbleCount);
            Span<byte> sector = stackalloc byte[256];
            for (int index = windowStart; index < windowEnd && index + 14 < nibbles.Length; index++)
            {
                if (nibbles[index] != 0xD5 || nibbles[index + 1] != 0xAA || nibbles[index + 2] != mark) { continue; }

                int volume = FourAndFour(nibbles, index + 3);
                int number = FourAndFour(nibbles, index + 5);
                int physical = FourAndFour(nibbles, index + 7);
                int check = FourAndFour(nibbles, index + 9);
                if ((volume ^ number ^ physical ^ check) != 0) { continue; }

                // Every whole address field's volume counts, whether or not its sector reads.
                volumes.Add(volume);

                // A sector whose address field is whole but names another track, or a sector past the last, has no place in a
                // sector image.
                if (number != track || physical >= sectors)
                {
                    losses.Add($"Track {track} has a sector that calls itself track {number}, sector {physical}, which a sector image cannot hold.");
                    index += 10;
                    continue;
                }

                int data = index + 11;
                while (data + 3 < nibbles.Length
                    && data < index + 60
                    && (nibbles[data] != 0xD5 || nibbles[data + 1] != 0xAA || nibbles[data + 2] != 0xAD))
                {
                    data++;
                }

                if (data + 3 + dataLength > nibbles.Length || nibbles[data + 2] != 0xAD)
                {
                    bool isBlank = sectors == 13 && IsUnwritten(nibbles[(index + 11)..], 3 + dataLength);
                    if (isBlank) { blank |= 1 << physical; }
                    continue;
                }

                // A bad checksum leaves the sector to another copy of it, and the scan goes on to the sectors after it.
                index = data + 3 + dataLength - 1;
                bool good = sectors == 13
                    ? DecodeSectorFiveAndThree(nibbles.Slice(data + 3, dataLength), sector)
                    : DecodeSector(nibbles, data + 3, SonyGcrTrack.GcrDecode, sector);

                if (!good)
                {
                    bad |= 1 << physical;
                    continue;
                }

                Span<byte> place = output.Slice(Place(physical) * 256, 256);
                if ((found & (1 << physical)) == 0)
                {
                    sector.CopyTo(place);
                    found |= 1 << physical;
                }
                else if (!sector.SequenceEqual(place))
                {
                    duplicated |= 1 << physical;
                }
            }
        }
        finally
        {
            ArrayPool<byte>.Shared.Return(rented);
        }

        // A sector with any data field, good or bad, was written.
        blank &= ~(found | bad);
        unwritten = BitOperations.PopCount((uint)blank);
        if ((found | blank) != (1 << sectors) - 1 || bad != 0)
        {
            // One line for each track: the sectors that never read, and those whose only copies had bad checksums.
            List<int> missing = [.. Enumerable.Range(0, sectors).Where(physical => ((found | bad | blank) & (1 << physical)) == 0)];
            List<int> failed = [.. Enumerable.Range(0, sectors).Where(physical => (found & (1 << physical)) == 0 && (bad & (1 << physical)) != 0)];
            if (missing.Count == sectors)
            {
                unreadable.Add($"Track {track} has no readable sectors.");
            }
            else if (missing.Count + failed.Count != 0)
            {
                List<string> parts = [];
                if (missing.Count != 0) { parts.Add($"no readable sector {string.Join(", ", missing)}"); }
                if (failed.Count != 0) { parts.Add($"a bad checksum in sector {string.Join(", ", failed)}"); }
                unreadable.Add($"Track {track} has {string.Join(" and ", parts)}.");
            }

            // A sector that read from one copy though another had a bad checksum loses nothing, but says so.
            List<int> recovered = [.. Enumerable.Range(0, sectors).Where(physical => (found & bad & (1 << physical)) != 0)];
            if (recovered.Count != 0)
            {
                notes.Add($"Track {track}, sector {string.Join(", ", recovered)}: a copy had a bad checksum, and another copy read.");
            }
        }

        for (int physical = 0; physical < sectors; physical++)
        {
            if ((duplicated & (1 << physical)) != 0)
            {
                losses.Add($"Track {track} has more than one sector {physical}, with other data; a sector image keeps the first.");
            }
        }

        int places = 0;
        for (int physical = 0; physical < sectors; physical++)
        {
            if ((found & (1 << physical)) != 0) { places |= 1 << Place(physical); }
        }

        return places;

        // Where a sector is on its track in the image.
        int Place(int physical) => sectors == 13 || physical == 15 ? physical : physical * (proDosOrder ? 8 : 7) % 15;
    }

    // Whether the nibbles after an address field are as DOS 3.2's formatter leaves them: the field's epilogue, then FF
    // for more than the length of a data field. Anything else there is a data field that does not read.
    private static bool IsUnwritten(ReadOnlySpan<byte> nibbles, int length) =>
        nibbles.Length >= 3 + length
            && nibbles.StartsWith((ReadOnlySpan<byte>)[0xDE, 0xAA, 0xEB])
            && !nibbles.Slice(3, length).ContainsAnyExcept((byte)0xFF);

    private static int FourAndFour(ReadOnlySpan<byte> nibbles, int index) => ((nibbles[index] << 1) | 1) & nibbles[index + 1];

    // The reverse of SectorDiskConverter.EncodeSector: 342 values, each the XOR of its nibble with the one before.
    private static bool DecodeSector(ReadOnlySpan<byte> nibbles, int start, ReadOnlySpan<sbyte> values, Span<byte> sector)
    {
        Span<byte> decoded = stackalloc byte[342];
        int previous = 0;
        for (int index = 0; index < 342; index++)
        {
            int value = values[nibbles[start + index]];
            if (value < 0) { return false; }
            previous ^= value;
            decoded[index] = (byte)previous;
        }

        if (values[nibbles[start + 342]] != previous) { return false; }

        for (int index = 0; index < 256; index++)
        {
            int pair = (decoded[index % 86] >> (index / 86 * 2)) & 3;
            sector[index] = (byte)((decoded[86 + index] << 2) | ((pair & 1) << 1) | (pair >> 1));
        }

        return true;
    }

    // The reverse of SectorDiskConverter.EncodeSectorFiveAndThree: 154 values of low bits, last first, and 256 of high
    // bits, each the XOR of its nibble with the one before.
    private static bool DecodeSectorFiveAndThree(ReadOnlySpan<byte> nibbles, Span<byte> sector)
    {
        const int Group = 51;
        const int Threes = 154;
        Span<byte> decoded = stackalloc byte[Threes + SectorSize];
        int previous = 0;
        for (int index = 0; index < decoded.Length; index++)
        {
            int value = SectorDiskConverter.Gcr53.IndexOf(nibbles[index]);
            if (value < 0) { return false; }
            previous ^= value;
            decoded[index < Threes ? Threes - 1 - index : index] = (byte)previous;
        }

        if (SectorDiskConverter.Gcr53.IndexOf(nibbles[decoded.Length]) != previous) { return false; }

        ReadOnlySpan<byte> threes = decoded[..Threes];
        ReadOnlySpan<byte> fives = decoded[Threes..];
        for (int chunk = 0; chunk < Group; chunk++)
        {
            int index = Group - 1 - chunk;
            Span<byte> bytes = sector.Slice(chunk * 5, 5);
            int fourth = 0;
            int fifth = 0;
            for (int part = 0; part < 3; part++)
            {
                int low = threes[(part * Group) + index];
                bytes[part] = (byte)((fives[(part * Group) + index] << 3) | (low >> 2));
                fourth = (fourth << 1) | ((low >> 1) & 1);
                fifth = (fifth << 1) | (low & 1);
            }

            bytes[3] = (byte)((fives[(3 * Group) + index] << 3) | fourth);
            bytes[4] = (byte)((fives[(4 * Group) + index] << 3) | fifth);
        }

        sector[255] = (byte)((fives[255] << 3) | (threes[153] & 7));
        return true;
    }
}
