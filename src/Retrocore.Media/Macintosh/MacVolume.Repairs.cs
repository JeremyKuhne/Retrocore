// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Macintosh;

internal abstract partial class MacVolume
{
    /// <summary>
    ///  Gets the number of the disk's block that the first allocation block starts with.
    /// </summary>
    protected abstract int FirstBlock { get; }

    /// <summary>
    ///  Gets how many allocation blocks there are, which are counted from 0 here on both file systems.
    /// </summary>
    protected abstract int AllocationBlocks { get; }

    /// <summary>
    ///  Gets the allocation blocks that a change to this copy of the volume doesn't free, as others have them too.
    /// </summary>
    protected HashSet<int> Kept { get; } = [];

    /// <summary>
    ///  Gets the disk's block that has the copy of the information, on a volume that has one: the last but one.
    /// </summary>
    protected Span<byte> InformationCopy => Image.AsSpan(CopyBlock * BlockSize, BlockSize);

    /// <summary>
    ///  Gets the number of that block.
    /// </summary>
    protected int CopyBlock => (Image.Length / BlockSize) - 2;

    /// <summary>
    ///  Gets whether the volume's map of blocks says that an allocation block is free.
    /// </summary>
    /// <param name="block">The block, from 0.</param>
    /// <returns>Whether it does.</returns>
    /// <exception cref="InvalidDataException">The image doesn't have the map.</exception>
    protected abstract bool IsFree(int block);

    /// <summary>
    ///  Says in the volume's map of blocks that an allocation block is free, or that something has it.
    /// </summary>
    /// <param name="block">The block, from 0.</param>
    /// <param name="free">Whether it is free.</param>
    protected abstract void Mark(int block, bool free);

    /// <summary>
    ///  Gets what has allocation blocks: the volume's own tables first, and then each file and any piece of no file.
    /// </summary>
    /// <returns>
    ///  Each one's path, or a name for what is no file, and its blocks, from 0. Some can be outside the volume.
    /// </returns>
    protected abstract IEnumerable<(string Path, SectorKind Kind, IEnumerable<int> Blocks)> Owners();

    /// <summary>
    ///  Says which of the disk's blocks have the volume's own tables, besides those that <see cref="Owners"/> has.
    /// </summary>
    /// <param name="map">Gets them.</param>
    protected abstract void MarkTables(SectorMapBuilder map);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The map is of the disk's blocks, which are smaller than what a file is given on most volumes. The information's
    ///   copy is in the last block but one.
    ///  </para>
    /// </remarks>
    public SectorMap Map()
    {
        int count = Image.Length / BlockSize;
        SectorMapBuilder map = new(count);
        for (int block = 0; block < count; block++) { map.Mark(block, SectorKind.Outside); }
        map.Mark(0, SectorKind.System);
        map.Mark(1, SectorKind.System);
        map.Mark(CopyBlock, SectorKind.Directory);
        for (int block = 0; block < AllocationBlocks; block++)
        {
            SectorKind kind = IsFree(block) ? SectorKind.Free : SectorKind.Used;
            foreach (int part in Parts(block)) { map.Mark(part, kind); }
        }

        map.Mark(2, SectorKind.Directory);
        MarkTables(map);
        foreach ((string path, SectorKind kind, IEnumerable<int> blocks) in Owners())
        {
            IReadOnlyList<string> owner = [path];
            foreach (int block in blocks.Where(block => block < AllocationBlocks))
            {
                // A table's block is the volume's own, but one that is said to be free is shown as any file's.
                foreach (int part in Parts(block))
                {
                    if (kind == SectorKind.Used || IsFree(block))
                    {
                        map.Claim(part, owner);
                    }
                    else
                    {
                        map.Mark(part, kind);
                    }
                }
            }
        }

        return new("block", HasTracks: false, PerTrack: 16, First: 0, BlockSize, map.Build());
    }

    /// <inheritdoc/>
    public byte[] ReadSector(int index)
    {
        SectorFiles.CheckSector(index, Image.Length / BlockSize);
        return Image.AsSpan(index * BlockSize, BlockSize).ToArray();
    }

    /// <inheritdoc/>
    public byte[] WriteSector(int index, ReadOnlySpan<byte> contents)
    {
        SectorFiles.CheckSector(index, Image.Length / BlockSize);
        SectorFiles.CheckSize(contents.Length, BlockSize);
        byte[] changed = [.. Image];
        contents.CopyTo(changed.AsSpan(index * BlockSize));
        return _container(changed);
    }

    /// <inheritdoc/>
    public bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public byte[] Mark(IReadOnlyList<int> sectors, bool free)
    {
        ArgumentNullException.ThrowIfNull(sectors);
        MacVolume work = Unchecked();
        foreach (int block in sectors.Select(AllocationBlockOf).Where(block => block >= 0).Distinct())
        {
            // One that is as wanted is left alone: an MFS map has where a file goes on for a block that is in use.
            if (work.IsFree(block) != free) { work.Mark(block, free); }
        }

        // Both file systems have the count of free blocks in one place.
        int count = Enumerable.Range(0, AllocationBlocks).Count(work.IsFree);
        BinaryPrimitives.WriteUInt16BigEndian(work.Information[34..], (ushort)count);
        return _container(work.Image);
    }

