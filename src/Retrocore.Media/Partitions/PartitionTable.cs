// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Partitions;

/// <summary>
///  One scheme's table of a hard disk's partitions, read to list them or to be changed and written again.
/// </summary>
internal abstract class PartitionTable
{
    /// <summary>
    ///  The size of a disk's block.
    /// </summary>
    internal const int BlockSize = 512;

    /// <summary>
    ///  Creates a table with no partitions.
    /// </summary>
    /// <param name="blocks">The disk's blocks.</param>
    protected PartitionTable(int blocks) => Blocks = blocks;

    /// <summary>
    ///  Gets the scheme.
    /// </summary>
    internal abstract PartitionScheme Scheme { get; }

    /// <summary>
    ///  Gets or sets the number of the disk's blocks.
    /// </summary>
    internal int Blocks { get; set; }

    /// <summary>
    ///  Gets the partitions, in the table's order, without the free space.
    /// </summary>
    internal List<PartitionEntry> Entries { get; } = [];

    /// <summary>
    ///  Gets what does not read, which a reading of the image notes.
    /// </summary>
    internal List<string> Notes { get; } = [];

    /// <summary>
    ///  Gets the damage that nothing in the table says how to mend.
    /// </summary>
    internal List<string> Damage { get; } = [];

    /// <summary>
    ///  Gets the faults that writing the table again mends.
    /// </summary>
    internal List<string> Mendable { get; } = [];

    /// <summary>
    ///  Gets or sets why the table is only read though it is not damaged, or null.
    /// </summary>
    internal string? OnlyRead { get; set; }

    /// <summary>
    ///  Gets the kinds of volume that a partition can be formatted as.
    /// </summary>
    internal abstract IReadOnlyList<string> Kinds { get; }

    /// <summary>
    ///  Gets the most characters in a partition's name, or 0 when they have none.
    /// </summary>
    internal abstract int LongestName { get; }

    /// <summary>
    ///  Gets the most characters in a partition's type.
    /// </summary>
    internal abstract int LongestType { get; }

    /// <summary>
    ///  Gets the blocks that are the table's own and no partition's.
    /// </summary>
    internal abstract IEnumerable<BlockRun> Reserved { get; }

    /// <summary>
    ///  Gets what a partition is for.
    /// </summary>
    /// <param name="entry">The partition.</param>
    /// <returns>Its role.</returns>
    internal virtual PartitionRole RoleOf(PartitionEntry entry) => PartitionRole.Volume;

    /// <summary>
    ///  Gets the drive letter that the machine gives a partition.
    /// </summary>
    /// <param name="entry">The partition.</param>
    /// <returns>The letter, or null.</returns>
    internal virtual string? DriveOf(PartitionEntry entry) => null;

    /// <summary>
    ///  Reads a partition's volume.
    /// </summary>
    /// <param name="entry">The partition.</param>
    /// <param name="blocks">Its blocks.</param>
    /// <param name="container">Makes the image with the partition's blocks changed.</param>
    /// <param name="notes">Gets why a volume that is there does not open.</param>
    /// <returns>The volume, or null.</returns>
    internal abstract IMediaVolume? Open(
        PartitionEntry entry,
        ReadOnlySpan<byte> blocks,
        Func<byte[], byte[]> container,
        List<string> notes);

    /// <summary>
    ///  Gets whether a new volume can have the name of the one before it.
    /// </summary>
    /// <param name="kind">The kind.</param>
    /// <param name="name">The name.</param>
    /// <param name="others">The names of the disk's other volumes.</param>
    /// <returns>Whether it can.</returns>
    internal abstract bool Takes(string kind, string name, IReadOnlyCollection<string> others);

    /// <summary>
    ///  Makes an empty volume.
    /// </summary>
    /// <param name="kind">One of <see cref="Kinds"/>.</param>
    /// <param name="name">Its name, or null for one that says nothing.</param>
    /// <param name="blocks">Its blocks.</param>
    /// <param name="others">The names of the disk's other volumes.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="ArgumentException">The kind has no such name or size.</exception>
    internal abstract byte[] Format(string kind, string? name, int blocks, IReadOnlyCollection<string> others);

