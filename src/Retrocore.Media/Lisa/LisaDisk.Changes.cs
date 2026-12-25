// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Macintosh;

namespace Retrocore.Media.Lisa;

// Changing the files of a Lisa disk. A change is made in the disk's blocks at once, so one that fails leaves a disk that is not to be kept.
internal sealed partial class LisaDisk
{
    // The hint page's places that only a new file's are written in.
    private const int HintIdPlace = 0x22;
    private const int HintCreatedPlace = 0x2E;
    private const int HintAccessedPlace = 0x32;

    // A file's number, times and lengths in its name's record.
    private const int FileCreatedPlace = KeySize + 4;
    private const int FileLengthPlace = KeySize + 12;
    private const int FilePagesPlace = KeySize + 16;
    private const int FileOverheadPlace = KeySize + 20;

    private const int HeaderSize = KeySize + 42;

    // What a page's place in its file, and a run's length, have room for.
    private const int MostPages = ushort.MaxValue;

    // The MDDF's copy, and the kind of page that it is.
    private const int CopyPage = 270;
    private const ushort CopyKind = 0x0200;
    private const ushort MapFile = 2;
    private const ushort ListFile = 3;

    // The files that every disk has count too: the MDDF, the bitmap, the s-list and the catalog.
    private const int OwnFiles = 4;

    /// <summary>
    ///  Refuses a name that the Lisa's operating system does not take.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <exception cref="ArgumentException">It does not.</exception>
    internal static void CheckName(string name)
    {
        if (name.Length is 0 or > LongestName || !name.All(IsNameCharacter) || name[0] == ' ' || name[^1] == ' ')
        {
            throw new ArgumentException(
                $"'{name}' is not a Lisa file name: 1 to {LongestName} characters, but no hyphen or slash, and no space at either end.",
                nameof(name));
        }
    }

    /// <summary>
    ///  Gets whether a new name can have a character. A hyphen parts the names of a path there.
    /// </summary>
    /// <param name="character">The character, where a colon is the Lisa's slash.</param>
    /// <returns>Whether it can.</returns>
    internal static bool IsNameCharacter(char character) =>
        character is >= ' ' and not ('-' or '/' or '\x7F') && MacText.Code(character) is not null;

