// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  The Macintosh's first file system, whose volumes have one directory: <em>Inside Macintosh</em>, Volume II, and
///  Volume IV's "Flat Directory Volumes".
/// </summary>
/// <remarks>
///  <para>
///   Block 2 has the volume's information, 64 bytes, then the allocation block map: 12 bits for each block from number
///   2, 0 when it is free, 1 for a file's last, or else the number of the file's next. The directory's entries, 51 bytes
///   and the name, are at even places and never go past a block's end.
///  </para>
///  <para>
///   A new entry goes after those of the first block with room, and one that is deleted leaves none: those after it in
///   the block move up, as the ROM of the Macintosh Plus does it (<c>PlusRom.Files.asm</c>).
///  </para>
/// </remarks>
internal sealed class MfsVolume : MacVolume
{
    private const int InformationStart = 2 * BlockSize;
    private const int MapStart = InformationStart + 64;
    private const ushort Signature = 0xD2D7;
    private const int LongestVolumeName = 27;
    private const int EntrySize = 51;

    // The map's 12 bits number blocks from 2 to 4095, as 0 and 1 are a free block and a file's last one.
    private const int MostBlocks = 4094;
    private const byte InUse = 0x80;
    private const byte LockedFlag = 1;
    private const int LastBlock = 1;
    private const int FirstNumber = 2;

    private readonly int _directory;
    private readonly int _directoryBlocks;
    private readonly int _count;
    private readonly int _size;
    private readonly int _first;

    // Where each file's entry is, by its path, until something changes.
    private readonly Dictionary<string, int> _entries = [];

