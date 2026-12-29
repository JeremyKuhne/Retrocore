// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Macintosh;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume whose files were found when it was opened, with no directories unless <see cref="HasDirectories"/> says so.
/// </summary>
internal sealed class FlatVolume : IMediaVolume
{
    private readonly List<(MediaFile File, Func<byte[]>? Contents, string HostName, string? Inf, Func<byte[]>? Copy)> _files = [];
    private readonly HashSet<string> _paths = [];
    private readonly Dictionary<string, int> _copies = [];
    private readonly List<string> _problems = [];

    /// <summary>
    ///  Creates a volume with no files.
    /// </summary>
    /// <param name="fileSystem">The file system's name.</param>
    /// <param name="name">The volume's name, or an empty string.</param>
    /// <param name="space">The volume's room, or null when it is not known.</param>
    internal FlatVolume(string fileSystem, string name, VolumeSpace? space)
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

    /// <summary>
    ///  Gets what makes a path the one that the volume lists, from another way that its system takes it, or null.
    /// </summary>
    internal Func<string, string>? Listing { get; init; }

    /// <summary>
    ///  Gets what reads a file with both its forks, by its path as the volume lists it, and gives null for a file with one.
    ///  It is null itself when no file here has two.
    /// </summary>
    internal Func<string, MacBinaryFile?>? Forked { get; init; }

    /// <summary>
    ///  Reads a file with both its forks.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <returns>The file, or null when it has one fork.</returns>
    internal MacBinaryFile? Whole(string path) => Forked?.Invoke(_files[Require(path)].File.Path);

    /// <summary>
    ///  Gets the paths of the files that are the volume's own directory, or its table of what is free.
    /// </summary>
    internal IReadOnlyList<string> Own { get; init; } = [];

    /// <inheritdoc/>
    public bool IsOwnDirectory(string path) => Own.Any(own => MediaFileRules.Same(own, path));

    /// <inheritdoc/>
    public IReadOnlyList<string> Problems => _problems;

    /// <summary>
    ///  Notes something wrong with the volume.
    /// </summary>
    /// <param name="problem">What is wrong.</param>
    internal void Report(string problem) => _problems.Add(problem);

    /// <summary>
    ///  Adds a file, giving it a path of its own when an earlier file has its path.
    /// </summary>
    /// <param name="file">The file. Contents that did not read leave a problem in it.</param>
    /// <param name="contents">Its contents, or null when they did not read.</param>
    /// <param name="hostName">An exact copy's name, before it is made one every local file system takes.</param>
    /// <param name="inf">An exact copy's <c>.inf</c> file, or null.</param>
    /// <param name="copy">An exact copy's bytes when they are not only the contents, or null when they are.</param>
    internal void Add(MediaFile file, byte[]? contents, string? hostName = null, string? inf = null, byte[]? copy = null) =>
        Add(file, contents is null ? null : () => (byte[])contents.Clone(), hostName ?? file.Name, inf, copy is null ? null : () => (byte[])copy.Clone());

    /// <summary>
    ///  Adds a file whose contents are read when they are asked for, as one of a large disk's are.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="contents">Reads its contents, which are not kept, or null for a directory.</param>
    /// <param name="hostName">An exact copy's name, before it is made one every local file system takes.</param>
    /// <param name="copy">Reads an exact copy's bytes, or null when they are the contents.</param>
    /// <returns>Its path here.</returns>
    internal string AddUnread(MediaFile file, Func<byte[]>? contents, string? hostName = null, Func<byte[]>? copy = null) =>
        Add(file, contents, hostName ?? file.Name, inf: null, copy);

    private string Add(MediaFile file, Func<byte[]>? contents, string hostName, string? inf, Func<byte[]>? copy)
    {
        string path = file.Path;
        if (!_paths.Add(path))
        {
            // From the last number that was given, as a damaged image can have very many files of one name.
            int number = _copies.GetValueOrDefault(file.Path, 1);
            do
            {
                number++;
                path = $"{file.Path}#{number}";
            }
            while (!_paths.Add(path));

            _copies[file.Path] = number;
        }

        _files.Add((file with { Path = path }, contents, hostName, inf, copy));
        return path;
    }

