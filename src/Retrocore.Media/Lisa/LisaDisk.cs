// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Macintosh;

namespace Retrocore.Media.Lisa;

/// <summary>
///  A disk of the Lisa's operating system, the Office System's and the Workshop's: its files, by number and by name.
/// </summary>
/// <remarks>
///  <para>
///   Apple's <em>Operating System Reference Manual for the Lisa</em> and its notes for release 3.0 say what a disk has:
///   the medium descriptor data file (MDDF), files with attributes and 128 bytes of label, and catalogs in catalogs. The
///   layout is not in them. It is read here from Apple's own disks, and from what the Workshop 3.0 changed on a disk as
///   it made, copied, renamed and deleted files.
///  </para>
///  <para>
///   The disk is pages of 512 bytes, from the MDDF, page 0, on. Page 1 starts the bitmap of the pages in use, the lowest
///   bit first. The s-list after it has 14 bytes for each file number: its hint page, its first page, its length and how
///   often the number was used before. The hint page has the name, times and attributes, and the runs of pages that the
///   file has. Each page's tags have the file too (<see cref="LisaTag"/>).
///  </para>
///  <para>
///   The names are in one B-tree for every catalog. Its nodes are four pages each. A key is 36 bytes: <c>$24</c>, the
///   number of the catalog that the name is in, and the name, by whose capitals they sort. A catalog also has a header
///   entry without a name, with its parent's number and its own name.
///  </para>
///  <para>
///   Only version 17 of the file system, which releases 2 and 3 have, is read.
///  </para>
/// </remarks>
internal sealed partial class LisaDisk
{
    /// <summary>
    ///  How many bytes a page has.
    /// </summary>
    internal const int PageSize = 512;

    /// <summary>
    ///  The longest name of a file, a catalog or a disk.
    /// </summary>
    internal const int LongestName = 32;

    /// <summary>
    ///  How many catalogs deep a file can be here. The Lisa's own limit, if it has one, is not known.
    /// </summary>
    internal const int DeepestCatalog = 32;

    // The MDDF, which only this version is known to have so.
    private const int Version = 17;
    private const ushort MddfFile = 1;
    private const ushort CatalogFile = 4;
    private const int NamePlace = 0x0C;
    private const int MachinePlace = 0x52;
    private const int FirstBlockPlace = 0x6C;
    private const int LastPagePlace = 0x74;
    private const int BlocksPlace = 0x78;
    private const int PageSizePlace = 0x7E;
    private const int MapPlace = 0x88;
    private const int MapPagesPlace = 0x92;
    private const int ListPlace = 0x94;
    private const int ListRecordsPlace = 0x98;
    private const int ListPagesPlace = 0x9A;
    private const int FirstFilePlace = 0x9C;
    private const int NextFilePlace = 0x9E;
    private const int LastFilePlace = 0xA0;
    private const int FileCountPlace = 0xB0;
    private const int FreePlace = 0xBA;
    private const int RootPlace = 0x12E;
    private const int DepthPlace = 0x132;
    private const int LastCatalogPlace = 0x134;

    // A file's record in the s-list.
    private const int ListRecordSize = 14;

    // The hint page.
    private const int HintPagesPlace = 0x80;
    private const int HintRunsPlace = 0x86;
    private const int HintRunPlace = 0x88;
    private const int HintLabelPlace = 0x180;
    private const int HintCatalogPlace = 0x6C;
    private const int HintModifiedPlace = 0x36;
    private const int HintSafetyPlace = 0x47;
    private const int RunSize = 6;
    private const int MostRuns = (HintLabelPlace - HintRunPlace) / RunSize;

    // The tree of names.
    private const int NodePages = 4;
    private const int NodeSize = NodePages * PageSize;
    private const int NodeEndsPlace = 0x7F0;
    private const int NodeCountPlace = 0x7F2;
    private const int NodeLastPlace = 0x7F6;
    private const int NodeNextPlace = 0x7FA;
    private const int NodeKindPlace = 0x7FE;
    private const int KeySize = 36;
    private const int KeyNamePlace = 3;
    private const int IndexSize = 4 + KeySize;
    private const int DeepestTree = 8;

    // A name's record, after its key.
    private const byte CatalogRecord = 1;
    private const byte FileRecord = 3;
    private const byte HeaderRecord = 8;
    private const int FileModifiedPlace = KeySize + 8;
    private const int FileFlagsPlace = KeySize + 22;
    private const int FileSize = KeySize + 28;
    private const int CatalogSize = KeySize + 12;
    private const byte SafetyFlag = 4;

