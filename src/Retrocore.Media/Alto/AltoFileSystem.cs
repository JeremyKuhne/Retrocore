// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Media.Alto;

/// <summary>
///  The Alto's file system on a disk pack: the files its main directory enters, and changes to them.
/// </summary>
/// <remarks>
///  <para>
///   This is the <i>Alto Operating System Reference Manual</i>'s (October 1979), "Disks &amp; Bfs", section 2: a file is
///   a chain of pages that their labels hold together, its first page, the leader, having only hints: the name, the
///   dates, the directory and the last page. <c>SysDir</c>, whose leader is page 1, enters the files, and
///   <c>DiskDescriptor</c> has the pack's shape and a bit for each page in use.
///  </para>
///  <para>
///   The bits are hints too, so what is free here is what the pages' labels say is, as the manual asks of a program
///   that takes a page. The places of the fields, which the manual leaves to a file of declarations, are the ones that
///   Xerox's own packs have. A leader page has the creation, write and read dates in words 0-5, the name in 6-25,
///   properties from 26, where those are in word 246, the directory in 248-252 and the last page in 253-255.
///  </para>
///  <para>
///   Files are changed in place, as the Alto's own programs do it, so that a program or a boot sector that keeps a
///   file's address as a hint finds it still. A Diablo pack's boot sector, page 0, is a copy of the first data page of
///   the file it starts, and changes with it.
///  </para>
/// </remarks>
internal sealed class AltoFileSystem
{
    /// <summary>
    ///  The most characters in a name, without the period that ends it: a leader page has 40 bytes for the name, one of
    ///  them its length.
    /// </summary>
    internal const int LongestName = 38;

    /// <summary>
    ///  The name of the main directory, which is a file.
    /// </summary>
    internal const string DirectoryName = "SysDir";

    /// <summary>
    ///  The name of the file that says which pages are free.
    /// </summary>
    internal const string DescriptorName = "DiskDescriptor";

    private const int DirectoryLeader = 1;

    // A leader page's words.
    private const int CreatedWord = 0;
    private const int WrittenWord = 2;
    private const int NameWord = 6;
    private const int NameWords = 20;
    private const int PropertiesWord = NameWord + NameWords;
    private const int PropertiesPlaceWord = 246;
    private const int DirectoryPointerWord = 248;
    private const int LastPageWord = 253;

    // A disk descriptor's words.
    private const int DisksWord = 0;
    private const int SerialWord = 4;
    private const int TableLengthWord = 7;
    private const int FreePagesWord = 9;
    private const int DescriptorWords = 32;

    // A directory entry: a word of its type and length, a file pointer of five words, and the name.
    private const int EntryName = 6;
    private const int FileEntry = 1;
    private const int TypeShift = 10;
    private const int LengthMask = (1 << TypeShift) - 1;

    // A new directory's free entries are each of the length that Xerox's packs have.
    private const int FreeEntryWords = 100;

    private readonly AltoPages _pages;
    private readonly TimeProvider _clock;
    private readonly List<AltoFile> _files = [];
    private byte[] _directory;

    private AltoFileSystem(AltoPages pages, byte[] directory, TimeProvider clock)
    {
        _pages = pages;
        _directory = directory;
        _clock = clock;
        ReadDirectory();
        PageCount = pages.Count;
        Problem ??= ReadShape();
    }

    /// <summary>
    ///  Gets the files, in the directory's order, as they were when the file system was opened.
    /// </summary>
    internal IReadOnlyList<AltoFile> Files => _files;

    /// <summary>
    ///  Gets the pages that the file system has: all of its place on the pack, or fewer, as where a Model 44 pack is
    ///  used as a Model 31's.
    /// </summary>
    internal int PageCount { get; private set; }

    /// <summary>
    ///  Gets a page's bytes of data.
    /// </summary>
    internal int PageBytes => _pages.PageBytes;

    /// <summary>
    ///  Gets the pack's kind, by its size.
    /// </summary>
    internal string Pack => _pages.Format;

