// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Media.Fat;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Partitions;

/// <summary>
///  The partitions of an Atari hard disk, as Atari's driver, AHDI, and its HDX keep them in the disk's root sector.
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
///  <para>
///   An edit writes the descriptions and the whole chain anew, as every link's place is from the extended partition's
///   start, which can change. Nothing else of the root sectors changes but the disk's size in the first, and the last word
///   of one that TOS runs: it does when the sector's words add up to <c>$1234</c>, which that word keeps so.
///  </para>
/// </remarks>
internal sealed class AhdiPartitionTable : PartitionTable
{
    /// <summary>
    ///  The size from which a partition is a big one, in sectors.
    /// </summary>
    internal const int BigPartition = 16 * 1024 * 1024 / BlockSize;

    /// <summary>
    ///  The last word of a boot sector, which makes the sector add up.
    /// </summary>
    internal const int SumAt = 0x1FE;

    // The root sector's fields: the disk's sectors, the descriptions, and the list of bad sectors.
    private const int SizeAt = 0x1C2;
    private const int DescriptionsAt = 0x1C6;
    private const int DescriptionSize = 12;
    private const int Descriptions = 4;
    private const int BadListAt = 0x1F6;

    private const byte Exists = 1;
    private const byte Starting = 0x80;
    private const string Extended = "XGM";
    private const string Regular = "GEM";
    private const string Big = "BGM";
    private const string FatKind = "fat";

    // GEMDOS has drives C to P for hard disks.
    private const int MostDrives = 14;

    // The words of a sector that TOS runs add up to this.
    private const ushort Runs = 0x1234;

    // The bad sectors' list, whose first block an empty one's checksum alone is in.
    private BlockRun _badList;
    private bool _hasBadSectors;

    private AhdiPartitionTable(int blocks)
        : base(blocks)
    {
    }

    /// <inheritdoc/>
    internal override PartitionScheme Scheme => PartitionScheme.Atari;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Kinds { get; } = [FatKind];

    /// <inheritdoc/>
    internal override int LongestName => 0;

    /// <inheritdoc/>
    internal override int LongestType => 3;

    /// <inheritdoc/>
    internal override IEnumerable<BlockRun> Reserved => _badList.Length == 0 ? [new(0, 1)] : [new(0, 1), _badList];

    /// <summary>
    ///  Reads a disk's root sector and the chain of its extended partition.
    /// </summary>
    /// <param name="disk">The disk's sectors.</param>
    /// <returns>The table, or null when the disk has no such root sector.</returns>
    internal static AhdiPartitionTable? Read(ReadOnlySpan<byte> disk)
    {
        if (disk.Length < 2 * BlockSize || disk.Length % BlockSize != 0) { return null; }
        AhdiPartitionTable table = new(disk.Length / BlockSize);
        List<PartitionEntry> root = DescriptionsOf(disk);

        // A disk whose last partition was deleted has its size and nothing else, and one can have other systems' alone.
        bool isAtaris = root.Exists(IsVolume) || Long(disk, SizeAt) == table.Blocks;
        bool isSound = root.TrueForAll(part => part.Start != 0 && part.Length != 0 && part.Type.All(char.IsAsciiLetterOrDigit));
        if (!isAtaris || !isSound) { return null; }
        uint badStart = Long(disk, BadListAt);
        uint badCount = Long(disk, BadListAt + 4);
        if (badStart != 0 && badCount != 0 && badStart + (long)badCount <= table.Blocks)
        {
            table._badList = new((int)badStart, (int)badCount);

            // An empty list has only the byte that makes its bytes add up to $A5.
            ReadOnlySpan<byte> bad = disk.Slice(table._badList.Start * BlockSize, BlockSize);
            table._hasBadSectors = bad[..3].ContainsAnyExcept((byte)0) || bad[4..].ContainsAnyExcept((byte)0);
        }

        foreach (PartitionEntry part in root)
        {
            if (part.Type == Extended)
            {
                table.Follow(disk, part.Start);
                continue;
            }

            table.Take(part.Start, part, root: null, disk[..BlockSize]);
            if (!IsVolume(part)) { table.Notes.Add($"A partition of the kind {part.Type} is not read."); }
        }

        if (root.Count(part => part.Type == Extended) > 1)
        {
            table.Damage.Add("The disk has two extended partitions.");
        }

        List<PartitionEntry> chain = table.Entries.FindAll(entry => entry.Root is not null);
        for (int index = 1; index < chain.Count; index++)
        {
            if (chain[index].Root <= chain[index - 1].Root)
            {
                table.OnlyRead ??= "The partitions of the extended one are not in the order of their places, so Retrocore does not change the table.";
            }
        }

        if (chain.Count != 0 && table.Entries[0].Root is not null)
        {
            table.OnlyRead ??= "The extended partition is before the ordinary ones, so Retrocore does not change the table.";
        }

        table.FindMisplaced();
        return table;
    }

