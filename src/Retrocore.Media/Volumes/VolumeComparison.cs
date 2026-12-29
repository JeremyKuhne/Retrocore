// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;

namespace Retrocore.Media.Volumes;

/// <summary>
///  What differs between two volumes: their files, by name, and the sectors of all but the files that differ.
/// </summary>
/// <param name="Files">The files that differ, in the first volume's order, and then those only the second has.</param>
/// <param name="Rest">What else differs, for a person to read.</param>
/// <param name="Same">How many files are the same on both.</param>
/// <param name="NotCompared">What was not compared, and why, for a person to read.</param>
/// <remarks>
///  <para>
///   Files are compared as they read, wherever their sectors are, so two file systems can be compared.
///   Types, locks and what is hidden are compared only between volumes of one file system, as each has its own. The dates
///   of files are not compared, nor is a directory or a table of what is free that is a file itself, as LDOS's and the Alto's are.
///  </para>
/// </remarks>
public sealed record VolumeComparison(IReadOnlyList<FileDifference> Files, IReadOnlyList<string> Rest, int Same, IReadOnlyList<string> NotCompared)
{
    /// <summary>
    ///  Gets every file and directory of either volume, in the first's order, and then those only the second has. Those in
    ///  a directory that does not read on one of them are left out.
    /// </summary>
    public IReadOnlyList<FilePair> Every { get; init; } = [];

    /// <summary>
    ///  Gets the sectors that <see cref="Rest"/> counts.
    /// </summary>
    public IReadOnlyList<SectorDifference> OtherSectors { get; init; } = [];

    /// <summary>
    ///  Gets whether nothing differs in what was compared.
    /// </summary>
    public bool IsSame => Files.Count == 0 && Rest.Count == 0;

    /// <summary>
    ///  Gets how many files are the same, and what was not compared, for a person to read.
    /// </summary>
    public string Summary
    {
        get
        {
            const int Most = 3;
            string more = NotCompared.Count > Most ? $" And {NotCompared.Count - Most:N0} more are not compared." : "";
            return $"{Same:N0} {(Same == 1 ? "file is" : "files are")} the same.{string.Concat(NotCompared.Take(Most).Select(text => $" {text}"))}{more}";
        }
    }