    /// <summary>
    ///  Makes an empty volume for a partition.
    /// </summary>
    /// <param name="entry">The partition, whose place a volume can need.</param>
    /// <param name="kind">One of <see cref="Kinds"/>.</param>
    /// <param name="name">Its name, or null for one that says nothing.</param>
    /// <param name="others">The names of the disk's other volumes.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="ArgumentException">The kind has no such name or size.</exception>
    internal virtual byte[] Format(PartitionEntry entry, string kind, string? name, IReadOnlyCollection<string> others) =>
        Format(kind, name, (int)entry.Length, others);

    /// <summary>
    ///  Gives a partition the type that goes with what is in it.
    /// </summary>
    /// <param name="entry">The partition.</param>
    /// <param name="kind">The kind of volume.</param>
    internal abstract void SetKind(PartitionEntry entry, string kind);

    /// <summary>
    ///  Gets the kind of volume that some bytes start with.
    /// </summary>
    /// <param name="blocks">The bytes.</param>
    /// <returns>The kind, which can be one that is not made here, or null.</returns>
    internal abstract string? KindOf(ReadOnlySpan<byte> blocks);

    /// <summary>
    ///  Gets whether a partition's type is one of a volume that Retrocore formats and resizes.
    /// </summary>
    /// <param name="entry">The partition.</param>
    /// <returns>Whether it is.</returns>
    internal abstract bool IsOwnType(PartitionEntry entry);

    /// <summary>
    ///  Says why a partition with some volume cannot have a type.
    /// </summary>
    /// <param name="entry">The partition.</param>
    /// <param name="type">The type.</param>
    /// <param name="kind">The kind of volume in it, or null.</param>
    /// <returns>Why not, or null when it can.</returns>
    internal abstract string? TypeProblem(PartitionEntry entry, string type, string? kind);

    /// <summary>
    ///  Finds room for a new partition and adds it.
    /// </summary>
    /// <param name="length">Its blocks, or null for all of the longest free run.</param>
    /// <param name="start">Its first block, or null for the first place with room.</param>
    /// <param name="kind">The kind of volume it is for.</param>
    /// <param name="within">The free run that it is to be in, or null for any.</param>
    /// <returns>The partition.</returns>
    /// <exception cref="IOException">There is no room for it on the disk or in the table.</exception>
    internal abstract PartitionEntry Add(int? length, int? start, string kind, BlockRun? within);

    /// <summary>
    ///  Gets whether the table's own rules let a partition be in some free blocks.
    /// </summary>
    /// <param name="entry">The partition.</param>
    /// <param name="blocks">The blocks, those of its root sector among them.</param>
    /// <returns>Whether they do.</returns>
    internal virtual bool CanBeAt(PartitionEntry entry, BlockRun blocks) => true;

    /// <summary>
    ///  Puts a partition that was moved in its place in the table's order.
    /// </summary>
    /// <param name="entry">The partition.</param>
    internal virtual void Moved(PartitionEntry entry)
    {
    }

    /// <summary>
    ///  Says that a partition has another length.
    /// </summary>
    /// <param name="entry">The partition.</param>
    /// <param name="length">Its new length.</param>
    internal virtual void SetLength(PartitionEntry entry, int length) => entry.Length = length;

    /// <summary>
    ///  Gets whether the machine starts from a partition.
    /// </summary>
    /// <param name="entry">The partition.</param>
    /// <param name="volume">Its volume, or null.</param>
    /// <param name="disk">The disk.</param>
    /// <returns>Whether it does.</returns>
    internal abstract bool Starts(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk);

    /// <summary>
    ///  Makes the machine start from a partition.
    /// </summary>
    /// <param name="entry">The partition.</param>
    /// <param name="volume">Its volume, or null.</param>
    /// <param name="disk">The disk.</param>
    /// <exception cref="InvalidDataException">It has nothing to start.</exception>
    internal abstract void StartFrom(PartitionEntry entry, IMediaVolume? volume, ReadOnlySpan<byte> disk);

    /// <summary>
    ///  Gets what a partition's or the disk's size or driver means for the machine.
    /// </summary>
    /// <param name="volumes">Each partition's volume.</param>
    /// <returns>What to say of it.</returns>
    internal abstract IEnumerable<string> Advice(IReadOnlyDictionary<PartitionEntry, IMediaVolume?> volumes);

