// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Trs80;

/// <summary>
///  JV3, Jeff Vavasour's general format: blocks of a 2,901-entry sector table and a write-protect byte, each
///  followed by the data of its sectors.
/// </summary>
/// <remarks>
///  <para>
///   An entry is the track, the sector and flags: bit 7 double density, bits 6-5 the data address mark, bit 4
///   the side, bit 3 a CRC error, and bits 1-0 the size (0 is 256 bytes, 1 is 128, 2 is 1024, 3 is 512).
///   A track of <c>$FF</c> marks a free entry. A track's sectors pass the head in table order.
///  </para>
///  <para>
///   An entry's track and side are both where the sector lies and what its ID says, so a sector whose ID names
///   another track or side, as copy protection writes, cannot be held; nor can a double-density mark other than
///   <c>$FB</c> and <c>$F8</c>, or more sectors than two tables list, as other emulators read no more. The writer
///   packs the tables, so a changed disk saves to the same sectors, not the same bytes.
///  </para>
///  <para>
///   Free entries own data too, sized by their own flags; the second table follows all slots of the first, while
///   trailing free data may be absent.
///  </para>
/// </remarks>
public static class Jv3Format
{
    /// <summary>
    ///  The entries in one table.
    /// </summary>
    public const int EntriesPerTable = 2901;

    /// <summary>
    ///  The most sectors an image holds: two tables' worth.
    /// </summary>
    public const int MaximumSectors = EntriesPerTable * 2;

    private const int TableSize = (EntriesPerTable * 3) + 1;
    private const byte Free = 0xFF;
    private const byte DoubleDensityFlag = 0x80;
    private const byte MarkMask = 0x60;
    private const byte SideFlag = 0x10;
    private const byte ErrorFlag = 0x08;
    private const byte SizeMask = 0x03;

    // The size in the flags: the IBM size code with its low bit inverted.
    private static readonly int[] s_sizes = [256, 128, 1024, 512];
    private static readonly int[] s_freeSizes = [512, 1024, 128, 256];

    /// <summary>
    ///  Gets whether an image looks like JV3: its first table lists at least one sector, and the sectors it lists fit
    ///  in the file. A JV1 image's first bytes, read as a table, list far more sectors than follow them.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it is JV3.</returns>
    public static bool IsJv3(ReadOnlySpan<byte> image)
    {
        if (image.Length < TableSize) { return false; }
        long data = 0;
        bool any = false;
        for (int entry = 0; entry < EntriesPerTable; entry++)
        {
            if (image[entry * 3] == Free) { continue; }
            any = true;
            data += s_sizes[image[(entry * 3) + 2] & SizeMask];
        }

        return any && TableSize + data <= image.Length;
    }

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The table or data is truncated.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        if (image.Length < TableSize) { throw new InvalidDataException("A JV3 image starts with a sector table."); }
        FloppyDisk disk = new() { IsWriteProtected = image[TableSize - 1] == 0 };
        foreach ((_, _, int data, int size, byte flags, byte track, byte number) in Walk(image))
        {
            int side = (flags & SideFlag) != 0 ? 1 : 0;
            FloppySector sector = new(
                track,
                (byte)side,
                number,
                image.Slice(data, size),
                (flags & DoubleDensityFlag) != 0,
                Mark(flags))
            {
                CrcError = (flags & ErrorFlag) != 0
            };

            disk.Add(track, side, sector);
        }