    private static readonly DateTime s_start = new(1901, 1, 1);

    private readonly TaggedBlockDevice _device;
    private readonly bool _isInterleaved;
    private readonly byte[] _mddf;
    private readonly byte[] _map;
    private readonly List<int> _nodes = [];
    private readonly List<byte[]> _entries = [];
    private readonly List<string> _problems = [];

    private LisaDisk(TaggedBlockDevice device, byte[] mddf, bool isInterleaved, byte[]? map = null)
    {
        _device = device;
        _mddf = mddf;
        _isInterleaved = isInterleaved;
        FirstBlock = (int)Long(mddf, FirstBlockPlace);
        Pages = (int)Long(mddf, LastPagePlace) + 1;
        Blocks = (int)Long(mddf, BlocksPlace);
        _map = map ?? [.. Enumerable.Range(MapStart, MapPages).SelectMany(Page)];
        if (map is not null)
        {
            // One that is being made has no names yet.
            Files = [];
            return;
        }

        IsRead = ReadTree();
        Files = ReadFiles();
    }

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="device">Its blocks and their tags, which changes then change.</param>
    /// <returns>The disk, or null when it is not one of the Lisa's operating system.</returns>
    internal static LisaDisk? Read(TaggedBlockDevice device)
    {
        if (Find(device) is not var (mddf, isInterleaved) || Word(mddf, 0) != Version) { return null; }
        long last = Long(mddf, LastPagePlace);
        long blocks = Long(mddf, BlocksPlace);
        bool isRight = Word(mddf, PageSizePlace) == PageSize
            && blocks <= device.BlockCount
            && last is > 0 and < int.MaxValue
            && Long(mddf, FirstBlockPlace) + last < blocks
            && Fits(MapPlace, MapPagesPlace)
            && Fits(ListPlace, ListPagesPlace)
            && Word(mddf, MapPagesPlace) * PageSize * 8L > last
            && Word(mddf, ListRecordsPlace) is > 0 and <= PageSize / ListRecordSize

            // Any of the last blocks can be the one that is furthest on.
            && (!isInterleaved || Enumerable.Range((int)Math.Max(blocks - 16, 0), 16).All(block => block >= blocks || Interleaved(block) < device.BlockCount));

        return isRight ? new(device, mddf, isInterleaved) : null;

        bool Fits(int start, int count) => Long(mddf, start) is > 0 and uint first && (long)first + Word(mddf, count) - 1 <= last;
    }

    /// <summary>
    ///  Gets the version of a file system of the Lisa's that is not read.
    /// </summary>
    /// <param name="device">The disk.</param>
    /// <returns>The version, or null when the disk has none or it is read.</returns>
    internal static int? OtherVersion(TaggedBlockDevice device) =>
        Find(device) is var (mddf, _) && Word(mddf, 0) is > 0 and < 32 and not Version and ushort version ? version : null;

    // The MDDF, whose place its own tags and what it says of its block agree on, and whether the blocks are interleaved.
    private static (byte[] Mddf, bool IsInterleaved)? Find(TaggedBlockDevice device)
    {
        Span<byte> tags = stackalloc byte[ProFileImage.TagSize];
        tags = tags[..device.TagSize];
        for (uint block = 0; block < device.BlockCount; block++)
        {
            device.ReadTags(block, tags);
            if (LisaTag.Read(tags) is not { File: MddfFile, Place: 0 }) { continue; }
            byte[] mddf = new byte[PageSize];
            device.ReadBlock(block, mddf);
            uint first = Long(mddf, FirstBlockPlace);
            if (first == block) { return (mddf, false); }
            if (device.TagSize != LisaTag.FloppySize && first < device.BlockCount && Interleaved((int)first) == block)
            {
                return (mddf, true);
            }
        }

        return null;
    }

    // Where the Lisa's ProFile driver has a block of the file system: after 8 of its own, and each group of 16 five apart.
    private static int Interleaved(int block)
    {
        const int Own = 8;
        const int Group = 16;
        const int Apart = 5;
        int place = block + Own;
        return (place / Group * Group) + (place * Apart % Group);
    }

    /// <summary>
    ///  Gets the disk's name.
    /// </summary>
    internal string Name => Text(_mddf.AsSpan(NamePlace, LongestName + 1));

    /// <summary>
    ///  Gets the block that page 0 is, after those that the machine starts from.
    /// </summary>
    internal int FirstBlock { get; }