    /// <inheritdoc/>
    public bool KnowsEveryFile(bool exactly) =>
        Problems.Count == 0 && _files.Values.All(file => file.Entry.Problem is null) && CountsAgree(exactly);

    /// <summary>
    ///  Gets whether what the volume's tables count is there: files and directories, and each file's blocks.
    /// </summary>
    /// <param name="exactly">Whether a file must have no more blocks than are counted for it either.</param>
    /// <returns>Whether it is.</returns>
    protected abstract bool CountsAgree(bool exactly);

    /// <inheritdoc/>
    public bool CanSeparate(string path) => _files.TryGetValue(path, out (MediaFile Entry, MacFile File) found)
        && !found.Entry.Locked
        && KnowsEveryFile(exactly: false);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The file gets new blocks for both its forks. Nothing that is in use for anything is taken, whatever the map of
    ///   blocks says, so what files have is marked as in use first.
    ///  </para>
    /// </remarks>
    public byte[] Separate(string path)
    {
        (MediaFile entry, MacFile file) = Require(path);
        if (entry.Locked) { throw new IOException($"'{entry.Path}' is locked."); }
        Func<byte[]> data = Require(entry, file.Data);
        Func<byte[]> resources = Require(entry, file.Resources);
        if (!KnowsEveryFile(exactly: false))
        {
            throw new InvalidDataException("Not every file can be followed, so what is free is not known.");
        }

        MacVolume work = Unchecked();
        IReadOnlyList<SectorUse> uses = Map().Sectors;
        for (int block = 0; block < AllocationBlocks; block++)
        {
            foreach (SectorUse use in Parts(block).Select(part => uses[part]))
            {
                if (use.Kind == SectorKind.Free && use.Files.Count != 0 && work.IsFree(block))
                {
                    work.Mark(block, free: false);
                }

                if (use.Files.Count > 1 || use.Kind is not (SectorKind.Free or SectorKind.Used))
                {
                    work.Kept.Add(block);
                }
            }
        }

        MacFileContents copy = new(
            file.NameCodes.ToArray(),
            file.FinderInfo.ToArray(),
            Locked: false,
            file.Created,
            file.Modified,
            data(),
            resources());

        work.Put(ParentOf(entry.Path).Parent, entry.Path, copy);
        return Finish(work);
    }

    /// <summary>
    ///  Reports a file, or a table, with a block outside the volume, or with one block in two places, which no other
    ///  file's own copy would mend, or with a block of one of the volume's tables, as any change writes those. So are
    ///  allocation blocks that go on into the information's copy.
    /// </summary>
    protected void ReportBlocks()
    {
        if (AllocationBlockOf(CopyBlock) >= 0 && InformationCopy[..2].SequenceEqual(Information[..2]))
        {
            Report("Its blocks go on into the copy of its information.");
        }

        HashSet<int> tables = [];
        foreach ((string path, SectorKind kind, IEnumerable<int> blocks) in Owners())
        {
            HashSet<int> own = [];
            foreach (int block in blocks)
            {
                if (block < AllocationBlocks && own.Add(block)) { continue; }
                Report(block < AllocationBlocks
                    ? $"{path} has a block twice."
                    : $"{path} has a block that is outside the volume.");

                break;
            }

            if (own.Overlaps(tables)) { Report($"{path} has a block that one of the volume's own tables has too."); }
            if (kind != SectorKind.Used) { tables.UnionWith(own); }
        }
    }

    // Refuses to change a volume where it isn't certain which blocks are free.
    private void CheckBlocks()
    {
        if (ProblemOfBlocks() is { } problem)
        {
            throw new InvalidDataException($"The volume is damaged, so it is not changed. {problem}");
        }
    }

    // What has a block that something else has too, or that the volume says is free.
    private string? ProblemOfBlocks()
    {
        bool[] used = new bool[AllocationBlocks];
        foreach ((string path, _, IEnumerable<int> blocks) in Owners())
        {
            foreach (int block in blocks)
            {
                if (used[block] || IsFree(block))
                {
                    return $"{path} has a block that {(used[block] ? "something else has too" : "the volume says is free")}.";
                }

                used[block] = true;
            }
        }

        return null;
    }

    // The disk's blocks that an allocation block is.
    private IEnumerable<int> Parts(int block)
    {
        int size = (Space?.UnitBytes ?? BlockSize) / BlockSize;
        return Enumerable.Range(FirstBlock + (block * size), size);
    }

    // The allocation block that one of the disk's blocks is in, or -1.
    private int AllocationBlockOf(int part)
    {
        int size = (Space?.UnitBytes ?? BlockSize) / BlockSize;
        return part >= FirstBlock && (part - FirstBlock) / size is int block && block < AllocationBlocks ? block : -1;
    }
}