    /// <summary>
    ///  Makes an empty disk, as the Workshop's File Manager initializes one, but for the code that the Lisa starts from.
    /// </summary>
    /// <param name="device">The disk's blocks, all zeros, which it is made in.</param>
    /// <param name="name">Its name.</param>
    /// <param name="now">The time to give it.</param>
    internal static void Create(TaggedBlockDevice device, string name, DateTime now)
    {
        // On the Workshop's disks the file system is after 28 blocks of a floppy and 30 of a ProFile, whose driver has 8 more.
        bool isFloppy = device.TagSize == LisaTag.FloppySize;
        int blocks = (int)device.BlockCount - (isFloppy ? 0 : 8);
        int first = isFloppy ? 28 : 30;
        int pages = blocks - first;
        int mapBytes = (pages + 7) / 8;
        int mapPages = (mapBytes + PageSize - 1) / PageSize;

        // The 4 pages of numbers that a 400K floppy has, and the 36 that a 10 MB ProFile does.
        const int NumberedPages = 540;
        const int Records = PageSize / ListRecordSize;
        int list = 1 + mapPages;

        // The largest disks have fewer, as the first node of names has to be before the MDDF's copy.
        int listPages = Math.Clamp((pages + NumberedPages - 1) / NumberedPages, 4, CopyPage - NodePages - list);
        int root = list + listPages;
        int limit = ((listPages - 1) * Records) - 1;
        const int LabelSize = 128;
        const int MddfSize = 0x13A;
        const int Machine = 1;
        const int FirstFile = CatalogFile + 1;
        uint seconds = Seconds(now);

        // The places without a name have the same values on every disk of Apple's. The Workshop fails on a disk without them.
        byte[] mddf = new byte[PageSize];
        SetWord(mddf, 0, Version);
        SetLong(mddf, 2, seconds);
        SetWord(mddf, 6, 0x0101);
        SetWord(mddf, 8, Machine);
        SetName(mddf.AsSpan(NamePlace), name);
        SetWord(mddf, MachinePlace - 2, 1);
        SetWord(mddf, MachinePlace, Machine);
        SetLong(mddf, 0x58, seconds);
        SetLong(mddf, FirstBlockPlace, (uint)first);
        SetLong(mddf, 0x70, (uint)(blocks - 1));
        SetLong(mddf, LastPagePlace, (uint)(pages - 1));
        SetLong(mddf, BlocksPlace, (uint)blocks);
        SetWord(mddf, 0x7C, PageSize + 24);
        SetWord(mddf, PageSizePlace, PageSize);
        SetWord(mddf, 0x80, 1);
        SetLong(mddf, 0x84, MddfSize);
        SetLong(mddf, MapPlace, 1);
        SetLong(mddf, 0x8C, (uint)pages);
        SetWord(mddf, 0x90, mapBytes);
        SetWord(mddf, MapPagesPlace, mapPages);
        SetLong(mddf, ListPlace, (uint)list);
        SetWord(mddf, ListRecordsPlace, Records);
        SetWord(mddf, ListPagesPlace, listPages);
        SetWord(mddf, FirstFilePlace, FirstFile);
        SetWord(mddf, NextFilePlace, FirstFile);
        SetWord(mddf, LastFilePlace, limit);
        SetWord(mddf, 0xA2, 1);
        SetLong(mddf, 0xA4, 1);
        SetWord(mddf, 0xA8, HintLabelPlace);
        SetWord(mddf, 0xAE, 84);
        SetWord(mddf, FileCountPlace, OwnFiles);
        SetLong(mddf, 0xB2, (uint)root);
        SetWord(mddf, 0xBE, CatalogFile);
        SetWord(mddf, 0xC0, limit);
        SetWord(mddf, 0xCC, 1);
        SetWord(mddf, 0xCE, Machine);
        SetWord(mddf, 0xD0, 15);
        SetWord(mddf, 0xD2, 4);
        SetWord(mddf, 0x114, LabelSize);
        SetWord(mddf, 0x120, LabelSize);
        mddf.AsSpan(0xF6..0x10E).Fill(0xFF);
        SetLong(mddf, FreePlace, (uint)pages);
        SetLong(mddf, RootPlace, (uint)root);
        SetWord(mddf, DepthPlace, 1);

        LisaDisk disk = new(device, mddf, isInterleaved: !isFloppy, new byte[mapPages * PageSize]);
        disk.SetPage(0, mddf, new(Version: 0, Kind: 0, MddfFile, Place: 0, MddfSize, Next: null, Last: null));
        LisaTag copy = new(Version: 0, CopyKind, MddfFile, Place: 0, MddfSize, Next: null, CopyPage - 1);
        disk.SetPage(CopyPage, mddf, copy);
        for (int page = 1; page < root; page++)
        {
            bool isMap = page < list;
            int start = isMap ? 1 : list;
            int end = isMap ? list : root;
            byte[] contents = new byte[PageSize];
            if (page == list) { ReserveNumbers(contents); }
            int used = isMap ? Math.Min(PageSize, mapBytes - ((page - start) * PageSize)) : PageSize;
            ushort kind = isMap ? (ushort)0 : LisaTag.HintKind;
            ushort file = isMap ? MapFile : ListFile;
            int? next = page + 1 < end ? page + 1 : null;
            int? before = page > start ? page - 1 : null;
            disk.SetPage(page, contents, new(Version: 0, kind, file, page - start, used, next, before));
        }

        disk.SetFree([.. Enumerable.Range(0, root + NodePages), CopyPage], free: false);
        if (!isFloppy) { disk.TagFree(); }
        disk._nodes.Add(root);
        disk._entries.Add(NewHeader(catalog: 0, parent: ushort.MaxValue, name: ""));
        disk.WriteTree();

        // The first numbers are the disk's own files', which have no hint pages.
        static void ReserveNumbers(Span<byte> contents)
        {
            for (int number = 0; number < FirstFile; number++)
            {
                contents.Slice(number * ListRecordSize, 8).Fill(0xFF);
            }
        }
    }

