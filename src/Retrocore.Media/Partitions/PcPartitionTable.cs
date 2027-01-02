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
///   the start of the extended partition and whose length is zeros. Microsoft's <em>MS-DOS Partitioning Summary</em>
///   (Q69912) has the types of later versions: <c>06H</c>, a 16-bit volume of more than 32 MB from MS-DOS 4.0, and
///   <c>0FH</c>, Windows 95's extended partition, which is read and not changed.
///  </para>
///  <para>
///   DOS gives the letter C to the primary DOS partition, and D on to the logical drives in the chain's order.
///  </para>
///  <para>
///   Partitions are whole cylinders, as the reference says: each starts at a cylinder's first head, but for the one at
///   the disk's start, which starts at its second, after the master boot record's track, and a logical drive starts a
///   track after its boot record. The first DOS partition that is made is the primary one, and the rest are logical
///   drives in the extended partition, as FDISK makes them. An extended partition stays when its last logical drive
///   goes, as FDISK leaves it.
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
    private const string FatKind = "dos";
    private const string NarrowKind = "fat12";
    private const string WideKind = "fat16";

    // The letters C to Z.
    private const int MostDrives = 24;

    // The fewest sectors whose volume FORMAT gives a 16-bit table, from the Technical Reference's chapter 5.
    private const int WidePartition = 20740;

    // Where a volume's boot sector has the sectors before it.
    private const int HiddenAt = 0x1C;

    private PcDiskGeometry _geometry;

    // The extended partition's place in the master boot record, which its logical drives can have only some of.
    private (long First, long End)? _extended;

    // The first sector's code and signature, which an edit keeps.
    private byte[] _master = new byte[BlockSize];

    // The partitions that were moved, whose volumes' boot sectors say where they are from the master boot record.
    private readonly List<PartitionEntry> _moved = [];

    private PcPartitionTable(int blocks, PcDiskGeometry geometry)
        : base(blocks) => _geometry = geometry;

    /// <inheritdoc/>
    internal override PartitionScheme Scheme => PartitionScheme.Pc;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Kinds { get; } = [FatKind];

    /// <inheritdoc/>
    internal override int LongestName => 0;

    /// <inheritdoc/>
    internal override int LongestType => 2;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The first track is the master boot record's, and what is past the last whole cylinder that the BIOS reaches is no
    ///   partition's.
    ///  </para>
    /// </remarks>
    internal override IEnumerable<BlockRun> Reserved
    {
        get
        {
            long first = Entries.Where(entry => entry.Length != 0).Select(entry => entry.First).DefaultIfEmpty(Blocks).Min();
            long last = Entries.Select(entry => entry.End).Append(_extended?.End ?? 0).Append(Reach).Max();
            List<BlockRun> reserved = [new(0, (int)Math.Max(1, Math.Min(_geometry.SectorsPerTrack, first)))];
            if (last < Blocks) { reserved.Add(new((int)last, (int)(Blocks - last))); }
            return reserved;
        }
    }

    // The last whole cylinder's end that the disk has.
    private long Reach => Math.Min(_geometry.Sectors, Blocks / _geometry.CylinderSectors * _geometry.CylinderSectors);

    private int Cylinder => _geometry.CylinderSectors;

    private int Track => _geometry.SectorsPerTrack;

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

        int blocks = disk.Length / BlockSize;
        if (!isEmpty && !slots.Exists(slot => slot.Start < blocks)) { return null; }
        PcPartitionTable table = new(blocks, geometry: default) { _master = master.ToArray() };
        List<PcPartitionSlot> all = [.. slots];
        foreach (PcPartitionSlot slot in slots)
        {
            if (IsExtended(slot.Type))
            {
                table._extended ??= (slot.Start, slot.Start + slot.Length);
                if (slot.Type == ExtendedLba)
                {
                    table.OnlyRead ??= "The extended partition is of the type 0F, Windows 95's, so Retrocore does not change the table.";
                }

                table.Follow(disk, slot.Start, slot.Length, all);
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

        List<PartitionEntry> chain = table.Entries.FindAll(entry => entry.Root is not null);
        for (int index = 1; index < chain.Count; index++)
        {
            if (chain[index].Root <= chain[index - 1].Root)
            {
                table.OnlyRead ??= "The logical drives are not in the order of their places, so Retrocore does not change the table.";
            }
        }

        table._geometry = GeometryOf(master, all, blocks);
        table.FindMisplaced();
        return table;
    }

    /// <summary>
    ///  Makes the master boot record of a disk with no partitions, with Retrocore's program to start one.
    /// </summary>
    /// <param name="disk">The disk, whose first sector is zeros.</param>
    /// <param name="drives">The table of drives whose cylinders and heads the disk has.</param>
    /// <returns>The table.</returns>
    internal static PcPartitionTable Create(Span<byte> disk, PcDriveTable drives)
    {
        PcDiskGeometry geometry = PcDiskGeometry.For(disk.Length / BlockSize, drives);
        PcMasterBoot.Write(disk[..BlockSize], geometry, drives);
        return new(disk.Length / BlockSize, geometry) { _master = disk[..BlockSize].ToArray() };
    }

    // The drive of the table that Retrocore's master boot record names, or else the one whose heads and sectors the
    // entries' places give, or else the AT's drive of the disk's size.
    private static PcDiskGeometry GeometryOf(ReadOnlySpan<byte> master, List<PcPartitionSlot> slots, int blocks)
    {
        if (PcMasterBoot.DrivesOf(master) is { } drives) { return PcDiskGeometry.For(blocks, drives); }
        int heads = slots.Select(slot => slot.Heads).DefaultIfEmpty().Max();
        int track = slots.Select(slot => slot.SectorsPerTrack).DefaultIfEmpty().Max();
        return heads == 0 || track == 0 ? PcDiskGeometry.For(blocks, PcDriveTable.At) : PcDiskGeometry.Of(blocks, heads, track);
    }

    /// <summary>
    ///  Gets the cylinders, heads and sectors that a master boot record's entries were made for, when each one's places by
    ///  cylinder, head and sector agree with its sector numbers.
    /// </summary>
    /// <param name="master">The disk's first sector.</param>
    /// <param name="blocks">The disk's sectors.</param>
    /// <returns>The geometry, or null when the sector has no such table.</returns>
    internal static PcDiskGeometry? ShapeOf(ReadOnlySpan<byte> master, long blocks)
    {
        const int MostHeads = 255;
        const int UnknownCylinder = 1023;
        if (!IsSigned(master)) { return null; }
        List<PcPartitionSlot> slots = SlotsOf(master);
        if (slots.Count == 0 || !slots.TrueForAll(IsSound)) { return null; }
        int heads = slots.Max(slot => slot.Heads);
        int track = slots.Max(slot => slot.SectorsPerTrack);
        if (heads > MostHeads || track == 0) { return null; }
        for (int index = 0; index < Slots; index++)
        {
            ReadOnlySpan<byte> entry = master.Slice(TableAt + (index * EntrySize), EntrySize);
            if (entry[4] == 0) { continue; }
            long start = BinaryPrimitives.ReadUInt32LittleEndian(entry[8..]);
            long last = start + BinaryPrimitives.ReadUInt32LittleEndian(entry[12..]) - 1;
            if (!IsAt(entry[1..], start) || !IsAt(entry[5..], last)) { return null; }
        }

        // A drive of no table, whose partitions go past the last cylinder of one that is like it, has all its cylinders.
        // INT 13H keeps the last one for tests, so there are at least two.
        PcDiskGeometry geometry = PcDiskGeometry.Of(blocks, heads, track);
        return slots.Exists(slot => slot.Start + slot.Length > geometry.Sectors) || geometry.Cylinders < 2
            ? geometry with { Cylinders = (int)Math.Clamp(blocks / (heads * track), 2, UnknownCylinder + 1) }
            : geometry;

        // The head, the sector with the cylinder's high bits, and the cylinder. One that is past the last can't be said.
        bool IsAt(ReadOnlySpan<byte> place, long sector)
        {
            int cylinder = ((place[1] & 0xC0) << 2) | place[2];
            return cylinder == UnknownCylinder
                || (((((long)cylinder * heads) + place[0]) * track) + (place[1] & 0x3F) - 1 == sector);
        }
    }

    // Follows the extended DOS partition's chain.
    private void Follow(ReadOnlySpan<byte> disk, long extended, long length, List<PcPartitionSlot> all)
    {
        long end = extended + length;
        HashSet<long> seen = [];
        long? next = extended;
        while (next is { } root)
        {
            if (root >= Blocks || !seen.Add(root))
            {
                string why = root >= Blocks ? "past the disk's end" : "in it already";
                Problem($"The extended DOS partition leads to sector {root}, which is {why}.");
                return;
            }

            next = null;
            ReadOnlySpan<byte> sector = disk.Slice((int)(root * BlockSize), BlockSize);
            if (!IsSigned(sector))
            {
                Problem($"The extended DOS partition's boot record at sector {root} has no signature.");
                return;
            }

            bool isTaken = false;
            foreach (PcPartitionSlot slot in SlotsOf(sector))
            {
                all.Add(slot);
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
                Math.Max(entry[2] & 0x3F, entry[6] & 0x3F),
                Math.Max(entry[1], entry[5]) + 1));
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
    internal override string? KindOf(ReadOnlySpan<byte> blocks) => FatShape.Read(blocks, FatMedium.Other) switch
    {
        null => null,
        { IsWide: true } => WideKind,
        _ => NarrowKind
    };

    /// <inheritdoc/>
    internal override bool Takes(string kind, string name, IReadOnlyCollection<string> others) => false;

    /// <inheritdoc/>
    internal override byte[] Format(string kind, string? name, int blocks, IReadOnlyCollection<string> others) =>
        Format(new PartitionEntry { Length = blocks }, kind, name, others);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A volume's hidden sectors are those before it from its boot record: the master boot record's for a primary
    ///   partition, and its own for a logical drive, which DOS takes for a disk of its own.
    ///  </para>
    /// </remarks>
    internal override byte[] Format(PartitionEntry entry, string kind, string? name, IReadOnlyCollection<string> others) => name is null
        ? PcFormatter.Partition((int)Math.Min(entry.Length, int.MaxValue), entry.Start - (entry.Root ?? 0), _geometry.Heads, Track)
        : throw new ArgumentException("Retrocore gives a new DOS volume no label. DOS's LABEL gives it one.", nameof(name));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A 12-bit volume is of the type <c>01</c>, and a 16-bit one <c>04</c>, or <c>06</c> when it has more sectors than
    ///   DOS 3.30's 32 MB. A new volume's is by its partition's size, as FDISK gives it.
    ///  </para>
    /// </remarks>
    internal override void SetKind(PartitionEntry entry, string kind) => entry.Type = kind switch
    {
        NarrowKind => "01",
        _ when entry.Length > PcFormatter.MostPartition => "06",
        WideKind => "04",
        _ => entry.Length < WidePartition ? "01" : "04"
    };

    /// <inheritdoc/>
    internal override bool IsOwnType(PartitionEntry entry) => IsVolume(entry);

    /// <inheritdoc/>
    internal override string? TypeProblem(PartitionEntry entry, string type, string? kind)
    {
        if (type.Length != 2 || !type.All(character => char.IsAsciiDigit(character) || character is >= 'A' and <= 'F'))
        {
            return $"An IBM PC's partition has a type of two hexadecimal digits in capitals, as 04, not '{type}'.";
        }

        if (type == "00") { return "The type 00 says that an entry is empty."; }
        if (type is "05" or "0F") { return "An extended partition is made when a logical drive needs it."; }
        if (entry.Root is not null && type is not ("01" or "04" or "06"))
        {
            return "A logical drive is of the type 01, 04 or 06.";
        }

        return (kind, type) switch
        {
            (NarrowKind, "04" or "06") => "The volume has a 12-bit table, whose type is 01.",
            (WideKind, "01") => "The volume has a 16-bit table, whose type is 04, or 06 from DOS 4.0.",
            _ => null
        };
    }

    /// <inheritdoc/>
    internal override PartitionEntry Add(int? length, int? start, string kind, BlockRun? within)
    {
        List<BlockRun> free = Free();
        (long First, long End)? extended = Span();
        int primaries = Entries.Count(entry => entry.Root is null);
        bool hasDos = Entries.Exists(entry => entry.Root is null && IsVolume(entry));
        bool hasPlace = primaries + (extended is null ? 0 : 1) < Slots;
        IEnumerable<BlockRun> runs = length is null && start is null ? free.OrderByDescending(run => run.Length) : free;
        foreach (BlockRun run in runs.Where(run => within is not { } wanted || run == wanted))
        {
            bool isInside = extended is { } span && run.Start >= span.First && run.End <= span.End;
            bool touches = extended is { } edge && (run.Start == edge.End || run.End == edge.First);

            // The first DOS partition is the primary one, and the rest are logical drives, as FDISK makes them.
            if (!isInside && !hasDos && hasPlace && Fit(run, length, start, isLogical: false) is { } own && !IsInExtended(own))
            {
                return Insert(own, isLogical: false);
            }

            bool canChain = isInside || (extended is null ? hasPlace && hasDos : touches);
            if (canChain && Fit(run, length, start, isLogical: true) is { } logical && ReachesOver(logical) is null)
            {
                return Insert(logical, isLogical: true);
            }
        }

        throw free.Exists(run => Fit(run, length, start, isLogical: true) is not null)
            ? new IOException("The master boot record's four places are taken, or the extended partition would have a primary one inside it.")
            : NoRoom(length, start);
    }

    // Where a partition of whole cylinders fits in a free run: its first sector, after the master boot record's track or
    // its own boot record's, and its length; a volume of as much as DOS 3.30 takes when the length is not given.
    private BlockRun? Fit(BlockRun run, int? length, int? start, bool isLogical)
    {
        long cylinder;
        if (start is { } wanted)
        {
            cylinder = wanted / Cylinder * Cylinder;
            if (wanted != cylinder + Offset(cylinder, isLogical)) { return null; }
        }
        else
        {
            cylinder = run.Start / Cylinder * Cylinder;
            if (Taken(cylinder) < run.Start) { cylinder += Cylinder; }
        }

        // A logical drive's boot record is never the master boot record.
        if ((isLogical && cylinder == 0) || Taken(cylinder) < run.Start) { return null; }
        long blocks = cylinder + Offset(cylinder, isLogical);
        long last = Math.Min(run.End, Reach) / Cylinder * Cylinder;
        long end = length is { } size
            ? (blocks + size + Cylinder - 1) / Cylinder * Cylinder
            : Math.Min(last, Math.Max(cylinder + Cylinder, (blocks + PcFormatter.MostPartition) / Cylinder * Cylinder));

        return end <= last && end > blocks ? new((int)blocks, (int)(end - blocks)) : null;

        // The first sector that the partition takes: its boot record's, or its own.
        long Taken(long at) => isLogical ? at : at + Offset(at, isLogical);
    }

    // How far into its first cylinder a partition starts: a track at the disk's start, after the master boot record, and a
    // track for a logical drive, after its own boot record.
    private long Offset(long cylinder, bool isLogical) => cylinder == 0 || isLogical ? Track : 0;

    // Whether a place is in the extended partition, where only logical drives go.
    private bool IsInExtended(BlockRun place) => Span() is { } span && place.Start < span.End && span.First < place.End;

    // The primary partition that the extended one would have inside it, if it had this logical drive too.
    private PartitionEntry? ReachesOver(BlockRun place)
    {
        (long First, long End) span = Span() is { } now
            ? (Math.Min(now.First, place.Start - Track), Math.Max(now.End, place.End))
            : (place.Start - Track, place.End);

        return Entries.Find(entry => entry.Root is null && entry.First < span.End && span.First < entry.End);
    }

    // The extended partition's place: what the master boot record gave, and as far as its logical drives go.
    private (long First, long End)? Span()
    {
        List<PartitionEntry> chain = Entries.FindAll(entry => entry.Root is not null);
        if (chain.Count == 0) { return _extended; }
        long first = chain.Min(entry => entry.First);
        long end = chain.Max(entry => entry.End);
        return _extended is { } given ? (Math.Min(first, given.First), Math.Max(end, given.End)) : (first, end);
    }

    private PartitionEntry Insert(BlockRun place, bool isLogical)
    {
        PartitionEntry entry = new()
        {
            Start = place.Start,
            Length = place.Length,
            Root = isLogical ? place.Start - Track : null
        };

        SetKind(entry, FatKind);
        Place(entry);
        return entry;
    }

    // The primary partitions are before the logical drives, and those are in the order of their places.
    private void Place(PartitionEntry entry)
    {
        int index = entry.Root is { } root
            ? Entries.FindIndex(other => other.Root is { } next && next > root)
            : Entries.FindIndex(other => other.Root is not null);

        Entries.Insert(index >= 0 ? index : Entries.Count, entry);
    }

    /// <inheritdoc/>
    internal override bool CanBeAt(PartitionEntry entry, BlockRun blocks)
    {
        if (entry.Root is null) { return !IsInExtended(blocks); }
        List<PartitionEntry> others = Entries.FindAll(other => other.Root is not null && other != entry);
        long first = others.Select(other => other.First).Append(blocks.Start).Min();
        long end = others.Select(other => other.End).Append(blocks.End).Max();
        return !Entries.Exists(other => other.Root is null && other.First < end && first < other.End);
    }

    /// <inheritdoc/>
    internal override void Moved(PartitionEntry entry)
    {
        bool isLogical = entry.Root is not null;
        long cylinder = entry.Start / Cylinder * Cylinder;
        bool isAligned = entry.Start == cylinder + Offset(cylinder, isLogical)
            && (!isLogical || (cylinder != 0 && entry.Root == cylinder))
            && entry.End % Cylinder == 0;

        if (!isAligned)
        {
            throw new IOException(
                $"A partition is whole cylinders of {Cylinder} sectors. It starts {Track} sectors into one when it is at the disk's start, or is a logical drive, and at one's start otherwise.");
        }

        _moved.Add(entry);
        Entries.Remove(entry);
        Place(entry);
    }

    /// <inheritdoc/>
    internal override bool Starts(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk) =>
        (entry.Flags & Bootable) != 0 && StartProblem(entry, volume, disk) is null;

    /// <inheritdoc/>
    internal override void StartFrom(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk)
    {
        if (StartProblem(entry, volume, disk) is { } problem) { throw new InvalidDataException(problem); }
        foreach (PartitionEntry other in Entries) { other.Flags = (byte)(other.Flags & ~Bootable); }
        entry.Flags |= Bootable;
    }

    private static string? StartProblem(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk)
    {
        if (entry.Root is not null)
        {
            return "The master boot record starts a primary partition, and not a logical drive.";
        }

        if (volume is null) { return "The partition has no volume to start from."; }
        if (!PcMasterBoot.HasCode(disk[..BlockSize]))
        {
            return "The master boot record has no program to start a partition. FDISK puts DOS's there, and Retrocore its own on a table that it makes.";
        }

        return (entry.Start + 1) * BlockSize <= disk.Length && IsSigned(disk.Slice((int)(entry.Start * BlockSize), BlockSize))
            ? null
            : "The partition's first sector has no signature. DOS's FORMAT puts one there.";
    }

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

        if (Entries.Exists(entry => IsVolume(entry) && (entry.Type == "06" || entry.Length > PcFormatter.MostPartition)))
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
    internal override void CheckLayout()
    {
        base.CheckLayout();
        if (Span() is { } span && Entries.Find(entry => entry.Root is null && entry.First < span.End && span.First < entry.End) is { } inside)
        {
            throw new IOException($"The partition at sector {inside.Start} would be inside the extended one.");
        }

        if (Entries.Count(entry => entry.Root is null) + (Span() is null ? 0 : 1) > Slots)
        {
            throw new IOException("The master boot record's four places are taken.");
        }
    }

    /// <inheritdoc/>
    internal override void Write(Span<byte> disk)
    {
        Span<byte> master = disk[..BlockSize];
        _master.CopyTo(master);
        master.Slice(TableAt, Slots * EntrySize).Clear();
        Sign(master);
        int place = 0;
        foreach (PartitionEntry entry in Entries.Where(entry => entry.Root is null))
        {
            Describe(master, place++, entry.Flags, entry.Type, entry.Start, entry.Length, entry.Start, entry.End);
        }

        // A primary partition's volume counts the sectors before it from the disk's start, which DOS's boot sector adds to
        // find its files; a logical drive's from its own boot record, which moves with it.
        foreach (PartitionEntry entry in _moved.Where(entry => entry.Root is null && Entries.Contains(entry)))
        {
            Span<byte> volume = disk.Slice((int)(entry.Start * BlockSize), (int)(entry.Length * BlockSize));
            if (KindOf(volume) is not null)
            {
                BinaryPrimitives.WriteUInt32LittleEndian(volume[HiddenAt..], (uint)entry.Start);
            }
        }

        if (Span() is not { } span) { return; }
        Describe(master, place, 0, Hex(Extended), span.First, span.End - span.First, span.First, span.End);

        // The chain starts at the extended partition's start, with a boot record of no logical drive when the first
        // starts later.
        List<PartitionEntry> chain = [.. Entries.Where(entry => entry.Root is not null).OrderBy(entry => entry.Root)];
        long root = span.First;
        if (chain.Count == 0 || chain[0].Root != span.First)
        {
            Span<byte> head = Record(disk, root, sector: null);
            if (chain.Count != 0) { Link(head, chain[0]); }
        }

        for (int index = 0; index < chain.Count; index++)
        {
            PartitionEntry entry = chain[index];
            Span<byte> sector = Record(disk, entry.First, entry.Sector);
            Describe(sector, 0, 0, entry.Type, entry.Start - entry.First, entry.Length, entry.Start, entry.End);
            if (index + 1 < chain.Count) { Link(sector, chain[index + 1]); }
        }

        void Link(Span<byte> sector, PartitionEntry next) =>
            Describe(sector, 1, 0, Hex(Extended), next.First - span.First, 0, next.First, next.End);
    }

    // A boot record of the chain, with the code that it had, an empty table and the signature.
    private static Span<byte> Record(Span<byte> disk, long at, byte[]? sector)
    {
        Span<byte> record = disk.Slice((int)(at * BlockSize), BlockSize);
        if (sector is null) { record.Clear(); }
        else { sector.CopyTo(record); }
        record.Slice(TableAt, Slots * EntrySize).Clear();
        Sign(record);
        return record;
    }

    private static void Sign(Span<byte> record)
    {
        record[SignatureAt] = 0x55;
        record[SignatureAt + 1] = 0xAA;
    }

    // An entry, whose heads, sectors and cylinders are where the partition is on the disk.
    private void Describe(Span<byte> record, int index, byte flags, string type, long start, long length, long first, long end)
    {
        Span<byte> entry = record.Slice(TableAt + (index * EntrySize), EntrySize);
        entry[0] = flags;
        (entry[1], entry[2], entry[3]) = _geometry.Place(first);
        entry[4] = Convert.ToByte(type, 16);
        (entry[5], entry[6], entry[7]) = _geometry.Place(end - 1);
        BinaryPrimitives.WriteUInt32LittleEndian(entry[8..], (uint)start);
        BinaryPrimitives.WriteUInt32LittleEndian(entry[12..], (uint)length);
    }
}
