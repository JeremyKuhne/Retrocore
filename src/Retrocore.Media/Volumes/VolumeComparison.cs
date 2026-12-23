// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;

namespace Retrocore.Media.Volumes;

/// <summary>
///  What differs between two volumes: their files, by name, and the sectors that hold no file's contents.
/// </summary>
/// <param name="Files">The files that differ, in the first volume's order, and then those only the second has.</param>
/// <param name="Rest">What else differs, for a person to read.</param>
/// <param name="Same">How many files are the same on both.</param>
/// <param name="Limit">Why sectors were not compared, or null when they were.</param>
/// <remarks>
///  <para>
///   Files are compared as they read, so where their sectors are does not matter, and two file systems can be compared.
///   Types, locks and what is hidden are compared only between volumes of one file system, as each has its own. The dates
///   of files are not compared, nor is a directory that is a file itself, as LDOS's and the Alto's are.
///  </para>
/// </remarks>
public sealed record VolumeComparison(IReadOnlyList<FileDifference> Files, IReadOnlyList<string> Rest, int Same, string? Limit)
{
    /// <summary>
    ///  Gets whether nothing differs in what was compared.
    /// </summary>
    public bool IsSame => Files.Count == 0 && Rest.Count == 0;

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
        if (first.Name != second.Name)
        {
            rest.Add($"The volumes' names are {Quoted(first.Name)} and {Quoted(second.Name)}.");
        }

        IReadOnlyList<MediaFile> ours = All(first, "first", rest);
        IReadOnlyList<MediaFile> theirs = All(second, "second", rest);
        Dictionary<string, MediaFile> pairs = Pairs(first, ours, second, theirs);
        HashSet<string> paired = [.. pairs.Values.Select(file => file.Path)];
        MediaFile[] added = [.. theirs.Where(file => !paired.Contains(file.Path))];
        Dictionary<string, MediaFile> renamed = Renamed(first, ours.Where(file => !pairs.ContainsKey(file.Path)), second, added);
        List<FileDifference> files = [];
        int same = 0;
        foreach (MediaFile file in ours)
        {
            if (renamed.TryGetValue(file.Path, out MediaFile? other))
            {
                files.Add(new(FileDifferenceKind.Renamed, file, other, $"It is {other.Path} on the second. {Changes(first, file, second, other)}".TrimEnd()));
            }
            else if (!pairs.TryGetValue(file.Path, out other))
            {
                files.Add(new(FileDifferenceKind.OnlyFirst, file, Second: null, Described(file)));
            }
            else if (Changes(first, file, second, other) is { Length: > 0 } text)
            {
                files.Add(new(FileDifferenceKind.Changed, file, other, text));
            }
            else if (!file.IsDirectory)
            {
                same++;
            }
        }

        HashSet<string> moved = [.. renamed.Values.Select(file => file.Path)];
        files.AddRange(added.Where(file => !moved.Contains(file.Path)).Select(file => new FileDifference(FileDifferenceKind.OnlySecond, First: null, file, Described(file))));
        string? limit = Sectors(first, second, files, rest);
        return new(files, rest, same, limit);
    }

    private static string Quoted(string name) => name.Length == 0 ? "none" : $"\"{name}\"";

    private static string Described(MediaFile file)
    {
        if (file.IsDirectory) { return "A directory."; }
        string type = file.Type.Length == 0 ? "" : $"{file.Type}, ";
        return file.Length is { } length ? $"{type}{length:N0} bytes." : $"{type}{file.Sectors ?? 0:N0} sectors.";
    }

    // A volume's files and directories, each directory before what is in it.
    private static List<MediaFile> All(IMediaVolume volume, string which, List<string> rest)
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
                rest.Add($"{(directory.Length == 0 ? "The directory" : directory)} does not read on the {which}. {exception.Message}");
                return;
            }

            foreach (MediaFile file in listed)
            {
                if (volume.IsOwnDirectory(file.Path)) { continue; }
                files.Add(file);
                if (file.IsDirectory && file.Problem is null) { Add(file.Path); }
            }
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
    private static string Changes(IMediaVolume first, MediaFile file, IMediaVolume second, MediaFile other)
    {
        if (file.IsDirectory || other.IsDirectory)
        {
            return file.IsDirectory == other.IsDirectory
                ? ""
                : $"It is a {(file.IsDirectory ? "directory on the first and a file on the second" : "file on the first and a directory on the second")}.";
        }

        List<string> changes = [];
        byte[]? contents = Read(first, file, out string? problem);
        byte[]? others = Read(second, other, out string? otherProblem);
        if (contents is not null && others is not null)
        {
            if (Bytes(contents, others) is { } bytes) { changes.Add(bytes); }
        }
        else if (contents is not null || others is not null)
        {
            changes.Add($"It does not read on the {(contents is null ? "first" : "second")}. {problem ?? otherProblem}");
        }
        else
        {
            changes.Add($"It reads on neither. {problem}");
        }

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
    private static string? Sectors(IMediaVolume first, IMediaVolume second, IReadOnlyList<FileDifference> files, List<string> rest)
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
            return "The volumes are laid out differently, so only their files are compared.";
        }

        HashSet<string> changed = [.. files.Select(file => file.First?.Path).OfType<string>()];
        HashSet<string> othersChanged = [.. files.Select(file => file.Second?.Path).OfType<string>()];
        IEnumerable<IGrouping<string, int>> differing = Enumerable.Range(0, map.Sectors.Count)
            .Where(index => !map.Sectors[index].Files.Any(changed.Contains) && !other.Sectors[index].Files.Any(othersChanged.Contains))
            .Where(index => !Sector(ours, index).AsSpan().SequenceEqual(Sector(theirs, index)))
            .GroupBy(index => Whose(Outside(first, map.Sectors[index]), Outside(second, other.Sectors[index])));

        foreach (IGrouping<string, int> each in differing)
        {
            int count = each.Count();
            rest.Add($"{count:N0} {map.Unit}{(count == 1 ? "" : "s")} {each.Key} {(count == 1 ? "differs" : "differ")}: {(count == 1 ? "" : "the first is ")}{map.NameOf(each.First())}.");
        }

        return null;

        // A sector's use, with the volume's own directory as no file.
        static SectorUse Outside(IMediaVolume volume, SectorUse use) => use.Files.Any(volume.IsOwnDirectory) ? new(SectorKind.Directory, []) : use;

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