    // The tags of a hard disk's free pages, which are in groups of 256 blocks.
    private void TagFree()
    {
        const int Group = 256;
        const ushort FreeKind = 0x0500;
        for (int page = 0; page < Pages; page++)
        {
            if (!IsFree(page)) { continue; }
            int place = (FirstBlock + page) % Group;
            int? next = place == Group - 1 || page == Pages - 1 ? null : place + 1;
            int? before = place == 0 ? null : place - 1;
            LisaTag tag = new(Version: 0, FreeKind, File: 0, place, Used: 0, next, before);

            SetPage(page, new byte[PageSize], tag, place);
        }
    }

    /// <summary>
    ///  Writes a file.
    /// </summary>
    /// <param name="parent">The number of the catalog it goes in.</param>
    /// <param name="name">Its name.</param>
    /// <param name="bytes">Its contents.</param>
    /// <param name="isLocked">Whether to turn its safety switch on.</param>
    /// <param name="replaced">The file that it takes the place, name and attributes of, or null for none.</param>
    /// <param name="now">The time to give it.</param>
    /// <exception cref="IOException">It does not fit.</exception>
    internal void Write(int parent, string name, ReadOnlySpan<byte> bytes, bool isLocked, LisaFile? replaced, DateTime now)
    {
        if (bytes.Length > MostPages * PageSize)
        {
            throw new IOException("A file of 32 MB or more does not go on a Lisa disk.");
        }

        // An entry without a hint page has nothing to keep.
        if (replaced is { Hint: 0 })
        {
            Remove(replaced);
            replaced = null;
        }

        HashSet<int> others = Taken(replaced);
        HashSet<int> taken = [.. others];
        if (replaced is not null)
        {
            taken.Add(replaced.Hint);
            Free(DataPages(replaced), taken);
        }

        byte[] hint;
        byte[] entry;
        int page;
        int number;
        uint seconds = Seconds(now);
        if (replaced is null)
        {
            number = NewNumber();
            page = Allocate(1, taken, isHint: true)[0].Start;
            taken.Add(page);
            hint = NewHint(parent, name, number, seconds);
            entry = NewEntry(parent, name, number, seconds);
            Insert(entry);
            Count(FileCountPlace, 1);
        }
        else
        {
            number = replaced.Number;
            hint = Page(replaced.Hint);

            // One that something else has too stays as it is, and the file gets its own.
            page = others.Contains(replaced.Hint) ? Allocate(1, taken, isHint: true)[0].Start : replaced.Hint;
            taken.Add(page);
            entry = EntryOf(replaced);
        }

        List<(int Start, int Count)> runs = Allocate((bytes.Length + PageSize - 1) / PageSize, taken, isHint: false);
        SetRuns(hint, runs);
        SetLong(hint, HintModifiedPlace, seconds);
        SetContents(number, runs, bytes);
        SetLong(entry, FileModifiedPlace, seconds);
        SetLong(entry, FileLengthPlace, (uint)bytes.Length);
        SetLong(entry, FilePagesPlace, (uint)(runs.Sum(run => run.Count) * PageSize));
        if (isLocked) { SetSafety(hint, entry, isLocked: true); }
        SetHint(number, page, hint, runs, bytes.Length);
        WriteTree();
    }

    /// <summary>
    ///  Makes an empty catalog.
    /// </summary>
    /// <param name="parent">The number of the catalog it goes in.</param>
    /// <param name="name">Its name.</param>
    /// <param name="now">The time to give it.</param>
    /// <exception cref="IOException">It does not fit.</exception>
    internal void MakeCatalog(int parent, string name, DateTime now)
    {
        // The Lisa gives no number twice. One that a damaged count would give again is not taken either.
        int number = Math.Max(Word(_mddf, LastCatalogPlace), _entries.Select(CatalogOf).DefaultIfEmpty().Max()) + 1;
        if (number > ushort.MaxValue) { throw new IOException("The disk has no number left for another catalog."); }
        byte[] entry = new byte[CatalogSize];
        SetKey(entry, parent, name);
        entry[KeySize] = CatalogRecord;
        SetWord(entry, KeySize + 2, number);
        SetLong(entry, KeySize + 4, Seconds(now));
        Insert(entry);
        Insert(NewHeader(number, parent, name));
        SetWord(_mddf, LastCatalogPlace, number);
        SetPage(0, _mddf);
        WriteTree();
    }