    /// <summary>
    ///  Compares two volumes.
    /// </summary>
    /// <param name="first">The first volume.</param>
    /// <param name="second">The second volume.</param>
    /// <returns>What differs.</returns>
    public static VolumeComparison Compare(IMediaVolume first, IMediaVolume second)
    {
        ArgumentNullException.ThrowIfNull(first);
        ArgumentNullException.ThrowIfNull(second);
        List<string> rest = [];
        List<string> notCompared = [];
        if (first.Name != second.Name)
        {
            rest.Add($"The volumes' names are {Quoted(first.Name)} and {Quoted(second.Name)}.");
        }

        HashSet<string> closed = [];
        HashSet<string> othersClosed = [];
        IReadOnlyList<MediaFile> ours = All(first, "first", closed, notCompared);
        IReadOnlyList<MediaFile> theirs = All(second, "second", othersClosed, notCompared);
        if (closed.Contains("") != othersClosed.Contains(""))
        {
            rest.Add($"The directory does not read on the {(closed.Contains("") ? "first" : "second")}.");
        }

        // The files of a directory that does not read on one volume say nothing on the other.
        string[] hidden = [.. closed.Union(othersClosed)];
        string[] left = [.. ours.Where(file => !IsOpen(file)).Select(file => file.Path)];
        string[] othersLeft = [.. theirs.Where(file => !IsOpen(file)).Select(file => file.Path)];
        ours = [.. ours.Where(IsOpen)];
        theirs = [.. theirs.Where(IsOpen)];
        Dictionary<string, MediaFile> pairs = Pairs(first, ours, second, theirs);
        HashSet<string> paired = [.. pairs.Values.Select(file => file.Path)];
        MediaFile[] added = [.. theirs.Where(file => !paired.Contains(file.Path))];
        Dictionary<string, MediaFile> renamed = Renamed(first, ours.Where(file => !pairs.ContainsKey(file.Path)), second, added);
        List<FileDifference> files = [];
        List<FilePair> every = [];
        List<SectorDifference> sectors = [];
        HashSet<string> unread = [];
        int same = 0;
        foreach (MediaFile file in ours)
        {
            int before = files.Count;
            if (renamed.TryGetValue(file.Path, out MediaFile? other))
            {
                files.Add(new(FileDifferenceKind.Renamed, file, other, $"It is {other.Path} on the second. {Changes(first, file, second, other, unread)}".TrimEnd()));
            }
            else if (!pairs.TryGetValue(file.Path, out other))
            {
                files.Add(new(FileDifferenceKind.OnlyFirst, file, Second: null, Described(file)));
            }
            else if (Changes(first, file, second, other, unread) is var text && file.IsDirectory && closed.Contains(file.Path) != othersClosed.Contains(other.Path))
            {
                string which = closed.Contains(file.Path) ? "first" : "second";
                files.Add(new(FileDifferenceKind.Changed, file, other, $"What is in it does not read on the {which}. {text}".TrimEnd()));
            }
            else if (text.Length != 0)
            {
                files.Add(new(FileDifferenceKind.Changed, file, other, text));
            }
            else if (!file.IsDirectory && !unread.Contains(file.Path))
            {
                same++;
            }

            every.Add(new(file, other, files.Count == before ? null : files[^1], !unread.Contains(file.Path)));
        }

        notCompared.AddRange(unread.Select(path => $"{path} reads on neither."));
        string[] othersUnread = [.. othersLeft, .. unread.Select(path => pairs.TryGetValue(path, out MediaFile? other) ? other.Path : path)];
        HashSet<string> moved = [.. renamed.Values.Select(file => file.Path)];
        FileDifference[] news =
        [
            .. added.Where(file => !moved.Contains(file.Path))
                .Select(file => new FileDifference(FileDifferenceKind.OnlySecond, First: null, file, Described(file)))
        ];

        files.AddRange(news);
        every.AddRange(news.Select(each => new FilePair(First: null, each.Second, each)));
        HashSet<string> directories = [.. ours.Where(file => file.IsDirectory).Select(file => file.Path)];
        HashSet<string> others = [.. theirs.Where(file => file.IsDirectory).Select(file => file.Path)];
        if (Sectors(first, directories, [.. unread, .. left], second, others, othersUnread, files, rest, sectors) is { } limit)
        {
            notCompared.Add(limit);
        }

        return new(files, rest, same, notCompared) { Every = every, OtherSectors = sectors };

        bool IsOpen(MediaFile file) =>
            !hidden.Any(directory => directory.Length == 0 || file.Path.StartsWith($"{directory}/", StringComparison.OrdinalIgnoreCase));
    }

    private static string Quoted(string name) => name.Length == 0 ? "none" : $"\"{name}\"";

    private static string Described(MediaFile file)
    {
        if (file.IsDirectory) { return "A directory."; }
        string type = file.Type.Length == 0 ? "" : $"{file.Type}, ";
        return file.Length is { } length ? $"{type}{length:N0} bytes." : $"{type}{file.Sectors ?? 0:N0} sectors.";
    }

    // A volume's files and directories, each directory before what is in it, and the directories that do not read.
    private static List<MediaFile> All(IMediaVolume volume, string which, HashSet<string> closed, List<string> notCompared)
    {
        List<MediaFile> files = [];
        Add("");
        return files;

        void Add(string directory)
        {
            IReadOnlyList<MediaFile> listed;
            try
            {
                listed = volume.List(directory);
            }
            catch (Exception exception) when (exception is InvalidDataException or IOException)
            {
                Close(directory, exception.Message);
                return;
            }

            foreach (MediaFile file in listed)
            {
                if (volume.IsOwnDirectory(file.Path)) { continue; }
                files.Add(file);
                if (!file.IsDirectory) { continue; }
                if (file.Problem is null)
                {
                    Add(file.Path);
                }
                else
                {
                    Close(file.Path, file.Problem);
                }
            }
        }

        void Close(string directory, string why)
        {
            closed.Add(directory);
            string what = directory.Length == 0 ? "the directory" : directory;
            notCompared.Add($"What is in {what} is not compared, as it does not read on the {which}. {why}");
        }
    }