    /// <inheritdoc/>
    public IReadOnlyList<MediaFile> List(string directory = "")
    {
        ArgumentNullException.ThrowIfNull(directory);
        directory = directory.Trim('/');
        if (HasDirectories)
        {
            if (directory.Length != 0)
            {
                MediaFile found = _files[Require(directory)].File;
                directory = found.IsDirectory
                    ? $"{found.Path}/"
                    : throw new FileNotFoundException($"'{found.Path}' is not a directory.", directory);
            }

            return [.. All.Where(file => file.Path.StartsWith(directory, StringComparison.Ordinal) && !file.Path.AsSpan(directory.Length).Contains('/'))];
        }

        return directory.Length == 0
            ? All
            : throw new FileNotFoundException($"{FileSystem} has no directories, so the volume has no '{directory}'.", directory);
    }

    /// <summary>
    ///  Gets whether its files can be in directories, which their paths then have before a slash.
    /// </summary>
    public bool HasDirectories { get; init; }

    /// <summary>
    ///  Gets whether the list can't say that a file is damaged, which only shows when it is read.
    /// </summary>
    internal bool ListsUnread { get; init; }

    /// <summary>
    ///  Gets every file, of any directory, in the order that they were added in.
    /// </summary>
    internal IReadOnlyList<MediaFile> All => [.. _files.Select(file => file.File)];

    /// <summary>
    ///  Finds a file's place in the list.
    /// </summary>
    /// <param name="path">
    ///  Its path, in any case, or another way the system takes it, when no file has it as it is.
    /// </param>
    /// <returns>Its place, or -1 when the volume has no such file.</returns>
    internal int Find(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        int index = _files.FindIndex(file => file.File.Path == path);
        if (index < 0) { index = _files.FindIndex(file => MediaFileRules.Same(file.File.Path, path)); }
        return index < 0 && Listed(path) is { } listed && listed != path ? Find(listed) : index;
    }

    /// <summary>
    ///  Finds the place in the list of a file, other than one, that has a name in any case.
    /// </summary>
    /// <param name="path">The path the name makes.</param>
    /// <param name="index">The place of the file to leave out.</param>
    /// <returns>Its place, or -1 when no other file has the name.</returns>
    internal int FindOther(string path, int index)
    {
        path = Listed(path);
        for (int place = 0; place < _files.Count; place++)
        {
            if (place != index && MediaFileRules.Same(_files[place].File.Path, path)) { return place; }
        }

        return -1;
    }

    /// <inheritdoc/>
    public string Listed(string path) => Listing?.Invoke(path) ?? path;

    /// <summary>
    ///  Finds the place in the list of a file that must be there.
    /// </summary>
    /// <param name="path">Its path, in any case when no file has it as it is.</param>
    /// <returns>Its place.</returns>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    internal int Require(string path) =>
        Find(path) is >= 0 and int index ? index : throw new FileNotFoundException($"The volume has no file '{path}'.", path);

    /// <inheritdoc/>
    public byte[] Read(string path)
    {
        (MediaFile file, Func<byte[]>? contents, _, _, _) = _files[Require(path)];
        return Whole(file, contents);
    }

    /// <inheritdoc/>
    public HostFile Export(string path)
    {
        (MediaFile file, Func<byte[]>? contents, string hostName, string? inf, Func<byte[]>? copy) = _files[Require(path)];
        return new(HostFile.SafeName(hostName), copy?.Invoke() ?? Whole(file, contents), inf, file.Problem);
    }

    private static byte[] Whole(MediaFile file, Func<byte[]>? contents) =>
        contents?.Invoke() ?? throw new InvalidDataException(
            file is { IsDirectory: true, Problem: null }
                ? $"'{file.Path}' is a directory."
                : $"'{file.Path}' does not read. {file.Problem}");
}
