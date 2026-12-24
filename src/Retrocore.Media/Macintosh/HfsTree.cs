// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  One of an HFS volume's two B*-trees, its records read from the leaves, and written into nodes anew after a change:
///  <em>Inside Macintosh: Files</em>, chapter 2, "B*-Trees".
/// </summary>
/// <remarks>
///  <para>
///   A tree's file is in nodes of 512 bytes. Node 0 is the header, whose third record is a map of the nodes in use, which
///   goes on in map nodes when there are more than it has bits for. The leaves have the records in the order of their
///   keys, and each index node above them has the first key of each of its nodes and that node's number.
///  </para>
///  <para>
///   A tree that got or lost a record has its leaves and index nodes written full, in the first nodes there are. The
///   header's own fields but those of the tree's shape stay, and so do the map nodes' places. A tree whose records are
///   the same ones has what they say written where it was.
///  </para>
/// </remarks>
internal sealed class HfsTree
{
    /// <summary>
    ///  The size of a node.
    /// </summary>
    internal const int NodeSize = 512;

    private const string Damaged = "The HFS volume's catalog or extents tree is damaged.";
    private const byte LeafNode = 0xFF;
    private const byte IndexNode = 0;
    private const byte MapNode = 2;

    /// <summary>
    ///  The bytes that a node starts with, before its records.
    /// </summary>
    internal const int Descriptor = 14;

    private const int KindAt = 8;
    private const int LevelAt = 9;
    private const int CountAt = 10;
    private const int HeaderMap = 0xF8;
    private const int HeaderMapEnd = 0x1F8;

    // The bytes that the ROM gives a map node's record: as many as are left, to a multiple of 4.
    private const int MapNodeEnd = Descriptor + 492;

    // An index node's record has the number of a node.
    private const int NumberSize = 4;

    private readonly Comparison<byte[]> _compare;
    private readonly int _longestKey;
    private readonly List<HfsRecord> _records = [];

    // Whether a record was added or removed.
    private bool _changed;

    private HfsTree(byte[] file, int longestKey, Comparison<byte[]> compare)
    {
        File = file;
        _longestKey = longestKey;
        _compare = compare;
    }

    /// <summary>
    ///  Gets the tree's file, which has the changes after <see cref="Write"/>.
    /// </summary>
    internal byte[] File { get; private set; }

    /// <summary>
    ///  Gets the records, in the order that the leaves have them.
    /// </summary>
    internal IReadOnlyList<HfsRecord> Records => _records;

    /// <summary>
    ///  Gets whether each record's key comes after the one before.
    /// </summary>
    internal bool IsInOrder
    {
        get
        {
            for (int index = 1; index < _records.Count; index++)
            {
                if (_compare(_records[index - 1].Key, _records[index].Key) >= 0) { return false; }
            }

            return true;
        }
    }

    /// <summary>
    ///  Gets whether there are as many records as the tree's header counts.
    /// </summary>
    internal bool HasEveryRecord => BinaryPrimitives.ReadUInt32BigEndian(File.AsSpan(Descriptor + 6)) == _records.Count;

