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
///   Block 2 has the volume's information. It gives the places of two files, each a B*-tree of 512-byte nodes
///   (<see cref="HfsTree"/>): the catalog, with a record for each file and directory by its parent's number and its
///   name, and the extents, with the places of a file's blocks past the three runs that its record has.
///  </para>
///  <para>
///   A directory also has a thread, a record by its own number and no name, which gives its parent and its name. A file
///   can have one. The map of the blocks in use has a bit for each. A tree that has no more room grows by the bytes that
///   the information has for it, or only by what it needs when there is less free.
///  </para>
///  <para>
///   All of the volume's records number its blocks from the first allocation block, so a volume whose map of blocks needs
///   more room can have all of them moved as one piece.
///  </para>
/// </remarks>
internal sealed class HfsVolume : MacVolume, IDirectoryVolume, IResizableVolume
{
    private const int InformationStart = 2 * BlockSize;
    private const ushort Signature = 0x4244;
    private const int LongestVolumeName = 27;
    private const int LongestName = 31;
    private const uint RootParent = 1;
    private const uint ExtentsNumber = 3;
    private const uint CatalogNumber = 4;
    private const uint BadBlocksNumber = 5;
    private const string MapOutside = "Its map of blocks is outside the image.";
    private const uint FirstNumber = 16;
    private const byte DirectoryRecord = 1;
    private const byte FileRecord = 2;
    private const byte DirectoryThread = 3;
    private const byte FileThread = 4;
    private const byte ResourceFork = 0xFF;
    private const byte LockedFlag = 1;
    private const byte HasThreadFlag = 2;
    private const int DirectoryRecordSize = 70;
    private const int FileRecordSize = 102;
    private const int ThreadRecordSize = 46;
    private const int ThreadParent = 10;
    private const int ThreadName = 14;
    private const int RunSize = 4;
    private const int ExtentRecordSize = 3 * RunSize;
    private const int DataExtents = 74;
    private const int ResourceExtents = 86;
    private const int DeepestDirectory = 128;
    private const int CatalogKeySize = 6;
    private const int LongestCatalogKey = CatalogKeySize + LongestName;
    private const int ExtentKeySize = 7;

    // Where the information has the length of each tree's file, which its first three runs follow, and the bytes that
    // the file grows by.
    private const int ExtentsFile = 130;
    private const int CatalogFile = 146;
    private const int ExtentsClump = 74;
    private const int CatalogClump = 78;

    private readonly long _first;
    private readonly int _count;
    private readonly uint _size;
    private readonly HfsTree _extents;
    private readonly HfsTree _catalog;

    // The catalog's key of each file and directory, and each directory's number, by its path.
    private readonly Dictionary<string, byte[]> _keys = [];
    private readonly Dictionary<string, uint> _numbers = [];

    // The numbers of the files and directories, once something has asked.
    private HashSet<uint>? _taken;

    // Whether a tree's file got longer.
    private bool _grew;

