// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Fat;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Partitions;

/// <summary>
///  The partitions of an IBM PC's fixed disk, as FDISK keeps them in the master boot record and, from DOS 3.30, the
///  extended DOS partition's chain of boot records.
/// </summary>
/// <remarks>
///  <para>
///   The tables are as the <em>IBM Disk Operating System Version 3.30 Technical Reference</em> (80X0945, 1987), chapter
///   9, "Fixed Disk Technical Information", describes them. The first sector ends with the signature <c>55AAH</c> and
///   has four entries of 16 bytes from <c>1BEH</c>: the boot indicator (<c>80H</c> to start from it), where it starts
///   as head, sector and cylinder, the system indicator, where it ends, and its first sector and its length, low word
///   first. <c>01H</c> is a DOS partition with a 12-bit file allocation table, <c>04H</c> one with a 16-bit table, and
///   <c>05H</c> the extended DOS partition: a chain of extended boot records, each with the signature, an entry for its
///   logical drive whose place is from that boot record, and one of type <c>05H</c> for the next, whose place is from
///   the start of the extended partition. Microsoft's <em>MS-DOS Partitioning Summary</em> (Q69912) has the types of
///   later versions: <c>06H</c>, a 16-bit volume of more than 32 MB from MS-DOS 4.0, and <c>0FH</c>, Windows 95's
///   extended partition.
///  </para>
///  <para>
///   DOS gives the letter C to the primary DOS partition, and D on to the logical drives in the chain's order.
///   Retrocore reads the table and the volumes in it, whose files can change; it does not change the table.
///  </para>
///  <para>
///   DOS tells a 12-bit table from a 16-bit one by its number of clusters (the Technical Reference's chapter 5). The
///   sources differ on where: <em>The MS-DOS Encyclopedia</em> (1988) has 16-bit tables from 4,087 clusters, and
///   Microsoft's FAT specification (fatgen103, 2000) from 4,085, which Retrocore uses. FORMAT makes none so near.
///  </para>
/// </remarks>
internal sealed class PcPartitionTable : PartitionTable
{
    // The table's place in a boot record, its entries, and the signature that ends every boot record.
    private const int TableAt = 0x1BE;
    private const int EntrySize = 16;
    private const int Slots = 4;
    private const int SignatureAt = 0x1FE;

    private const byte Bootable = 0x80;
    private const byte Narrow = 0x01;
    private const byte Wide = 0x04;
    private const byte Extended = 0x05;
    private const byte Big = 0x06;
    private const byte ExtendedLba = 0x0F;
    private const string FatKind = "fat";

    // The letters C to Z.
    private const int MostDrives = 24;

    // The most sectors that DOS 3.30's volume has, whose count has 16 bits.
    private const int MostSectors = ushort.MaxValue;

    private const string NotChanged = "Retrocore reads an IBM PC's partition table but does not change it.";

    // The blocks before the first partition, which DOS leaves to the master boot record: the first track.
    private int _reserved = 1;

    private PcPartitionTable(int blocks)
        : base(blocks)
    {
    }

    /// <inheritdoc/>
    internal override PartitionScheme Scheme => PartitionScheme.Pc;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Kinds { get; } = [FatKind];

    /// <inheritdoc/>
    internal override int LongestName => 0;

    /// <inheritdoc/>
    internal override int LongestType => 2;

    /// <inheritdoc/>
    internal override IEnumerable<BlockRun> Reserved => [new(0, _reserved)];

    /// <summary>
    ///  Reads a disk's master boot record and the chain of its extended DOS partition.
    /// </summary>
    /// <param name="disk">The disk's sectors.</param>
    /// <returns>The table, or null when the disk has no such master boot record.</returns>
    internal static PcPartitionTable? Read(ReadOnlySpan<byte> disk)
    {
        if (disk.Length < 2 * BlockSize || disk.Length % BlockSize != 0) { return null; }
        ReadOnlySpan<byte> master = disk[..BlockSize];
        if (!IsSigned(master)) { return null; }

        // A volume of the whole disk starts with its own boot sector, which has the signature too.
        if (FatShape.Read(disk, FatMedium.Other) is not null) { return null; }
        List<PcPartitionSlot> slots = SlotsOf(master);
        bool isEmpty = !master.Slice(TableAt, Slots * EntrySize).ContainsAnyExcept((byte)0);
        if (!isEmpty && (slots.Count == 0 || !slots.TrueForAll(IsSound))) { return null; }

        PcPartitionTable table = new(disk.Length / BlockSize);
        if (!isEmpty && !slots.Exists(slot => slot.Start < table.Blocks)) { return null; }
        int track = slots.Select(slot => slot.SectorsPerTrack).DefaultIfEmpty().Max();
        foreach (PcPartitionSlot slot in slots)
        {
            if (IsExtended(slot.Type))
            {
                track = Math.Max(track, table.Follow(disk, slot.Start, slot.Length));
                continue;
            }

            table.Take(slot.Start, slot, root: null, master);
            if (!IsVolume(slot.Type))
            {
                table.Notes.Add($"A partition of the type {Hex(slot.Type)} is not read.");
            }
        }

        if (slots.Count(slot => (slot.Flags & Bootable) != 0) > 1)
        {
            table.Damage.Add("More than one partition is marked to start from, which DOS's master boot record takes for an invalid table.");
        }

        if (slots.Count(slot => IsExtended(slot.Type)) > 1)
        {
            table.Damage.Add("The disk has two extended DOS partitions.");
        }

        long first = table.Entries.Where(entry => entry.Length != 0).Select(entry => entry.First).DefaultIfEmpty(table.Blocks).Min();
        table._reserved = (int)Math.Max(1, Math.Min(Math.Max(track, 1), first));
        table.OnlyRead = NotChanged;
        table.FindMisplaced();
        return table;
    }

