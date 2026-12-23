// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Fat;

/// <summary>
///  Finds the partitions of an Atari hard disk, as Atari's driver, AHDI, and its HDX keep them in the disk's root
///  sector.
/// </summary>
/// <remarks>
///  <para>
///   The root sector is as the <em>AHDI 3.00 Release Notes</em> (Atari, 4 May 1989), "Hard Disk Partitioning", describe
///   it: four descriptions of 12 bytes from <c>$1C6</c>, each with a flag byte whose bit 0 says that it is there, three
///   letters that say what it is, and where it starts and how long it is in 512-byte sectors, high byte first.
///   <c>GEM</c> and <c>BGM</c> are volumes, of less than 16 MB and more, and <c>XGM</c> an extended partition: a chain
///   of root sectors, each with a volume, whose place is from that root sector, and a link to the next, whose place is
///   from the start of the extended partition.
///  </para>
/// </remarks>
internal static class AhdiPartitions
{
    private const int SectorSize = 512;
    private const int First = 0x1C6;
    private const int Size = 12;
    private const int Count = 4;
    private const byte Exists = 1;
    private const string Extended = "XGM";

    /// <summary>
    ///  Reads the partitions.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="notes">Receives what does not read.</param>
    /// <returns>
    ///  Where each volume starts and its length, in bytes, or null when the disk has no such root sector.
    /// </returns>
    internal static IReadOnlyList<(int Start, int Length)>? Read(ReadOnlySpan<byte> disk, List<string> notes)
    {
        if (disk.Length < 2 * SectorSize || disk.Length % SectorSize != 0) { return null; }
        int sectors = disk.Length / SectorSize;
        List<(string Id, long Start, long Length)> root = Descriptions(disk);
        bool sound = root.Exists(part => IsVolume(part.Id))
            && root.TrueForAll(part => part.Start != 0 && part.Length != 0 && part.Id.All(char.IsAsciiLetterOrDigit));

        if (!sound) { return null; }

        List<(int Start, int Length)> found = [];
        foreach ((string id, long start, long length) in root)
        {
            if (id == Extended) { Follow(disk, start, found, notes); }
            else if (IsVolume(id)) { Add(start, length, sectors, found, notes); }
            else { notes.Add($"A partition of the kind {id} is not read."); }
        }

        return found;
    }

    private static void Follow(
        ReadOnlySpan<byte> disk,
        long extended,
        List<(int Start, int Length)> found,
        List<string> notes)
    {
        int sectors = disk.Length / SectorSize;
        HashSet<long> seen = [];
        long? next = extended;
        while (next is { } root)
        {
            if (root >= sectors || !seen.Add(root))
            {
                string why = root >= sectors ? "past the disk's end" : "in it already";
                notes.Add($"The extended partition leads to sector {root}, which is {why}.");
                return;
            }

            next = null;
            foreach ((string id, long start, long length) in Descriptions(disk[(int)(root * SectorSize)..]))
            {
                if (id == Extended) { next = extended + start; }
                else if (IsVolume(id)) { Add(root + start, length, sectors, found, notes); }
            }
        }
    }

    private static void Add(
        long start,
        long length,
        int sectors,
        List<(int Start, int Length)> found,
        List<string> notes)
    {
        if (start + length > sectors)
        {
            notes.Add($"The partition at sector {start} runs past the disk's end.");
            return;
        }

        found.Add(((int)start * SectorSize, (int)length * SectorSize));
    }

    private static bool IsVolume(string id) => id is "GEM" or "BGM";

    // The descriptions in a root sector of the partitions that exist.
    private static List<(string Id, long Start, long Length)> Descriptions(ReadOnlySpan<byte> root)
    {
        List<(string Id, long Start, long Length)> parts = [];
        for (int index = 0; index < Count; index++)
        {
            ReadOnlySpan<byte> part = root.Slice(First + (index * Size), Size);
            if ((part[0] & Exists) == 0) { continue; }
            parts.Add((
                Encoding.ASCII.GetString(part.Slice(1, 3)),
                BinaryPrimitives.ReadUInt32BigEndian(part[4..]),
                BinaryPrimitives.ReadUInt32BigEndian(part[8..])));
        }

        return parts;
    }
}
