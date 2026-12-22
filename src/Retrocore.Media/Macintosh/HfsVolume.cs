// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  The Macintosh's hierarchical file system, HFS: <em>Inside Macintosh</em>, Volume IV's "Hierarchical Directory
///  Volumes", and <em>Inside Macintosh: Files</em>, chapter 2, for the trees' header records and the numbers of the
///  root directory and the catalog.
/// </summary>
/// <remarks>
///  <para>
///   Block 2 has the volume's information. It gives the places of two files, each a B*-tree of 512-byte nodes: the
///   catalog, with a record for each file and directory by its parent's number and its name, and the extents, with the
///   places of a file's blocks past the three runs that its record has. The leaf nodes hold all the records, and lead
///   from one to the next, so the index nodes aren't read here.
///  </para>
/// </remarks>
internal sealed class HfsVolume
{
    private const int BlockSize = 512;
    private const int Information = 2 * BlockSize;
    private const ushort Signature = 0x4244;
    private const int LongestVolumeName = 27;
    private const int LongestName = 31;
    private const uint RootParent = 1;
    private const uint CatalogNumber = 4;
    private const byte DirectoryRecord = 1;
    private const byte FileRecord = 2;
    private const byte LeafNode = 0xFF;
    private const byte ResourceFork = 0xFF;
    private const int DirectoryRecordSize = 70;
    private const int FileRecordSize = 102;
    private const int ExtentRecordSize = 12;
    private const int DeepestDirectory = 128;

    private readonly ReadOnlyMemory<byte> _blocks;
    private readonly long _first;
    private readonly int _count;
    private readonly uint _size;

    // The extents past a record's three, by the fork, the file's number and the number in it of the first block.
    private readonly Dictionary<(byte Fork, uint File, int Block), ReadOnlyMemory<byte>> _extents = [];
    private readonly Dictionary<uint, List<(string Name, byte[] Codes, ReadOnlyMemory<byte> Record)>> _entries = [];
    private readonly MacVolume _volume;

    private HfsVolume(ReadOnlyMemory<byte> blocks)
    {
        ReadOnlySpan<byte> information = blocks.Span.Slice(Information, BlockSize);
        _blocks = blocks;
        _count = BinaryPrimitives.ReadUInt16BigEndian(information[18..]);
        _size = BinaryPrimitives.ReadUInt32BigEndian(information[20..]);
        _first = BinaryPrimitives.ReadUInt16BigEndian(information[28..]) * (long)BlockSize;
        if (_size == 0 || _size % BlockSize != 0 || _count == 0 || _first + (_count * (long)_size) > blocks.Length)
        {
            throw new InvalidDataException("The HFS volume's blocks are outside the image.");
        }

        _volume = new(
            "HFS",
            MacText.ReadString(information[36..], LongestVolumeName),
            new(BinaryPrimitives.ReadUInt16BigEndian(information[34..]), _count, (int)_size, "blocks"));

        foreach ((ReadOnlyMemory<byte> key, ReadOnlyMemory<byte> record) in Records(Tree(130, file: null)))
        {
            if (key.Length < 7 || record.Length < ExtentRecordSize) { continue; }
            ReadOnlySpan<byte> place = key.Span;
            _extents[(place[0], BinaryPrimitives.ReadUInt32BigEndian(place[1..]), BinaryPrimitives.ReadUInt16BigEndian(place[5..]))] =
                record[..ExtentRecordSize];
        }

        foreach ((ReadOnlyMemory<byte> key, ReadOnlyMemory<byte> record) in Records(Tree(146, CatalogNumber)))
        {
            // A key has a byte of its own, the parent's number and the name.
            if (key.Length < 6 || record.Length < 1) { continue; }
            int needed = record.Span[0] switch
            {
                DirectoryRecord => DirectoryRecordSize,
                FileRecord => FileRecordSize,
                _ => 0
            };

            if (needed == 0) { continue; }
            uint parent = BinaryPrimitives.ReadUInt32BigEndian(key.Span[1..]);
            string name = MacVolume.NameOf(key.Span[5..], LongestName);
            if (record.Length < needed)
            {
                _volume.Report($"The catalog's record of '{name}' is cut short, so it is not listed.");
                continue;
            }

            if (!_entries.TryGetValue(parent, out List<(string, byte[], ReadOnlyMemory<byte>)>? entries))
            {
                _entries[parent] = entries = [];
            }

            entries.Add((name, key.Span.Slice(6, Math.Min(key.Length - 6, Math.Min(key.Span[5], (byte)LongestName))).ToArray(), record));
        }

        if (!_entries.Remove(RootParent, out List<(string Name, byte[] Codes, ReadOnlyMemory<byte> Record)>? roots)
            || roots.Find(entry => entry.Record.Span[0] == DirectoryRecord).Record is not { Length: > 0 } root)
        {
            throw new InvalidDataException("The HFS volume's catalog has no root directory.");
        }

        AddDirectory("", DirectoryNumber(root.Span), depth: 0);
        if (_entries.Count != 0)
        {
            _volume.Report($"{_entries.Sum(entry => entry.Value.Count)} files and directories are in no directory, so they are not listed.");
        }
    }

