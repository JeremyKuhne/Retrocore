// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Acorn;

/// <summary>
///  A disk of Acorn's Advanced Disc Filing System (ADFS), as the BBC Micro, the Master and the Electron have it:
///  directories of up to 47 files and directories, each in one run of sectors.
/// </summary>
/// <remarks>
///  <para>
///   The disk is as the <em>Advanced Disc Filing System User Guide</em> (Acorn, 1985), "Technical information", the
///   <em>Electron Plus 3 User Guide</em> (Acorn, 1984), chapter 9, and the <em>BBC Microcomputer System Master Series
///   Reference Manual</em>, part 1 (Acorn, 1986), J.10, describe it. The user guide's "ACCESS" has the E attribute but not
///   where it is: real disks have it in the fifth character of a name, as the others are in the first four.
///  </para>
///  <para>
///   What the manuals leave open is as the Master's ADFS 1.50 does it: a file goes in the first free space that holds it,
///   an entry that is new or changed and its directory have the same new sequence number, and a name in a directory is
///   compared as if in capitals.
///  </para>
///  <para>
///   A directory is five sectors, whose first and last say so and have the same sequence number. One in which they differ
///   is not read. A sector that another file has is never freed or given to a file, though the disk says that it is free.
///  </para>
/// </remarks>
internal sealed partial class AdfsVolume : IDirectoryVolume, IRepairableVolume
{
    /// <summary>
    ///  The name of the file system.
    /// </summary>
    internal const string SystemName = "Acorn ADFS";

    /// <summary>
    ///  The first sector that a file can have, after the map and the root directory.
    /// </summary>
    internal const int FirstFree = Root + DirectorySectors;

    /// <summary>
    ///  The most characters in a name.
    /// </summary>
    internal const int NameLength = 10;

    /// <summary>
    ///  The most characters in a directory's title.
    /// </summary>
    internal const int TitleLength = 19;

    private const int SectorSize = AdfsDiskFormat.SectorSize;
    private const int Root = AdfsMap.Sectors;
    private const int DirectorySectors = 5;
    private const int DirectorySize = DirectorySectors * SectorSize;
    private const string DirectoryMark = "Hugo";

    // Within a directory. An entry's name is first in it, with the attributes in the top bits of its characters.
    private const int MarkAt = 1;
    private const int EntriesAt = 5;
    private const int EntrySize = 26;
    private const int MaximumEntries = 47;
    private const int OwnNameAt = 0x4CC;
    private const int ParentAt = 0x4D6;
    private const int TitleAt = 0x4D9;
    private const int SequenceAgainAt = 0x4FA;
    private const int MarkAgainAt = 0x4FB;

    // Within an entry.
    private const int LoadAt = 10;
    private const int ExecuteAt = 14;
    private const int LengthAt = 18;
    private const int StartAt = 22;
    private const int EntrySequenceAt = 25;

    private const int ReadBit = 0;
    private const int WriteBit = 1;
    private const int LockBit = 2;
    private const int DirectoryBit = 3;
    private const byte Attribute = 0x80;
    private const byte End = (byte)'\r';

    // A slash is an ordinary character here, but divides directories in a path, and no name has a colon.
    private const char Slash = ':';

    private static readonly NameRule s_names = new(
        NameLength,
        NameLength,
        LongestExtension: 5,
        Slash,
        IsNameCharacter,
        InPlace: '_',
        FromLetter: false)
    {
        KeepsCase = true
    };

    private readonly byte[] _disk;
    private readonly int _sectors;
    private readonly bool _isFloppy;
    private readonly Func<byte[], byte[]>? _save;
    private readonly Func<int, bool> _isLost;
    private readonly Func<int, bool> _isCut;
    private readonly string? _doubt;

    // The entry that holds each directory, by its first sector; null until something asks.
    private Dictionary<int, int>? _holders;

    private AdfsVolume(
        byte[] disk,
        bool isFloppy,
        Func<byte[], byte[]>? save,
        Func<int, bool> isLost,
        Func<int, bool> isCut,
        string? doubt)
    {
        _disk = disk;
        _sectors = AdfsDiskFormat.Sectors(disk);
        _isFloppy = isFloppy;
        _save = save;
        _isLost = isLost;
        _isCut = isCut;
        _doubt = doubt;
        string title = Text(disk.AsSpan((Root * SectorSize) + TitleAt, TitleLength), slash: '/');
        Name = title == "$" ? "" : title;
        Space = new(AdfsMap.Runs(disk).Sum(run => run.Length), _sectors, SectorSize, "sectors");
    }