    /// <summary>
    ///  Gets how many blocks there are.
    /// </summary>
    internal int Blocks { get; }

    /// <summary>
    ///  Gets how many pages there are.
    /// </summary>
    internal int Pages { get; }

    /// <summary>
    ///  Gets what is wrong with the disk itself, rather than with a file.
    /// </summary>
    internal IReadOnlyList<string> Problems => _problems;

    /// <summary>
    ///  Gets whether every name was read.
    /// </summary>
    internal bool IsRead { get; }

    /// <summary>
    ///  Gets the files and catalogs, in the order of the tree: by catalog, and then by name.
    /// </summary>
    internal IReadOnlyList<LisaFile> Files { get; }

    private int MapStart => (int)Long(_mddf, MapPlace);

    private int MapPages => Word(_mddf, MapPagesPlace);

    private int ListStart => (int)Long(_mddf, ListPlace);

    private int ListPages => Word(_mddf, ListPagesPlace);

    private int RecordsPerPage => Word(_mddf, ListRecordsPlace);

    // The lowest number that no file can have.
    private int FileLimit => Math.Min(Word(_mddf, LastFilePlace) + 1, ListPages * RecordsPerPage);

    /// <summary>
    ///  Gets whether a page is free.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsFree(int page) => (_map[page / 8] & (1 << (page % 8))) == 0;

    /// <summary>
    ///  Gets whether a page is the MDDF, a copy of it, the bitmap or the s-list.
    /// </summary>
    /// <param name="page">The page.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsSystem(int page) => page == 0
        || (page >= MapStart && page < MapStart + MapPages)
        || (page >= ListStart && page < ListStart + ListPages)
        || (Tag(page).File == MddfFile && !IsFree(page));

    /// <summary>
    ///  Gets the pages of the tree of names.
    /// </summary>
    internal IEnumerable<int> CatalogPages => _nodes.SelectMany(node => Enumerable.Range(node, NodePages));

    /// <summary>
    ///  Gets the pages that a file has: its hint page and then its own.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The pages, in order.</returns>
    internal static IReadOnlyList<int> PagesOf(LisaFile file) => file.Hint == 0 ? [] : [file.Hint, .. DataPages(file)];

    private static IEnumerable<int> DataPages(LisaFile file) => file.Runs.SelectMany(run => Enumerable.Range(run.Start, run.Count));

    /// <summary>
    ///  Gets a file's contents.
    /// </summary>
    /// <param name="file">The file, which has no problem.</param>
    /// <returns>Its contents.</returns>
    internal byte[] Contents(LisaFile file)
    {
        byte[] contents = new byte[file.Length];
        int at = 0;
        foreach (int page in DataPages(file))
        {
            if (at >= contents.Length) { break; }
            int count = Math.Min(PageSize, contents.Length - at);
            Page(page).AsSpan(0, count).CopyTo(contents.AsSpan(at));
            at += count;
        }

        return contents;
    }

    /// <summary>
    ///  Reads a block, which the file system numbers from the disk's start.
    /// </summary>
    /// <param name="block">The block.</param>
    /// <returns>Its bytes.</returns>
    internal byte[] Block(int block)
    {
        byte[] bytes = new byte[PageSize];
        _device.ReadBlock(Place(block), bytes);
        return bytes;
    }

    private uint Place(int block) => (uint)(_isInterleaved ? Interleaved(block) : block);

    private byte[] Page(int page) => Block(FirstBlock + page);

    private LisaTag Tag(int page)
    {
        Span<byte> tags = stackalloc byte[ProFileImage.TagSize];
        tags = tags[.._device.TagSize];
        _device.ReadTags(Place(FirstBlock + page), tags);
        return LisaTag.Read(tags);
    }