    /// <summary>
    ///  Makes the root sector of a disk with no partitions.
    /// </summary>
    /// <param name="disk">
    ///  The disk, whose first two sectors are zeros. It makes the list of bad sectors too, with none in it.
    /// </param>
    /// <returns>The table.</returns>
    internal static AhdiPartitionTable Create(Span<byte> disk)
    {
        const byte BadListSum = 0xA5;
        AhdiPartitionTable table = new(disk.Length / BlockSize)
        {
            _badList = new(1, 1)
        };

        BinaryPrimitives.WriteInt32BigEndian(disk[BadListAt..], 1);
        BinaryPrimitives.WriteInt32BigEndian(disk[(BadListAt + 4)..], 1);
        disk[BlockSize + 3] = BadListSum;
        return table;
    }

    private void Follow(ReadOnlySpan<byte> disk, long extended)
    {
        HashSet<long> seen = [];
        long? next = extended;
        while (next is { } root)
        {
            if (root >= Blocks || !seen.Add(root))
            {
                string why = root >= Blocks ? "past the disk's end" : "in it already";
                string problem = $"The extended partition leads to sector {root}, which is {why}.";
                Notes.Add(problem);
                Damage.Add(problem);
                return;
            }

            next = null;
            ReadOnlySpan<byte> sector = disk.Slice((int)(root * BlockSize), BlockSize);
            bool isTaken = false;
            foreach (PartitionEntry part in DescriptionsOf(sector))
            {
                if (part.Type == Extended) { next = extended + part.Start; }
                else if (IsVolume(part))
                {
                    if (isTaken) { Damage.Add($"The root sector at {root} has more than one partition."); }
                    if (part.Start == 0 || part.Length == 0)
                    {
                        Damage.Add($"The root sector at {root} has a partition with no place of its own.");
                    }

                    isTaken = true;
                    Take(root + part.Start, part, root, sector);
                }
                else
                {
                    Damage.Add($"The root sector at {root} has a partition of the kind {part.Type}.");
                }
            }
        }
    }

    private void Take(long start, PartitionEntry part, long? root, ReadOnlySpan<byte> sector)
    {
        if (start + part.Length > Blocks)
        {
            Notes.Add($"The partition at sector {start} runs past the disk's end.");
        }

        Entries.Add(new()
        {
            Number = Entries.Count + 1,
            Type = part.Type,
            Start = start,
            Length = part.Length,
            Flags = part.Flags,
            Root = root,
            Sector = sector.ToArray()
        });
    }

    private static bool IsVolume(PartitionEntry entry) => entry.Type is Regular or Big;

    // The descriptions in a root sector of the partitions that exist.
    private static List<PartitionEntry> DescriptionsOf(ReadOnlySpan<byte> root)
    {
        List<PartitionEntry> parts = [];
        for (int index = 0; index < Descriptions; index++)
        {
            ReadOnlySpan<byte> part = root.Slice(DescriptionsAt + (index * DescriptionSize), DescriptionSize);
            if ((part[0] & Exists) == 0) { continue; }
            parts.Add(new()
            {
                Flags = part[0],
                Type = Encoding.Latin1.GetString(part.Slice(1, 3)),
                Start = Long(part, 4),
                Length = Long(part, 8)
            });
        }

        return parts;
    }

