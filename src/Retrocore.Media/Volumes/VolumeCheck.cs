// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  Checks a volume: that its files read, and that each sector has one use, which the volume's own table agrees with.
/// </summary>
/// <remarks>
///  <para>
///   Only a volume with a map (<see cref="ISectorVolume"/>) has its sectors checked. On any other, what is wrong with the
///   volume and its files is all there is.
///  </para>
///  <para>
///   Sectors that no file has are offered as free only when nothing else is wrong, and each file has as many sectors as
///   the directory counts for it, where it does, since a damaged one, or one that is not all followed, could have them.
///  </para>
/// </remarks>
public static class VolumeCheck
{
    /// <summary>
    ///  Checks a volume.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <returns>What is wrong with it, the worst first, or nothing.</returns>
    public static IReadOnlyList<VolumeFault> Check(IMediaVolume volume)
    {
        ArgumentNullException.ThrowIfNull(volume);
        List<VolumeFault> faults = [.. volume.Problems.Select(problem => new VolumeFault(problem))];
        Files(volume, "", faults);
        if (volume is not ISectorVolume sectors) { return faults; }
        SectorMap map;
        try
        {
            map = sectors.Map();
        }
        catch (InvalidDataException exception)
        {
            return [.. faults, new(exception.Message)];
        }

        IRepairableVolume? repairable = volume.Problems.Count == 0 ? volume as IRepairableVolume : null;
        foreach (IGrouping<string, int> shared in Places(map, use => use.Files.Count > 1).GroupBy(index => string.Join('\0', map.Sectors[index].Files)))
        {
            IReadOnlyList<string> files = map.Sectors[shared.First()].Files;
            string last = files[^1];
            string? copied = files.LastOrDefault(file => repairable?.CanSeparate(file) == true);
            faults.Add(new(
                $"{string.Join(", ", files.SkipLast(1))} and {last} {(files.Count == 2 ? "both" : "all")} have {Named(map, [.. shared])}. What one wrote there can have replaced the other's.",
                copied is null ? null : new($"Give {copied} Its Own Copy", VolumeRepairKind.Separate, copied)));
        }

        IReadOnlyList<int> notFiles = Places(map, use => use.Files.Count == 1 && use.Kind is not (SectorKind.Free or SectorKind.Used));
        foreach (IGrouping<(string File, SectorKind Kind), int> taken in notFiles.GroupBy(index => (map.Sectors[index].Files[0], map.Sectors[index].Kind)))
        {
            string whose = taken.Key.Kind switch
            {
                SectorKind.Directory => "the directory's",
                SectorKind.System => "the system's",
                _ => "not the file system's"
            };

            faults.Add(new($"{taken.Key.File} has {Named(map, [.. taken])}, which {(taken.Count() == 1 ? "is" : "are")} {whose}."));
        }

        if (Unmarked(map) is { Count: > 0 } unmarked)
        {
            string[] files = [.. unmarked.SelectMany(index => map.Sectors[index].Files).Distinct()];
            faults.Add(new(
                $"{(files is [string only] ? only : $"{files.Length:N0} files")} {(files.Length == 1 ? "has" : "have")} {Named(map, unmarked)}, which the disk says {(unmarked.Count == 1 ? "is" : "are")} free. A new file could be written there.",
                repairable?.CanMark(free: false) == true ? new("Mark What Files Have as in Use", VolumeRepairKind.MarkUsed) : null));
        }

        // Any other fault can be a file's place that changed, and what the file had before is among these.
        bool whole = faults.Count == 0 && repairable?.KnowsEveryFile(exactly: true) == true;
        if (Lost(map) is { Count: > 0 } lost)
        {
            string what = lost.Count == 1 ? "is in use, but no file has it" : "are in use, but no file has them";
            string named = Named(map, lost);
            string rest = whole ? "" : $" A damaged file, or one that Retrocore does not follow, could have {(lost.Count == 1 ? "it" : "them")}, so there is no repair.";
            faults.Add(new(
                $"{char.ToUpperInvariant(named[0])}{named[1..]} {what}.{rest}",
                whole && repairable?.CanMark(free: true) == true ? new("Mark What No File Has as Free", VolumeRepairKind.MarkFree) : null));
        }

        return faults;
    }

    /// <summary>
    ///  Finds the sectors that files have but the volume says are free.
    /// </summary>
    /// <param name="map">The volume's map.</param>
    /// <returns>Their places in the map.</returns>
    internal static IReadOnlyList<int> Unmarked(SectorMap map) => Places(map, use => use.Kind == SectorKind.Free && use.Files.Count != 0);

    /// <summary>
    ///  Finds the sectors that the volume says are in use but no file has.
    /// </summary>
    /// <param name="map">The volume's map.</param>
    /// <returns>Their places in the map.</returns>
    internal static IReadOnlyList<int> Lost(SectorMap map) => Places(map, use => use.Kind == SectorKind.Used && use.Files.Count == 0);

    private static IReadOnlyList<int> Places(SectorMap map, Func<SectorUse, bool> isWanted) =>
        [.. Enumerable.Range(0, map.Sectors.Count).Where(index => isWanted(map.Sectors[index]))];

    // The first sector by name, and how many more there are.
    private static string Named(SectorMap map, IReadOnlyList<int> places)
    {
        string first = map.NameOf(places[0]);
        return places.Count == 1 ? first : $"{first} and {places.Count - 1:N0} more {map.Unit}{(places.Count == 2 ? "" : "s")}";
    }

    // The faults of a directory's files, and of those in its directories that can be followed.
    private static void Files(IMediaVolume volume, string directory, List<VolumeFault> faults)
    {
        IReadOnlyList<MediaFile> files;
        try
        {
            files = volume.List(directory);
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException)
        {
            faults.Add(new($"{(directory.Length == 0 ? "The directory" : directory)} does not read. {exception.Message}"));
            return;
        }

        foreach (MediaFile file in files)
        {
            if (file.Problem is { } problem) { faults.Add(new($"{file.Path}: {problem}")); }
            else if (file.IsDirectory) { Files(volume, file.Path, faults); }
            else if (volume is FlatVolume { ListsUnread: true })
            {
                try
                {
                    _ = volume.Export(file.Path);
                }
                catch (InvalidDataException exception)
                {
                    faults.Add(new($"{file.Path}: {exception.Message}"));
                }
            }
        }
    }
}
