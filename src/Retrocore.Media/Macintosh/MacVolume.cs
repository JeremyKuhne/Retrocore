// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  A Macintosh volume, whose directories were read when it was opened, and whose files are read as they are asked for.
/// </summary>
/// <remarks>
///  <para>
///   A file has two forks. Its data fork is its contents here, and an exact copy is MacBinary, which keeps both and the
///   Finder's type and creator; but a text file with no resource fork is copied as it is. A <c>/</c> in a name, which
///   the Macintosh allows, shows as the <c>:</c> that it doesn't.
///  </para>
///  <para>
///   A new file is in one piece where there is room for that. One that is replaced keeps its resource fork, its Finder
///   information and when it was made, but for what the change gives. Names are compared as the File Manager compares
///   them. A volume whose software lock is set isn't changed, nor is one where two files have the same block, or a
///   file has a block that the volume says is free.
///  </para>
/// </remarks>
internal abstract class MacVolume : IEditableVolume
{
    /// <summary>
    ///  The size of a disk's block.
    /// </summary>
    protected const int BlockSize = 512;

    // Names on both file systems, as Inside Macintosh, Volume IV, says of the first one's too, though that has room for
    // 255 characters.
    private const int LongestName = 31;
    private const ushort SoftwareLock = 0x8000;
    private const int InvisibleFlag = 0x4000;
    private static readonly byte[] s_text = "TEXT"u8.ToArray();

    // A new file whose type and creator nothing says has question marks for both, or is one of TeachText's, which came
    // with the system, when all of it is ASCII text.
    private static readonly byte[] s_unknown = [.. "????????"u8, .. new byte[8]];
    private static readonly byte[] s_teachText = [.. "TEXTttxt"u8, .. new byte[8]];
    private const int FinderSize = 16;

    private static readonly NameRule s_names =
        new(LongestName, LongestName, 5, '.', IsNameCharacter, InPlace: '_', FromLetter: false) { KeepsCase = true };

    private readonly Dictionary<string, List<MediaFile>> _directories = new() { [""] = [] };
    private readonly Dictionary<string, (MediaFile Entry, MacFile File)> _files = [];
    private readonly HashSet<string> _paths = [];

    // The last number that each name in a directory took.
    private readonly Dictionary<string, int> _copies = [];
    private readonly List<string> _problems = [];

    private readonly Func<byte[], byte[]> _container;

    /// <summary>
    ///  Creates a volume with no files.
    /// </summary>
    /// <param name="image">The volume's bytes, which it keeps.</param>
    /// <param name="fileSystem"><c>MFS</c> or <c>HFS</c>.</param>
    /// <param name="name">The volume's name.</param>
    /// <param name="space">The volume's room.</param>
    /// <param name="container">Makes the image that a change gives of the changed bytes.</param>
    /// <param name="clock">The clock that dates a change.</param>
    protected MacVolume(
        byte[] image,
        string fileSystem,
        string name,
        VolumeSpace space,
        Func<byte[], byte[]> container,
        TimeProvider clock)
    {
        Image = image;
        FileSystem = fileSystem;
        Name = name;
        Space = space;
        _container = container;
        Clock = clock;
    }

    /// <summary>
    ///  Gets the volume's bytes.
    /// </summary>
    protected byte[] Image { get; }

    /// <summary>
    ///  Gets the clock that dates a change.
    /// </summary>
    protected TimeProvider Clock { get; }

    /// <summary>
    ///  Gets the time as the Macintosh's clock would have it.
    /// </summary>
    protected uint Now => MacText.WriteTime(Clock.GetLocalNow().DateTime);

    /// <summary>
    ///  Gets the block with the volume's information.
    /// </summary>
    protected Span<byte> Information => Image.AsSpan(2 * BlockSize, BlockSize);

    /// <inheritdoc/>
    public string FileSystem { get; }

    /// <inheritdoc/>
    public string Name { get; }

    /// <inheritdoc/>
    public VolumeSpace? Space { get; }

    /// <inheritdoc/>
    public IReadOnlyList<string> Problems => _problems;

    /// <inheritdoc/>
    public bool HasAppleTypes => false;

    /// <inheritdoc/>
    public bool KeepsCase => true;