    // The files of one name, by the first volume's path: as it is, or else in any case and as the other system writes it.
    private static Dictionary<string, MediaFile> Pairs(IMediaVolume first, IReadOnlyList<MediaFile> ours, IMediaVolume second, IReadOnlyList<MediaFile> theirs)
    {
        Dictionary<string, MediaFile> exact = [];
        foreach (MediaFile file in theirs) { exact.TryAdd(file.Path, file); }
        Dictionary<string, MediaFile> pairs = [];
        foreach (MediaFile file in ours)
        {
            if (exact.Remove(file.Path, out MediaFile? other)) { pairs.TryAdd(file.Path, other); }
        }

        Dictionary<string, MediaFile> near = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (MediaFile file in theirs.Where(file => exact.ContainsKey(file.Path)))
        {
            near.TryAdd(file.Path, file);
            near.TryAdd(first.Listed(file.Path), file);
        }

        foreach (MediaFile file in ours.Where(file => !pairs.ContainsKey(file.Path)))
        {
            if ((near.GetValueOrDefault(file.Path) ?? near.GetValueOrDefault(second.Listed(file.Path))) is { } other && exact.Remove(other.Path))
            {
                pairs.TryAdd(file.Path, other);
            }
        }

        return pairs;
    }

    // The files that only have another name on the second volume, by the first's path.
    private static Dictionary<string, MediaFile> Renamed(IMediaVolume first, IEnumerable<MediaFile> gone, IMediaVolume second, IReadOnlyList<MediaFile> added)
    {
        Dictionary<string, MediaFile> renamed = [];
        List<(string Hash, MediaFile File)> candidates = [.. added.Select(file => (Hash(second, file), file))];
        foreach (MediaFile file in gone)
        {
            string hash = Hash(first, file);
            int index = hash.Length == 0 ? -1 : candidates.FindIndex(each => each.Hash == hash);
            if (index < 0) { continue; }
            renamed.TryAdd(file.Path, candidates[index].File);
            candidates.RemoveAt(index);
        }

        return renamed;

        // Empty for what does not read or has nothing in it, as that says nothing.
        static string Hash(IMediaVolume volume, MediaFile file)
        {
            byte[] contents = file.IsDirectory ? [] : Read(volume, file, out _) ?? [];
            return contents.Length == 0 ? "" : Convert.ToHexString(SHA256.HashData(contents));
        }
    }

    private static byte[]? Read(IMediaVolume volume, MediaFile file, out string? problem)
    {
        try
        {
            problem = null;
            return volume.Read(file.Path);
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or NotSupportedException)
        {
            problem = exception.Message;
            return null;
        }
    }

    // What differs between two files of one name, or nothing.
    private static string Changes(IMediaVolume first, MediaFile file, IMediaVolume second, MediaFile other, HashSet<string> unread)
    {
        if (file.IsDirectory != other.IsDirectory)
        {
            return $"It is a {(file.IsDirectory ? "directory on the first and a file on the second" : "file on the first and a directory on the second")}.";
        }

        List<string> changes = [];
        if (!file.IsDirectory) { Contents(); }
        if (first.FileSystem == second.FileSystem)
        {
            if (file.Type != other.Type || file.TypeCode != other.TypeCode)
            {
                changes.Add($"Its types are {Typed(file)} and {Typed(other)}.");
            }

            if (file.Locked != other.Locked)
            {
                changes.Add($"Only the {(file.Locked ? "first" : "second")} is locked.");
            }

            if (file.Hidden != other.Hidden)
            {
                changes.Add($"Only the {(file.Hidden ? "first" : "second")} is hidden.");
            }
        }

        Numbers("addresses", file.Address, other.Address);
        Numbers("start addresses", file.ExecutionAddress, other.ExecutionAddress);
        if ((file.ResourceLength ?? 0) != (other.ResourceLength ?? 0))
        {
            changes.Add($"Its resource forks have {file.ResourceLength ?? 0:N0} and {other.ResourceLength ?? 0:N0} bytes.");
        }

        return string.Join(' ', changes);

        void Contents()
        {
            byte[]? contents = Read(first, file, out string? problem);
            byte[]? others = Read(second, other, out string? otherProblem);
            if (contents is not null && others is not null)
            {
                if (Bytes(contents, others) is { } bytes) { changes.Add(bytes); }

                // One that reads can have something wrong with it too.
                if (file.Problem == other.Problem) { return; }
                if (file.Problem is { } ours) { changes.Add($"On the first: {ours}"); }
                if (other.Problem is { } theirs) { changes.Add($"On the second: {theirs}"); }
            }
            else if (contents is not null || others is not null)
            {
                changes.Add($"It does not read on the {(contents is null ? "first" : "second")}. {problem ?? otherProblem}");
            }
            else
            {
                unread.Add(file.Path);
            }
        }

        void Numbers(string what, long? ours, long? theirs)
        {
            if (ours is { } from && theirs is { } to && from != to)
            {
                changes.Add(string.Create(CultureInfo.InvariantCulture, $"Its {what} are ${from:X4} and ${to:X4}."));
            }
        }

        // A type's name, with its number where the names are the same.
        string Typed(MediaFile each)
        {
            string name = each.Type.Length == 0 ? "none" : each.Type;
            return file.Type == other.Type && each.TypeCode is { } code ? $"{name} (${code:X2})" : name;
        }
    }