    /// <summary>
    ///  Deletes a file, or a catalog that is empty.
    /// </summary>
    /// <param name="file">The file.</param>
    internal void Delete(LisaFile file)
    {
        Remove(file);
        WriteTree();
    }

    /// <summary>
    ///  Gives a file or a catalog another name.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">The name.</param>
    internal void Rename(LisaFile file, string name)
    {
        byte[] entry = EntryOf(file);
        _entries.Remove(entry);
        SetKey(entry, file.Parent, name);
        Insert(entry);
        if (file is { IsCatalog: true, Problem: null } && HeaderOf(file.Number) is { } header)
        {
            SetName(header.AsSpan(KeySize + 4), name);
        }

        if (file.Hint != 0)
        {
            byte[] hint = Page(file.Hint);
            SetName(hint, name);
            SetHintPage(file, hint);
        }

        WriteTree();
    }

    /// <summary>
    ///  Turns a file's safety switch on or off.
    /// </summary>
    /// <param name="file">The file, which has a hint page.</param>
    /// <param name="isLocked">Whether it goes on.</param>
    internal void SetLocked(LisaFile file, bool isLocked)
    {
        byte[] hint = Page(file.Hint);
        SetSafety(hint, EntryOf(file), isLocked);
        SetHintPage(file, hint);
        WriteTree();
    }

    /// <summary>
    ///  Says in the bitmap that pages are free or in use.
    /// </summary>
    /// <param name="blocks">The pages' blocks. Those before page 0 have no place in it, and are left out.</param>
    /// <param name="free">Whether they are free.</param>
    internal void Mark(IReadOnlyList<int> blocks, bool free) =>
        SetFree(blocks.Where(block => block >= FirstBlock && block < FirstBlock + Pages).Select(block => block - FirstBlock), free);

    /// <summary>
    ///  Lists a deleted file again.
    /// </summary>
    /// <param name="file">The file, as <see cref="DeletedFiles"/> gives it.</param>
    /// <param name="name">Its name.</param>
    /// <exception cref="IOException">The disk has no number left for it.</exception>
    internal void Recover(LisaFile file, string name)
    {
        int number = NewNumber();
        byte[] contents = Contents(file);
        byte[] hint = Page(file.Hint);
        byte[] entry = NewEntry(file.Parent, name, number, Long(hint, HintCreatedPlace));
        SetLong(entry, FileModifiedPlace, Long(hint, HintModifiedPlace));
        SetLong(entry, FileLengthPlace, (uint)file.Length);
        SetLong(entry, FilePagesPlace, Long(hint, HintPagesPlace) * PageSize);
        SetName(hint, name);
        SetWord(hint, HintCatalogPlace, file.Parent);
        SetFree(PagesOf(file), free: false);
        SetContents(number, file.Runs, contents);
        SetHint(number, file.Hint, hint, file.Runs, contents.Length);
        Insert(entry);
        Count(FileCountPlace, 1);
        WriteTree();
    }

    /// <summary>
    ///  Writes a block, which the file system numbers from the disk's start.
    /// </summary>
    /// <param name="block">The block.</param>
    /// <param name="contents">Its bytes.</param>
    internal void SetBlock(int block, ReadOnlySpan<byte> contents)
    {
        Span<byte> tags = stackalloc byte[ProFileImage.TagSize];
        tags = tags[.._device.TagSize];
        _device.ReadTags(Place(block), tags);
        LisaTag.SetChecksum(tags, contents);
        _device.WriteTags(Place(block), tags);
        _device.WriteBlock(Place(block), contents);
    }