    /// <inheritdoc/>
    internal override string? DriveOf(PartitionEntry entry)
    {
        int drive = IsVolume(entry) ? Entries.FindAll(IsVolume).IndexOf(entry) : -1;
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
        FatVolume? volume = FatVolume.Read(blocks, FatMedium.Partition, container);
        if (volume is null) { notes.Add($"The partition at sector {entry.Start} has no volume that reads."); }
        return volume;
    }

    /// <inheritdoc/>
    internal override string? KindOf(ReadOnlySpan<byte> blocks) =>
        FatShape.Read(blocks, FatMedium.Partition) is null ? null : FatKind;

    /// <inheritdoc/>
    internal override bool Takes(string kind, string name, IReadOnlyCollection<string> others) => false;

    /// <inheritdoc/>
    internal override byte[] Format(string kind, string? name, int blocks, IReadOnlyCollection<string> others) => name is null
        ? FatFormatter.Partition(blocks)
        : throw new ArgumentException("Retrocore gives an Atari ST's partition no name.", nameof(name));

    /// <inheritdoc/>
    internal override void SetKind(PartitionEntry entry, string kind) => entry.Type = entry.Length < BigPartition ? Regular : Big;

    /// <inheritdoc/>
    internal override bool IsOwnType(PartitionEntry entry) => IsVolume(entry);

    /// <inheritdoc/>
    internal override string? TypeProblem(PartitionEntry entry, string type, string? kind)
    {
        if (type.Length != 3 || !type.All(char.IsAsciiLetterOrDigit))
        {
            return $"An Atari ST's partition has a type of three letters or digits, not '{type}'.";
        }

        if (type == Extended)
        {
            return "An extended partition is made when more than four partitions need it.";
        }

        string fits = entry.Length < BigPartition ? Regular : Big;
        if (type is Regular or Big)
        {
            return type == fits ? null : $"A partition {(fits == Regular ? "under" : "from")} 16 MB is a {fits} one.";
        }

        return entry.Root is null ? null : $"A partition in the extended one is {Regular} or {Big}.";
    }

    /// <inheritdoc/>
    internal override PartitionEntry Add(int? length, int? start, string kind, BlockRun? within)
    {
        List<BlockRun> free = Free();
        int primaries = Entries.Count(entry => entry.Root is null);
        bool isExtended = primaries != Entries.Count;

        // The extended partition takes one of the four places.
        bool hasPlace = primaries + (isExtended ? 1 : 0) < Descriptions;
        IEnumerable<BlockRun> runs = length is null && start is null ? free.OrderByDescending(run => run.Length) : free;
        foreach (BlockRun run in runs.Where(run => within is not { } wanted || run == wanted))
        {
            BlockRun? alone = Fit(run, length, start, before: 0);
            BlockRun? chained = Fit(run, length, start, before: 1);
            bool canChain = chained is { } place && primaries != 0 && (isExtended || hasPlace) && ReachesOver(place) is null;

            // The last of the four places is the first of an extended partition when there is room for another after it.
            bool isLast = !isExtended && primaries == Descriptions - 1 && free.Sum(each => each.Length) > (alone?.Length ?? 0);
            if (canChain && (isExtended || isLast)) { return Insert(chained ?? default, isChained: true); }
            if (alone is { } own && hasPlace && !IsInside(own)) { return Insert(own, isChained: false); }
        }

        bool fits = free.Exists(run => Fit(run, length, start, before: 1) is not null);
        throw fits
            ? new IOException("The root sector's four places are taken, and an extended partition here would have an ordinary one inside it.")
            : NoRoom(length, start);
    }

    /// <inheritdoc/>
    internal override bool CanBeAt(PartitionEntry entry, BlockRun blocks)
    {
        // No ordinary partition is between the extended one's.
        (long First, long End, bool IsChained)[] places =
        [
            .. Entries.Select(each => each == entry
                ? (blocks.Start, blocks.End, each.Root is not null)
                : (each.First, each.End, each.Root is not null))
        ];

        if (!Array.Exists(places, place => place.IsChained)) { return true; }
        long first = places.Where(place => place.IsChained).Min(place => place.First);
        long end = places.Where(place => place.IsChained).Max(place => place.End);
        return !Array.Exists(places, place => !place.IsChained && place.First < end && first < place.End);
    }