    /// <summary>
    ///  Gets whether blocks start with a volume.
    /// </summary>
    /// <param name="blocks">The blocks.</param>
    /// <returns>Whether they do.</returns>
    public static bool IsVolume(ReadOnlySpan<byte> blocks) => blocks.Length >= Information + BlockSize
        && BinaryPrimitives.ReadUInt16BigEndian(blocks[Information..]) == Signature;

    /// <summary>
    ///  Reads a volume.
    /// </summary>
    /// <param name="blocks">Its blocks.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">The blocks don't hold one, or its catalog doesn't read.</exception>
    public static IMediaVolume Read(ReadOnlyMemory<byte> blocks) => IsVolume(blocks.Span)
        ? new HfsVolume(blocks)._volume
        : throw new InvalidDataException("The blocks have no HFS volume.");

    private static uint DirectoryNumber(ReadOnlySpan<byte> record) => BinaryPrimitives.ReadUInt32BigEndian(record[6..]);

    // Adds what a directory holds. Its entries are taken from the list, so one that leads back to itself ends there.
    private void AddDirectory(string path, uint number, int depth)
    {
        if (!_entries.Remove(number, out List<(string Name, byte[] Codes, ReadOnlyMemory<byte> Record)>? entries))
        {
            return;
        }

        if (depth > DeepestDirectory)
        {
            _volume.Report($"The directories in '{path}' go too deep, so they are not listed.");
            return;
        }

        foreach ((string name, byte[] codes, ReadOnlyMemory<byte> place) in entries)
        {
            ReadOnlySpan<byte> record = place.Span;
            if (record[0] == DirectoryRecord)
            {
                string inner = _volume.AddDirectory(
                    path,
                    name,
                    MacText.ReadTime(BinaryPrimitives.ReadUInt32BigEndian(record[14..])),
                    MacVolume.IsHidden(record.Slice(22, 16)));

                AddDirectory(inner, DirectoryNumber(record), depth + 1);
                continue;
            }

            uint file = BinaryPrimitives.ReadUInt32BigEndian(record[20..]);
            MacFile entry = new(
                name,
                codes,
                place.Slice(4, 16),
                (record[2] & 1) != 0,
                BinaryPrimitives.ReadUInt32BigEndian(record[44..]),
                BinaryPrimitives.ReadUInt32BigEndian(record[48..]),
                Fork(file, 0, record[26..], place.Slice(74, ExtentRecordSize)),
                Fork(file, ResourceFork, record[36..], place.Slice(86, ExtentRecordSize)));

            _volume.AddFile(path, entry, (int)((entry.Data.Allocated + entry.Resources.Allocated) / _size));
        }
    }

    private MacFork Fork(uint file, byte fork, ReadOnlySpan<byte> lengths, ReadOnlyMemory<byte> extents)
    {
        uint length = BinaryPrimitives.ReadUInt32BigEndian(lengths);
        uint allocated = BinaryPrimitives.ReadUInt32BigEndian(lengths[4..]);
        try
        {
            Walk(length, extents, (file, fork), into: null);
            return new(length, allocated, () => Contents(length, extents, (file, fork)), Problem: null);
        }
        catch (InvalidDataException exception)
        {
            return new(length, allocated, Contents: null, exception.Message);
        }
    }