    /// <summary>
    ///  Gets the pages that no file has.
    /// </summary>
    internal int FreePages => Enumerable.Range(1, PageCount - 1).Count(IsFree);

    /// <summary>
    ///  Gets what is wrong with the file system, so that it cannot be changed, or null.
    /// </summary>
    internal string? Problem { get; private set; }

    /// <summary>
    ///  Gets the image.
    /// </summary>
    internal byte[] Image => _pages.Image;

    /// <summary>
    ///  Opens a Diablo pack's file system.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="clock">What gives a changed file its dates, or null for the host's clock.</param>
    /// <returns>The file system, or null when the image is not a pack with a main directory that reads.</returns>
    internal static AltoFileSystem? Open(byte[] image, TimeProvider? clock = null) =>
        DiabloPages.IsPack(image.Length) ? Open(new DiabloPages(image), clock) : null;

    /// <summary>
    ///  Opens the file system of a pack's pages.
    /// </summary>
    /// <param name="pages">The pages.</param>
    /// <param name="clock">What gives a changed file its dates, or null for the host's clock.</param>
    /// <returns>The file system, or null when they have no main directory that reads.</returns>
    internal static AltoFileSystem? Open(AltoPages pages, TimeProvider? clock = null)
    {
        AltoFileId id = pages.Label(DirectoryLeader).Id;
        if (!id.IsDirectory) { return null; }
        (List<int> chain, int length, string? problem) = Follow(pages, DirectoryLeader, id);
        return problem is null ? new(pages, Contents(pages, chain, length), clock ?? TimeProvider.System) : null;
    }

    /// <summary>
    ///  Makes a Diablo pack with a file system and no files but its own two.
    /// </summary>
    /// <param name="cylinders">The pack's cylinders.</param>
    /// <param name="clock">What gives the files their dates, or null for the host's clock.</param>
    /// <returns>The image.</returns>
    internal static byte[] Format(int cylinders, TimeProvider? clock = null)
    {
        DiabloPages pages = DiabloPages.Create(cylinders);
        Format(pages, clock);
        return pages.Image;
    }

    /// <summary>
    ///  Makes a Trident pack with no files but the file systems' own.
    /// </summary>
    /// <param name="heads">The pack's sides.</param>
    /// <param name="clock">What gives the files their dates, or null for the host's clock.</param>
    /// <returns>The image.</returns>
    /// <remarks>
    ///  <para>
    ///   A T-300's pack has its two large file systems. The third place, of 49 cylinders, is left as it is: Xerox's manual
    ///   says that a file system there is "probably not worthwhile".
    ///  </para>
    /// </remarks>
    internal static byte[] FormatTrident(int heads, TimeProvider? clock = null)
    {
        byte[] image = TridentPages.Create(heads);
        foreach (TridentPages pages in TridentPages.Systems(image).Take(2)) { Format(pages, clock); }
        return image;
    }