    // Where a partition fits in a free run, when a sector before it is needed or not.
    private static BlockRun? Fit(BlockRun run, int? length, int? start, int before)
    {
        int first = start ?? run.Start + before;
        long room = run.End - (long)first;
        long blocks = length ?? Math.Min(room, FatFormatter.MostPartition);
        return blocks > 0 && blocks <= room && first >= run.Start + before ? new(first, (int)blocks) : null;
    }

    // The ordinary partition that an extended one would have inside it, if it had this place too.
    private PartitionEntry? ReachesOver(BlockRun place)
    {
        IEnumerable<PartitionEntry> chain = Entries.Where(entry => entry.Root is not null);
        long first = chain.Select(entry => entry.First).Append(place.Start - 1).Min();
        long end = chain.Select(entry => entry.End).Append(place.End).Max();
        return Entries.Find(entry => entry.Root is null && entry.Start < end && first < entry.End);
    }

    private bool IsInside(BlockRun place)
    {
        List<PartitionEntry> chain = Entries.FindAll(entry => entry.Root is not null);
        return chain.Count != 0 && place.Start < chain.Max(entry => entry.End) && chain.Min(entry => entry.First) < place.End;
    }

    private PartitionEntry Insert(BlockRun place, bool isChained)
    {
        PartitionEntry entry = new()
        {
            Start = place.Start,
            Length = place.Length,
            Root = isChained ? place.Start - 1 : null,
            Flags = Exists
        };

        SetKind(entry, FatKind);
        Place(entry);
        return entry;
    }

    // An ordinary partition is before the extended one's, and those are in the order of their places.
    private void Place(PartitionEntry entry)
    {
        int next = Entries.FindIndex(other => other.Root is { } root && (entry.Root is null || root > entry.Root));
        int last = Entries.FindLastIndex(other => other.Root is not null);
        Entries.Insert(next >= 0 ? next : entry.Root is not null && last >= 0 ? last + 1 : Entries.Count, entry);
    }

    /// <inheritdoc/>
    internal override void Moved(PartitionEntry entry)
    {
        if (entry.Root is null) { return; }
        Entries.Remove(entry);
        Place(entry);
    }

    /// <inheritdoc/>
    internal override bool Starts(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk) =>
        entry == Entries.Find(each => (each.Flags & Starting) != 0) && StartProblem(entry, volume, disk) is null;

    /// <inheritdoc/>
    internal override void StartFrom(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk)
    {
        if (StartProblem(entry, volume, disk) is { } problem) { throw new InvalidDataException(problem); }
        foreach (PartitionEntry other in Entries) { other.Flags = (byte)(other.Flags & ~Starting); }
        entry.Flags |= Starting;
    }

    private static string? StartProblem(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk)
    {
        const string Install = "Atari's HINSTALL.PRG puts it there.";
        if (volume is null) { return "The partition has no volume to start from."; }
        if (entry.Root is not null)
        {
            return "An Atari ST does not start from a partition in the extended one.";
        }

        if (!IsRun(disk)) { return $"The disk's root sector has no start code. {Install}"; }
        return IsRun(disk[((int)entry.Start * BlockSize)..]) ? null : $"The partition's first sector has no start code. {Install}";
    }

    /// <inheritdoc/>
    internal override IEnumerable<string> Advice(IReadOnlyDictionary<PartitionEntry, IMediaVolume?> volumes)
    {
        const int Megabyte = 1024 * 1024 / BlockSize;
        int count = Entries.Count(IsVolume);
        long longest = Entries.Where(IsVolume).Select(entry => entry.Length).DefaultIfEmpty().Max();
        if (count > MostDrives)
        {
            yield return $"GEMDOS has letters for {MostDrives} of the disk's {count} partitions.";
        }

        if (longest > 512 * Megabyte)
        {
            yield return "TOS takes partitions of up to 512 MB, and before 1.04 of up to 256.";
        }
        else if (longest > 256 * Megabyte)
        {
            yield return "TOS before 1.04 takes partitions of up to 256 MB.";
        }

        if (_hasBadSectors)
        {
            yield return "The disk has a list of bad sectors, which Retrocore keeps but does not avoid.";
        }
    }