    private void SetPage(int page, ReadOnlySpan<byte> contents, LisaTag? tag = null, int? number = null)
    {
        if (tag is { } own)
        {
            Span<byte> tags = stackalloc byte[ProFileImage.TagSize];
            tags = tags[.._device.TagSize];
            own.Write(tags, number ?? page);
            _device.WriteTags(Place(FirstBlock + page), tags);
        }

        SetBlock(FirstBlock + page, contents);
    }

    // A number that the Lisa's own way of numbering gives: the lowest that no file has.
    private int NewNumber()
    {
        HashSet<int> used = [.. Files.Where(file => !file.IsCatalog).Select(file => file.Number)];
        int limit = FileLimit;
        for (int number = Math.Max((int)Word(_mddf, FirstFilePlace), CatalogFile + 1); number < limit; number++)
        {
            if (!used.Contains(number) && Long(Record(number), 0) == 0) { return number; }
        }

        throw new IOException("The disk has as many files as it can.");
    }

    private byte[] Record(int number) => Page(ListStart + (number / RecordsPerPage))
        .AsSpan(number % RecordsPerPage * ListRecordSize, ListRecordSize)
        .ToArray();

    private void SetRecord(int number, int hint, int first, int length, ushort version)
    {
        int page = ListStart + (number / RecordsPerPage);
        byte[] list = Page(page);
        Span<byte> record = list.AsSpan(number % RecordsPerPage * ListRecordSize, ListRecordSize);
        SetLong(record, 0, (uint)hint);
        SetLong(record, 4, (uint)first);
        SetLong(record, 8, (uint)length);
        SetWord(record, 12, version);
        SetPage(page, list);

        // Where the Lisa next looks for a number.
        int next = Word(_mddf, FirstFilePlace);
        while (next < FileLimit && Long(Record(next), 0) != 0) { next++; }
        SetWord(_mddf, NextFilePlace, next);
        SetPage(0, _mddf);
    }

    private ushort VersionOf(int number) => Word(Record(number), 12);

    private void SetHint(int number, int page, byte[] hint, IReadOnlyList<(int Start, int Count)> runs, int length)
    {
        ushort version = VersionOf(number);
        SetPage(page, hint, new(version, LisaTag.HintKind, unchecked((ushort)-number), Place: 0, Used: 0, Next: null, Last: null));
        SetRecord(number, page, runs.Count == 0 ? 0 : runs[0].Start, length, version);
    }

    private void SetContents(int number, IReadOnlyList<(int Start, int Count)> runs, ReadOnlySpan<byte> bytes)
    {
        ushort version = VersionOf(number);
        int[] pages = [.. runs.SelectMany(run => Enumerable.Range(run.Start, run.Count))];
        byte[] contents = new byte[PageSize];
        for (int index = 0; index < pages.Length; index++)
        {
            int at = Math.Min(index * PageSize, bytes.Length);
            int used = Math.Min(PageSize, bytes.Length - at);
            contents.AsSpan().Clear();
            bytes.Slice(at, used).CopyTo(contents);
            int? next = index + 1 < pages.Length ? pages[index + 1] : null;
            int? last = index == 0 ? null : pages[index - 1];
            SetPage(pages[index], contents, new(version, Kind: 0, (ushort)number, index, used, next, last));
        }
    }

    private byte[] NewHint(int parent, string name, int number, uint seconds)
    {
        // These have the same numbers on every disk that the Workshop wrote. What they say is not known.
        const int FirstPlace = 0x2A;
        const int First = 0x15;
        const int SecondPlace = 0x2C;
        const int Second = 0x0E00;
        const int ThirdPlace = 0x6E;
        const int Third = 1;
        const int FourthPlace = 0x84;
        const int Fourth = 9;
        byte[] hint = new byte[PageSize];
        SetName(hint, name);
        SetLong(hint, HintIdPlace, seconds);
        SetWord(hint, HintIdPlace + 4, ((number << 8) | 1) & 0xFFFF);
        SetWord(hint, HintIdPlace + 6, Word(_mddf, MachinePlace));
        SetWord(hint, FirstPlace, First);
        SetWord(hint, SecondPlace, Second);
        SetLong(hint, HintCreatedPlace, seconds);
        SetLong(hint, HintAccessedPlace, seconds);
        SetWord(hint, HintCatalogPlace, parent);
        SetWord(hint, ThirdPlace, Third);
        SetWord(hint, FourthPlace, Fourth);
        return hint;
    }