    private static string? Bytes(ReadOnlySpan<byte> contents, ReadOnlySpan<byte> others)
    {
        int alike = contents.CommonPrefixLength(others);
        if (contents.Length == others.Length)
        {
            if (alike == contents.Length) { return null; }
            int count = 0;
            for (int index = alike; index < contents.Length; index++)
            {
                if (contents[index] != others[index]) { count++; }
            }

            return $"{count:N0} of its {contents.Length:N0} bytes {(count == 1 ? "differs" : "differ")}, the first at ${alike:X4}.";
        }

        string lengths = $"It has {contents.Length:N0} and {others.Length:N0} bytes";
        return alike == Math.Min(contents.Length, others.Length)
            ? $"{lengths}, and the shorter one is the start of the longer."
            : $"{lengths}, which differ from ${alike:X4}.";
    }

    // Adds how many sectors differ that are none of the files that do, or gives why they are not compared.
    private static string? Sectors(
        IMediaVolume first,
        HashSet<string> directories,
        IReadOnlyCollection<string> unread,
        IMediaVolume second,
        HashSet<string> othersDirectories,
        IReadOnlyCollection<string> othersUnread,
        IReadOnlyList<FileDifference> files,
        List<string> rest,
        List<SectorDifference> sectors)
    {
        if (first is not ISectorVolume ours || second is not ISectorVolume theirs)
        {
            return "Retrocore has no map of both volumes, so only their files are compared.";
        }

        SectorMap map;
        SectorMap other;
        try
        {
            (map, other) = (ours.Map(), theirs.Map());
        }
        catch (InvalidDataException exception)
        {
            return $"Only the files are compared. {exception.Message}";
        }

        if (first.FileSystem != second.FileSystem || (map.Unit, map.Size, map.PerTrack, map.Sectors.Count) != (other.Unit, other.Size, other.PerTrack, other.Sectors.Count))
        {
            return "The volumes are of two systems or are laid out differently, so only their files are compared.";
        }

        HashSet<string> changed = [.. files.Select(file => file.First?.Path).OfType<string>(), .. unread];
        HashSet<string> othersChanged = [.. files.Select(file => file.Second?.Path).OfType<string>(), .. othersUnread];
        IEnumerable<IGrouping<string, int>> differing = Enumerable.Range(0, map.Sectors.Count)
            .Where(index => !map.Sectors[index].Files.Any(changed.Contains) && !other.Sectors[index].Files.Any(othersChanged.Contains))
            .Where(index => !Sector(ours, index).AsSpan().SequenceEqual(Sector(theirs, index)))
            .GroupBy(index => Whose(Outside(first, directories, map.Sectors[index]), Outside(second, othersDirectories, other.Sectors[index])));

        foreach (IGrouping<string, int> each in differing)
        {
            int count = each.Count();
            sectors.Add(new(each.Key, [.. each]));
            rest.Add($"{count:N0} {map.Unit}{(count == 1 ? "" : "s")} {each.Key} {(count == 1 ? "differs" : "differ")}: {(count == 1 ? "" : "the first is ")}{map.NameOf(each.First())}.");
        }

        return null;

        // A sector's use, with a directory as no file.
        static SectorUse Outside(IMediaVolume volume, HashSet<string> directories, SectorUse use) =>
            use.Files.Any(path => directories.Contains(path) || volume.IsOwnDirectory(path)) ? new(SectorKind.Directory, []) : use;

        static string Whose(SectorUse use, SectorUse other) => (use.Files.Count + other.Files.Count, use.Kind, other.Kind) switch
        {
            ( > 0, _, _) => "of files that read the same",
            (_, SectorKind.System, _) or (_, _, SectorKind.System) => "of the system",
            (_, SectorKind.Directory, _) or (_, _, SectorKind.Directory) => "of the directory",
            (_, SectorKind.Free, SectorKind.Free) => "with no file, free on both,",
            _ => "with no file"
        };

        // What does not read is nothing, on either.
        static byte[] Sector(ISectorVolume volume, int index)
        {
            try
            {
                return volume.ReadSector(index);
            }
            catch (Exception exception) when (exception is InvalidDataException or IOException)
            {
                return [];
            }
        }
    }
}