    private HfsVolume(byte[] image, Func<byte[], byte[]> container, TimeProvider clock)
        : base(
            image,
            "HFS",
            MacText.ReadString(image.AsSpan(InformationStart + 36), LongestVolumeName),
            new(
                BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(InformationStart + 34)),
                BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(InformationStart + 18)),
                (int)BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(InformationStart + 20)),
                "blocks"),
            container,
            clock)
    {
        _count = BinaryPrimitives.ReadUInt16BigEndian(Information[18..]);
        _size = BinaryPrimitives.ReadUInt32BigEndian(Information[20..]);
        _first = BinaryPrimitives.ReadUInt16BigEndian(Information[28..]) * (long)BlockSize;
        if (_size == 0 || _size % BlockSize != 0 || _count == 0 || _first + (_count * (long)_size) > image.Length)
        {
            throw new InvalidDataException("The HFS volume's blocks are outside the image.");
        }

        // The extents' own file has no more runs than those three.
        _extents = HfsTree.Read(Tree(ExtentsFile, Runs(ExtentsFile)), ExtentKeySize, ExtentKeySize, CompareExtents);
        _catalog = HfsTree.Read(Tree(CatalogFile, CatalogRuns()), CatalogKeySize, LongestCatalogKey, CompareNames);
        Dictionary<uint, List<HfsRecord>> entries = [];
        foreach (HfsRecord entry in _catalog.Records)
        {
            if (!IsCatalogKey(entry.Key))
            {
                Report("The catalog has a record whose name or key has a wrong length, so it is not listed.");
                continue;
            }

            int needed = (entry.Data.Length == 0 ? 0 : entry.Data[0]) switch
            {
                DirectoryRecord => DirectoryRecordSize,
                FileRecord => FileRecordSize,
                _ => 0
            };

            if (needed == 0) { continue; }
            if (entry.Data.Length < needed)
            {
                Report($"The catalog's record of '{NameOf(entry.Key.AsSpan(5), LongestName)}' is cut short, so it is not listed.");
                continue;
            }

            uint parent = ParentOf(entry.Key);
            if (!entries.TryGetValue(parent, out List<HfsRecord>? siblings))
            {
                entries[parent] = siblings = [];
            }

            siblings.Add(entry);
        }

        if (!entries.Remove(RootParent, out List<HfsRecord>? roots)
            || roots.Find(entry => entry.Data[0] == DirectoryRecord) is not { } root)
        {
            throw new InvalidDataException("The HFS volume's catalog has no root directory.");
        }

        if (roots.Count != 1)
        {
            Report("The catalog has more beside the root directory, which is not listed.");
        }

        _keys[""] = root.Key;
        AddEntries(entries, "", DirectoryNumber(root.Data), depth: 0);
        if (entries.Count != 0)
        {
            Report($"{entries.Sum(entry => entry.Value.Count)} files and directories are in no directory, so they are not listed.");
        }

        ReportTables();
        if (Problems.Count == 0) { ReportBlocks(); }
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
    /// <exception cref="InvalidDataException">The blocks don't hold one, or its catalog doesn't read.</exception>
    public static HfsVolume Read(
        ReadOnlySpan<byte> blocks,
        Func<byte[], byte[]>? container = null,
        TimeProvider? clock = null,
        ReadOnlyMemory<byte> tags = default) => IsVolume(blocks)
            ? new(blocks.ToArray(), container ?? (changed => changed), clock ?? TimeProvider.System) { Tags = tags }
            : throw new InvalidDataException("The blocks have no HFS volume.");

    /// <inheritdoc/>
    public byte[] MakeDirectory(string path)
    {
        HfsVolume work = (HfsVolume)Copy();
        (string directory, string name) = work.Place(path);
        byte[] codes = Codes(name);
        string whole = Joined(directory, name);
        work.CheckFree(whole);
        if (whole.Count(character => character == '/') >= DeepestDirectory)
        {
            throw new IOException("The directories go too deep.");
        }

        uint number = work.NextNumber();
        uint parent = work._numbers[directory];
        byte[] record = new byte[DirectoryRecordSize];
        record[0] = DirectoryRecord;
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(6), number);
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(10), Now);
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(14), Now);
        work._catalog.Add(CatalogKey(parent, codes), record);
        byte[] thread = new byte[ThreadRecordSize];
        thread[0] = DirectoryThread;
        SetThread(thread, parent, codes);
        work._catalog.Add(CatalogKey(number, []), thread);
        work.Count(directory, isDirectory: true, 1);
        return Finish(work);
    }

    // The volume's last two blocks have a copy of its information and nothing.
    private const int AfterBlocks = 2 * BlockSize;

    /// <inheritdoc/>
    public long LeastLength
    {
        get
        {
            _ = Copy();
            int last = _count - 1;
            while (last > 0 && !IsUsed(last)) { last--; }
            return _first + ((last + 1) * (long)_size) + AfterBlocks;
        }
    }

    /// <inheritdoc/>
    public long MostLength =>
        Math.Max(_first, MapStart + (MacFormatter.MapBlocks(MacFormatter.MostBlocks) * BlockSize))
            + (MacFormatter.MostBlocks * (long)_size)
            + AfterBlocks;

    /// <inheritdoc/>
    public byte[] Resize(long length)
    {
        if (length % BlockSize != 0 || length < LeastLength || length > Math.Min(MostLength, Array.MaxLength))
        {
            throw new ArgumentOutOfRangeException(nameof(length), $"The volume cannot have {length:N0} bytes.");
        }

        // The map stays before the first block, where it has room, or else the blocks move by what it needs.
        long first = _first;
        int count = Count();
        long mapEnd = MapStart + ((long)MacFormatter.MapBlocks(count) * BlockSize);
        if (mapEnd > first)
        {
            first = mapEnd;
            count = Count();
        }

        byte[] image = new byte[length];
        int kept = Math.Min(count, _count);
        Image.AsSpan(0, MapStart).CopyTo(image);
        Image.AsSpan(MapStart, (_count + 7) / 8).CopyTo(image.AsSpan(MapStart));
        Blocks(0, kept).CopyTo(image.AsSpan((int)first));
        for (int block = kept; block < ((_count + 7) & ~7); block++)
        {
            image[MapStart + (block / 8)] &= (byte)~(0x80 >> (block % 8));
        }

        Span<byte> information = image.AsSpan(InformationStart, BlockSize);
        int free = BinaryPrimitives.ReadUInt16BigEndian(information[34..]);
        BinaryPrimitives.WriteUInt16BigEndian(information[18..], (ushort)count);
        BinaryPrimitives.WriteUInt16BigEndian(information[28..], (ushort)(first / BlockSize));
        BinaryPrimitives.WriteUInt16BigEndian(information[34..], (ushort)(free + count - _count));

        // Where the File Manager looks for free blocks next.
        if (BinaryPrimitives.ReadUInt16BigEndian(information[16..]) >= count)
        {
            BinaryPrimitives.WriteUInt16BigEndian(information[16..], 0);
        }

        information.CopyTo(image.AsSpan(image.Length - AfterBlocks));
        return image;

        int Count() => (int)Math.Min((length - first - AfterBlocks) / _size, MacFormatter.MostBlocks);
    }

    /// <inheritdoc/>
    protected override MacVolume Open(byte[] image) => new HfsVolume(image, changed => changed, Clock);

    // What is wrong with the trees and the map of blocks themselves.
    private void ReportTables()
    {
        if (!_extents.Records.All(record => record.Key.Length == ExtentKeySize && record.Data.Length >= ExtentRecordSize)
            || !_catalog.Records.All(record => IsCatalogKey(record.Key) && record.Data.Length != 0)
            || !_extents.IsInOrder
            || !_catalog.IsInOrder)
        {
            Report("Its catalog or extents tree is not in order.");
            return;
        }

        if (!HasMap)
        {
            Report(MapOutside);
        }
        else if (MapStart < InformationStart + BlockSize || MapStart + ((_count + 7) / 8) > _first)
        {
            Report("Its map of blocks is not between its information and its first block.");
        }

        // The records of a file's or directory's number are its own, and those below 16 are the system's, with the root's.
        HashSet<uint> numbers = [];
        foreach (HfsRecord record in Entries.Where(record => record.Data.Length >= NeededBy(record)))
        {
            uint number = NumberOf(record.Data);
            if (!numbers.Add(number) || (number < FirstNumber && ParentOf(record.Key) != RootParent))
            {
                Report($"'{NameOf(record.Key.AsSpan(5), LongestName)}' has a number of another's, or of the system's.");
            }
        }
    }

    // The catalog's records of files and directories.
    private IEnumerable<HfsRecord> Entries =>
        _catalog.Records.Where(record => record.Data is [DirectoryRecord or FileRecord, ..]);

    private static int NeededBy(HfsRecord entry) => entry.Data[0] == DirectoryRecord ? DirectoryRecordSize : FileRecordSize;

    /// <inheritdoc/>
    protected override int FirstBlock => (int)(_first / BlockSize);

    /// <inheritdoc/>
    protected override int AllocationBlocks => _count;

    /// <inheritdoc/>
    protected override bool IsFree(int block) => HasMap ? !IsUsed(block) : throw new InvalidDataException(MapOutside);

    /// <inheritdoc/>
    protected override void Mark(int block, bool free) => SetUsed((block, 1), !free);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A run past a file's end is the file's too, and so are those of the extents tree that nothing leads to.
    ///  </para>
    /// </remarks>
    protected override IEnumerable<(string Path, SectorKind Kind, IEnumerable<int> Blocks)> Owners()
    {
        Dictionary<uint, List<int>> extents = [];
        foreach (HfsRecord record in _extents.Records.Where(record => record.Key.Length == ExtentKeySize && record.Data.Length >= ExtentRecordSize))
        {
            uint number = ParentOf(record.Key);
            if (!extents.TryGetValue(number, out List<int>? blocks))
            {
                extents[number] = blocks = [];
            }

            blocks.AddRange(BlocksOf(Runs(record.Data)));
        }

        IEnumerable<int> Extents(uint number) => extents.Remove(number, out List<int>? blocks) ? blocks : [];

        // By the very array that is a record's key, not by what is in it: a damaged catalog can have two alike, or one
        // that doesn't compare.
        Dictionary<byte[], byte[]> records = _catalog.Records.ToDictionary(record => record.Key, record => record.Data);
        yield return ("The extents tree", SectorKind.Directory, BlocksOf(Runs(ExtentsFile)));
        yield return ("The catalog", SectorKind.Directory, BlocksOf(Runs(CatalogFile)).Concat(Extents(CatalogNumber)));
        yield return ("The list of bad blocks", SectorKind.System, Extents(BadBlocksNumber));
        foreach ((string path, byte[] key) in _keys)
        {
            if (!records.TryGetValue(key, out byte[]? record) || record[0] != FileRecord) { continue; }
            yield return (
                path,
                SectorKind.Used,
                BlocksOf(Runs(record.AsSpan(DataExtents))).Concat(BlocksOf(Runs(record.AsSpan(ResourceExtents)))).Concat(Extents(NumberOf(record))));
        }

        foreach ((uint number, List<int> blocks) in extents)
        {
            yield return ($"File {number}", SectorKind.Used, blocks);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The volume's count of its writes, which the ROM has there and not a time on this file system.
    ///  </para>
    /// </remarks>
    public override uint TagDate => BinaryPrimitives.ReadUInt32BigEndian(Information[70..]);

    /// <inheritdoc/>
    protected override bool AreTagsDated => false;

    /// <inheritdoc/>
    protected override uint FirstFile => FirstNumber;

    /// <inheritdoc/>
    protected override bool HasNumber(uint number) => (_taken ??= [.. Entries.Select(record => NumberOf(record.Data))]).Contains(number);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The File Manager takes a record out of a node by moving those after it over it, so what was at the node's end
    ///   stays past what it has now: the record itself when it was the last one. Else that is a second copy of the
    ///   last one, or of its end when it is longer than the record taken out, and it stays when the last one is
    ///   deleted too. Such a record can be older than the file's last change: of those that have its number the one
    ///   with the latest date is taken.
    ///  </para>
    /// </remarks>
    protected override IEnumerable<MacDeletedFile> Remnants()
    {
        Dictionary<uint, (byte[] Key, byte[] Record, int Place)> found = [];
        byte[] file = _catalog.File;
        for (int node = HfsTree.NodeSize; node + HfsTree.NodeSize <= file.Length; node += HfsTree.NodeSize)
        {
            for (int at = node + HfsTree.Descriptor; OldFile(file.AsSpan(at, node + HfsTree.NodeSize - at)) is { } length and >= 0; at += 2)
            {
                if (length == 0) { continue; }
                byte[] key = file[(at + 1)..(at + 1 + length)];
                int start = at + ((1 + length + 1) & ~1);
                byte[] record = file[start..(start + FileRecordSize)];
                uint number = NumberOf(record);
                if (number < FirstNumber || HasNumber(number)) { continue; }
                if (!found.TryGetValue(number, out (byte[], byte[] Record, int) other) || Modified(other.Record) <= Modified(record))
                {
                    found[number] = (key, record, at);
                }
            }
        }

        Dictionary<uint, string> directories = _numbers.ToDictionary(directory => directory.Value, directory => directory.Key);
        foreach ((uint number, (byte[] key, byte[] record, int place)) in found.OrderBy(entry => entry.Value.Place))
        {
            string? directory = directories.GetValueOrDefault(ParentOf(key));
            const string Lost = "The directory that it was in is gone, so it comes back in the volume's root.";
            const string Other = "By their tags, some of its blocks were last written for something else, so its contents may be that.";
            bool isWhole = true;
            bool isOverwritten = false;
            MacDeletedFork data = Fork(26, DataExtents, isResource: false);
            MacDeletedFork resources = Fork(36, ResourceExtents, isResource: true);
            ReadOnlyMemory<byte> finder = record.AsMemory(4, 16);
            string? doubt = isOverwritten ? Other : null;
            if (directory is null) { doubt = doubt is null ? Lost : $"{Lost} {doubt}"; }
            isWhole &= !data.Blocks.Intersect(resources.Blocks).Any();
            DeletedFile? listed = isWhole
                ? Listed(directory ?? "", MacText.Read(key.AsSpan(CatalogKeySize)), number, finder.Span, data.Length, place, doubt)
                : null;

            yield return new(
                listed,
                directory ?? "",
                number,
                finder,
                BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(44)),
                Modified(record),
                data,
                resources,
                record);

            // The extents tree has nothing of a fork's runs after the first three any more.
            MacDeletedFork Fork(int lengths, int extents, bool isResource)
            {
                uint length = BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(lengths));
                uint allocated = BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(lengths + 4));
                int[] blocks = [.. BlocksOf(Runs(record.AsSpan(extents))).Where(block => block < _count)];
                MacDeletedFork fork = new(length, blocks);
                isWhole &= length <= allocated
                    && (long)_size * blocks.Length == allocated
                    && blocks.Distinct().Count() == blocks.Length;

                isOverwritten |= IsOverwritten(number, isResource, fork);

                return fork;
            }
        }

        static uint Modified(byte[] record) => BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(48));
    }

    // The length of a key that has a file's record after it, 0 when there is none here, or null when there is no room for
    // one.
    private static int? OldFile(ReadOnlySpan<byte> bytes)
    {
        if (bytes.Length < CatalogKeySize + 2 + FileRecordSize) { return null; }
        int length = bytes[0];
        int start = (1 + length + 1) & ~1;
        return length is > CatalogKeySize and <= LongestCatalogKey
            && bytes[1] == 0
            && bytes[CatalogKeySize] == length - CatalogKeySize
            && start + FileRecordSize <= bytes.Length
            && bytes[start] == FileRecord
            && bytes[start + 1] == 0
                ? length
                : 0;
    }

    /// <inheritdoc/>
    protected override void Restore(MacDeletedFile file, byte[] name)
    {
        byte[] record = file.Record?.ToArray() ?? new byte[FileRecordSize];
        record[0] = FileRecord;

        // A file's thread was deleted with it.
        record[2] &= unchecked((byte)~HasThreadFlag);
        file.FinderInfo.CopyTo(record.AsMemory(4));
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(20), file.Number);
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(44), file.Created);
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(48), file.Modified);
        Fork(file.Data, 0, 26, DataExtents);
        Fork(file.Resources, ResourceFork, 36, ResourceExtents);
        _catalog.Add(CatalogKey(_numbers[file.Directory], name), record);
        Count(file.Directory, isDirectory: false, 1);
        uint next = BinaryPrimitives.ReadUInt32BigEndian(Information[30..]);
        BinaryPrimitives.WriteUInt32BigEndian(Information[30..], Math.Max(next, file.Number + 1));

        void Fork(MacDeletedFork fork, byte kind, int lengths, int extents)
        {
            List<(int First, int Count)> runs = [];
            foreach (int block in fork.Blocks)
            {
                if (runs.Count != 0 && runs[^1].First + runs[^1].Count == block)
                {
                    runs[^1] = (runs[^1].First, runs[^1].Count + 1);
                }
                else
                {
                    runs.Add((block, 1));
                }
            }

            foreach ((int First, int Count) run in runs) { SetUsed(run, used: true); }
            BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(lengths), fork.Length);
            BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(lengths + 4), (uint)fork.Blocks.Count * _size);
            PutAllRuns(record.AsSpan(extents), kind, file.Number, runs);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The block of the information's copy is a file's or free on a volume that has none.
    ///  </para>
    /// </remarks>
    protected override IEnumerable<int> Tables
    {
        get
        {
            IEnumerable<int> tables = Enumerable.Range(2, Math.Max(0, FirstBlock - 2));
            return BinaryPrimitives.ReadUInt16BigEndian(InformationCopy) == Signature ? tables.Append(CopyBlock) : tables;
        }
    }

    /// <inheritdoc/>
    protected override IEnumerable<(uint File, bool IsTable, bool IsResource, IEnumerable<int> Blocks)> TaggedForks()
    {
        yield return (ExtentsNumber, true, false, BlocksOf(Runs(ExtentsFile)));
        yield return (CatalogNumber, true, false, BlocksOf(CatalogRuns()));
        foreach (byte[] record in _catalog.Records.Select(entry => entry.Data).Where(IsWholeFile))
        {
            uint number = NumberOf(record);
            yield return (number, false, false, BlocksOf(AllRuns(record.AsSpan(DataExtents), 0, number)));
            yield return (number, false, true, BlocksOf(AllRuns(record.AsSpan(ResourceExtents), ResourceFork, number)));
        }

        static bool IsWholeFile(byte[] data) => data.Length >= FileRecordSize && data[0] == FileRecord;
    }

    private static IEnumerable<int> BlocksOf(List<(int First, int Count)> runs) =>
        runs.SelectMany(run => Enumerable.Range(run.First, run.Count));

    /// <inheritdoc/>
    protected override void MarkTables(SectorMapBuilder map)
    {
        for (int block = 0; block * BlockSize < (_count + 7) / 8; block++)
        {
            map.Mark((MapStart / BlockSize) + block, SectorKind.Directory);
        }
    }

    /// <inheritdoc/>
    protected override bool CountsAgree(bool exactly)
    {
        // What the volume, its trees and each directory count is what is there, and each thread and piece is of one of those.
        HashSet<uint> numbers = [.. Entries.Select(record => NumberOf(record.Data))];
        HashSet<uint> files = [.. Entries.Where(record => record.Data[0] == FileRecord).Select(record => NumberOf(record.Data))];
        if (!_extents.HasEveryRecord
            || !_catalog.HasEveryRecord
            || BinaryPrimitives.ReadInt32BigEndian(Information[84..]) != files.Count
            || BinaryPrimitives.ReadInt32BigEndian(Information[88..]) != numbers.Count - files.Count - 1
            || _catalog.Records.Any(record => record.Data[0] is not (DirectoryRecord or FileRecord) && !numbers.Contains(ParentOf(record.Key)))
            || _extents.Records.Any(record => ParentOf(record.Key) is not (CatalogNumber or BadBlocksNumber) && !files.Contains(ParentOf(record.Key)))
            || !_numbers.Keys.All(path => BinaryPrimitives.ReadUInt16BigEndian(Record(path).AsSpan(4)) == List(path).Count))
        {
            return false;
        }

        return Owners().Where(owner => owner.Kind == SectorKind.Used).All(owner =>
        {
            byte[] record = Record(owner.Path);
            long counted = BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(30)) + (long)BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(40));
            long has = owner.Blocks.Count() * (long)_size;
            return exactly ? has == counted : has >= counted;
        });
    }

    /// <inheritdoc/>
    protected override void Put(string directory, string? replaced, MacFileContents file)
    {
        byte[] record;
        uint number;
        if (replaced is null)
        {
            number = NextNumber();
            record = new byte[FileRecordSize];
            record[0] = FileRecord;
            BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(20), number);
            _catalog.Add(CatalogKey(_numbers[directory], file.Name), record);
            Count(directory, isDirectory: false, 1);
        }
        else
        {
            // The number, the Finder's second part and the bytes that the file grows by stay.
            record = Record(replaced);
            number = BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(20));
            Release(record, number);
        }

        record[2] = (byte)(file.Locked ? record[2] | LockedFlag : record[2] & ~LockedFlag);
        file.FinderInfo.CopyTo(record.AsSpan(4));
        Store(record, number, 0, 24, DataExtents, file.Data);
        Store(record, number, ResourceFork, 34, ResourceExtents, file.Resources);
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(44), file.Created);
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(48), file.Modified);
    }

    /// <inheritdoc/>
    protected override void Remove(string path)
    {
        byte[] record = Record(path);
        bool isDirectory = record[0] == DirectoryRecord;
        uint number = NumberOf(record);
        if (!isDirectory) { Release(record, number); }
        _catalog.Remove(_keys[path]);
        _catalog.Remove(CatalogKey(number, []));
        Count(DirectoryOf(path), isDirectory, -1);
    }

    /// <inheritdoc/>
    protected override void Rename(string path, byte[] name)
    {
        byte[] record = Record(path);
        uint parent = ParentOf(_keys[path]);
        _catalog.Remove(_keys[path]);
        _catalog.Add(CatalogKey(parent, name), record);
        if (_catalog.Find(CatalogKey(NumberOf(record), [])) is { Data: [DirectoryThread or FileThread, ..] thread }
            && thread.Length >= ThreadRecordSize)
        {
            SetThread(thread, parent, name);
        }

        BinaryPrimitives.WriteUInt32BigEndian(Record(DirectoryOf(path)).AsSpan(14), Now);
    }

    /// <inheritdoc/>
    protected override void Lock(string path, bool locked)
    {
        byte[] record = Record(path);
        record[2] = (byte)(locked ? record[2] | LockedFlag : record[2] & ~LockedFlag);
    }

    /// <inheritdoc/>
    protected override void Flush()
    {
        // The catalog's blocks can go into the extents, so it is first.
        _catalog.Write(bytes => Grow(CatalogFile, CatalogClump, CatalogRuns(), bytes, PutCatalogRuns));
        _extents.Write(bytes => Grow(ExtentsFile, ExtentsClump, Runs(ExtentsFile), bytes, PutExtentsRuns));
        Write(CatalogRuns(), _catalog.File);
        Write(Runs(ExtentsFile), _extents.File);
        int free = 0;
        for (int block = 0; block < _count; block++)
        {
            if (!IsUsed(block)) { free++; }
        }

        BinaryPrimitives.WriteUInt32BigEndian(Information[6..], Now);
        BinaryPrimitives.WriteUInt16BigEndian(Information[34..], (ushort)free);
        BinaryPrimitives.WriteUInt32BigEndian(Information[70..], BinaryPrimitives.ReadUInt32BigEndian(Information[70..]) + 1);

        // The information's copy, in the volume's last block but one, is only for finding the trees again.
        Span<byte> copy = InformationCopy;
        if (_grew && BinaryPrimitives.ReadUInt16BigEndian(copy) == Signature)
        {
            Information[ExtentsFile..(CatalogFile + 4 + ExtentRecordSize)].CopyTo(copy[ExtentsFile..]);
        }
    }

    // The extents are in order by the file, its fork and the block in it.
    private static int CompareExtents(byte[] first, byte[] second)
    {
        int order = first.AsSpan(1, 4).SequenceCompareTo(second.AsSpan(1, 4));
        if (order == 0) { order = first[0].CompareTo(second[0]); }
        return order == 0 ? first.AsSpan(5, 2).SequenceCompareTo(second.AsSpan(5, 2)) : order;
    }

    // The catalog is in order by the parent and the name.
    private static int CompareNames(byte[] first, byte[] second)
    {
        int order = first.AsSpan(1, 4).SequenceCompareTo(second.AsSpan(1, 4));
        return order == 0 ? MacText.Compare(first.AsSpan(CatalogKeySize, first[5]), second.AsSpan(CatalogKeySize, second[5])) : order;
    }

    // A key has a byte of its own, the parent's number, and the name with its length.
    private static byte[] CatalogKey(uint parent, ReadOnlySpan<byte> name)
    {
        byte[] key = new byte[CatalogKeySize + name.Length];
        BinaryPrimitives.WriteUInt32BigEndian(key.AsSpan(1), parent);
        key[5] = (byte)name.Length;
        name.CopyTo(key.AsSpan(CatalogKeySize));
        return key;
    }

    private static bool IsCatalogKey(byte[] key) =>
        key.Length >= CatalogKeySize && key[5] <= LongestName && key.Length >= CatalogKeySize + key[5];

    private static byte[] ExtentKey(byte fork, uint file, int block)
    {
        byte[] key = new byte[ExtentKeySize];
        key[0] = fork;
        BinaryPrimitives.WriteUInt32BigEndian(key.AsSpan(1), file);
        BinaryPrimitives.WriteUInt16BigEndian(key.AsSpan(5), (ushort)block);
        return key;
    }

    private static uint ParentOf(byte[] key) => BinaryPrimitives.ReadUInt32BigEndian(key.AsSpan(1));

    private static uint DirectoryNumber(ReadOnlySpan<byte> record) => BinaryPrimitives.ReadUInt32BigEndian(record[6..]);

    private static uint NumberOf(byte[] record) => record[0] == DirectoryRecord
        ? DirectoryNumber(record)
        : BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(20));

    private static string DirectoryOf(string path) => path.LastIndexOf('/') is int slash and >= 0 ? path[..slash] : "";

    private static void SetThread(byte[] thread, uint parent, byte[] name)
    {
        BinaryPrimitives.WriteUInt32BigEndian(thread.AsSpan(ThreadParent), parent);
        thread.AsSpan(ThreadName).Clear();
        thread[ThreadName] = (byte)name.Length;
        name.CopyTo(thread.AsSpan(ThreadName + 1));
    }

    // The runs that are in a record: each its first block and count, without those of no blocks.
    private static List<(int First, int Count)> Runs(ReadOnlySpan<byte> extents)
    {
        List<(int, int)> runs = [];
        for (int run = 0; run < ExtentRecordSize; run += RunSize)
        {
            int count = BinaryPrimitives.ReadUInt16BigEndian(extents[(run + 2)..]);
            if (count != 0)
            {
                runs.Add((BinaryPrimitives.ReadUInt16BigEndian(extents[run..]), count));
            }
        }

        return runs;
    }

    // Writes up to three runs, and nothing in the places of the others.
    private static void PutRuns(Span<byte> extents, IEnumerable<(int First, int Count)> runs)
    {
        extents[..ExtentRecordSize].Clear();
        foreach ((int first, int count) in runs.Take(ExtentRecordSize / RunSize))
        {
            BinaryPrimitives.WriteUInt16BigEndian(extents, (ushort)first);
            BinaryPrimitives.WriteUInt16BigEndian(extents[2..], (ushort)count);
            extents = extents[RunSize..];
        }
    }

    // The first three runs of a tree's file.
    private List<(int First, int Count)> Runs(int tree) => Runs(Information[(tree + 4)..]);

    private List<(int First, int Count)> CatalogRuns() => AllRuns(Information[(CatalogFile + 4)..], 0, CatalogNumber);

    // The runs in a file's record and in the extents after it, as far as they go on.
    private List<(int First, int Count)> AllRuns(ReadOnlySpan<byte> extents, byte fork, uint file)
    {
        List<(int First, int Count)> runs = Runs(extents);
        for (int blocks = runs.Sum(run => run.Count); blocks is > 0 and <= ushort.MaxValue;)
        {
            if (_extents.Find(ExtentKey(fork, file, blocks)) is not { } more || more.Data.Length < ExtentRecordSize)
            {
                break;
            }

            List<(int First, int Count)> next = Runs(more.Data);
            if (next.Count == 0) { break; }
            runs.AddRange(next);
            blocks += next.Sum(run => run.Count);
        }

        return runs;
    }

    private byte[] Record(string path) =>
        _catalog.Find(_keys[path])?.Data ?? throw new InvalidOperationException($"The catalog has no '{path}'.");

    // Adds what a directory holds. Its entries are taken from the list, so one that leads back to itself ends there.
    private void AddEntries(Dictionary<uint, List<HfsRecord>> entries, string path, uint number, int depth)
    {
        _numbers[path] = number;
        if (!entries.Remove(number, out List<HfsRecord>? inside)) { return; }
        if (depth > DeepestDirectory)
        {
            Report($"The directories in '{path}' go too deep, so they are not listed.");
            return;
        }

        foreach (HfsRecord entry in inside)
        {
            string name = NameOf(entry.Key.AsSpan(5), LongestName);
            byte[] record = entry.Data;
            if (record[0] == DirectoryRecord)
            {
                string inner = AddDirectory(
                    path,
                    name,
                    MacText.ReadTime(BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(14))),
                    IsHidden(record.AsSpan(22, 16)));

                _keys[inner] = entry.Key;
                AddEntries(entries, inner, DirectoryNumber(record), depth + 1);
                continue;
            }

            uint file = NumberOf(record);
            MacFile found = new(
                name,
                entry.Key.AsSpan(CatalogKeySize, entry.Key[5]).ToArray(),
                record.AsMemory(4, 16),
                (record[2] & LockedFlag) != 0,
                BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(44)),
                BinaryPrimitives.ReadUInt32BigEndian(record.AsSpan(48)),
                Fork(file, 0, record.AsSpan(26), record.AsSpan(DataExtents)),
                Fork(file, ResourceFork, record.AsSpan(36), record.AsSpan(ResourceExtents)));

            _keys[AddFile(path, found, (int)((found.Data.Allocated + found.Resources.Allocated) / _size))] = entry.Key;
        }
    }

    private MacFork Fork(uint file, byte fork, ReadOnlySpan<byte> lengths, ReadOnlySpan<byte> extents)
    {
        uint length = BinaryPrimitives.ReadUInt32BigEndian(lengths);
        uint allocated = BinaryPrimitives.ReadUInt32BigEndian(lengths[4..]);
        List<(int First, int Count)> runs = AllRuns(extents, fork, file);
        return ProblemOf(runs, length) is { } problem
            ? new(length, allocated, Contents: null, problem)
            : new(length, allocated, () => Contents(runs, length), Problem: null);
    }

    // One of the two trees' files.
    private byte[] Tree(int tree, List<(int First, int Count)> runs)
    {
        uint length = BinaryPrimitives.ReadUInt32BigEndian(Information[tree..]);
        return ProblemOf(runs, length) is { } problem ? throw new InvalidDataException(problem) : Contents(runs, length);
    }

    // Why a fork doesn't read, or null when it does.
    private string? ProblemOf(List<(int First, int Count)> runs, uint length)
    {
        if (length > _count * (long)_size) { return "It is longer than the volume."; }
        long blocks = 0;
        foreach ((int first, int count) in runs)
        {
            if (blocks * _size >= length) { break; }
            if (first + count > _count) { return "Its blocks are outside the volume."; }
            blocks += count;
        }

        return blocks * _size < length ? "Its blocks end before it does." : null;
    }

    private byte[] Contents(List<(int First, int Count)> runs, uint length)
    {
        byte[] contents = new byte[length];
        int done = 0;
        foreach ((int first, int count) in runs)
        {
            int part = (int)Math.Min(count * (long)_size, length - done);
            if (part == 0) { break; }
            Blocks(first, count)[..part].CopyTo(contents.AsSpan(done));
            done += part;
        }

        return contents;
    }

    private Span<byte> Blocks(int first, int count) =>
        Image.AsSpan((int)(_first + (first * (long)_size)), (int)(count * (long)_size));

    // Writes contents to runs with room for them, and zeros after them.
    private void Write(List<(int First, int Count)> runs, ReadOnlySpan<byte> contents)
    {
        foreach ((int first, int count) in runs)
        {
            Span<byte> blocks = Blocks(first, count);
            int part = Math.Min(blocks.Length, contents.Length);
            contents[..part].CopyTo(blocks);
            blocks[part..].Clear();
            contents = contents[part..];
        }
    }

    private bool HasMap => MapStart + ((_count + 7) / 8) <= Image.Length;

    // Where the map of blocks is.
    private int MapStart => BinaryPrimitives.ReadUInt16BigEndian(Information[14..]) * BlockSize;

    // The place in the map of blocks of a block's bit, whose byte's first bit is its highest.
    private ref byte MapByte(int block) =>
        ref Image[MapStart + (block / 8)];

    private bool IsUsed(int block) => (MapByte(block) & (0x80 >> (block % 8))) != 0;

    private void SetUsed((int First, int Count) run, bool used)
    {
        for (int block = run.First; block < run.First + run.Count; block++)
        {
            ref byte map = ref MapByte(block);
            int bit = 0x80 >> (block % 8);
            map = (byte)(used ? map | bit : map & ~bit);
        }
    }

    // Takes free blocks: the first ones that are all in a row, or else the longest rows there are.
    private List<(int First, int Count)> Take(int count)
    {
        if (count == 0) { return []; }
        List<(int First, int Count)> free = [];
        for (int block = 0; block < _count; block++)
        {
            if (IsUsed(block)) { continue; }
            if (free.Count != 0 && free[^1].First + free[^1].Count == block)
            {
                free[^1] = (free[^1].First, free[^1].Count + 1);
            }
            else
            {
                free.Add((block, 1));
            }
        }

        int all = free.Sum(run => run.Count);
        if (all < count)
        {
            throw new IOException($"The volume has {all:N0} blocks free, and the change needs {count:N0} more.");
        }

        List<(int First, int Count)> taken = [];
        int place = free.FindIndex(run => run.Count >= count);
        IEnumerable<(int First, int Count)> from = place >= 0 ? free.GetRange(place, 1) : free.OrderByDescending(run => run.Count);
        foreach ((int first, int length) in from)
        {
            (int First, int Count) run = (first, Math.Min(length, count));
            SetUsed(run, used: true);
            taken.Add(run);
            count -= run.Count;
            if (count == 0) { break; }
        }

        return taken;
    }

    // Writes a fork, and into its file's record its first block, which is always 0, its length and the bytes of its
    // blocks.
    private void Store(byte[] record, uint number, byte fork, int place, int extents, byte[] contents)
    {
        int blocks = (int)((contents.Length + (long)_size - 1) / _size);
        List<(int First, int Count)> runs = Take(blocks);
        Write(runs, contents);
        BinaryPrimitives.WriteUInt16BigEndian(record.AsSpan(place), 0);
        BinaryPrimitives.WriteInt32BigEndian(record.AsSpan(place + 2), contents.Length);
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(place + 6), (uint)blocks * _size);
        PutAllRuns(record.AsSpan(extents), fork, number, runs);
    }

    // Puts a fork's first three runs in its place, and the others in the extents tree.
    private void PutAllRuns(Span<byte> place, byte fork, uint number, List<(int First, int Count)> runs)
    {
        PutRuns(place, runs);
        int blocks = 0;
        foreach ((int First, int Count)[] part in runs.Chunk(ExtentRecordSize / RunSize))
        {
            if (blocks != 0)
            {
                byte[] more = new byte[ExtentRecordSize];
                PutRuns(more, part);
                _extents.Add(ExtentKey(fork, number, blocks), more);
            }

            blocks += part.Sum(run => run.Count);
        }
    }

    // Frees the blocks of a file's forks, and removes its extents.
    private void Release(byte[] record, uint number)
    {
        foreach ((int First, int Count) run in Runs(record.AsSpan(DataExtents)).Concat(Runs(record.AsSpan(ResourceExtents))))
        {
            Free(run);
        }

        foreach (HfsRecord extents in ExtentsOf(number))
        {
            foreach ((int First, int Count) run in Runs(extents.Data)) { Free(run); }
            _extents.Remove(extents.Key);
        }
    }

    private void Free((int First, int Count) run)
    {
        for (int block = run.First; block < run.First + run.Count; block++)
        {
            if (!Kept.Contains(block)) { SetUsed((block, 1), used: false); }
        }
    }

    private HfsRecord[] ExtentsOf(uint number) =>
        [.. _extents.Records.Where(record => BinaryPrimitives.ReadUInt32BigEndian(record.Key.AsSpan(1)) == number)];

    // The number of a new file or directory.
    private uint NextNumber()
    {
        // A damaged volume can have records of a number that no file or directory has, which a new one doesn't take over.
        uint next = Math.Max(BinaryPrimitives.ReadUInt32BigEndian(Information[30..]), FirstNumber);
        foreach (HfsRecord record in _extents.Records)
        {
            next = Math.Max(next, BinaryPrimitives.ReadUInt32BigEndian(record.Key.AsSpan(1)) + 1);
        }

        foreach (HfsRecord record in _catalog.Records)
        {
            next = Math.Max(next, ParentOf(record.Key) + 1);
            if (record.Data[0] is DirectoryRecord or FileRecord)
            {
                next = Math.Max(next, NumberOf(record.Data) + 1);
            }
        }

        BinaryPrimitives.WriteUInt32BigEndian(Information[30..], next + 1);
        return next;
    }

    // Counts one more or less in a directory and on the volume, and dates the directory.
    private void Count(string directory, bool isDirectory, int change)
    {
        byte[] record = Record(directory);
        AddTo(record.AsSpan(4));
        BinaryPrimitives.WriteUInt32BigEndian(record.AsSpan(14), Now);
        if (directory.Length == 0) { AddTo(Information[(isDirectory ? 82 : 12)..]); }
        Span<byte> total = Information[(isDirectory ? 88 : 84)..];
        BinaryPrimitives.WriteInt32BigEndian(total, BinaryPrimitives.ReadInt32BigEndian(total) + change);

        void AddTo(Span<byte> count) =>
            BinaryPrimitives.WriteUInt16BigEndian(count, (ushort)(BinaryPrimitives.ReadUInt16BigEndian(count) + change));
    }

    // Makes a tree's file longer, to so many bytes at least, and gives its new length.
    private int Grow(
        int tree,
        int clump,
        List<(int First, int Count)> runs,
        long bytes,
        Action<List<(int First, int Count)>> put)
    {
        int blocks = runs.Sum(run => run.Count);
        int needed = (int)((bytes + _size - 1) / _size) - blocks;
        if (needed > 0)
        {
            int free = Enumerable.Range(0, _count).Count(block => !IsUsed(block));
            int more = (int)Math.Min(BinaryPrimitives.ReadUInt32BigEndian(Information[clump..]) / _size, _count);
            int taken = more > needed && more <= free ? more : needed;
            foreach ((int First, int Count) run in Take(taken))
            {
                // One right after the last makes it longer.
                if (runs[^1].First + runs[^1].Count == run.First)
                {
                    runs[^1] = (runs[^1].First, runs[^1].Count + run.Count);
                }
                else
                {
                    runs.Add(run);
                }
            }

            blocks += taken;
            put(runs);
        }

        BinaryPrimitives.WriteUInt32BigEndian(Information[tree..], (uint)blocks * _size);
        _grew = true;
        return (int)(blocks * (long)_size);
    }

    private void PutCatalogRuns(List<(int First, int Count)> runs)
    {
        foreach (HfsRecord extents in ExtentsOf(CatalogNumber)) { _extents.Remove(extents.Key); }
        PutAllRuns(Information[(CatalogFile + 4)..], 0, CatalogNumber, runs);
    }

    private void PutExtentsRuns(List<(int First, int Count)> runs)
    {
        if (runs.Count > ExtentRecordSize / RunSize)
        {
            throw new IOException("The volume's files are in too many pieces for its extents tree.");
        }

        PutRuns(Information[(ExtentsFile + 4)..], runs);
    }
}