    /// <summary>
    ///  Notes something wrong with the volume.
    /// </summary>
    /// <param name="problem">What is wrong.</param>
    protected void Report(string problem) => _problems.Add(problem);

    /// <summary>
    ///  Adds a directory.
    /// </summary>
    /// <param name="parent">Its parent's path.</param>
    /// <param name="name">Its name.</param>
    /// <param name="modified">When it was last changed.</param>
    /// <param name="hidden">Whether the Finder doesn't show it.</param>
    /// <returns>Its path.</returns>
    protected string AddDirectory(string parent, string name, DateTime? modified, bool hidden)
    {
        string path = PathOf(parent, name);
        _directories[parent].Add(new(name, path, "DIR", IsDirectory: true, Hidden: hidden, Modified: modified));
        _directories[path] = [];
        return path;
    }

    /// <summary>
    ///  Adds a file.
    /// </summary>
    /// <param name="parent">Its directory's path.</param>
    /// <param name="file">The file.</param>
    /// <param name="blocks">The allocation blocks it takes.</param>
    /// <returns>Its path.</returns>
    protected string AddFile(string parent, MacFile file, int blocks)
    {
        string path = PathOf(parent, file.Name);
        ReadOnlySpan<byte> finder = file.FinderInfo.Span;
        string? problem = file.Data.Problem is { } data ? $"Its data fork doesn't read: {data}" : null;
        if (file.Resources.Problem is { } resources)
        {
            problem = $"{(problem is null ? "" : $"{problem} ")}Its resource fork doesn't read: {resources}";
        }

        MediaFile entry = new(
            file.Name,
            path,
            Type(finder),
            file.Data.Length,
            Locked: file.Locked,
            Sectors: blocks,
            Hidden: IsHidden(finder),
            Modified: MacText.ReadTime(file.Modified),
            Problem: problem,
            ResourceLength: file.Resources.Length);

        _directories[parent].Add(entry);
        _files[path] = (entry, file);
        return path;
    }

    /// <summary>
    ///  Gets whether the Finder's information says that it doesn't show the file or directory.
    /// </summary>
    /// <param name="finder">The information's 16 bytes.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsHidden(ReadOnlySpan<byte> finder) =>
        (BinaryPrimitives.ReadUInt16BigEndian(finder[8..]) & InvisibleFlag) != 0;

    /// <summary>
    ///  Gets a file's or directory's name. One with none, which is damage, gets a name to be found by.
    /// </summary>
    /// <param name="bytes">The name's length and its characters.</param>
    /// <param name="longest">The most characters a name has.</param>
    /// <returns>The name.</returns>
    internal static string NameOf(ReadOnlySpan<byte> bytes, int longest) =>
        MacText.ReadString(bytes, longest) is { Length: > 0 } name ? name : "(no name)";

    /// <inheritdoc/>
    public IReadOnlyList<MediaFile> List(string directory = "")
    {
        ArgumentNullException.ThrowIfNull(directory);
        string path = directory.Trim('/');
        return _directories.GetValueOrDefault(Find(_directories.Keys, path) ?? path)
            ?? throw new FileNotFoundException($"The volume has no directory '{directory}'.", directory);
    }

    /// <inheritdoc/>
    public byte[] Read(string path)
    {
        (MediaFile entry, MacFile file) = Require(path);
        return Contents(entry, file.Data);
    }

    /// <inheritdoc/>
    public HostFile Export(string path)
    {
        (MediaFile entry, MacFile file) = Require(path);
        Func<byte[]> data = Require(entry, file.Data);
        Require(entry, file.Resources);
        string name = HostFile.SafeName(file.Name);
        return file.Resources.Length == 0 && file.FinderInfo.Span[..4].SequenceEqual(s_text)
            ? new(name, data())
            : new($"{name}.bin", MacBinaryFile.Write(file));
    }

    /// <summary>
    ///  Copies a file with both its forks, whatever is in them.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <returns>The copy, a MacBinary file.</returns>
    internal byte[] Whole(string path)
    {
        (MediaFile entry, MacFile file) = Require(path);
        Require(entry, file.Data);
        Require(entry, file.Resources);
        return MacBinaryFile.Write(file);
    }

