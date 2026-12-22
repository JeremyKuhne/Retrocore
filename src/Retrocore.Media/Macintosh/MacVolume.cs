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
/// </remarks>
internal sealed class MacVolume : IMediaVolume
{
    private const int InvisibleFlag = 0x4000;
    private static readonly byte[] s_text = "TEXT"u8.ToArray();

    private readonly Dictionary<string, List<MediaFile>> _directories = new() { [""] = [] };
    private readonly Dictionary<string, (MediaFile Entry, MacFile File)> _files = [];
    private readonly HashSet<string> _paths = [];

    // The last number that each name in a directory took.
    private readonly Dictionary<string, int> _copies = [];
    private readonly List<string> _problems = [];

    /// <summary>
    ///  Creates a volume with no files.
    /// </summary>
    /// <param name="fileSystem"><c>MFS</c> or <c>HFS</c>.</param>
    /// <param name="name">The volume's name.</param>
    /// <param name="space">The volume's room.</param>
    internal MacVolume(string fileSystem, string name, VolumeSpace space)
    {
        FileSystem = fileSystem;
        Name = name;
        Space = space;
    }

    /// <inheritdoc/>
    public string FileSystem { get; }

    /// <inheritdoc/>
    public string Name { get; }

    /// <inheritdoc/>
    public VolumeSpace? Space { get; }

    /// <inheritdoc/>
    public IReadOnlyList<string> Problems => _problems;

    /// <summary>
    ///  Notes something wrong with the volume.
    /// </summary>
    /// <param name="problem">What is wrong.</param>
    internal void Report(string problem) => _problems.Add(problem);

    /// <summary>
    ///  Adds a directory.
    /// </summary>
    /// <param name="parent">Its parent's path.</param>
    /// <param name="name">Its name.</param>
    /// <param name="modified">When it was last changed.</param>
    /// <param name="hidden">Whether the Finder doesn't show it.</param>
    /// <returns>Its path.</returns>
    internal string AddDirectory(string parent, string name, DateTime? modified, bool hidden)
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
    internal void AddFile(string parent, MacFile file, int blocks)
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
            : new($"{name}.bin", MacBinary.Write(file));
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
            if (found is null && MediaFileRules.Same(candidate, path)) { found = candidate; }
        }

        return found;
    }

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