        return disk;
    }

    /// <summary>
    ///  Writes a disk as JV3, listing what JV3 cannot hold of it.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        FloppyLosses losses = new();
        List<(int Cylinder, int Side, FloppySector Sector)> sectors = [];
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> track) in disk.Tracks())
        {
            foreach (FloppySector sector in track)
            {
                if (sector.Track != cylinder || sector.Side != side)
                {
                    losses.Add("Sector IDs naming another track or side", cylinder);
                }

                if (sector.DoubleDensity && sector.DataAddressMark is not (0xFB or 0xF8))
                {
                    losses.Add("Double-density data address marks other than $FB and $F8", cylinder);
                }

                // JV3's flags size a sector at 128 to 1024 bytes; a larger one, as the 8271 makes, has no entry.
                if (Array.IndexOf(s_sizes, sector.Data.Length) < 0)
                {
                    losses.Add("Sectors of more than 1024 bytes", cylinder);
                    continue;
                }

                if (sectors.Count == MaximumSectors)
                {
                    losses.Add($"Sectors past the {MaximumSectors} that two JV3 tables list.");
                    continue;
                }

                sectors.Add((cylinder, side, sector));
            }
        }

        return new(Tables(sectors, disk.IsWriteProtected), losses.ToList());
    }

    /// <summary>
    ///  Writes a disk as JV3, which must hold all of it.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The file's bytes.</returns>
    /// <exception cref="InvalidOperationException">JV3 cannot hold all of the disk.</exception>
    public static byte[] Write(FloppyDisk disk)
    {
        EncodedImage encoded = Encode(disk);
        return encoded.IsLossless
            ? encoded.Bytes
            : throw new InvalidOperationException($"JV3 cannot hold all of the disk: {string.Join(" ", encoded.Losses)}");
    }

    /// <summary>
    ///  Patches only changed sectors into an existing JV3, preserving its table holes and trailing bytes.
    /// </summary>
    /// <param name="disk">The disk with changed sectors.</param>
    /// <param name="image">The original image.</param>
    /// <param name="mends">Whether a sector with a bad checksum may become one with a good one, with new data.</param>
    /// <returns>The patched image.</returns>
    /// <exception cref="InvalidDataException">A sector is ambiguous, truncated or cannot be patched safely.</exception>
    public static byte[] Patch(FloppyDisk disk, ReadOnlySpan<byte> image, bool mends = false)
    {
        ArgumentNullException.ThrowIfNull(disk);
        FloppyDisk original = Read(image);
        byte[] result = image.ToArray();
        Dictionary<(int Track, int Side, int Sector), FloppySector> before = Unique(original);
        Dictionary<(int Track, int Side, int Sector), FloppySector> after = Unique(disk);
        if (before.Count != after.Count || before.Keys.Any(key => !after.ContainsKey(key)))
        {
            throw new InvalidDataException("The JV3 disk's sector identities changed.");
        }

        foreach ((int table, int entry, int data, int size, byte flags, byte track, byte number) in Walk(image))
        {
            int side = (flags & SideFlag) != 0 ? 1 : 0;
            (int Track, int Side, int Sector) key = (track, side, number);
            FloppySector was = before[key];
            FloppySector now = after[key];
            if (was.Data.Length != now.Data.Length || was.DoubleDensity != now.DoubleDensity)
            {
                throw new InvalidDataException($"JV3 sector {track}:{side}:{number} changed geometry.");
            }

            bool mended = mends && was.CrcError && !now.CrcError;
            if (was.CrcError != now.CrcError && !mended)
            {
                throw new InvalidDataException($"JV3 sector {track}:{side}:{number} changes its CRC error flag.");
            }

            if (!mended && was.Data.SequenceEqual(now.Data) && was.DataAddressMark == now.DataAddressMark) { continue; }
            if (was.CrcError && !mended)
            {
                throw new InvalidDataException($"JV3 sector {track}:{side}:{number} has a CRC error and cannot be overwritten.");
            }

            if (now.DoubleDensity && now.DataAddressMark is not (0xFB or 0xF8))
            {
                throw new InvalidDataException($"JV3 cannot hold double-density data mark ${now.DataAddressMark:X2}.");
            }

            int kept = mended ? flags & ~ErrorFlag : flags;
            if (now.DataAddressMark != was.DataAddressMark)
            {
                int mark = now.DoubleDensity ? (now.DataAddressMark == 0xFB ? 0 : 1) : 0xFB - now.DataAddressMark;
                kept = (kept & ~MarkMask) | (mark << 5);
            }

            result[table + (entry * 3) + 2] = (byte)kept;

            now.Data.CopyTo(result.AsSpan(data, size));
        }

        return result;
    }

    // Every slot owns data, including free slots before a live one; trailing free data may be absent.
    private static List<(int Table, int Entry, int Data, int Size, byte Flags, byte Track, byte Sector)> Walk(ReadOnlySpan<byte> image)
    {
        if (image.Length < TableSize) { throw new InvalidDataException("A JV3 image starts with a sector table."); }
        List<(int, int, int, int, byte, byte, byte)> entries = [];
        int offset = 0;
        for (int table = 0; table < 2 && offset + TableSize <= image.Length; table++)
        {
            int start = offset;
            offset += TableSize;
            int last = -1;
            for (int entry = 0; entry < EntriesPerTable; entry++)
            {
                if (image[start + (entry * 3)] != Free) { last = entry; }
            }

            for (int entry = 0; entry < EntriesPerTable; entry++)
            {
                int at = start + (entry * 3);
                byte track = image[at];
                byte flags = image[at + 2];
                if (track == Free)
                {
                    int freeSize = (flags & 0xFC) == 0xFC ? s_freeSizes[flags & SizeMask] : 256;
                    offset += freeSize;
                    if (offset > image.Length)
                    {
                        if (entry < last) { throw new InvalidDataException("A JV3 sector's data is truncated."); }
                        break;
                    }

                    continue;
                }

                int size = s_sizes[flags & SizeMask];
                if (offset + size > image.Length)
                {
                    throw new InvalidDataException("A JV3 sector's data is truncated.");
                }

                entries.Add((start, entry, offset, size, flags, track, image[at + 1]));
                offset += size;
            }
        }

        return entries;
    }

    private static Dictionary<(int Track, int Side, int Sector), FloppySector> Unique(FloppyDisk disk)
    {
        Dictionary<(int, int, int), FloppySector> sectors = [];
        foreach ((int track, int side, IReadOnlyList<FloppySector> found) in disk.Tracks())
        {
            foreach (FloppySector sector in found)
            {
                if (sector.Track != track || sector.Side != side)
                {
                    throw new InvalidDataException($"JV3 sector {track}:{side}:{sector.Sector} has a different ID.");
                }

                (int, int, int) key = (track, side, sector.Sector);
                if (!sectors.TryAdd(key, sector))
                {
                    throw new InvalidDataException($"JV3 sector {track}:{side}:{sector.Sector} is ambiguous.");
                }
            }
        }

        return sectors;
    }

    // The tables and their sectors' data, each entry where its sector lies.
    private static byte[] Tables(List<(int Cylinder, int Side, FloppySector Sector)> sectors, bool writeProtected)
    {
        using MemoryStream output = new();
        int written = 0;
        do
        {
            int count = Math.Min(EntriesPerTable, sectors.Count - written);
            byte[] table = new byte[TableSize];
            Array.Fill(table, Free);
            for (int entry = 0; entry < count; entry++)
            {
                (int cylinder, int side, FloppySector sector) = sectors[written + entry];
                table[entry * 3] = (byte)cylinder;
                table[(entry * 3) + 1] = sector.Sector;
                table[(entry * 3) + 2] = Flags(sector, side);
            }

            table[TableSize - 1] = writeProtected ? (byte)0 : (byte)0xFF;
            output.Write(table);
            for (int entry = 0; entry < count; entry++) { output.Write(sectors[written + entry].Sector.Data); }
            written += count;
        }
        while (written < sectors.Count);

        return output.ToArray();
    }

    // Single density marks are $FB, $FA, $F9, $F8; double density has only $FB and $F8.
    private static byte Mark(byte flags)
    {
        int mark = (flags & MarkMask) >> 5;
        return (flags & DoubleDensityFlag) == 0 ? (byte)(0xFB - mark) : mark == 0 ? (byte)0xFB : (byte)0xF8;
    }

    private static byte Flags(FloppySector sector, int side)
    {
        int mark = sector.DoubleDensity ? (sector.DataAddressMark == 0xFB ? 0 : 1) : 0xFB - sector.DataAddressMark;
        int flags = (sector.DoubleDensity ? DoubleDensityFlag : 0)
            | (mark << 5)
            | (side != 0 ? SideFlag : 0)
            | (sector.CrcError ? ErrorFlag : 0)
            | Array.IndexOf(s_sizes, sector.Data.Length);

        return (byte)flags;
    }
}