    /// <summary>
    ///  Reads a tree.
    /// </summary>
    /// <param name="file">Its file, which it keeps.</param>
    /// <param name="shortestKey">The length of the shortest key.</param>
    /// <param name="longestKey">The longest key, which those of the index nodes are filled up to.</param>
    /// <param name="compare">Compares two keys.</param>
    /// <returns>The tree.</returns>
    /// <exception cref="InvalidDataException">The leaves don't read.</exception>
    internal static HfsTree Read(byte[] file, int shortestKey, int longestKey, Comparison<byte[]> compare)
    {
        if (file.Length < NodeSize) { throw new InvalidDataException(Damaged); }
        HfsTree tree = new(file, longestKey, compare);

        // Node 0's first record is the tree's header, whose first leaf node's number is after the depth, the root's
        // number and the records' count. A node starts with the number of the next one of its kind.
        uint number = BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(Descriptor + 10));
        for (int left = file.Length / NodeSize; number != 0; left--)
        {
            if (left == 0 || number >= file.Length / NodeSize) { throw new InvalidDataException(Damaged); }
            ReadOnlySpan<byte> node = file.AsSpan((int)number * NodeSize, NodeSize);
            int count = BinaryPrimitives.ReadUInt16BigEndian(node[CountAt..]);
            if (node[KindAt] != LeafNode || count > (NodeSize / 2) - 8) { throw new InvalidDataException(Damaged); }

            // The records' places are at the node's end, the first's last, and one more is where the last record ends.
            int room = NodeSize - (2 * (count + 1));
            for (int record = 0; record < count; record++)
            {
                int start = BinaryPrimitives.ReadUInt16BigEndian(node[(NodeSize - 2 - (2 * record))..]);
                int end = BinaryPrimitives.ReadUInt16BigEndian(node[(NodeSize - 4 - (2 * record))..]);
                if (start < Descriptor || end <= start || end > room) { throw new InvalidDataException(Damaged); }

                // A key with no length is a deleted record's. What follows a key starts at an even place.
                int length = node[start];
                int data = (start + 1 + length + 1) & ~1;
                if (length == 0) { continue; }
                if (data > end || length < shortestKey) { throw new InvalidDataException(Damaged); }
                tree._records.Add(new(node.Slice(start + 1, length).ToArray(), node[data..end].ToArray(), ((int)number * NodeSize) + data));
            }

            number = BinaryPrimitives.ReadUInt32BigEndian(node);
        }