    // Follows the extended DOS partition's chain, and gives the most sectors to a track that its entries say.
    private int Follow(ReadOnlySpan<byte> disk, long extended, long length)
    {
        long end = extended + length;
        int track = 0;
        HashSet<long> seen = [];
        long? next = extended;
        while (next is { } root)
        {
            if (root >= Blocks || !seen.Add(root))
            {
                string why = root >= Blocks ? "past the disk's end" : "in it already";
                Problem($"The extended DOS partition leads to sector {root}, which is {why}.");
                return track;
            }

            next = null;
            ReadOnlySpan<byte> sector = disk.Slice((int)(root * BlockSize), BlockSize);
            if (!IsSigned(sector))
            {
                Problem($"The extended DOS partition's boot record at sector {root} has no signature.");
                return track;
            }

            bool isTaken = false;
            foreach (PcPartitionSlot slot in SlotsOf(sector))
            {
                track = Math.Max(track, slot.SectorsPerTrack);
                if (IsExtended(slot.Type))
                {
                    if (next is not null)
                    {
                        Damage.Add($"The extended boot record at sector {root} leads to two others.");
                    }

                    next = extended + slot.Start;
                    continue;
                }

                if (isTaken)
                {
                    Damage.Add($"The extended boot record at sector {root} has more than one logical drive.");
                }

                if (slot.Start == 0 || slot.Length == 0)
                {
                    Damage.Add($"The extended boot record at sector {root} has a logical drive with no place of its own.");
                }

                isTaken = true;
                long start = root + slot.Start;
                if (start + slot.Length > end)
                {
                    Damage.Add($"The logical drive at sector {start} runs past the extended DOS partition's end.");
                }

                Take(start, slot, root, sector);
                if (!IsVolume(slot.Type))
                {
                    Notes.Add($"A logical drive of the type {Hex(slot.Type)} is not read.");
                }
            }
        }

        return track;

        void Problem(string problem)
        {
            Notes.Add(problem);
            Damage.Add(problem);
        }
    }

    private void Take(long start, PcPartitionSlot slot, long? root, ReadOnlySpan<byte> sector)
    {
        if (start + slot.Length > Blocks)
        {
            Notes.Add($"The partition at sector {start} runs past the disk's end.");
        }

        Entries.Add(new()
        {
            Number = Entries.Count + 1,
            Type = Hex(slot.Type),
            Start = start,
            Length = slot.Length,
            Flags = slot.Flags,
            Root = root,
            Sector = sector.ToArray()
        });
    }

    private static bool IsSigned(ReadOnlySpan<byte> sector) => sector[SignatureAt] == 0x55 && sector[SignatureAt + 1] == 0xAA;

    // An entry that the boot code would take: a boot indicator of 0 or 80H, and a place and a length.
    private static bool IsSound(PcPartitionSlot slot) => slot.Flags is 0 or Bootable && slot.Start != 0 && slot.Length != 0;

    private static bool IsExtended(byte type) => type is Extended or ExtendedLba;

    private static bool IsVolume(byte type) => type is Narrow or Wide or Big;

    private static bool IsVolume(PartitionEntry entry) => entry.Type is "01" or "04" or "06";

    private static string Hex(byte type) => $"{type:X2}";