    /// <summary>
    ///  Gets whether an image starts with an ADFS disk's map and root directory.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsVolume(ReadOnlySpan<byte> image)
    {
        if (image.Length < FirstFree * SectorSize || !HasMarks(image.Slice(Root * SectorSize, DirectorySize)))
        {
            return false;
        }

        int sectors = AdfsDiskFormat.Sectors(image);
        return AdfsDiskFormat.Shape(sectors) is not null || (sectors >= FirstFree && AdfsMap.Problem(image) is null);
    }

    /// <summary>
    ///  Reads a disk that <see cref="IsVolume"/> says is one.
    /// </summary>
    /// <param name="sectors">Its sectors in the file system's order, less any that the image lacks at its end.</param>
    /// <param name="isFloppy">Whether it has tracks of 16 sectors.</param>
    /// <param name="save">Makes the image from the changed sectors, or null when it is only read.</param>
    /// <param name="isLost">Whether the image lacks a sector or has it damaged, or null for none.</param>
    /// <param name="isCut">
    ///  Whether the image ends before a sector does, or null when it does so where <paramref name="sectors"/> do.
    /// </param>
    /// <param name="doubt">Why the disk may not be as it reads, which keeps it from being changed, or null.</param>
    /// <returns>The volume.</returns>
    internal static AdfsVolume Read(
        byte[] sectors,
        bool isFloppy,
        Func<byte[], byte[]>? save,
        Func<int, bool>? isLost = null,
        Func<int, bool>? isCut = null,
        string? doubt = null)
    {
        byte[] disk = new byte[(long)AdfsDiskFormat.Sectors(sectors) * SectorSize];
        sectors.AsSpan(0, Math.Min(sectors.Length, disk.Length)).CopyTo(disk);
        return new(
            disk,
            isFloppy,
            save,
            isLost ?? (_ => false),
            isCut ?? (index => ((long)index + 1) * SectorSize > sectors.Length),
            doubt);
    }

    /// <summary>
    ///  Makes an empty disk's sectors.
    /// </summary>
    /// <param name="title">The root directory's title, or an empty string for the usual <c>$</c>.</param>
    /// <param name="sectors">How many sectors it has.</param>
    /// <returns>The sectors, in the file system's order.</returns>
    internal static byte[] Format(string title, int sectors)
    {
        // The byte that the Advanced Reference Manual formats a disk with.
        const byte Filler = 0x5A;
        byte[] disk = new byte[sectors * SectorSize];
        disk.AsSpan().Fill(Filler);
        AdfsMap.Format(disk, sectors);
        PutDirectory(disk.AsSpan(Root * SectorSize, DirectorySize), "$", title.Length == 0 ? "$" : title, Root);
        return disk;
    }

    /// <inheritdoc/>
    public string FileSystem => SystemName;

    /// <inheritdoc/>
    public string Name { get; }

    /// <inheritdoc/>
    public VolumeSpace? Space { get; }

    /// <inheritdoc/>
    public IReadOnlyList<string> Problems => field ??= FindProblems();

    /// <summary>
    ///  Gets whether the root directory reads.
    /// </summary>
    internal bool HasRoot => DirectoryProblem(Root) is null;

    /// <inheritdoc/>
    public bool HasAppleTypes => false;

    /// <inheritdoc/>
    public bool KeepsCase => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The ADFS's own form of a path, such as <c>$.LETTERS.Memo</c>, is taken too, as no name has a period.
    ///  </para>
    /// </remarks>
    public string Listed(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        return path == "$" ? "" : (path.StartsWith("$.", StringComparison.Ordinal) ? path[2..] : path).Replace('.', '/');
    }