        return tree;
    }

    /// <summary>
    ///  Finds a record.
    /// </summary>
    /// <param name="key">Its key.</param>
    /// <returns>The record, or null.</returns>
    internal HfsRecord? Find(byte[] key) => PlaceOf(key) is int place and >= 0 ? _records[place] : null;

    /// <summary>
    ///  Adds a record.
    /// </summary>
    /// <param name="key">Its key, which no other record has.</param>
    /// <param name="data">What follows the key.</param>
    /// <exception cref="InvalidDataException">Another record has the key, which only a damaged tree's does.</exception>
    internal void Add(byte[] key, byte[] data)
    {
        int place = PlaceOf(key);
        if (place >= 0)
        {
            throw new InvalidDataException("The volume is damaged, so it is not changed. A tree has a record that belongs to no file.");
        }

        _records.Insert(~place, new(key, data));
        _changed = true;
    }

    /// <summary>
    ///  Removes a record.
    /// </summary>
    /// <param name="key">Its key.</param>
    /// <returns>Whether there was one.</returns>
    internal bool Remove(byte[] key)
    {
        int place = PlaceOf(key);
        if (place < 0) { return false; }
        _records.RemoveAt(place);
        _changed = true;
        return true;
    }

    /// <summary>
    ///  Writes the records into the file's nodes.
    /// </summary>
    /// <param name="grow">
    ///  Makes the volume's room for the file longer, to so many bytes or more, and gives its new length.
    /// </param>
    internal void Write(Func<long, int> grow)
    {
        if (!_changed)
        {
            foreach (HfsRecord record in _records) { record.Data.CopyTo(File, record.Place); }
            return;
        }

        List<HfsTreeLevel> levels = Levels();
        int needed = 1 + levels.Sum(level => level.Nodes.Count);
        List<int> maps = MapNodes();
        while (true)
        {
            int nodes = File.Length / NodeSize;
            int most = MapBits(maps);

            // A map node is taken for the nodes that the map has no bits for, from those that are new.
            if (nodes >= needed + maps.Count && most >= nodes) { break; }
            if (nodes < needed + maps.Count + (most < nodes ? 1 : 0))
            {
                byte[] longer = new byte[grow((needed + maps.Count + (most < nodes ? 1L : 0)) * NodeSize)];
                File.CopyTo(longer.AsSpan());
                File = longer;
                continue;
            }

            AddMapNode(maps, nodes);
        }

        Lay(levels, maps);
    }

    private int PlaceOf(byte[] key)
    {
        int low = 0;
        int high = _records.Count - 1;
        while (low <= high)
        {
            int middle = (low + high) / 2;
            int order = _compare(_records[middle].Key, key);
            if (order == 0) { return middle; }
            if (order < 0) { low = middle + 1; } else { high = middle - 1; }
        }

        return ~low;
    }

    // The leaves, and the index nodes over them up to the one that is the root: each node as the records it has.
    private List<HfsTreeLevel> Levels()
    {
        List<HfsTreeLevel> levels = [];
        if (_records.Count == 0) { return levels; }
        levels.Add(new(Divide(_records), LeafNode));
        while (levels[^1].Nodes.Count > 1)
        {
            // The numbers are not known yet.
            levels.Add(new(Divide([.. levels[^1].Nodes.Select(node => new HfsRecord(Filled(node[0].Key), new byte[NumberSize]))]), IndexNode));
        }

        return levels;
    }

    private byte[] Filled(byte[] key)
    {
        byte[] filled = new byte[_longestKey];
        key.AsSpan(0, Math.Min(key.Length, filled.Length)).CopyTo(filled);
        return filled;
    }

    // Divides records into nodes, as many in each as go in.
    private static List<List<HfsRecord>> Divide(IReadOnlyList<HfsRecord> records)
    {
        List<List<HfsRecord>> nodes = [[]];
        int room = Room();
        foreach (HfsRecord record in records)
        {
            int size = SizeOf(record) + 2;
            if (size > room)
            {
                nodes.Add([]);
                room = Room();
            }

            nodes[^1].Add(record);
            room -= size;
        }

        return nodes;

        // The place of what is free takes two bytes.
        static int Room() => NodeSize - Descriptor - 2;
    }

    private static int SizeOf(HfsRecord record) => ((1 + record.Key.Length + 1) & ~1) + ((record.Data.Length + 1) & ~1);

    // The nodes with more of the map, which lead from the header one to the next.
    private List<int> MapNodes()
    {
        List<int> maps = [];
        for (uint next = BinaryPrimitives.ReadUInt32BigEndian(File); next != 0; next = BinaryPrimitives.ReadUInt32BigEndian(Node(maps[^1])))
        {
            if (next >= File.Length / NodeSize || maps.Contains((int)next) || Node((int)next)[KindAt] != MapNode)
            {
                throw new InvalidDataException(Damaged);
            }

            maps.Add((int)next);
        }

        return maps;
    }

    private int MapBits(List<int> maps) => 8 * maps.Aggregate(HeaderMapEnd - HeaderMap, (bytes, map) => bytes + Map(map).Length);

    // The part of the map that a node has.
    private Span<byte> Map(int number)
    {
        if (number == 0) { return Node(0)[HeaderMap..HeaderMapEnd]; }
        Span<byte> node = Node(number);
        int start = BinaryPrimitives.ReadUInt16BigEndian(node[(NodeSize - 2)..]);
        int end = BinaryPrimitives.ReadUInt16BigEndian(node[(NodeSize - 4)..]);
        return start >= Descriptor && end > start && end <= NodeSize - 4 ? node[start..end] : throw new InvalidDataException(Damaged);
    }

    // Makes the file's last node one with more of the map.
    private void AddMapNode(List<int> maps, int nodes)
    {
        int number = nodes - 1;
        while (maps.Contains(number)) { number--; }
        BinaryPrimitives.WriteInt32BigEndian(Node(maps.Count == 0 ? 0 : maps[^1]), number);
        Span<byte> node = Node(number);
        node.Clear();
        node[KindAt] = MapNode;
        BinaryPrimitives.WriteUInt16BigEndian(node[CountAt..], 1);
        BinaryPrimitives.WriteUInt16BigEndian(node[(NodeSize - 2)..], Descriptor);
        BinaryPrimitives.WriteUInt16BigEndian(node[(NodeSize - 4)..], MapNodeEnd);
        maps.Add(number);
    }

    private Span<byte> Node(int number) => File.AsSpan(number * NodeSize, NodeSize);

    // Writes the nodes, the map and the header.
    private void Lay(List<HfsTreeLevel> levels, List<int> maps)
    {
        int next = 0;
        int[][] numbers = [.. levels.Select(level => level.Nodes.Select(_ => NextNumber()).ToArray())];
        for (int level = 0; level < levels.Count; level++)
        {
            int child = 0;
            for (int index = 0; index < numbers[level].Length; index++)
            {
                List<HfsRecord> records = levels[level].Nodes[index];
                if (level != 0)
                {
                    foreach (HfsRecord record in records)
                    {
                        BinaryPrimitives.WriteInt32BigEndian(record.Data, numbers[level - 1][child++]);
                    }
                }

                Span<byte> node = Node(numbers[level][index]);
                Fill(node, records);
                BinaryPrimitives.WriteInt32BigEndian(node, index + 1 < numbers[level].Length ? numbers[level][index + 1] : 0);
                BinaryPrimitives.WriteInt32BigEndian(node[4..], index == 0 ? 0 : numbers[level][index - 1]);
                node[KindAt] = levels[level].Kind;
                node[LevelAt] = (byte)(level + 1);
            }
        }

        int nodes = File.Length / NodeSize;
        int used = 1 + maps.Count + numbers.Sum(level => level.Length);
        HashSet<int> taken = [0, .. maps, .. numbers.SelectMany(level => level)];
        int first = 0;
        foreach (int part in maps.Prepend(0))
        {
            Span<byte> map = Map(part);
            map.Clear();
            for (int bit = 0; bit < map.Length * 8; bit++)
            {
                if (taken.Contains(first + bit)) { map[bit / 8] |= (byte)(0x80 >> (bit % 8)); }
            }

            first += map.Length * 8;
        }

        Span<byte> header = Node(0)[Descriptor..];
        BinaryPrimitives.WriteUInt16BigEndian(header, (ushort)levels.Count);
        BinaryPrimitives.WriteInt32BigEndian(header[2..], levels.Count == 0 ? 0 : numbers[^1][0]);
        BinaryPrimitives.WriteInt32BigEndian(header[6..], _records.Count);
        BinaryPrimitives.WriteInt32BigEndian(header[10..], levels.Count == 0 ? 0 : numbers[0][0]);
        BinaryPrimitives.WriteInt32BigEndian(header[14..], levels.Count == 0 ? 0 : numbers[0][^1]);
        BinaryPrimitives.WriteInt32BigEndian(header[22..], nodes);
        BinaryPrimitives.WriteInt32BigEndian(header[26..], nodes - used);

        int NextNumber()
        {
            do { next++; } while (maps.Contains(next));
            return next;
        }
    }

    private static void Fill(Span<byte> node, List<HfsRecord> records)
    {
        node.Clear();
        int at = Descriptor;
        int offset = NodeSize;
        foreach (HfsRecord record in records)
        {
            BinaryPrimitives.WriteUInt16BigEndian(node[(offset -= 2)..], (ushort)at);
            node[at] = (byte)record.Key.Length;
            record.Key.CopyTo(node[(at + 1)..]);
            record.Data.CopyTo(node[(at + ((1 + record.Key.Length + 1) & ~1))..]);
            at += SizeOf(record);
        }

        BinaryPrimitives.WriteUInt16BigEndian(node[(offset - 2)..], (ushort)at);
        BinaryPrimitives.WriteUInt16BigEndian(node[CountAt..], (ushort)records.Count);
    }
}