    /// <summary>
    ///  Gets the deleted files that are still whole, each page by its tags. The Lisa leaves a file's pages and their tags as
    ///  they are, and takes the file's number out of its hint page's.
    /// </summary>
    /// <returns>The files.</returns>
    internal IReadOnlyList<LisaFile> DeletedFiles()
    {
        Dictionary<int, string> catalogs = Files.Where(file => file.IsCatalog && file.Problem is null)
            .ToDictionary(file => file.Number, file => $"{file.Path}/");

        List<LisaFile> found = [];
        for (int page = 0; page < Pages; page++)
        {
            if (!IsFree(page) || Tag(page) is not { Kind: LisaTag.HintKind, File: 0 }) { continue; }
            byte[] hint = Page(page);
            string name = Text(hint);
            if (hint[0] is 0 or > LongestName || Runs(hint) is not { } runs) { continue; }
            LisaTag tags = Tag(page);
            int number = 0;
            int place = 0;
            long length = 0;
            bool isWhole = true;
            foreach (int own in runs.SelectMany(run => Enumerable.Range(run.Start, run.Count)))
            {
                LisaTag tag = Tag(own);
                if (place == 0) { number = tag.File; }

                // The number of a deleted file goes to another, with the next version.
                isWhole = tag.File is > CatalogFile and < 0x8000
                    && tag.File == number
                    && tag.Version == tags.Version
                    && tag.Place == place++
                    && tag.Used <= PageSize
                    && length % PageSize == 0;

                if (!isWhole) { break; }
                length += tag.Used;
            }

            if (!isWhole) { continue; }
            int parent = Word(hint, HintCatalogPlace);
            if (!catalogs.TryGetValue(parent, out string? path)) { (parent, path) = (0, ""); }
            found.Add(new(
                name,
                path + name,
                Entry: -1,
                parent,
                Number: 0,
                IsCatalog: false,
                page,
                length,
                runs,
                IsLocked: false,
                Date(hint, HintModifiedPlace),
                Problem: null));
        }

        return found;
    }

    // Reads the tree's nodes, and the names of its leaves in order.
    private bool ReadTree()
    {
        HashSet<int> seen = [];
        long root = Long(_mddf, RootPlace);
        if (Walk(root, depth: 1)) { return true; }
        _problems.Add("The catalog does not read whole, so files can be missing.");
        return false;

        bool Walk(long node, int depth)
        {
            if (depth > DeepestTree || node <= 0 || node + NodePages > Pages || !seen.Add((int)node)) { return false; }
            byte[] bytes = [.. Enumerable.Range((int)node, NodePages).SelectMany(Page)];
            _nodes.Add((int)node);
            uint count = Long(bytes, NodeCountPlace);
            if (count > NodeEndsPlace / 2) { return false; }
            bool isWhole = bytes[NodeKindPlace] <= 1;
            bool isIndex = bytes[NodeKindPlace] == 1;
            int start = 0;
            for (int index = 0; index < count; index++)
            {
                int ends = NodeEndsPlace - (2 * index);
                int end = Word(bytes, ends);
                if (end < start + KeySize || end > ends || (isIndex && end - start != IndexSize)) { return false; }
                if (isIndex) { isWhole &= Walk(Long(bytes, start), depth + 1); }
                else { _entries.Add(bytes[start..end]); }
                start = end;
            }

            return isWhole;
        }
    }

    // Lists the names. A catalog is listed before what is in it, wherever its number comes in the tree.
    private List<LisaFile> ReadFiles()
    {
        ILookup<int, int> entries = Enumerable.Range(0, _entries.Count)
            .Where(place => _entries[place][KeyNamePlace] != 0)
            .ToLookup(place => CatalogOf(_entries[place]));

        List<LisaFile> files = [];
        HashSet<int> listed = [];
        long pages = 0;
        List(0, "", depth: 0);
        SetApart(files);
        foreach (IGrouping<int, int> lost in entries.Where(entry => !listed.Contains(entry.Key)))
        {
            _problems.Add($"Catalog {lost.Key} has files, but is in no other catalog.");
        }

        return files;

        void List(int catalog, string path, int depth)
        {
            if (!listed.Add(catalog)) { return; }
            foreach (int place in entries[catalog])
            {
                LisaFile file = FileOf(place, path, ref pages);
                if (file.IsCatalog && file.Problem is null && (file.Number == 0 || listed.Contains(file.Number)))
                {
                    file = file with { Problem = "Another catalog has its number." };
                }
                else if (file.IsCatalog && depth == DeepestCatalog)
                {
                    file = file with { Problem = $"Catalogs more than {DeepestCatalog} deep are not followed." };
                }

                files.Add(file);
                if (file.IsCatalog && file.Problem is null) { List(file.Number, $"{file.Path}/", depth + 1); }
            }
        }
    }