    /// <summary>
    ///  Writes the table.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <exception cref="IOException">The table has no room, or no place for a partition where it is.</exception>
    internal abstract void Write(Span<byte> disk);

    /// <summary>
    ///  Gets the runs of blocks that no partition has.
    /// </summary>
    /// <returns>The runs, in order.</returns>
    internal List<BlockRun> Free()
    {
        IEnumerable<(long Start, long End)> taken =
        [
            .. Reserved.Select(run => ((long)run.Start, (long)run.End)),
            .. Entries.Select(entry => (entry.First, entry.End))
        ];

        List<BlockRun> free = [];
        long next = 0;
        foreach ((long start, long end) in taken.OrderBy(run => run.Start))
        {
            if (Math.Min(start, Blocks) > next)
            {
                free.Add(new((int)next, (int)(Math.Min(start, Blocks) - next)));
            }

            next = Math.Max(next, end);
        }

        if (next < Blocks) { free.Add(new((int)next, (int)(Blocks - next))); }
        return free;
    }

    /// <summary>
    ///  Refuses an edit that would put a partition over another or past the disk's end.
    /// </summary>
    /// <exception cref="IOException">It would.</exception>
    internal virtual void CheckLayout()
    {
        long end = 0;
        foreach (PartitionEntry entry in Entries.Where(entry => entry.Length != 0).OrderBy(entry => entry.First))
        {
            if (entry.First < end || Reserved.Any(run => entry.First < run.End && run.Start < entry.End))
            {
                throw new IOException($"The partition at block {entry.Start} would be over another.");
            }

            if (entry.End > Blocks)
            {
                throw new IOException($"The partition at block {entry.Start} would run past the disk's end.");
            }

            end = entry.End;
        }
    }

    /// <summary>
    ///  Finds the partitions that run past the disk's end or are over another.
    /// </summary>
    protected void FindMisplaced()
    {
        for (int index = 0; index < Entries.Count; index++)
        {
            PartitionEntry entry = Entries[index];
            if (entry.End > Blocks)
            {
                // What is there of one that was cut off still reads.
                entry.IsMisplaced = entry.Start >= Blocks;
                Damage.Add($"Partition {entry.Number} runs past the disk's end.");
            }

            if (!entry.IsMisplaced && Entries.Take(index).Any(other => !other.IsMisplaced && entry.First < other.End && other.First < entry.End))
            {
                entry.IsMisplaced = true;
                string over = $"Partition {entry.Number} is over another, so it is not read.";
                Damage.Add(over);
                Notes.Add(over);
            }
        }
    }

    /// <summary>
    ///  Gets a table's text, which ends at a zero or where its field does.
    /// </summary>
    /// <param name="field">The field.</param>
    /// <returns>The text.</returns>
    protected static string Text(ReadOnlySpan<byte> field)
    {
        int end = field.IndexOf((byte)0);
        return Encoding.Latin1.GetString(end < 0 ? field : field[..end]);
    }

    /// <summary>
    ///  Says that there is no room for a partition.
    /// </summary>
    /// <param name="length">Its blocks, or null for as many as there are.</param>
    /// <param name="start">Where it was to be, or null for anywhere.</param>
    /// <returns>The problem.</returns>
    protected IOException NoRoom(int? length, int? start)
    {
        int longest = Free().Select(run => run.Length).DefaultIfEmpty().Max();
        string room = longest == 0 ? "The disk has no free space." : $"Its longest free run has {Size(longest)}.";
        return new((length, start) switch
        {
            (_, { } place) => $"The partition does not fit at block {place}. {room}",
            ({ } blocks, _) => $"The disk has no free run of {Size(blocks)}. {room}",
            _ => "The disk has no free space for a partition."
        });
    }

    /// <summary>
    ///  Gives a size in words.
    /// </summary>
    /// <param name="blocks">The blocks.</param>
    /// <returns>The size in K, or in blocks when it is not a whole number of them.</returns>
    internal static string Size(long blocks) => blocks % 2 == 0 ? $"{blocks / 2:N0}K" : $"{blocks:N0} blocks";
}