    // A page that something else has too is left to that.
    private void SetHintPage(LisaFile file, byte[] hint)
    {
        if (!Taken(file).Contains(file.Hint)) { SetPage(file.Hint, hint); }
    }

    // A catalog's own record, which is before its files'.
    private static byte[] NewHeader(int catalog, int parent, string name)
    {
        byte[] header = new byte[HeaderSize];
        SetKey(header, catalog, "");
        header[KeySize] = HeaderRecord;
        SetWord(header, KeySize + 2, parent);
        SetName(header.AsSpan(KeySize + 4), name);
        return header;
    }

    private static byte[] NewEntry(int parent, string name, int number, uint seconds)
    {
        byte[] entry = new byte[FileSize];
        SetKey(entry, parent, name);
        entry[KeySize] = FileRecord;
        SetWord(entry, KeySize + 2, number);
        SetLong(entry, FileCreatedPlace, seconds);
        SetWord(entry, FileOverheadPlace, 1);
        return entry;
    }

    private static void SetRuns(byte[] hint, List<(int Start, int Count)> runs)
    {
        hint.AsSpan(HintRunPlace, MostRuns * RunSize).Clear();
        SetLong(hint, HintPagesPlace, (uint)runs.Sum(run => run.Count));
        SetWord(hint, HintRunsPlace, runs.Count);
        for (int index = 0; index < runs.Count; index++)
        {
            SetLong(hint, HintRunPlace + (index * RunSize), (uint)runs[index].Start);
            SetWord(hint, HintRunPlace + (index * RunSize) + 4, runs[index].Count);
        }
    }

    private static void SetSafety(byte[] hint, byte[] entry, bool isLocked)
    {
        hint[HintSafetyPlace] = isLocked ? (byte)1 : (byte)0;
        entry[FileFlagsPlace] = (byte)(isLocked ? entry[FileFlagsPlace] | SafetyFlag : entry[FileFlagsPlace] & ~SafetyFlag);
    }

    // A file's entry, before any is added or removed.
    private byte[] EntryOf(LisaFile file) => _entries[file.Entry];

    private byte[]? HeaderOf(int catalog) => _entries.FirstOrDefault(entry =>
        CatalogOf(entry) == catalog && entry[KeyNamePlace] == 0 && entry.Length >= HeaderSize);

    private void Insert(byte[] entry)
    {
        int place = _entries.FindIndex(other => Compare(other, entry) > 0);
        _entries.Insert(place < 0 ? _entries.Count : place, entry);
    }

    private void Remove(LisaFile file)
    {
        _entries.Remove(EntryOf(file));
        if (file.IsCatalog)
        {
            if (file.Problem is null && HeaderOf(file.Number) is { } header) { _entries.Remove(header); }
            return;
        }

        Count(FileCountPlace, -1);
        if (file.Hint == 0) { return; }
        HashSet<int> taken = Taken(file);
        LisaTag tag = Tag(file.Hint);
        SetPage(file.Hint, Page(file.Hint), tag with { File = 0 });
        Free(PagesOf(file), taken);
        SetRecord(file.Number, hint: 0, first: 0, length: 0, (ushort)(VersionOf(file.Number) + 1));
    }

    // Every page that something other than a file has, whatever the bitmap says.
    private HashSet<int> Taken(LisaFile? except)
    {
        HashSet<int> taken = [.. CatalogPages, .. Files.Where(file => file.Entry != except?.Entry).SelectMany(PagesOf)];
        taken.UnionWith(Enumerable.Range(0, Pages).Where(IsSystem));
        return taken;
    }

    private void Free(IEnumerable<int> pages, HashSet<int> taken) => SetFree(pages.Where(page => !taken.Contains(page)), free: true);