    /// <inheritdoc/>
    public string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        if (name.StartsWith("$.", StringComparison.Ordinal)) { name = name[2..]; }
        string own = name.Replace('/', Slash).Replace('.', Slash);
        return number == 1 && IsName(own) ? own : s_names.Fit(name.Replace(Slash, '.'), number);
    }

    /// <inheritdoc/>
    public IReadOnlyList<MediaFile> List(string directory = "")
    {
        string path = PathOf(directory);
        return [.. Parts(DirectoryAt(path)).Select(item => Info(item.Entry, path.Length == 0 ? item.Part : $"{path}/{item.Part}"))];
    }

    private MediaFile Info(AdfsEntry entry, string path) => new(
        entry.Name,
        path,
        entry.IsDirectory ? "DIR" : "",
        entry.IsDirectory ? null : entry.Length,
        entry.IsDirectory,
        entry.Locked,
        entry.IsDirectory ? null : entry.LoadAddress,
        entry.IsDirectory ? null : entry.ExecutionAddress,
        Sectors: SectorsOf(entry),
        Problem: Damage(entry) ?? Doubt(entry));

    // What is wrong with an entry that reads, or null.
    private string? Doubt(AdfsEntry entry)
    {
        if (IsCut(entry)) { return "The image ends before the file does, and the rest reads as zeros."; }
        return Extent(entry).Any(_isLost) ? "A sector of it is missing, and reads as zeros, or is damaged." : null;
    }

    /// <inheritdoc/>
    public byte[] Read(string path)
    {
        AdfsEntry entry = Require(PathOf(path));
        if (entry.IsDirectory) { throw new InvalidDataException($"'{path}' is a directory."); }
        return Damage(entry) is { } damage
            ? throw new InvalidDataException($"'{path}' does not read. {damage}")
            : entry.Length == 0 ? [] : _disk.AsSpan(entry.Start * SectorSize, (int)entry.Length).ToArray();
    }

    /// <inheritdoc/>
    public HostFile Export(string path)
    {
        AdfsEntry entry = Require(PathOf(path));
        byte[] contents = Read(path);
        string name = entry.Name.Replace(Slash, '/');
        string inf = $"{(name.Contains(' ', StringComparison.Ordinal) ? $"\"{name}\"" : name)} {entry.LoadAddress:X8} {entry.ExecutionAddress:X8} {contents.Length:X8}{(entry.Locked ? " L" : "")}\n";
        return new(HostFile.SafeName(name), contents, inf, Info(entry, path).Problem);
    }

    /// <inheritdoc/>
    public SectorMap Map()
    {
        SectorMapBuilder map = new(_sectors);
        for (int sector = 0; sector < _sectors; sector++)
        {
            map.Mark(sector, sector < FirstFree ? SectorKind.Directory : SectorKind.Used);
        }

        foreach ((int start, int length) in AdfsMap.Runs(_disk))
        {
            for (int sector = Math.Max(start, FirstFree); sector < Math.Min(start + length, _sectors); sector++)
            {
                map.Mark(sector, SectorKind.Free);
            }
        }

        foreach ((AdfsEntry entry, string path) in Tree())
        {
            IReadOnlyList<string> file = [path];
            foreach (int sector in Extent(entry)) { map.Claim(sector, file); }
        }

        return new("sector", _isFloppy, AdfsDiskFormat.SectorsPerTrack, First: 0, SectorSize, map.Build());
    }

    /// <inheritdoc/>
    public byte[] ReadSector(int index)
    {
        SectorFiles.CheckSector(index, _sectors);
        return _disk.AsSpan(index * SectorSize, SectorSize).ToArray();
    }

    /// <summary>
    ///  Gets the name of a file that the image cuts short, or null.
    /// </summary>
    internal string? CutFile => Tree().Select(item => item.Entry).FirstOrDefault(IsCut)?.Name;

    /// <summary>
    ///  Tells whether any file or directory has a sector from one on.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Whether one has.</returns>
    internal bool HasFilesPast(int sector) => Tree().Any(item => Extent(item.Entry).Any(own => own >= sector));

    // What is wrong with the disk itself. A file that the image cuts short would seem whole once the image is written.
    private List<string> FindProblems()
    {
        List<string> problems = _doubt is null ? [] : [_doubt];
        if (AdfsMap.Problem(_disk) is { } map) { problems.Add(map); }
        if (Enumerable.Range(0, FirstFree).Any(_isLost))
        {
            problems.Add("A sector of the free space map or the root directory is missing or damaged.");
        }

        if (DirectoryProblem(Root) is { } root) { problems.Add($"The root directory does not read. {root}"); }
        if (CutFile is { } cut) { problems.Add($"The image ends before {cut} does, so it is not changed."); }

        return problems;
    }

    private bool IsCut(AdfsEntry entry) => Extent(entry).Any(_isCut);

    private static int SectorsOf(AdfsEntry entry) => entry.IsDirectory ? DirectorySectors : entry.Sectors;

    // The sectors that an entry has, less those that its disk does not.
    private IEnumerable<int> Extent(AdfsEntry entry) =>
        Enumerable.Range(entry.Start, Math.Clamp(SectorsOf(entry), 0, Math.Max(0, _sectors - entry.Start)));

    // Why an entry does not read, or null.
    private string? Damage(AdfsEntry entry)
    {
        if (SectorsOf(entry) == 0) { return null; }
        if (entry.Start < FirstFree || (long)entry.Start + SectorsOf(entry) > _sectors)
        {
            return "It is said to be where the disk has no files.";
        }

        if (entry.IsDirectory)
        {
            return DirectoryProblem(entry.Start) ?? (Holds(entry) ? null : "It leads to a directory that is already another's.");
        }

        return null;
    }

    private string? DirectoryProblem(int start)
    {
        ReadOnlySpan<byte> directory = _disk.AsSpan(start * SectorSize, DirectorySize);
        return HasMarks(directory) && directory[0] == directory[SequenceAgainAt] ? null : "Its first and last sectors are not one directory's.";
    }

    private static bool HasMarks(ReadOnlySpan<byte> directory) =>
        IsMark(directory[MarkAt..]) && IsMark(directory[MarkAgainAt..]);

    private static bool IsMark(ReadOnlySpan<byte> bytes) => bytes.StartsWith("Hugo"u8);

    private string PathOf(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        return MediaFileRules.Clean(Listed(path));
    }

    private static (string Parent, string Name) ParentOf(string path)
    {
        int slash = path.LastIndexOf('/');
        return slash < 0 ? ("", path) : (path[..slash], path[(slash + 1)..]);
    }

    // The first sector of the directory at a path.
    private int DirectoryAt(string path)
    {
        if (DirectoryProblem(Root) is { } damage)
        {
            throw new InvalidDataException($"The root directory does not read. {damage}");
        }

        int directory = Root;
        foreach (string part in path.Length == 0 ? [] : path.Split('/'))
        {
            AdfsEntry entry = Find(directory, part) ?? throw new FileNotFoundException($"The volume has no directory '{path}'.", path);
            if (!entry.IsDirectory) { throw new FileNotFoundException($"'{part}' is a file, not a directory.", path); }
            if (Damage(entry) is { } problem)
            {
                throw new InvalidDataException($"The directory '{path}' does not read. {problem}");
            }

            directory = entry.Start;
        }

        return directory;
    }

    private AdfsEntry? Find(int directory, string part)
    {
        foreach ((AdfsEntry entry, string own) in Parts(directory))
        {
            if (MediaFileRules.Same(own, part)) { return entry; }
        }

        return null;
    }

    private AdfsEntry Require(string path)
    {
        (string parent, string name) = ParentOf(path);
        return Find(DirectoryAt(parent), name) ?? throw new FileNotFoundException($"The volume has no file '{path}'.", path);
    }

    // Every file and directory, those in a directory that does not read aside.
    private IEnumerable<(AdfsEntry Entry, string Path)> Tree()
    {
        if (DirectoryProblem(Root) is not null) { yield break; }
        Queue<(int Directory, string Path)> directories = new([(Root, "")]);
        while (directories.TryDequeue(out (int Start, string Path) directory))
        {
            foreach ((AdfsEntry entry, string part) in Parts(directory.Start))
            {
                string path = directory.Path.Length == 0 ? part : $"{directory.Path}/{part}";
                yield return (entry, path);
                if (entry.IsDirectory && Damage(entry) is null) { directories.Enqueue((entry.Start, path)); }
            }
        }
    }

    // Whether an entry is the one that holds its directory: the first to lead there, from the root down. A damaged one
    // can lead to the directory it is in, and following it would go on for ever.
    private bool Holds(AdfsEntry entry)
    {
        if (_holders is null)
        {
            _holders = new() { [Root] = -1 };
            Queue<int> directories = new([Root]);
            while (directories.TryDequeue(out int directory))
            {
                foreach (AdfsEntry held in Entries(directory))
                {
                    bool reads = held.IsDirectory && held.Start >= FirstFree && held.Start + DirectorySectors <= _sectors;
                    if (reads && DirectoryProblem(held.Start) is null && _holders.TryAdd(held.Start, held.Offset))
                    {
                        directories.Enqueue(held.Start);
                    }
                }
            }
        }

        return _holders.TryGetValue(entry.Start, out int offset) && offset == entry.Offset;
    }

    // A directory's entries, each with its own part of a path: its name, with a number when an earlier entry has it.
    private IEnumerable<(AdfsEntry Entry, string Part)> Parts(int directory)
    {
        HashSet<string> parts = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (AdfsEntry entry in Entries(directory))
        {
            string part = entry.Name;
            for (int copy = 2; !parts.Add(part); copy++) { part = $"{entry.Name}#{copy}"; }
            yield return (entry, part);
        }
    }

    private List<AdfsEntry> Entries(int directory)
    {
        List<AdfsEntry> entries = [];
        for (int index = 0; index < MaximumEntries; index++)
        {
            int offset = EntryOffset(directory, index);
            ReadOnlySpan<byte> entry = _disk.AsSpan(offset, EntrySize);
            if (entry[0] == 0) { break; }
            string name = Text(entry[..NameLength], Slash);
            entries.Add(new(
                name.Length == 0 ? "?" : name,
                (entry[DirectoryBit] & Attribute) != 0,
                (entry[LockBit] & Attribute) != 0,
                BinaryPrimitives.ReadUInt32LittleEndian(entry[LoadAt..]),
                BinaryPrimitives.ReadUInt32LittleEndian(entry[ExecuteAt..]),
                BinaryPrimitives.ReadUInt32LittleEndian(entry[LengthAt..]),
                AdfsMap.Three(entry[StartAt..]),
                offset));
        }

        return entries;
    }

    private static int EntryOffset(int directory, int index) => (directory * SectorSize) + EntriesAt + (index * EntrySize);

    // A name or a title, which a carriage return or a zero ends when it is shorter than its room. What no path can hold,
    // as only a damaged name has, is a question mark.
    private static string Text(ReadOnlySpan<byte> bytes, char slash)
    {
        Span<char> text = stackalloc char[TitleLength];
        int length = 0;
        foreach (byte value in bytes)
        {
            char character = (char)(value & ~Attribute);
            if (character is '\0' or (char)End) { break; }
            text[length++] = character switch
            {
                '/' => slash,
                '.' or '$' or Slash when slash == Slash => '?',
                < ' ' or '\x7F' => '?',
                _ => character
            };
        }

        return text[..length].TrimEnd(' ').ToString();
    }

    private static bool IsNameCharacter(char character) =>
        character is > ' ' and < '\x7F' && !"#*.$&@^\"/".Contains(character, StringComparison.Ordinal);

    private static bool IsName(string name) => name.Length is >= 1 and <= NameLength && name.All(IsNameCharacter);

    private static void CheckName(string name)
    {
        if (!IsName(name))
        {
            throw new ArgumentException(
                $"'{name}' is not an ADFS name: 1 to {NameLength} printable characters, with : for a /, and no space or # * . $ & @ ^ \".",
                nameof(name));
        }
    }

    private static void PutText(Span<byte> room, string text)
    {
        room.Clear();
        Encoding.ASCII.GetBytes(text.Replace(Slash, '/'), room);
        if (text.Length < room.Length) { room[text.Length] = End; }
    }

    private static void PutDirectory(Span<byte> directory, string name, string title, int parent)
    {
        directory.Clear();
        Encoding.ASCII.GetBytes(DirectoryMark, directory[MarkAt..]);
        Encoding.ASCII.GetBytes(DirectoryMark, directory[MarkAgainAt..]);
        PutText(directory.Slice(OwnNameAt, NameLength), name);
        PutText(directory.Slice(TitleAt, TitleLength), title);
        AdfsMap.PutThree(directory[ParentAt..], parent);
    }
}