    // The entries in a boot record that have a system indicator.
    private static List<PcPartitionSlot> SlotsOf(ReadOnlySpan<byte> record)
    {
        List<PcPartitionSlot> slots = [];
        for (int index = 0; index < Slots; index++)
        {
            ReadOnlySpan<byte> entry = record.Slice(TableAt + (index * EntrySize), EntrySize);
            if (entry[4] == 0) { continue; }

            // The sector's number is in the low six bits of the byte after the head's.
            slots.Add(new(
                entry[0],
                entry[4],
                BinaryPrimitives.ReadUInt32LittleEndian(entry[8..]),
                BinaryPrimitives.ReadUInt32LittleEndian(entry[12..]),
                Math.Max(entry[2] & 0x3F, entry[6] & 0x3F)));
        }

        return slots;
    }

    /// <inheritdoc/>
    internal override string? DriveOf(PartitionEntry entry)
    {
        List<PartitionEntry> lettered =
        [
            .. Entries.Where(each => each.Root is null && IsVolume(each)).Take(1),
            .. Entries.Where(each => each.Root is not null && IsVolume(each))
        ];

        int drive = lettered.IndexOf(entry);
        return drive is >= 0 and < MostDrives ? $"{(char)('C' + drive)}" : null;
    }

    /// <inheritdoc/>
    internal override IMediaVolume? Open(
        PartitionEntry entry,
        ReadOnlySpan<byte> blocks,
        Func<byte[], byte[]> container,
        List<string> notes)
    {
        if (!IsVolume(entry)) { return null; }

        // DOS tells a 12-bit table from a 16-bit one by the number of clusters, as the Technical Reference's chapter 5 says.
        FatVolume? volume = FatVolume.Read(blocks, FatMedium.Other, container);
        if (volume is null)
        {
            notes.Add($"The partition at sector {entry.Start} has no volume that reads.");
            return null;
        }

        string expected = entry.Type == "01" ? "FAT12" : "FAT16";
        if (volume.FileSystem != expected)
        {
            notes.Add($"The partition at sector {entry.Start} is of the type {entry.Type}, which is {expected}'s, and its volume is {volume.FileSystem}.");
        }

        return volume;
    }

    /// <inheritdoc/>
    internal override string? KindOf(ReadOnlySpan<byte> blocks) =>
        FatShape.Read(blocks, FatMedium.Other) is null ? null : FatKind;

    /// <inheritdoc/>
    internal override bool Takes(string kind, string name, IReadOnlyCollection<string> others) => false;

    /// <inheritdoc/>
    internal override byte[] Format(string kind, string? name, int blocks, IReadOnlyCollection<string> others) =>
        throw new NotSupportedException(NotChanged);

    /// <inheritdoc/>
    internal override void SetKind(PartitionEntry entry, string kind) => throw new NotSupportedException(NotChanged);

    /// <inheritdoc/>
    internal override bool IsOwnType(PartitionEntry entry) => IsVolume(entry);

    /// <inheritdoc/>
    internal override string? TypeProblem(PartitionEntry entry, string type, string? kind) => NotChanged;

    /// <inheritdoc/>
    internal override PartitionEntry Add(int? length, int? start, string kind, BlockRun? within) =>
        throw new NotSupportedException(NotChanged);

    /// <inheritdoc/>
    internal override bool Starts(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk) =>
        entry.Root is null
            && (entry.Flags & Bootable) != 0
            && volume is not null
            && (entry.Start + 1) * BlockSize <= disk.Length
            && IsSigned(disk.Slice((int)(entry.Start * BlockSize), BlockSize));

    /// <inheritdoc/>
    internal override void StartFrom(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk) =>
        throw new NotSupportedException(NotChanged);

    /// <inheritdoc/>
    internal override IEnumerable<string> Advice(IReadOnlyDictionary<PartitionEntry, IMediaVolume?> volumes)
    {
        List<PartitionEntry> primaries = Entries.FindAll(entry => entry.Root is null && IsVolume(entry));
        if (primaries.Count > 1)
        {
            yield return "FDISK makes one primary DOS partition on a disk, and DOS before 5.0 gives a letter to only one.";
        }

        if (Entries.Exists(entry => entry.Root is not null && IsVolume(entry)))
        {
            yield return "DOS before 3.30 has no extended DOS partition, and reads only drive C.";
        }

        if (Entries.Exists(entry => IsVolume(entry) && (entry.Type == "06" || entry.Length > MostSectors)))
        {
            yield return "DOS before 4.0 takes volumes of up to 32 MB, and no partition of the type 06.";
        }

        int lettered = Math.Min(1, primaries.Count) + Entries.Count(entry => entry.Root is not null && IsVolume(entry));
        if (lettered > MostDrives)
        {
            yield return $"DOS has letters for {MostDrives} of the disk's {lettered} volumes.";
        }
    }

    /// <inheritdoc/>
    internal override void Write(Span<byte> disk) => throw new NotSupportedException(NotChanged);
}
