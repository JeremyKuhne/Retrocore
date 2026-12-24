// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Macintosh;

internal abstract partial class MacVolume
{
    private const int TagSize = DiskCopyImage.TagSize;

    /// <summary>
    ///  Gets the tags of the disk's blocks, 12 bytes for each, or nothing for an image that doesn't have them.
    /// </summary>
    public ReadOnlyMemory<byte> Tags { get; init; }

    /// <summary>
    ///  Gets the number of the first file that isn't the volume's own.
    /// </summary>
    protected abstract uint FirstFile { get; }

    /// <summary>
    ///  Gets whether a file or directory has a number.
    /// </summary>
    /// <param name="number">The number.</param>
    /// <returns>Whether one has it.</returns>
    protected abstract bool HasNumber(uint number);

    /// <summary>
    ///  Finds the deleted files that the directory still has something of.
    /// </summary>
    /// <returns>The files, at most one for a number, whoever has their blocks now.</returns>
    protected abstract IEnumerable<MacDeletedFile> Remnants();

    /// <summary>
    ///  Puts a deleted file back into this copy of the volume, in the blocks that it had.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">Its name's codes, which nothing in its directory has.</param>
    protected abstract void Restore(MacDeletedFile file, byte[] name);

    /// <inheritdoc/>
    public IReadOnlyList<DeletedFile> Deleted() => Problems.Count != 0 || ProblemOfBlocks() is not null
        ? []
        : DeletedFiles.Whole(Map(), Erased().Select(erased => (erased.File, SectorsOf(erased))));

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        MacVolume work = Copy();
        DeletedFiles.Require(this, file);
        MacDeletedFile erased = Erased().First(erased => erased.File?.Place == file.Place);
        string next = name ?? file.Name;
        byte[] codes = Codes(next);
        work.CheckFree(Joined(erased.Directory, next));
        uint now = Now;
        work.Restore(
            erased with
            {
                Created = erased.Created != 0 ? erased.Created : erased.Modified != 0 ? erased.Modified : now,
                Modified = erased.Modified != 0 ? erased.Modified : now
            },
            codes);