    /// <inheritdoc/>
    internal override void CheckLayout()
    {
        base.CheckLayout();
        List<PartitionEntry> chain = Entries.FindAll(entry => entry.Root is not null);
        if (chain.Count == 0) { return; }
        if (Entries[0].Root is not null)
        {
            throw new IOException("An ordinary partition has to come before the extended one. Delete those in the extended one first.");
        }

        if (Entries.Find(entry => entry.Root is null && entry.Start < chain[^1].End && chain[0].First < entry.End) is { } inside)
        {
            throw new IOException($"The partition at sector {inside.Start} would be inside the extended one.");
        }

        if (Entries.Count - chain.Count >= Descriptions)
        {
            throw new IOException("The root sector's four places are taken.");
        }
    }

    /// <inheritdoc/>
    internal override void Write(Span<byte> disk)
    {
        List<PartitionEntry> chain = Entries.FindAll(entry => entry.Root is not null);
        Span<byte> root = disk[..BlockSize];
        bool isRun = IsRun(root);
        BinaryPrimitives.WriteInt32BigEndian(root[SizeAt..], Blocks);
        root.Slice(DescriptionsAt, Descriptions * DescriptionSize).Clear();
        int place = 0;
        foreach (PartitionEntry entry in Entries)
        {
            if (entry.Root is null)
            {
                Describe(root, place++, entry.Flags, entry.Type, entry.Start, entry.Length);
            }
            else if (entry == chain[0])
            {
                Describe(root, place++, Exists, Extended, entry.First, chain[^1].End - entry.First);
            }
        }

        Seal(root, isRun);
        for (int index = 0; index < chain.Count; index++)
        {
            PartitionEntry entry = chain[index];
            Span<byte> sector = disk.Slice((int)entry.First * BlockSize, BlockSize);
            entry.Sector.CopyTo(sector);
            sector.Slice(DescriptionsAt, Descriptions * DescriptionSize).Clear();
            Describe(sector, 0, entry.Flags, entry.Type, entry.Start - entry.First, entry.Length);
            if (index + 1 == chain.Count) { continue; }
            PartitionEntry next = chain[index + 1];
            Describe(sector, 1, Exists, Extended, next.First - chain[0].First, next.End - next.First);
        }
    }

    private static void Describe(Span<byte> root, int index, byte flags, string type, long start, long length)
    {
        Span<byte> part = root.Slice(DescriptionsAt + (index * DescriptionSize), DescriptionSize);
        part[0] = flags;
        Encoding.Latin1.GetBytes(type, part[1..]);
        BinaryPrimitives.WriteUInt32BigEndian(part[4..], (uint)start);
        BinaryPrimitives.WriteUInt32BigEndian(part[8..], (uint)length);
    }

    /// <summary>
    ///  Gets whether TOS runs a sector.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether its words add up to what TOS looks for.</returns>
    internal static bool IsRun(ReadOnlySpan<byte> sector) => Sum(sector) == Runs;

    /// <summary>
    ///  Keeps a sector that was changed one that TOS runs, or one that it does not.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <param name="isRun">Whether TOS ran it before the change.</param>
    internal static void Seal(Span<byte> sector, bool isRun)
    {
        if (IsRun(sector) == isRun) { return; }
        Span<byte> last = sector[SumAt..];
        ushort word = BinaryPrimitives.ReadUInt16BigEndian(last);
        BinaryPrimitives.WriteUInt16BigEndian(last, (ushort)(isRun ? word + Runs - Sum(sector) : word + 1));
    }

    private static ushort Sum(ReadOnlySpan<byte> sector)
    {
        ushort sum = 0;
        for (int at = 0; at < BlockSize; at += 2) { sum += BinaryPrimitives.ReadUInt16BigEndian(sector[at..]); }
        return sum;
    }

    private static uint Long(ReadOnlySpan<byte> bytes, int offset) => BinaryPrimitives.ReadUInt32BigEndian(bytes[offset..]);
}