    /// <inheritdoc/>
    public string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return number == 1 && ProblemOfName(name) is null ? name : s_names.Fit(name.TrimStart([' ', '.']), number);
    }

    /// <inheritdoc/>
    public byte[] Write(
        string path,
        ReadOnlySpan<byte> contents,
        MediaFileOptions? options = null,
        bool overwrite = false)
    {
        options ??= new();
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A file here has no address.", nameof(options));
        }

        if (options.Macintosh is { FinderInfo.Length: not FinderSize })
        {
            throw new ArgumentException($"The Finder's information is {FinderSize} bytes.", nameof(options));
        }

        MacVolume work = Copy();
        (string directory, string name) = work.Place(path);
        string whole = Joined(directory, name);
        string? replaced = Find(work._files.Keys, whole);
        MacFile? before = null;
        if (replaced is not null)
        {
            (MediaFile entry, before) = work._files[replaced];
            MediaFileRules.Exists(entry, overwrite);
            Require(entry, before.Data);
            Require(entry, before.Resources);
        }
        else
        {
            work.CheckFree(whole);
            CheckName(name);
        }

        uint now = Now;
        MacFileAttributes? given = options.Macintosh;
        ReadOnlyMemory<byte> finder = given?.FinderInfo ?? before?.FinderInfo ?? (options.Type is null && IsText(contents) ? s_teachText : s_unknown);
        MacFileContents file = new(
            before?.NameCodes.ToArray() ?? Codes(name),
            WithType(finder, options.Type),
            options.Locked,
            given is { Created: not 0 } made ? made.Created : before?.Created ?? now,
            given is { Modified: not 0 } changed ? changed.Modified : now,
            contents.ToArray(),
            given?.Resources.ToArray() ?? before?.Resources.Contents?.Invoke() ?? []);

        work.Put(directory, replaced, file);
        return Finish(work);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A directory is deleted only when it is empty, as the File Manager does.
    ///  </para>
    /// </remarks>
    public byte[] Delete(string path)
    {
        MacVolume work = Copy();
        string found = work.Changeable(path);
        if (work._directories.TryGetValue(found, out List<MediaFile>? files) && files.Count != 0)
        {
            throw new IOException($"The directory '{found}' is not empty.");
        }

        work.Remove(found);
        return Finish(work);
    }

    /// <inheritdoc/>
    public byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        CheckName(name);
        MacVolume work = Copy();
        string found = work.Changeable(path);
        string whole = Joined(ParentOf(found).Parent, name);
        if (!IsSame(found, whole)) { work.CheckFree(whole); }
        work.Rename(found, Codes(name));
        return Finish(work);
    }

    /// <inheritdoc/>
    public byte[] SetLocked(string path, bool locked)
    {
        ArgumentNullException.ThrowIfNull(path);
        MacVolume work = Copy();
        if (Find(work._files.Keys, path.Trim('/')) is not { } found)
        {
            throw Find(work._directories.Keys, path.Trim('/')) is null
                ? new FileNotFoundException($"The volume has no file '{path}'.", path)
                : new IOException($"'{path}' is a directory, which has no lock.");
        }

        work.Lock(found, locked);
        return Finish(work);
    }

    /// <summary>
    ///  Makes a copy of the volume to change.
    /// </summary>
    /// <param name="image">The copy's bytes.</param>
    /// <returns>The copy.</returns>
    protected abstract MacVolume Open(byte[] image);

    /// <summary>
    ///  Refuses to change a volume where it isn't certain which blocks are free.
    /// </summary>
    /// <exception cref="InvalidDataException">A block has two uses, or is marked as free and has one.</exception>
    protected abstract void CheckBlocks();

    /// <summary>
    ///  Puts a file on this copy of the volume.
    /// </summary>
    /// <param name="directory">Its directory's path.</param>
    /// <param name="replaced">The path of the file that it replaces, or null for a new one.</param>
    /// <param name="file">The file.</param>
    /// <exception cref="IOException">There is no room for it.</exception>
    protected abstract void Put(string directory, string? replaced, MacFileContents file);

    /// <summary>
    ///  Takes a file or an empty directory from this copy of the volume.
    /// </summary>
    /// <param name="path">Its path.</param>
    protected abstract void Remove(string path);

    /// <summary>
    ///  Renames a file or a directory of this copy of the volume.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <param name="name">The new name's codes.</param>
    /// <exception cref="IOException">There is no room for the name.</exception>
    protected abstract void Rename(string path, byte[] name);

    /// <summary>
    ///  Locks or unlocks a file of this copy of the volume.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <param name="locked">Whether to lock it.</param>
    protected abstract void Lock(string path, bool locked);

    /// <summary>
    ///  Writes the volume's tables into its bytes after a change.
    /// </summary>
    protected abstract void Flush();

    /// <summary>
    ///  Gets the copy of the volume to make a change in, unless this one is damaged or locked.
    /// </summary>
    /// <returns>The copy.</returns>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="IOException">The volume is locked.</exception>
    protected MacVolume Copy()
    {
        if (Problems is [string problem, ..])
        {
            throw new InvalidDataException($"The volume is damaged, so it is not changed. {problem}");
        }

        if ((BinaryPrimitives.ReadUInt16BigEndian(Information[10..]) & SoftwareLock) != 0)
        {
            throw new IOException("The volume is locked.");
        }

        MacVolume work = Open((byte[])Image.Clone());
        work.CheckBlocks();
        return work;
    }

    /// <summary>
    ///  Gives the image with a changed copy's bytes.
    /// </summary>
    /// <param name="work">The copy.</param>
    /// <returns>The image.</returns>
    protected byte[] Finish(MacVolume work)
    {
        work.Flush();
        return _container(work.Image);
    }

    /// <summary>
    ///  Finds where a new file or directory goes.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <returns>Its directory's path, as the volume has it, and its name.</returns>
    /// <exception cref="ArgumentException">The path has no name.</exception>
    /// <exception cref="FileNotFoundException">The volume has no such directory.</exception>
    protected (string Directory, string Name) Place(string path)
    {
        string clean = MediaFileRules.Clean(path);
        if (clean.Length == 0) { throw new ArgumentException("A file name is required.", nameof(path)); }
        (string parent, string name) = ParentOf(clean);
        string directory = Find(_directories.Keys, parent)
            ?? throw new FileNotFoundException($"The volume has no directory '{parent}'.", parent);

        return (directory, name);
    }

    /// <summary>
    ///  Refuses a path that a file or directory has.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <exception cref="IOException">One has it.</exception>
    protected void CheckFree(string path)
    {
        if ((Find(_files.Keys, path) ?? Find(_directories.Keys, path)) is { } taken)
        {
            throw new IOException($"The volume already has '{taken}'.");
        }
    }

    /// <summary>
    ///  Gives a new name's codes.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The codes.</returns>
    /// <exception cref="ArgumentException">The Macintosh takes no such name.</exception>
    protected static byte[] Codes(string name)
    {
        CheckName(name);
        return MacText.Write(name.Replace(':', '/')) ?? throw new ArgumentException($"'{name}' is not a Macintosh name.", nameof(name));
    }

    /// <summary>
    ///  Joins a directory's path and a name.
    /// </summary>
    /// <param name="directory">The path, or an empty string for the root.</param>
    /// <param name="name">The name.</param>
    /// <returns>The path.</returns>
    protected static string Joined(string directory, string name) => directory.Length == 0 ? name : $"{directory}/{name}";

    // The path of a file or directory that can be renamed or deleted, as the volume has it.
    private string Changeable(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        string given = path.Trim('/');
        if (given.Length == 0) { throw new FileNotFoundException("The volume's root is not a file.", path); }
        if (Find(_files.Keys, given) is { } file)
        {
            (MediaFile entry, MacFile found) = _files[file];
            if (entry.Locked) { throw new IOException($"'{file}' is locked."); }
            Require(entry, found.Data);
            Require(entry, found.Resources);
            return file;
        }

        return Find(_directories.Keys, given) ?? throw new FileNotFoundException($"The volume has no file '{path}'.", path);
    }

    private static (string Parent, string Name) ParentOf(string path)
    {
        int slash = path.LastIndexOf('/');
        return slash < 0 ? ("", path) : (path[..slash], path[(slash + 1)..]);
    }

    private static void CheckName(string name)
    {
        if (ProblemOfName(name) is { } problem)
        {
            throw new ArgumentException($"'{name}' is not a Macintosh name: {problem}", nameof(name));
        }
    }

    // The colon stands for a slash here, and the slash is between directories.
    private static string? ProblemOfName(string name)
    {
        if (name.Length is 0 or > LongestName) { return $"it has from 1 to {LongestName} characters."; }
        if (name[0] == '.') { return "one that starts with a period is a driver's."; }
        return name.All(IsNameCharacter) ? null : "it has a character that the Macintosh lacks, a slash or a control code.";
    }

    private static bool IsNameCharacter(char character) =>
        character >= ' ' && character is not ('/' or '\x7F') && MacText.Code(character) is not null;

    // The Finder's information with a type, such as TEXT or TEXT ttxt: 4 characters each, filled with spaces.
    private static byte[] WithType(ReadOnlyMemory<byte> finder, string? type)
    {
        const int Code = 4;
        byte[] changed = finder.ToArray();
        if (type is null) { return changed; }
        string creator = "";
        if (type.Length > Code)
        {
            int space = type.Length > Code && type[Code] == ' ' ? Code : type.IndexOf(' ');
            (type, creator) = space < 0 ? (type, "") : (type[..space], type[(space + 1)..]);
        }

        if (type.Length is 0 or > Code
            || creator.Length > Code
            || MacText.Write($"{type,-Code}{creator,-Code}") is not { } codes)
        {
            throw new ArgumentException("A type here is up to 4 characters, or the type, a space and the creator, such as 'TEXT ttxt'.", nameof(type));
        }

        codes.AsSpan(0, creator.Length == 0 ? Code : 2 * Code).CopyTo(changed);
        return changed;
    }

    private static bool IsText(ReadOnlySpan<byte> contents)
    {
        foreach (byte value in contents)
        {
            if (value is not ((>= 0x20 and < 0x7F) or (byte)'\t' or (byte)'\n' or (byte)'\f' or (byte)'\r'))
            {
                return false;
            }
        }

        return !contents.IsEmpty;
    }

    private static byte[] Contents(MediaFile entry, MacFork fork) => Require(entry, fork)();

    private static Func<byte[]> Require(MediaFile entry, MacFork fork) => fork.Contents
        ?? throw new InvalidDataException($"'{entry.Path}' does not read. {entry.Problem}");

    private (MediaFile Entry, MacFile File) Require(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        string given = path.Trim('/');
        if (Find(_files.Keys, given) is { } found) { return _files[found]; }
        throw Find(_directories.Keys, given) is null
            ? new FileNotFoundException($"The volume has no file '{path}'.", path)
            : new InvalidDataException($"'{path}' is a directory.");
    }

    // A path as it is, or else in any case.
    private static string? Find(IEnumerable<string> paths, string path)
    {
        string? found = null;
        foreach (string candidate in paths)
        {
            if (candidate == path) { return candidate; }
            if (found is null && IsSame(candidate, path)) { found = candidate; }
        }

        return found;
    }

    // Whether two paths, or names, are the same to the File Manager.
    private static bool IsSame(string first, string second) => first.Length == second.Length
        && (MacText.Write(first) is { } one && MacText.Write(second) is { } other
            ? MacText.Compare(one, other) == 0
            : MediaFileRules.Same(first, second));

    // The path of a new name in a directory, with #2 and so on when an earlier one has it.
    private string PathOf(string parent, string name)
    {
        string shown = name.Replace('/', ':');
        string whole = parent.Length == 0 ? shown : $"{parent}/{shown}";
        string path = whole;
        int copy = _copies.GetValueOrDefault(whole, 1);
        while (!_paths.Add(path)) { path = $"{whole}#{++copy}"; }
        _copies[whole] = copy;
        return path;
    }

    // The type and the creator, such as APPL MACA, or nothing for a file with neither.
    private static string Type(ReadOnlySpan<byte> finder)
    {
        return $"{Code(finder[..4])} {Code(finder[4..8])}".Trim();

        static string Code(ReadOnlySpan<byte> code) =>
            string.Concat(MacText.Read(code).Select(character => char.IsControl(character) ? ' ' : character));
    }
}