        return Finish(work);
    }

    /// <summary>
    ///  Gets how a deleted file is listed.
    /// </summary>
    /// <param name="directory">The path of the directory that it comes back to.</param>
    /// <param name="name">Its name, or null when that is lost or not one that a new file can have.</param>
    /// <param name="number">Its number.</param>
    /// <param name="finder">What the Finder keeps about it.</param>
    /// <param name="length">Its data fork's length.</param>
    /// <param name="place">What tells it from others.</param>
    /// <param name="doubt">Why it may not be what was deleted, or null.</param>
    /// <returns>The file.</returns>
    protected DeletedFile Listed(string directory, string? name, uint number, ReadOnlySpan<byte> finder, uint length, int place, string? doubt)
    {
        string own = name?.Replace('/', ':') is { } shown && ProblemOfName(shown) is null ? shown : $"Deleted {number}";
        string free = DeletedFiles.FreeName(
            this,
            own,
            name => (Find(_files.Keys, Joined(directory, name)) ?? Find(_directories.Keys, Joined(directory, name))) is not null);

        return new(Joined(directory, own), free, Type(finder), length, Sectors: 0, place, doubt);
    }

    /// <summary>
    ///  Gets whether the tags say that a block of a deleted fork was last written for another file. The Macintosh Plus's
    ///  driver can also give a block the tags of a sector that passed before it, so that isn't certain.
    /// </summary>
    /// <param name="number">The file's number.</param>
    /// <param name="isResource">Whether it is the resource fork.</param>
    /// <param name="fork">The fork.</param>
    /// <returns>Whether they do, which those that were never written don't.</returns>
    protected bool IsOverwritten(uint number, bool isResource, MacDeletedFork fork)
    {
        int place = 0;
        foreach (int part in fork.Blocks.SelectMany(Parts))
        {
            if (place * (long)BlockSize >= fork.Length) { break; }
            if (TagOf(part) is { } tag
                && (tag.File != number || tag.IsResource != isResource || tag.Place != (ushort)place))
            {
                return true;
            }

            place++;
        }

        return false;
    }

    private IEnumerable<MacDeletedFile> Erased()
    {
        const string Older =
            "By their tags, other blocks were written for it later or had more of it, so this may be an older version.";

        Dictionary<uint, MacDeletedFile> tagged = Tagged().ToDictionary(file => file.Number);
        foreach (MacDeletedFile file in Remnants())
        {
            if (!tagged.Remove(file.Number, out MacDeletedFile? other))
            {
                yield return file;
                continue;
            }

            // An old record that can't be put back, or that is of an empty file, doesn't hide what the tags tell.
            if (file.File is null || file.Blocks.Count == 0 || !file.Blocks.All(IsFree))
            {
                yield return other.File is null ? file : other;
                continue;
            }

            DeletedFile listed = file.File;
            if (other.Data.Blocks.Except(file.Data.Blocks).Any() || other.Resources.Blocks.Except(file.Resources.Blocks).Any())
            {
                listed = listed with { Doubt = $"{listed.Doubt} {Older}".TrimStart() };
            }

            yield return file with { File = listed };
        }

        foreach (MacDeletedFile file in tagged.Values) { yield return file; }
    }

    // The files that only the tags of free blocks still tell of.
    private IEnumerable<MacDeletedFile> Tagged()
    {
        SortedDictionary<uint, Dictionary<(bool IsResource, int Place), (int Part, uint Date)>> files = [];
        for (int block = 0; block < AllocationBlocks; block++)
        {
            if (!IsFree(block)) { continue; }
            foreach (int part in Parts(block))
            {
                if (TagOf(part) is not { } tag || HasNumber(tag.File)) { continue; }
                if (!files.TryGetValue(tag.File, out Dictionary<(bool, int), (int Part, uint Date)>? parts))
                {
                    parts = [];
                    files[tag.File] = parts;
                }

                // A file that was written again elsewhere has a place twice, and the later one is taken. When that isn't
                // free any more only the older one is seen, so the doubt says that too.
                if (!parts.TryGetValue((tag.IsResource, tag.Place), out (int, uint Date) other) || other.Date <= tag.Date)
                {
                    parts[(tag.IsResource, tag.Place)] = (part, tag.Date);
                }
            }
        }

        foreach ((uint number, Dictionary<(bool IsResource, int Place), (int Part, uint Date)> parts) in files)
        {
            const string Lost = "Only the tags of its blocks tell of it: its name and type are lost, it may have ended sooner"
                + " or later, and some of it may be from before its last change.";

            bool isWhole = true;
            MacDeletedFork data = Fork(isResource: false);
            MacDeletedFork resources = Fork(isResource: true);
            uint date = AreTagsDated ? parts.Values.Max(part => part.Date) : 0;
            DeletedFile? file = isWhole ? Listed("", name: null, number, s_unknown, data.Length, -(int)number, Lost) : null;
            yield return new(file, "", number, s_unknown, Created: 0, date, data, resources);

            MacDeletedFork Fork(bool isResource)
            {
                int count = parts.Keys.Where(key => key.IsResource == isResource).Select(key => key.Place + 1).DefaultIfEmpty().Max();
                List<int> blocks = [];
                for (int place = 0; place < count; place++)
                {
                    if (!parts.TryGetValue((isResource, place), out (int Part, uint Date) at))
                    {
                        isWhole = false;
                        continue;
                    }

                    // Each allocation block has as many places in a row as it has of the disk's blocks.
                    int block = AllocationBlockOf(at.Part);
                    int[] own = [.. Parts(block)];
                    int inside = place % own.Length;
                    if (inside == 0) { blocks.Add(block); }
                    isWhole &= own[inside] == at.Part && blocks.Count != 0 && blocks[^1] == block;
                }

                return new((uint)count * BlockSize, blocks);
            }
        }
    }

    private IReadOnlyCollection<int> SectorsOf(MacDeletedFile file) =>
        [.. file.Blocks.Distinct().SelectMany(Parts)];

    // The file that one of the disk's blocks was last written for, or null when its tags don't say one.
    private (uint File, bool IsResource, int Place, uint Date)? TagOf(int part)
    {
        // The fork's byte is what the open file had: bit 0 for one that could be written, 1 for the resource fork, 4 for a
        // shared one, 5 for a locked one, 6 for one with its own clump size, and 7 for one that had changed.
        const int Unused = 0x0C;
        if ((part + 1) * TagSize > Tags.Length) { return null; }
        ReadOnlySpan<byte> tag = Tags.Span.Slice(part * TagSize, TagSize);
        uint file = BinaryPrimitives.ReadUInt32BigEndian(tag);
        return file < FirstFile || file > int.MaxValue || (tag[4] & Unused) != 0
            ? null
            : (file, (tag[4] & 2) != 0, BinaryPrimitives.ReadUInt16BigEndian(tag[6..]), BinaryPrimitives.ReadUInt32BigEndian(tag[8..]));
    }
}