    // The pages of two files with one number could be either's, so neither has them, and deleting one leaves them to the other.
    private static void SetApart(List<LisaFile> files)
    {
        foreach (IGrouping<int, int> same in Enumerable.Range(0, files.Count)
            .Where(index => !files[index].IsCatalog && files[index].Hint != 0)
            .GroupBy(index => files[index].Number)
            .Where(same => same.Count() > 1))
        {
            foreach (int index in same)
            {
                files[index] = files[index] with
                {
                    Hint = 0,
                    Length = 0,
                    Runs = [],
                    Problem = "Another file has its number, so whose the pages are is not known. Once only one of them is left, it has them."
                };
            }
        }
    }

    private LisaFile FileOf(int place, string path, ref long pages)
    {
        byte[] entry = _entries[place];
        string name = MacText.Read(entry.AsSpan(KeyNamePlace..KeySize).TrimEnd((byte)0)).Replace('/', ':');
        path += name;
        int parent = CatalogOf(entry);
        byte kind = entry.Length == KeySize ? (byte)0 : entry[KeySize];
        bool isCatalog = kind == CatalogRecord;
        if (entry.Length < (isCatalog ? CatalogSize : FileSize) || (!isCatalog && kind != FileRecord))
        {
            return Bad($"Its entry is of kind {kind}, which is not read.", 0);
        }

        int number = Word(entry, KeySize + 2);
        if (isCatalog)
        {
            return new(
                name,
                path,
                place,
                parent,
                number,
                IsCatalog: true,
                Hint: 0,
                Length: 0,
                [],
                IsLocked: false,
                Date(entry, KeySize + 4),
                Problem: null);
        }

        bool isLocked = (entry[FileFlagsPlace] & SafetyFlag) != 0;
        DateTime? modified = Date(entry, FileModifiedPlace);
        if (number <= CatalogFile || number >= FileLimit)
        {
            return Bad($"Its number, {number}, is not one a file has.", 0);
        }

        byte[] record = Record(number);
        uint hint = Long(record, 0);
        uint length = Long(record, 8);
        if (hint == 0 || hint >= Pages || Tag((int)hint).File != unchecked((ushort)-number))
        {
            return Bad("It has no page that says where it is.", 0);
        }

        if (Runs(Page((int)hint)) is not { } runs)
        {
            return Bad("The page that says where it is does not read.", (int)hint);
        }

        long own = runs.Sum(run => (long)run.Count);
        pages += own;
        string? problem = null;
        if (length > own * PageSize) { problem = $"It has {own} pages, fewer than its length of {length} bytes."; }

        // Runs that overlap could make a small disk's files larger than memory.
        if (pages > 2L * Pages)
        {
            if (!_problems.Contains(Tangled)) { _problems.Add(Tangled); }
            return Bad(Tangled, (int)hint);
        }

        return new(name, path, place, parent, number, IsCatalog: false, (int)hint, length, runs, isLocked, modified, problem);

        LisaFile Bad(string problem, int hint) =>
            new(name, path, place, parent, NumberOf(entry), isCatalog, hint, Length: 0, [], IsLocked: false, Modified: null, problem);
    }

    private const string Tangled = "The files have far more pages than the disk does, so some are not read.";

    // The runs of pages that a hint page says its file has, or null when they are not right.
    private List<(int Start, int Count)>? Runs(byte[] hint)
    {
        int count = Word(hint, HintRunsPlace);
        if (count > MostRuns) { return null; }
        List<(int Start, int Count)> runs = [];
        for (int index = 0; index < count; index++)
        {
            int place = HintRunPlace + (index * RunSize);
            uint start = Long(hint, place);
            int length = Word(hint, place + 4);
            if (start == 0 || start + (long)length > Pages) { return null; }
            runs.Add(((int)start, length));
        }

        return runs;
    }

    private static int CatalogOf(byte[] entry) => Word(entry, 1);

    private static int NumberOf(byte[] entry) => entry.Length < KeySize + 4 ? 0 : Word(entry, KeySize + 2);

    // A name that starts with its length. A slash would part a path here, so it shows as a colon, as on a Macintosh.
    private static string Text(ReadOnlySpan<byte> bytes) => MacText.ReadString(bytes, LongestName).Replace('/', ':');

    private static DateTime? Date(ReadOnlySpan<byte> bytes, int place) =>
        Long(bytes, place) is not 0 and uint seconds ? s_start.AddSeconds(seconds) : null;

    private static ushort Word(ReadOnlySpan<byte> bytes, int place) => BinaryPrimitives.ReadUInt16BigEndian(bytes[place..]);

    private static uint Long(ReadOnlySpan<byte> bytes, int place) => BinaryPrimitives.ReadUInt32BigEndian(bytes[place..]);
}