    private void SetFree(IEnumerable<int> pages, bool free)
    {
        int changed = 0;
        foreach (int page in pages)
        {
            if (IsFree(page) == free) { continue; }
            _map[page / 8] ^= (byte)(1 << (page % 8));
            changed++;
        }

        if (changed == 0) { return; }
        for (int page = 0; page < MapPages; page++)
        {
            SetPage(MapStart + page, _map.AsSpan(page * PageSize, PageSize));
        }

        SetLong(_mddf, FreePlace, (uint)Math.Clamp(Long(_mddf, FreePlace) + (long)(free ? changed : -changed), 0, Pages));
        SetPage(0, _mddf);
    }

    private void Count(int place, int change)
    {
        SetWord(_mddf, place, Math.Max(OwnFiles, Word(_mddf, place) + change));
        SetPage(0, _mddf);
    }

    // Takes free pages, in one run where there is one that is long enough. The Lisa keeps the first tenth of a disk for hint pages, so
    // a file's own come after it when they can.
    private List<(int Start, int Count)> Allocate(int count, HashSet<int> taken, bool isHint)
    {
        if (count == 0) { return []; }
        List<(int Start, int Count)> free = [];
        for (int page = 0; page < Pages; page++)
        {
            if (!IsFree(page) || taken.Contains(page)) { continue; }
            if (free.Count != 0 && free[^1].Start + free[^1].Count == page)
            {
                free[^1] = (free[^1].Start, free[^1].Count + 1);
            }
            else
            {
                free.Add((page, 1));
            }
        }

        if (free.Sum(run => run.Count) < count) { throw new IOException("The disk is full."); }
        List<(int Start, int Count)> runs = [];
        int least = isHint ? 0 : Pages / 10;
        (int Start, int Count) whole = free.FirstOrDefault(run => run.Start + run.Count - Math.Max(run.Start, least) >= count);
        if (whole.Count != 0) { runs.Add((Math.Max(whole.Start, least), count)); }
        else
        {
            int left = count;
            foreach ((int start, int length) in free.OrderByDescending(run => run.Count))
            {
                int part = Math.Min(length, left);
                runs.Add((start, part));
                left -= part;
                if (left == 0) { break; }
            }

            if (runs.Count > MostRuns) { throw new IOException("What is free is in too many places for one file."); }
        }

        SetFree(runs.SelectMany(run => Enumerable.Range(run.Start, run.Count)), free: false);
        return runs;
    }

    // Writes the tree again from its entries, in the nodes it has, and takes or frees nodes as it grows or shrinks.
    private void WriteTree()
    {
        // Every disk has the main catalog's record, but a damaged one could be without any.
        if (_entries.Count == 0) { _entries.Add(NewHeader(catalog: 0, parent: ushort.MaxValue, name: "")); }
        HashSet<int> taken = Taken(except: null);
        Queue<int> nodes = new(_nodes);
        List<(int Node, byte[] Key)> level = [];
        List<List<byte[]>> leaves = Fill(_entries);
        int[] places = [.. leaves.Select(_ => Node())];
        for (int index = 0; index < leaves.Count; index++)
        {
            uint last = index == 0 ? uint.MaxValue : (uint)places[index - 1];
            uint next = index + 1 == leaves.Count ? uint.MaxValue : (uint)places[index + 1];
            SetNode(places[index], leaves[index], last, next, isIndex: false);
            level.Add((places[index], leaves[index][0][..KeySize]));
        }

        int depth = 1;
        while (level.Count > 1)
        {
            depth++;
            List<(int Node, byte[] Key)> above = [];
            foreach (List<byte[]> records in Fill([.. level.Select(IndexRecord)]))
            {
                int node = Node();
                SetNode(node, records, uint.MaxValue, uint.MaxValue, isIndex: true);
                above.Add((node, records[0][^KeySize..]));
            }

            level = above;
        }

        if (nodes.Count != 0) { SetFree([.. nodes.SelectMany(node => Enumerable.Range(node, NodePages))], free: true); }
        SetLong(_mddf, RootPlace, (uint)level[0].Node);
        SetWord(_mddf, DepthPlace, depth);
        SetPage(0, _mddf);

        static byte[] IndexRecord((int Node, byte[] Key) child)
        {
            byte[] record = new byte[IndexSize];
            SetLong(record, 0, (uint)child.Node);
            child.Key.CopyTo(record, 4);
            return record;
        }

        int Node()
        {
            if (nodes.TryDequeue(out int node)) { return node; }
            for (int page = 1; page + NodePages <= Pages; page++)
            {
                int[] pages = [.. Enumerable.Range(page, NodePages)];
                if (!pages.All(own => IsFree(own) && !taken.Contains(own))) { continue; }
                SetFree(pages, free: false);
                return page;
            }

            throw new IOException("The disk has no room for a longer catalog.");
        }
    }