    private MfsVolume(byte[] image, Func<byte[], byte[]> container, TimeProvider clock)
        : base(
            image,
            "MFS",
            MacText.ReadString(image.AsSpan(InformationStart + 36), LongestVolumeName),
            new(
                BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(InformationStart + 34)),
                BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(InformationStart + 18)),
                (int)BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(InformationStart + 20)),
                "blocks"),
            container,
            clock)
    {
        ReadOnlySpan<byte> information = Information;
        int files = BinaryPrimitives.ReadUInt16BigEndian(information[12..]);
        _directory = BinaryPrimitives.ReadUInt16BigEndian(information[14..]);
        _directoryBlocks = BinaryPrimitives.ReadUInt16BigEndian(information[16..]);
        _count = BinaryPrimitives.ReadUInt16BigEndian(information[18..]);
        uint size = BinaryPrimitives.ReadUInt32BigEndian(information[20..]);
        _first = BinaryPrimitives.ReadUInt16BigEndian(information[28..]) * BlockSize;
        if (size == 0
            || size % BlockSize != 0
            || _count is 0 or > MostBlocks
            || MapStart + (((_count * 3) + 1) / 2) > Math.Min(image.Length, _directory * BlockSize)
            || _first + (_count * (long)size) > image.Length
            || _directory < 3
            || (_directory + _directoryBlocks) * (long)BlockSize > image.Length)
        {
            throw new InvalidDataException("The MFS volume's directory or blocks are outside the image.");
        }

        _size = (int)size;
        int found = 0;
        for (int block = _directory; block < _directory + _directoryBlocks; block++)
        {
            int start = block * BlockSize;
            int end = start + BlockSize;
            for (int at = start; at + EntrySize <= end && (image[at] & InUse) != 0;)
            {
                int length = EntrySize + image[at + 50];
                if (at + length > end)
                {
                    Report($"The directory's block {block} has a name that goes past its end, so the rest of it is not listed.");
                    break;
                }

                ReadOnlySpan<byte> entry = image.AsSpan(at, length);
                MacFile file = new(
                    NameOf(entry[50..], byte.MaxValue),
                    entry[EntrySize..].ToArray(),
                    entry.Slice(2, 16).ToArray(),
                    (entry[0] & LockedFlag) != 0,
                    BinaryPrimitives.ReadUInt32BigEndian(entry[42..]),
                    BinaryPrimitives.ReadUInt32BigEndian(entry[46..]),
                    Fork(entry[22..]),
                    Fork(entry[32..]));

                _entries[AddFile("", file, (int)((file.Data.Allocated + file.Resources.Allocated) / _size))] = at;
                found++;

                // The last entry can end one byte before the block does.
                at += length + (length & 1);
            }
        }

        if (found != files)
        {
            Report($"The volume says that it has {files} files, and its directory lists {found}.");
        }

        if (_first < MapStart + (((_count * 3) + 1) / 2)) { Report("Its blocks start before its map of them ends."); }

        // The directory can be among the blocks, when the map says that those are used.
        if (DirectoryBlocks().Any(IsFree)) { Report("Its directory is in blocks that are free."); }
        ReportBlocks();
    }

    /// <summary>
    ///  Gets whether blocks start with a volume.
    /// </summary>
    /// <param name="blocks">The blocks.</param>
    /// <returns>Whether they do.</returns>
    public static bool IsVolume(ReadOnlySpan<byte> blocks) => blocks.Length >= InformationStart + BlockSize
        && BinaryPrimitives.ReadUInt16BigEndian(blocks[InformationStart..]) == Signature;

    /// <summary>
    ///  Reads a volume.
    /// </summary>
    /// <param name="blocks">Its blocks, copied for it.</param>
    /// <param name="container">
    ///  Makes the image that a change gives of the changed blocks, or null when they are it.
    /// </param>
    /// <param name="clock">The clock that dates a change, or null for the computer's.</param>
    /// <param name="tags">The blocks' tags, 12 bytes for each, or nothing.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">The blocks don't hold one.</exception>
    public static MfsVolume Read(
        ReadOnlySpan<byte> blocks,
        Func<byte[], byte[]>? container = null,
        TimeProvider? clock = null,
        ReadOnlyMemory<byte> tags = default) => IsVolume(blocks)
            ? new(blocks.ToArray(), container ?? (changed => changed), clock ?? TimeProvider.System) { Tags = tags }
            : throw new InvalidDataException("The blocks have no MFS volume.");

    /// <inheritdoc/>
    protected override MacVolume Open(byte[] image) => new MfsVolume(image, changed => changed, Clock);

    /// <inheritdoc/>
    protected override void Put(string directory, string? replaced, MacFileContents file)
    {
        // The file's number and version stay when it is replaced, and so does its place.
        int at;
        if (replaced is null)
        {
            at = NewEntry(file.Name);
            uint number = NextNumber();
            Image[at] = InUse;
            BinaryPrimitives.WriteUInt32BigEndian(Image.AsSpan(at + 18), number);
            BinaryPrimitives.WriteUInt32BigEndian(Information[30..], number + 1);
        }
        else
        {
            at = _entries[replaced];
            Release(at);
        }

        Span<byte> entry = Image.AsSpan(at, EntrySize);
        if (file.Locked) { entry[0] |= LockedFlag; }
        file.FinderInfo.CopyTo(entry[2..]);
        Store(entry[22..], file.Data);
        Store(entry[32..], file.Resources);
        BinaryPrimitives.WriteUInt32BigEndian(entry[42..], file.Created);
        BinaryPrimitives.WriteUInt32BigEndian(entry[46..], file.Modified);
    }

    /// <inheritdoc/>
    protected override void Remove(string path)
    {
        int at = _entries[path];
        Release(at);
        RemoveEntry(at);
    }

    /// <inheritdoc/>
    protected override void Rename(string path, byte[] name)
    {
        int at = _entries[path];
        byte[] kept = Image.AsSpan(at, 50).ToArray();
        RemoveEntry(at);
        kept.CopyTo(Image.AsSpan(NewEntry(name)));
    }

    /// <inheritdoc/>
    protected override void Lock(string path, bool locked)
    {
        ref byte flags = ref Image[_entries[path]];
        flags = (byte)(locked ? flags | LockedFlag : flags & ~LockedFlag);
    }

    /// <inheritdoc/>
    protected override int FirstBlock => _first / BlockSize;

    /// <inheritdoc/>
    protected override int AllocationBlocks => _count;

    /// <inheritdoc/>
    protected override bool IsFree(int block) => Next(block + FirstNumber) == 0;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The map has where a file goes on, so a file's block that it says is free is where the file ends.
    ///  </para>
    /// </remarks>
    protected override void Mark(int block, bool free) => SetNext(block + FirstNumber, free ? 0 : LastBlock);

    /// <inheritdoc/>
    protected override IEnumerable<(string Path, SectorKind Kind, IEnumerable<int> Blocks)> Owners() => _entries
        .Select(entry => (entry.Key, SectorKind.Used, Forks(entry.Value).Select(block => block - FirstNumber)))
        .Prepend(("The directory", SectorKind.Directory, DirectoryBlocks()));

    /// <inheritdoc/>
    protected override void MarkTables(SectorMapBuilder map)
    {
        foreach (int block in Tables) { map.Mark(block, SectorKind.Directory); }
    }

    /// <inheritdoc/>
    public override uint TagDate => Now;

    /// <inheritdoc/>
    protected override bool AreTagsDated => true;

    /// <inheritdoc/>
    protected override uint FirstFile => 1;

    /// <inheritdoc/>
    protected override bool HasNumber(uint number) =>
        _entries.Values.Any(entry => BinaryPrimitives.ReadUInt32BigEndian(Image.AsSpan(entry + 18)) == number);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   There are none: the File Manager closes the directory up over a deleted file's entry and clears what is left, and
    ///   clears the file's blocks in the map.
    ///  </para>
    /// </remarks>
    protected override IEnumerable<MacDeletedFile> Remnants() => [];

    /// <inheritdoc/>
    protected override void Restore(MacDeletedFile file, byte[] name)
    {
        Span<byte> entry = Image.AsSpan(NewEntry(name), EntrySize);
        file.FinderInfo.Span.CopyTo(entry[2..]);
        BinaryPrimitives.WriteUInt32BigEndian(entry[18..], file.Number);
        Fork(file.Data, entry[22..]);
        Fork(file.Resources, entry[32..]);
        BinaryPrimitives.WriteUInt32BigEndian(entry[42..], file.Created);
        BinaryPrimitives.WriteUInt32BigEndian(entry[46..], file.Modified);
        uint next = BinaryPrimitives.ReadUInt32BigEndian(Information[30..]);
        BinaryPrimitives.WriteUInt32BigEndian(Information[30..], Math.Max(next, file.Number + 1));

        void Fork(MacDeletedFork fork, Span<byte> place)
        {
            int next = 0;
            foreach (int block in fork.Blocks.Reverse())
            {
                SetNext(block + FirstNumber, next == 0 ? LastBlock : next);
                next = block + FirstNumber;
            }

            BinaryPrimitives.WriteUInt16BigEndian(place, (ushort)next);
            BinaryPrimitives.WriteUInt32BigEndian(place[2..], fork.Length);
            BinaryPrimitives.WriteInt32BigEndian(place[6..], fork.Blocks.Count * _size);
        }
    }

    /// <inheritdoc/>
    protected override IEnumerable<int> Tables
    {
        get
        {
            // The directory doesn't always follow the information and the map at once: it can be among the files' blocks.
            int end = MapStart + (((_count * 3) + 1) / 2);
            return Enumerable.Range(InformationStart / BlockSize, (end + BlockSize - 1 - InformationStart) / BlockSize)
                .Concat(Enumerable.Range(_directory, _directoryBlocks));
        }
    }

    /// <inheritdoc/>
    protected override IEnumerable<(uint File, bool IsTable, bool IsResource, IEnumerable<int> Blocks)> TaggedForks()
    {
        foreach (int entry in _entries.Values)
        {
            uint number = BinaryPrimitives.ReadUInt32BigEndian(Image.AsSpan(entry + 18));
            yield return (number, false, false, Chain(entry + 22).Select(block => block - FirstNumber));
            yield return (number, false, true, Chain(entry + 32).Select(block => block - FirstNumber));
        }
    }

    /// <inheritdoc/>
    protected override bool CountsAgree(bool exactly) => _entries.All(entry =>
    {
        long counted = BinaryPrimitives.ReadUInt32BigEndian(Image.AsSpan(entry.Value + 28))
            + (long)BinaryPrimitives.ReadUInt32BigEndian(Image.AsSpan(entry.Value + 38));

        long has = Forks(entry.Value).Count() * (long)_size;
        return exactly ? has == counted : has >= counted;
    });

    /// <inheritdoc/>
    protected override void Flush()
    {
        int files = 0;
        for (int block = _directory; block < _directory + _directoryBlocks; block++)
        {
            for (int at = block * BlockSize; IsEntry(at, block); at += SizeOf(Image[at + 50])) { files++; }
        }

        BinaryPrimitives.WriteUInt32BigEndian(Information[6..], Now);
        BinaryPrimitives.WriteUInt16BigEndian(Information[12..], (ushort)files);
        BinaryPrimitives.WriteUInt16BigEndian(Information[34..], (ushort)Free().Count);
    }

    private static int SizeOf(int name) => (EntrySize + name + 1) & ~1;

    // Whether an entry in a directory's block is a file's.
    private bool IsEntry(int at, int block) =>
        at + EntrySize <= (block + 1) * BlockSize && (Image[at] & InUse) != 0;

    // Makes an entry with a name and nothing else, after those of the first block with room.
    private int NewEntry(byte[] name)
    {
        for (int block = _directory; block < _directory + _directoryBlocks; block++)
        {
            int at = block * BlockSize;
            while (IsEntry(at, block)) { at += SizeOf(Image[at + 50]); }

            // The File Manager takes no entry that fills the block to its last byte.
            if (at + SizeOf(name.Length) >= (block + 1) * BlockSize) { continue; }
            Span<byte> entry = Image.AsSpan(at, SizeOf(name.Length));
            entry.Clear();
            entry[0] = InUse;
            entry[50] = (byte)name.Length;
            name.CopyTo(entry[EntrySize..]);
            return at;
        }

        throw new IOException("The volume's directory has no room for another name.");
    }

    // Takes an entry out, and moves those after it in its block up.
    private void RemoveEntry(int at)
    {
        int next = at + SizeOf(Image[at + 50]);
        int end = ((at / BlockSize) + 1) * BlockSize;
        Image.AsSpan(next, end - next).CopyTo(Image.AsSpan(at));
        Image.AsSpan(end - (next - at), next - at).Clear();
    }

    // The volume's next file number, above every file's, as the File Manager puts it right when it mounts the volume.
    private uint NextNumber()
    {
        uint next = BinaryPrimitives.ReadUInt32BigEndian(Information[30..]);
        foreach (int entry in _entries.Values)
        {
            next = Math.Max(next, BinaryPrimitives.ReadUInt32BigEndian(Image.AsSpan(entry + 18)) + 1);
        }

        return next;
    }

    // Writes a fork's contents, and its first block, its length and the bytes of its blocks into its place.
    private void Store(Span<byte> place, byte[] contents)
    {
        int needed = (int)((contents.Length + (long)_size - 1) / _size);
        List<int> blocks = Take(needed);
        for (int index = 0; index < blocks.Count; index++)
        {
            Span<byte> block = Image.AsSpan(_first + ((blocks[index] - FirstNumber) * _size), _size);
            ReadOnlySpan<byte> part = contents.AsSpan(index * _size);
            if (part.Length > _size) { part = part[.._size]; }
            part.CopyTo(block);
            block[part.Length..].Clear();
            SetNext(blocks[index], index == blocks.Count - 1 ? LastBlock : blocks[index + 1]);
        }

        BinaryPrimitives.WriteUInt16BigEndian(place, (ushort)(blocks.Count == 0 ? 0 : blocks[0]));
        BinaryPrimitives.WriteInt32BigEndian(place[2..], contents.Length);
        BinaryPrimitives.WriteInt32BigEndian(place[6..], blocks.Count * _size);
    }

    // Finds free blocks: the first ones that are all in a row, or else the first there are.
    private List<int> Take(int count)
    {
        List<int> free = Free();
        if (free.Count < count)
        {
            throw new IOException($"The volume has {free.Count:N0} blocks free, and the file needs {count:N0} more.");
        }

        int start = 0;
        for (int index = 1; index < free.Count && index - start < count; index++)
        {
            if (free[index] != free[index - 1] + 1) { start = index; }
        }

        return free.GetRange(start + count <= free.Count && IsRow(start) ? start : 0, count);

        bool IsRow(int from) => count == 0 || free[from + count - 1] - free[from] == count - 1;
    }

    private List<int> Free() => [.. Enumerable.Range(FirstNumber, _count).Where(block => Next(block) == 0)];

    // Frees the blocks of both of a file's forks.
    private void Release(int entry)
    {
        foreach (int block in Forks(entry).ToArray())
        {
            if (!Kept.Contains(block - FirstNumber)) { SetNext(block, 0); }
        }
    }

    // The allocation blocks, from 0, that have a part of the directory.
    private IEnumerable<int> DirectoryBlocks()
    {
        int start = _directory * BlockSize;
        int end = start + (_directoryBlocks * BlockSize);
        return Enumerable.Range(0, _count).Where(block =>
            _first + (block * (long)_size) is long at && at < end && at + _size > start);
    }

    private IEnumerable<int> Forks(int entry) => Chain(entry + 22).Concat(Chain(entry + 32));

    // A fork's blocks, by its place in its entry, as far as they can be followed.
    private IEnumerable<int> Chain(int place)
    {
        int block = BinaryPrimitives.ReadUInt16BigEndian(Image.AsSpan(place));
        for (int left = _count; left > 0 && block >= FirstNumber && block < _count + FirstNumber; left--)
        {
            yield return block;
            block = Next(block);
        }
    }

    // A fork's first block, its length and the bytes of its blocks.
    private MacFork Fork(ReadOnlySpan<byte> place)
    {
        int block = BinaryPrimitives.ReadUInt16BigEndian(place);
        uint length = BinaryPrimitives.ReadUInt32BigEndian(place[2..]);
        uint allocated = BinaryPrimitives.ReadUInt32BigEndian(place[6..]);
        if (length > _count * (long)_size)
        {
            return new(length, allocated, Contents: null, "It is longer than the volume.");
        }

        int next = block;
        for (long done = 0; done < length; done += _size)
        {
            if (next < FirstNumber || next >= _count + FirstNumber)
            {
                return new(length, allocated, Contents: null, "Its blocks end before it does.");
            }

            next = Next(next);
        }

        return new(length, allocated, () => Contents(block, length), Problem: null);
    }

    // The contents of a fork whose blocks are all there.
    private byte[] Contents(int block, uint length)
    {
        byte[] contents = new byte[length];
        for (int done = 0; done < contents.Length; block = Next(block))
        {
            int part = Math.Min(_size, contents.Length - done);
            Image.AsSpan(_first + ((block - FirstNumber) * _size), part).CopyTo(contents.AsSpan(done));
            done += part;
        }

        return contents;
    }

    // Two entries of the map are three bytes.
    private int Next(int block)
    {
        ReadOnlySpan<byte> map = Image.AsSpan(MapStart + ((block - FirstNumber) * 3 / 2), 2);
        return (block & 1) == 0 ? (map[0] << 4) | (map[1] >> 4) : ((map[0] & 0x0F) << 8) | map[1];
    }

    private void SetNext(int block, int next)
    {
        Span<byte> map = Image.AsSpan(MapStart + ((block - FirstNumber) * 3 / 2), 2);
        int both = (map[0] << 8) | map[1];
        both = (block & 1) == 0 ? (both & 0x000F) | (next << 4) : (both & 0xF000) | next;
        BinaryPrimitives.WriteUInt16BigEndian(map, (ushort)both);
    }
}