    private static void Format(AltoPages pages, TimeProvider? clock)
    {
        for (int page = 1; page < pages.Count; page++) { pages.SetFree(page); }
        int directoryPages = PagesFor(pages, pages.NewDirectoryWords * 2);
        int descriptorLeader = pages.NewDescriptorLeader(directoryPages);
        AltoFileId descriptorId = new(0, (ushort)(AltoFileId.SysDir.SerialLow + 1), 1);
        ushort[] directory = new ushort[pages.NewDirectoryWords];
        int end = SetEntry(directory, 0, DirectoryName, AltoFileId.SysDir, DirectoryLeader);
        end += SetEntry(directory, end, DescriptorName, descriptorId, descriptorLeader);
        SetFree(directory, end, directory.Length - end);

        int tableWords = (pages.Count + 15) / 16;
        ushort[] descriptor = new ushort[pages.TableWord + tableWords];
        pages.Describe(descriptor, descriptorLeader);
        descriptor[SerialWord + 1] = descriptorId.SerialLow;
        descriptor[TableLengthWord] = (ushort)tableWords;
        List<int> directoryChain = [.. Enumerable.Range(DirectoryLeader, directoryPages)];
        List<int> descriptorChain = [.. Enumerable.Range(descriptorLeader, PagesFor(pages, descriptor.Length * 2))];

        // The table's last word is full, though the pack ends within it.
        IEnumerable<int> past = Enumerable.Range(pages.Count, (tableWords * 16) - pages.Count);
        foreach (int page in (IEnumerable<int>)[0, .. directoryChain, .. descriptorChain, .. past])
        {
            descriptor[pages.TableWord + (page / 16)] |= Bit(page);
        }

        descriptor[FreePagesWord] = (ushort)(pages.Count - 1 - directoryChain.Count - descriptorChain.Count);

        uint now = Seconds(clock ?? TimeProvider.System);
        SetLeader(pages, DirectoryLeader, DirectoryName, now);
        ReadOnlySpan<ushort> shape = pages.CanStart ? [(1 << 8) | 5, .. descriptor.AsSpan(DisksWord, 4)] : [];
        for (int word = 0; word < shape.Length; word++)
        {
            pages.SetWord(DirectoryLeader, PropertiesWord + word, shape[word]);
        }

        SetLeader(pages, descriptorLeader, DescriptorName, now);
        SetChain(pages, directoryChain, AltoFileId.SysDir, Bytes(directory));
        SetChain(pages, descriptorChain, descriptorId, Bytes(descriptor));
    }

    /// <summary>
    ///  Copies the file system, to change the copy.
    /// </summary>
    /// <returns>The copy.</returns>
    /// <exception cref="InvalidDataException">It is damaged, so it cannot be changed.</exception>
    internal AltoFileSystem Copy() => Problem is null
        ? new(_pages.Copied(), [.. _directory], _clock)
        : throw new InvalidDataException($"The pack is damaged, so it is not changed. {Problem}");

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="file">The file, which has no problem.</param>
    /// <returns>Its contents.</returns>
    internal byte[] Read(AltoFile file) => Contents(_pages, file.Pages, file.Length);

    /// <summary>
    ///  Gets whether a file's name can have a character.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>Whether it can.</returns>
    internal static bool IsNameCharacter(char character) =>
        char.IsAsciiLetterOrDigit(character) || "+-.!$".Contains(character, StringComparison.Ordinal);

    /// <summary>
    ///  Adds a file.
    /// </summary>
    /// <param name="name">Its name, which no file has.</param>
    /// <param name="contents">Its contents.</param>
    /// <exception cref="IOException">There is no room.</exception>
    internal void Add(string name, ReadOnlySpan<byte> contents)
    {
        AltoFileId id = NextId();
        List<int> pages = Allocate(PagesFor(_pages, contents.Length), after: 0);
        uint now = Seconds(_clock);
        SetLeader(_pages, pages[0], name, now);
        SetChain(_pages, pages, id, contents);
        Enter(name, id, pages[0]);
    }

    /// <summary>
    ///  Replaces a file's contents, in its own pages as far as they go.
    /// </summary>
    /// <param name="file">The file, which has no problem.</param>
    /// <param name="contents">The contents.</param>
    /// <exception cref="IOException">There is no room.</exception>
    internal void Replace(AltoFile file, ReadOnlySpan<byte> contents)
    {
        bool boots = Boots(file);
        List<int> pages = [.. file.Pages];
        int needed = PagesFor(_pages, contents.Length);
        if (needed > pages.Count) { pages.AddRange(Allocate(needed - pages.Count, pages[^1])); }
        Release(pages[needed..]);
        pages = pages[..needed];

        SetDate(_pages, pages[0], CreatedWord, Seconds(_clock));
        SetDate(_pages, pages[0], WrittenWord, Seconds(_clock));
        SetChain(_pages, pages, file.Id, contents);
        if (boots) { (_pages as DiabloPages)?.Copy(pages[1], 0); }
    }