    // Parts records into nodes, each as full as it can be.
    private static List<List<byte[]>> Fill(List<byte[]> records)
    {
        List<List<byte[]>> nodes = [];
        int end = 0;
        foreach (byte[] record in records)
        {
            if (nodes.Count == 0 || end + record.Length > NodeCountPlace - (2 * (nodes[^1].Count + 1)))
            {
                nodes.Add([]);
                end = 0;
            }

            nodes[^1].Add(record);
            end += record.Length;
        }

        return nodes;
    }

    private void SetNode(int node, List<byte[]> records, uint last, uint next, bool isIndex)
    {
        byte[] bytes = new byte[NodeSize];
        bytes.AsSpan().Fill(0xFF);
        int end = 0;
        for (int index = 0; index < records.Count; index++)
        {
            records[index].CopyTo(bytes, end);
            end += records[index].Length;
            SetWord(bytes, NodeEndsPlace - (2 * index), end);
        }

        SetLong(bytes, NodeCountPlace, (uint)records.Count);
        SetLong(bytes, NodeLastPlace, last);
        SetLong(bytes, NodeNextPlace, next);
        bytes[NodeKindPlace] = isIndex ? (byte)1 : (byte)0;
        for (int index = 0; index < NodePages; index++)
        {
            int page = node + index;
            int? after = index == NodePages - 1 ? null : page + 1;
            int? before = index == 0 ? null : page - 1;
            LisaTag tag = new(Version: 0, Kind: 0, CatalogFile, index, PageSize, after, before);
            SetPage(page, bytes.AsSpan(index * PageSize, PageSize), tag);
        }
    }

    private static int Compare(byte[] first, byte[] second)
    {
        int difference = CatalogOf(first) - CatalogOf(second);
        for (int index = KeyNamePlace; difference == 0 && index < KeySize; index++)
        {
            difference = Capital(first[index]) - Capital(second[index]);
        }

        return difference;

        static int Capital(byte code) => code is >= (byte)'a' and <= (byte)'z' ? code - 0x20 : code;
    }

    private static void SetKey(byte[] entry, int catalog, string name)
    {
        entry[0] = KeySize;
        SetWord(entry, 1, catalog);
        Span<byte> place = entry.AsSpan(KeyNamePlace..KeySize);
        place.Clear();
        Codes(name).CopyTo(place);
    }

    private static void SetName(Span<byte> place, string name)
    {
        place[..(LongestName + 1)].Clear();
        place[0] = (byte)name.Length;
        Codes(name).CopyTo(place[1..]);
    }

    private static byte[] Codes(string name) => MacText.Write(name.Replace(':', '/'))
        ?? throw new ArgumentException($"The Lisa does not have every character of '{name}'.", nameof(name));

    private static uint Seconds(DateTime time) => (uint)Math.Clamp((time - s_start).TotalSeconds, 0, uint.MaxValue);

    private static void SetWord(Span<byte> bytes, int place, int value) => BinaryPrimitives.WriteUInt16BigEndian(bytes[place..], (ushort)value);

    private static void SetLong(Span<byte> bytes, int place, uint value) => BinaryPrimitives.WriteUInt32BigEndian(bytes[place..], value);
}