    // One of the two trees' files, from its length and its first extents in the volume's information. The extents'
    // own has no more of them.
    private byte[] Tree(int offset, uint? file)
    {
        ReadOnlyMemory<byte> place = _blocks.Slice(Information + offset, 4 + ExtentRecordSize);
        return Contents(
            BinaryPrimitives.ReadUInt32BigEndian(place.Span),
            place[4..],
            file is { } number ? (number, (byte)0) : null);
    }

    private byte[] Contents(uint length, ReadOnlyMemory<byte> extents, (uint File, byte Fork)? more)
    {
        CheckLength(length);
        byte[] contents = new byte[length];
        Walk(length, extents, more, contents);
        return contents;
    }

    private void CheckLength(uint length)
    {
        if (length > _count * (long)_size) { throw new InvalidDataException("It is longer than the volume."); }
    }

    // Goes through the blocks that extents give, each run's first block and count, three to a record, and copies them.
    private void Walk(uint length, ReadOnlyMemory<byte> extents, (uint File, byte Fork)? more, byte[]? into)
    {
        CheckLength(length);
        int done = 0;
        int blocks = 0;
        while (true)
        {
            int before = blocks;
            for (int run = 0; run < ExtentRecordSize && done < length; run += 4)
            {
                int first = BinaryPrimitives.ReadUInt16BigEndian(extents.Span[run..]);
                int count = BinaryPrimitives.ReadUInt16BigEndian(extents.Span[(run + 2)..]);
                if (first + count > _count) { throw new InvalidDataException("Its blocks are outside the volume."); }
                int part = (int)Math.Min(count * (long)_size, length - done);
                if (into is not null)
                {
                    _blocks.Span.Slice((int)(_first + (first * (long)_size)), part).CopyTo(into.AsSpan(done));
                }

                done += part;
                blocks += count;
            }

            if (done == length) { return; }
            if (blocks == before || more is not { } fork || !_extents.TryGetValue((fork.Fork, fork.File, blocks), out extents))
            {
                throw new InvalidDataException("Its blocks end before it does.");
            }
        }
    }

    // The records of a tree's leaves, each its key without its length and what follows the key.
    private static List<(ReadOnlyMemory<byte> Key, ReadOnlyMemory<byte> Record)> Records(byte[] tree)
    {
        const string Damaged = "The HFS volume's catalog or extents tree is damaged.";
        List<(ReadOnlyMemory<byte>, ReadOnlyMemory<byte>)> records = [];
        if (tree.Length < BlockSize) { throw new InvalidDataException(Damaged); }

        // Node 0's first record is the tree's header, whose first leaf node's number is after the depth, the root's
        // number and the records' count. A node starts with the number of the next one of its kind.
        uint node = BinaryPrimitives.ReadUInt32BigEndian(tree.AsSpan(14 + 10));
        for (int left = tree.Length / BlockSize; node != 0; left--)
        {
            if (left == 0 || node >= tree.Length / BlockSize) { throw new InvalidDataException(Damaged); }
            ReadOnlyMemory<byte> bytes = tree.AsMemory((int)node * BlockSize, BlockSize);
            ReadOnlySpan<byte> span = bytes.Span;
            int count = BinaryPrimitives.ReadUInt16BigEndian(span[10..]);
            if (span[8] != LeafNode || count > (BlockSize / 2) - 8) { throw new InvalidDataException(Damaged); }

            // The records' places are at the node's end, the first's last.
            for (int record = 0; record < count; record++)
            {
                int start = BinaryPrimitives.ReadUInt16BigEndian(span[(BlockSize - 2 - (2 * record))..]);
                int end = BinaryPrimitives.ReadUInt16BigEndian(span[(BlockSize - 4 - (2 * record))..]);
                if (start < 14 || end <= start || end > BlockSize) { throw new InvalidDataException(Damaged); }

                // A key with no length is a deleted record's. What follows a key starts at an even place.
                int length = span[start];
                int data = (start + 1 + length + 1) & ~1;
                if (length == 0) { continue; }
                if (data > end) { throw new InvalidDataException(Damaged); }
                records.Add((bytes.Slice(start + 1, length), bytes[data..end]));
            }

            node = BinaryPrimitives.ReadUInt32BigEndian(span);
        }

        return records;
    }
}