    /// <summary>
    ///  Deletes a file.
    /// </summary>
    /// <param name="file">The file, which has no problem.</param>
    internal void Delete(AltoFile file)
    {
        Release(file.Pages);
        int header = DirectoryWord(file.Place);
        SetDirectoryWord(file.Place, (ushort)(header & LengthMask));
        StoreDirectory(_directory);
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="file">The file, which has no problem.</param>
    /// <param name="name">Its new name, which no other file has.</param>
    /// <exception cref="IOException">There is no room.</exception>
    internal void Rename(AltoFile file, string name)
    {
        SetName(_pages, file.Leader, name);
        int header = DirectoryWord(file.Place);
        SetDirectoryWord(file.Place, (ushort)(header & LengthMask));
        Enter(name, file.Id, file.Leader);
    }

    /// <summary>
    ///  Gets whether the boot sector starts a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>Whether it does.</returns>
    internal bool Boots(AltoFile file) => _pages.CanStart && file.Pages.Count > 1 && _pages.Label(0) == _pages.Label(file.Pages[1]);

    /// <summary>
    ///  Gets whether a file is one of the file system's own, its directory or its descriptor.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsOwn(AltoFile file) =>
        file.Leader == DirectoryLeader || MediaFileRules.Same(file.Name, DescriptorName);

    // The pages of a file of so many bytes: the leader, the full pages, and a last one that is not full.
    private static int PagesFor(AltoPages pages, int length) => (length / pages.PageBytes) + 2;

    private static ushort Bit(int page) => (ushort)(0x8000 >> (page % 16));

    private static byte[] Bytes(ReadOnlySpan<ushort> words)
    {
        byte[] bytes = new byte[words.Length * 2];
        for (int word = 0; word < words.Length; word++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(bytes.AsSpan(word * 2), words[word]);
        }

        return bytes;
    }

    // Follows a file's pages from its leader page, as far as each label is the next page's.
    private static (List<int> Pages, int Length, string? Problem) Follow(AltoPages pages, int leader, AltoFileId id)
    {
        List<int> chain = [];
        int page = leader;
        int length = 0;
        while (true)
        {
            AltoLabel label = pages.Label(page);
            uint previous = chain.Count == 0 ? 0 : pages.RealAddress(chain[^1]);
            if (label.Id != id || label.Number != chain.Count || label.Previous != previous)
            {
                return (chain, length, $"Its page {chain.Count}, at disk page {page}, has another file's label.");
            }

            if (label.Characters > pages.PageBytes || (label.Next != 0 && label.Characters != pages.PageBytes))
            {
                return (chain, length, $"Its page {chain.Count} has {label.Characters} characters.");
            }

            if (chain.Count != 0) { length += label.Characters; }
            chain.Add(page);
            if (label.Next == 0)
            {
                return (chain, length, chain.Count == 1 ? "It has no page after its leader page." : null);
            }

            page = pages.PageAt(label.Next);
            if (page < 0)
            {
                return (chain, length, $"Its page {chain.Count} is at {Convert.ToString((long)label.Next, 8)}B, which the pack does not have.");
            }
        }
    }

    private static byte[] Contents(AltoPages pages, IReadOnlyList<int> chain, int length)
    {
        byte[] contents = new byte[length];
        for (int start = 0; start < length; start += pages.PageBytes)
        {
            pages.Read(chain[(start / pages.PageBytes) + 1], contents.AsSpan(start, Math.Min(pages.PageBytes, length - start)));
        }

        return contents;
    }

    // Labels a file's pages and gives them its contents, and its leader page where the last one is.
    private static void SetChain(AltoPages pages, List<int> chain, AltoFileId id, ReadOnlySpan<byte> contents)
    {
        for (int number = 0; number < chain.Count; number++)
        {
            int start = Math.Max(0, number - 1) * pages.PageBytes;
            int count = number == 0 ? pages.PageBytes : Math.Min(pages.PageBytes, contents.Length - start);
            AltoLabel label = new(
                number == chain.Count - 1 ? 0 : pages.RealAddress(chain[number + 1]),
                number == 0 ? 0 : pages.RealAddress(chain[number - 1]),
                (ushort)count,
                (ushort)number,
                id);

            pages.SetLabel(chain[number], label);
            if (number != 0) { pages.Write(chain[number], contents.Slice(start, count)); }
        }

        pages.SetWord(chain[0], LastPageWord, (ushort)chain[^1]);
        pages.SetWord(chain[0], LastPageWord + 1, (ushort)(chain.Count - 1));
        pages.SetWord(chain[0], LastPageWord + 2, (ushort)(contents.Length % pages.PageBytes));
    }

    private static void SetLeader(AltoPages pages, int page, string name, uint now)
    {
        pages.Write(page, []);
        SetDate(pages, page, CreatedWord, now);
        SetDate(pages, page, WrittenWord, now);
        SetName(pages, page, name);
        pages.SetWord(page, PropertiesPlaceWord, (PropertiesWord << 8) | (PropertiesPlaceWord - PropertiesWord - 10));
        ReadOnlySpan<ushort> directory = Pointer(AltoFileId.SysDir, DirectoryLeader);
        for (int word = 0; word < directory.Length; word++)
        {
            pages.SetWord(page, DirectoryPointerWord + word, directory[word]);
        }
    }

    private static void SetDate(AltoPages pages, int page, int word, uint seconds)
    {
        pages.SetWord(page, word, (ushort)(seconds >> 16));
        pages.SetWord(page, word + 1, (ushort)seconds);
    }

    private static void SetName(AltoPages pages, int page, string name)
    {
        ReadOnlySpan<ushort> words = NameString(name);
        for (int word = 0; word < NameWords; word++)
        {
            pages.SetWord(page, NameWord + word, word < words.Length ? words[word] : (ushort)0);
        }
    }

    // The date's seconds since the start of 1901, in Greenwich.
    private static uint Seconds(TimeProvider clock) => unchecked((uint)(long)(clock.GetUtcNow().DateTime - s_epoch).TotalSeconds);

    private static readonly DateTime s_epoch = new(1901, 1, 1);

    // A name as a Bcpl string: its length in a byte, then the characters, with the period that ends it.
    private static ushort[] NameString(string name)
    {
        string whole = $"{name}.";
        ushort[] words = new ushort[(whole.Length / 2) + 1];
        words[0] = (ushort)(whole.Length << 8);
        for (int index = 0; index < whole.Length; index++)
        {
            words[(index + 1) / 2] |= (ushort)(index % 2 == 0 ? whole[index] : whole[index] << 8);
        }

        return words;
    }

    // A file pointer: the serial number, the version, a word not in use, and the leader page.
    private static ushort[] Pointer(AltoFileId id, int leader) => [id.SerialHigh, id.SerialLow, id.Version, 0, (ushort)leader];

    // Puts a file's entry in a directory's words, and gives its length.
    private static int SetEntry(Span<ushort> directory, int place, string name, AltoFileId id, int leader)
    {
        ushort[] text = NameString(name);
        int length = EntryName + text.Length;
        directory[place] = (ushort)((FileEntry << TypeShift) | length);
        Pointer(id, leader).CopyTo(directory[(place + 1)..]);
        text.CopyTo(directory[(place + EntryName)..]);
        return length;
    }

    private static void SetFree(Span<ushort> directory, int place, int length)
    {
        for (int end = place + length; place < end; place += FreeEntryWords)
        {
            directory[place] = (ushort)Math.Min(FreeEntryWords, end - place);
        }
    }

    private bool IsFree(int page) => _pages.Label(page).Id == AltoFileId.Free;

    private ushort DirectoryWord(int word) => BinaryPrimitives.ReadUInt16BigEndian(_directory.AsSpan(word * 2));

    private void SetDirectoryWord(int word, ushort value) => BinaryPrimitives.WriteUInt16BigEndian(_directory.AsSpan(word * 2), value);

    private void ReadDirectory()
    {
        int words = _directory.Length / 2;
        for (int place = 0; place < words;)
        {
            int type = DirectoryWord(place) >> TypeShift;
            int length = DirectoryWord(place) & LengthMask;
            if (length == 0 || place + length > words)
            {
                Problem = $"The main directory is damaged at its word {place}.";
                return;
            }

            if (type == FileEntry)
            {
                if (length <= EntryName || ReadEntry(place, length) is not { } file)
                {
                    Problem = $"The main directory's entry at its word {place} is damaged.";
                    return;
                }

                _files.Add(file);
            }

            place += length;
        }
    }

    private AltoFile? ReadEntry(int place, int length)
    {
        int start = (place + EntryName) * 2;
        int characters = _directory[start];
        if (characters == 0 || characters >= (length - EntryName) * 2) { return null; }
        string name = Encoding.Latin1.GetString(_directory, start + 1, characters);
        AltoFileId id = new(DirectoryWord(place + 1), DirectoryWord(place + 2), DirectoryWord(place + 3));
        AltoFile file = new(name.EndsWith('.') ? name[..^1] : name, id, DirectoryWord(place + 5), place);
        if (file.Leader >= _pages.Count)
        {
            return file with { Problem = $"Its leader page is {file.Leader}, which the pack does not have." };
        }

        (List<int> pages, int size, string? problem) = Follow(_pages, file.Leader, id);
        return file with
        {
            Pages = pages,
            Length = size,
            Problem = problem,
            Written = pages.Count == 0 ? null : WrittenDate(file.Leader)
        };
    }

    // The date on a leader page, or null for zero, which some files on Xerox's packs have.
    private DateTime? WrittenDate(int leader)
    {
        uint seconds = (uint)((_pages.Word(leader, WrittenWord) << 16) | _pages.Word(leader, WrittenWord + 1));
        return seconds == 0 ? null : s_epoch.AddSeconds(seconds);
    }

    // Checks the descriptor, and takes the pack's shape from it.
    private string? ReadShape()
    {
        if (_files.Find(file => MediaFileRules.Same(file.Name, DescriptorName)) is not { Problem: null } descriptor)
        {
            return $"It has no {DescriptorName} that reads.";
        }

        if (descriptor.Length < Math.Max(_pages.TableWord, DescriptorWords) * 2)
        {
            return $"Its {DescriptorName} is too short.";
        }

        int disks = DescriptorWord(descriptor, DisksWord);
        if (disks != 1) { return $"Its file system is on {disks} packs, and Retrocore reads one."; }
        ushort[] words = [.. Enumerable.Range(0, DescriptorWords).Select(word => DescriptorWord(descriptor, word))];
        int count = _pages.CountOf(words, words[TableLengthWord] * 16);
        if (count == 0
            || count > _pages.Count
            || descriptor.Length < (_pages.TableWord + ((count + 15) / 16)) * 2)
        {
            return $"Its {DescriptorName} is of another disk.";
        }

        if (_pages.CanEndInTable) { count = EndOf(descriptor, count); }
        PageCount = count;
        for (int index = 0; index < _files.Count; index++)
        {
            if (_files[index] is { Problem: null } file && file.Pages.Any(page => page >= count))
            {
                _files[index] = file with { Problem = "It has pages past the file system's end." };
            }
        }

        // A change writes to both of these.
        return _files.Find(file => file.Problem is not null && (file.Leader == DirectoryLeader || file.Name == descriptor.Name))?.Problem;
    }

    // Leaves out the last pages that the table has as used, though no file has them.
    private int EndOf(AltoFile descriptor, int count)
    {
        HashSet<int> used = [.. _files.SelectMany(file => file.Pages)];
        int least = count - 15;
        while (count > least
            && !used.Contains(count - 1)
            && (DescriptorWord(descriptor, _pages.TableWord + ((count - 1) / 16)) & Bit(count - 1)) != 0)
        {
            count--;
        }

        return count;
    }

    private AltoFile Descriptor => _files.Find(file => MediaFileRules.Same(file.Name, DescriptorName))
        ?? throw new InvalidOperationException("The file system has no descriptor.");

    private ushort DescriptorWord(AltoFile descriptor, int word) =>
        _pages.Word(descriptor.Pages[(word / _pages.PageWords) + 1], word % _pages.PageWords);

    private void SetDescriptorWord(AltoFile descriptor, int word, ushort value) =>
        _pages.SetWord(descriptor.Pages[(word / _pages.PageWords) + 1], word % _pages.PageWords, value);

    // Takes the next serial number.
    private AltoFileId NextId()
    {
        AltoFile descriptor = Descriptor;
        uint serial = ((uint)DescriptorWord(descriptor, SerialWord) << 16 | DescriptorWord(descriptor, SerialWord + 1)) + 1;
        SetDescriptorWord(descriptor, SerialWord, (ushort)(serial >> 16));
        SetDescriptorWord(descriptor, SerialWord + 1, (ushort)serial);
        return new((ushort)(serial >> 16), (ushort)serial, 1);
    }

    // Takes free pages: the ones after a file's last page, or else the first run that is long enough, or else any.
    private List<int> Allocate(int count, int after)
    {
        List<int> free = [.. Enumerable.Range(1, PageCount - 1).Where(IsFree)];
        if (free.Count < count)
        {
            throw new IOException($"The pack has {free.Count} free pages, and the change needs {count}.");
        }

        int next = free.IndexOf(after + 1);
        int start = after != 0 && next >= 0 && IsRun(next)
            ? next
            : Math.Max(0, Enumerable.Range(0, free.Count - count + 1).FirstOrDefault(IsRun, -1));

        List<int> pages = free.GetRange(start, count);
        Mark(pages, used: true);
        return pages;

        bool IsRun(int index) => index + count <= free.Count && free[index + count - 1] == free[index] + count - 1;
    }

    private void Release(IReadOnlyList<int> pages)
    {
        foreach (int page in pages) { _pages.SetFree(page); }
        Mark(pages, used: false);
    }

    private void Mark(IReadOnlyList<int> pages, bool used)
    {
        AltoFile descriptor = Descriptor;
        foreach (int page in pages)
        {
            int place = _pages.TableWord + (page / 16);
            int word = DescriptorWord(descriptor, place);
            SetDescriptorWord(descriptor, place, (ushort)(used ? word | Bit(page) : word & ~Bit(page)));
        }

        int free = Enumerable.Range(0, PageCount).Count(page => (DescriptorWord(descriptor, _pages.TableWord + (page / 16)) & Bit(page)) == 0);
        SetDescriptorWord(descriptor, FreePagesWord, (ushort)free);
    }

    // Enters a file in the main directory, in the first free entry that is long enough or at the end.
    private void Enter(string name, AltoFileId id, int leader)
    {
        ushort[] entry = new ushort[EntryName + NameString(name).Length];
        SetEntry(entry, 0, name, id, leader);
        int words = _directory.Length / 2;
        for (int place = 0; place < words; place += DirectoryWord(place) & LengthMask)
        {
            int length = DirectoryWord(place);
            if (length >> TypeShift != 0 || length < entry.Length) { continue; }
            Bytes(entry).CopyTo(_directory, place * 2);
            if (length > entry.Length) { SetDirectoryWord(place + entry.Length, (ushort)(length - entry.Length)); }
            StoreDirectory(_directory);
            return;
        }

        StoreDirectory([.. _directory, .. Bytes(entry)]);
    }

    private void StoreDirectory(byte[] directory)
    {
        _directory = directory;
        (List<int> pages, _, _) = Follow(_pages, DirectoryLeader, _pages.Label(DirectoryLeader).Id);
        Replace(new(DirectoryName, _pages.Label(DirectoryLeader).Id, DirectoryLeader, 0) { Pages = pages }, directory);
    }
}
