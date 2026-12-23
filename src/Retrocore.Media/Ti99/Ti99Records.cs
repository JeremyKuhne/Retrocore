// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Ti99;

/// <summary>
///  The records of a TI-99/4A's file, in its contents as the disk's sectors have them.
/// </summary>
/// <remarks>
///  <para>
///   As section 6 of TI's <em>Software Specification for the 99/4 Disk Peripheral</em> has them. No record is in two
///   sectors. Each of variable length has its length before it, and <c>$FF</c> ends a sector's. The contents here end with
///   the last record, without the <c>$FF</c> after it.
///  </para>
/// </remarks>
public static class Ti99Records
{
    /// <summary>
    ///  What ends the records of variable length in a sector.
    /// </summary>
    internal const byte EndOfSector = 0xFF;

    private const int SectorSize = Ti99Directory.SectorSize;

    /// <summary>
    ///  Takes a file's records apart.
    /// </summary>
    /// <param name="type">The file's type, which is not a program.</param>
    /// <param name="contents">Its contents.</param>
    /// <returns>The records, or null when the contents are not whole records of the type.</returns>
    public static IReadOnlyList<ReadOnlyMemory<byte>>? Read(Ti99FileType type, ReadOnlyMemory<byte> contents)
    {
        if (type.RecordsPerSector == 0) { return null; }
        List<ReadOnlyMemory<byte>> records = [];
        for (int sector = 0; sector < contents.Length; sector += SectorSize)
        {
            ReadOnlyMemory<byte> bytes = contents[sector..Math.Min(sector + SectorSize, contents.Length)];
            bool isLast = sector + SectorSize >= contents.Length;
            if (!(type.IsVariable ? Variable(type, bytes, isLast, records) : Fixed(type, bytes, isLast, records)))
            {
                return null;
            }
        }

        return records;
    }

    /// <summary>
    ///  Puts records together as a file's contents. One of fixed length that is shorter is filled with spaces.
    /// </summary>
    /// <param name="type">The file's type, which is not a program.</param>
    /// <param name="records">The records, none longer than the type's.</param>
    /// <returns>The contents.</returns>
    public static byte[] Write(Ti99FileType type, IEnumerable<byte[]> records)
    {
        ArgumentNullException.ThrowIfNull(records);
        List<byte> contents = [];
        int inSector = 0;
        foreach (byte[] record in records)
        {
            if (type.IsVariable)
            {
                // The sector keeps a byte for its end.
                if (inSector + 1 + record.Length >= SectorSize)
                {
                    contents.Add(EndOfSector);
                    Fill();
                }

                contents.Add((byte)record.Length);
                contents.AddRange(record);
                inSector += record.Length + 1;
                continue;
            }

            if (inSector + type.RecordLength > SectorSize) { Fill(); }
            contents.AddRange(record);
            for (int index = record.Length; index < type.RecordLength; index++)
            {
                contents.Add((byte)' ');
            }

            inSector += type.RecordLength;
        }

        return [.. contents];

        void Fill()
        {
            while (contents.Count % SectorSize != 0) { contents.Add(0); }
            inSector = 0;
        }
    }

    /// <summary>
    ///  Gets where the last sector's records of variable length end, whether the contents have what ends them or not.
    /// </summary>
    /// <param name="contents">The contents.</param>
    /// <returns>The place in the sector.</returns>
    internal static int EndOf(ReadOnlySpan<byte> contents)
    {
        if (contents.Length % SectorSize != 0 || contents.IsEmpty)
        {
            return contents.Length % SectorSize;
        }

        ReadOnlySpan<byte> last = contents[^SectorSize..];
        int offset = 0;
        while (offset < SectorSize - 1 && last[offset] != EndOfSector)
        {
            offset += last[offset] + 1;
        }

        return Math.Min(offset, SectorSize - 1);
    }

    private static bool Variable(Ti99FileType type, ReadOnlyMemory<byte> bytes, bool isLast, List<ReadOnlyMemory<byte>> records)
    {
        ReadOnlySpan<byte> sector = bytes.Span;
        int offset = 0;
        while (offset < sector.Length && sector[offset] != EndOfSector)
        {
            int length = sector[offset];
            if (length > type.RecordLength || offset + 1 + length > sector.Length) { return false; }
            records.Add(bytes.Slice(offset + 1, length));
            offset += length + 1;
        }

        // The contents end where the last sector's records do, with room for what ends them.
        return isLast && sector.Length < SectorSize ? offset == sector.Length : offset < sector.Length;
    }

    private static bool Fixed(Ti99FileType type, ReadOnlyMemory<byte> bytes, bool isLast, List<ReadOnlyMemory<byte>> records)
    {
        int count = Math.Min(type.RecordsPerSector, bytes.Length / type.RecordLength);
        for (int record = 0; record < count; record++)
        {
            records.Add(bytes.Slice(record * type.RecordLength, type.RecordLength));
        }

        return !isLast || bytes.Length == SectorSize || bytes.Length == count * type.RecordLength;
    }
}
