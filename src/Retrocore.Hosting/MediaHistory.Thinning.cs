// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// Thinning the history as Time Machine thins its backups, toward a size it aims to stay within, and removing the
// chunks no version names once the grace window has passed.
internal sealed partial class MediaHistory
{
    private string ThinStamp => Path.Join(Root, "thinned");

    /// <summary>
    ///  Checks without taking the store lock whether a thinning pass is due.
    /// </summary>
    /// <param name="interval">The minimum time between completed passes.</param>
    /// <returns>Whether enough time has passed.</returns>
    internal bool ThinDue(TimeSpan interval) => Now - File.GetLastWriteTimeUtc(ThinStamp) >= interval;

    /// <summary>
    ///  Thins the store only when another host has not already done so within the interval.
    /// </summary>
    /// <param name="target">The size the history aims to stay within, in bytes.</param>
    /// <param name="protectedVersions">Versions that accepted recovery work still needs.</param>
    /// <param name="interval">The minimum time between completed passes.</param>
    internal void ThinIfDue(long target, IReadOnlyCollection<(Guid Medium, string Id)> protectedVersions, TimeSpan interval)
    {
        using FileStream held = TakeLock();
        if (ThinDue(interval)) { ThinHeld(held, target, protectedVersions); }
    }

    /// <summary>
    ///  Thins every medium's history: it keeps every version from the last hour, the newest of each hour for the last
    ///  day, of each day for the last month and of each week before that; then, while the history is over its target,
    ///  drops the oldest versions it may. It never drops a pinned version, one that a saved state needs, a medium's newest,
    ///  or the newest that matches an image as it was loaded or saved.
    /// </summary>
    /// <param name="target">The size the history aims to stay within, in bytes.</param>
    /// <param name="protectedVersions">Versions that accepted recovery work still needs.</param>
    /// <returns>How large the history is now, its target, and how far over it what must be kept is.</returns>
    internal HistorySize Thin(
        long target,
        IReadOnlyCollection<(Guid Medium, string Id)>? protectedVersions = null)
    {
        using FileStream held = TakeLock();
        return ThinHeld(held, target, protectedVersions);
    }

    private HistorySize ThinHeld(FileStream held, long target, IReadOnlyCollection<(Guid Medium, string Id)>? protectedVersions)
    {
        DateTime now = Now;
        List<HistoryVersion> all = [];
        List<string> damagedFiles = [];
        foreach (Guid medium in Media(strict: true))
        {
            List<(string Id, string Reason)> damaged = [];
            all.AddRange(Versions(medium, damaged: damaged, strict: true));
            foreach ((string id, _) in damaged) { damagedFiles.Add(Path.Join(MediumFolder(medium), id + Manifest)); }
        }

        HashSet<HistoryVersion> kept = [];
        HashSet<HistoryVersion> protectedOnes = [];
        HashSet<(Guid Medium, string Id)> required = protectedVersions is null ? [] : [.. protectedVersions];
        foreach (IGrouping<Guid, HistoryVersion> medium in all.GroupBy(version => version.Medium))
        {
            // Newest first, so the first of each period is its newest.
            List<HistoryVersion> versions = [.. medium.OrderByDescending(version => version.Id, StringComparer.Ordinal)];
            protectedOnes.Add(versions[0]);
            if (versions.FirstOrDefault(version => version.Image is not null) is { } baseline)
            {
                protectedOnes.Add(baseline);
            }

            HashSet<string> periods = [];
            foreach (HistoryVersion version in versions)
            {
                if (version.Pinned || version.States.Count != 0) { protectedOnes.Add(version); }
                if (required.Contains((version.Medium, version.Id))) { protectedOnes.Add(version); }
                TimeSpan age = now - version.When;
                string? period = age <= TimeSpan.FromHours(1) ? null
                    : age <= TimeSpan.FromDays(1) ? $"h{version.When:yyyyMMddHH}"
                        : age <= TimeSpan.FromDays(30) ? $"d{version.When:yyyyMMdd}"
                            : $"w{version.When.Date.AddDays(-(((int)version.When.DayOfWeek + 6) % 7)):yyyyMMdd}";

                if (period is null || periods.Add(period) || protectedOnes.Contains(version)) { kept.Add(version); }
            }
        }

        // What the kept versions take, each chunk once.
        Dictionary<string, (long Length, int Uses)> chunks = [];
        long size = 0;
        foreach (HistoryVersion version in kept) { Use(version, +1); }

        // Over the target, the oldest that may go go first.
        foreach (HistoryVersion version in kept.Where(version => !protectedOnes.Contains(version)).OrderBy(version => version.When).ToList())
        {
            if (size <= target) { break; }
            kept.Remove(version);
            Use(version, -1);
        }

        foreach (HistoryVersion version in all.Where(version => !kept.Contains(version)))
        {
            File.Delete(Path.Join(MediumFolder(version.Medium), version.Id + Manifest));
        }

        Collect(held, [.. chunks.Keys], damagedFiles);
        if (!File.Exists(ThinStamp)) { File.WriteAllBytes(ThinStamp, []); }
        File.SetLastWriteTimeUtc(ThinStamp, Now);
        return new(size, target, Math.Max(0, size - target), all.Count - kept.Count);

        void Use(HistoryVersion version, int by)
        {
            for (int index = 0; index < version.Chunks.Count; index++)
            {
                string chunk = version.Chunks[index];
                long length = Math.Min(ChunkSize, version.Length - ((long)index * ChunkSize));
                chunks.TryGetValue(chunk, out (long Length, int Uses) entry);
                int uses = entry.Uses + by;
                if (uses <= 0)
                {
                    chunks.Remove(chunk);
                    size -= entry.Length;
                }
                else
                {
                    if (entry.Uses == 0) { size += length; }
                    chunks[chunk] = (entry.Uses == 0 ? length : entry.Length, uses);
                }
            }
        }
    }

    /// <summary>
    ///  Gets how large the history is: the chunks its versions name, each once.
    /// </summary>
    /// <param name="target">The size the history aims to stay within, in bytes.</param>
    /// <returns>Its size, its target and how far over it is.</returns>
    internal HistorySize Size(long target)
    {
        Dictionary<string, long> chunks = [];
        foreach (Guid medium in Media())
        {
            CountChunks(Versions(medium), chunks);
        }

        long size = chunks.Values.Sum();
        return new(size, target, Math.Max(0, size - target), 0);
    }

    /// <summary>
    ///  Measures a history view and its total using the versions the view already listed.
    /// </summary>
    /// <param name="medium">The history the view listed.</param>
    /// <param name="versions">The listed versions.</param>
    /// <param name="target">The store's target size.</param>
    /// <returns>The size of this history and the size of the whole store.</returns>
    internal (long Size, HistorySize Total) ViewSize(Guid medium, List<HistoryVersion> versions, long target)
    {
        Dictionary<string, long> shown = [];
        CountChunks(versions, shown);
        Dictionary<string, long> chunks = [];
        foreach (Guid other in Media())
        {
            if (other == medium)
            {
                foreach ((string hash, long length) in shown) { chunks.TryAdd(hash, length); }
            }
            else
            {
                CountChunks(Versions(other), chunks);
            }
        }

        long total = chunks.Values.Sum();
        return (shown.Values.Sum(), new(total, target, Math.Max(0, total - target), 0));
    }

    /// <summary>
    ///  Gets the size of one medium's history: the chunks its versions name, each once.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <returns>Its size in bytes.</returns>
    internal long SizeOf(Guid medium)
    {
        Dictionary<string, long> chunks = [];
        CountChunks(Versions(medium), chunks);
        return chunks.Values.Sum();
    }

    private static void CountChunks(List<HistoryVersion> versions, Dictionary<string, long> chunks)
    {
        foreach (HistoryVersion version in versions)
        {
            for (int index = 0; index < version.Chunks.Count; index++)
            {
                chunks.TryAdd(version.Chunks[index], Math.Min(ChunkSize, version.Length - ((long)index * ChunkSize)));
            }
        }

    }

    // The histories in the store, by their ids.
    private List<Guid> Media(bool strict = false)
    {
        string folder = Path.Join(Root, MediaFolder);
        if (!Directory.Exists(folder)) { return []; }
        List<Guid> media = [];
        IEnumerable<string> folders = strict
            ? Directory.EnumerateDirectories(folder)
            : SafeEnumerate(() => Directory.EnumerateDirectories(folder));

        foreach (string medium in folders)
        {
            if (Guid.TryParseExact(Path.GetFileName(medium), "N", out Guid id)) { media.Add(id); }
        }

        return media;
    }

    // Removes, under the store lock, each chunk no manifest names that is more than an hour old, and each file left
    // half written that long ago. A manifest that is there but cannot be read now stops the collection, as it may name
    // chunks; one gone since it was listed names none, as does one that is not a JSON object, as one torn by a crash,
    // is larger than any the store writes, or has a name that cannot be read or is given twice. Any other keeps each
    // chunk its chunks name that can be read, however damaged its other values, so what a repair could still read back
    // stays.
    private void Collect(FileStream held, HashSet<string>? named = null, List<string>? damagedFiles = null)
    {
        _ = held;
        CollectionStaged?.Invoke();
        named ??= [];
        if (damagedFiles is not null)
        {
            foreach (string file in damagedFiles) { ReadNamed(file); }
        }
        else
        {
            foreach (Guid medium in Media(strict: true))
            {
                foreach (string file in Directory.EnumerateFiles(MediumFolder(medium), "*" + Manifest))
                {
                    if (!HistoryVersion.IsId(Path.GetFileNameWithoutExtension(file))) { continue; }
                    ReadNamed(file);
                }
            }
        }

        DateTime before = Now - Grace;
        string chunksFolder = Path.Join(Root, ChunksFolder);
        if (!Directory.Exists(chunksFolder)) { return; }
        // The chunks are in two-letter folders.
        List<string> files = [.. Directory.EnumerateFiles(chunksFolder)];
        foreach (string folder in Directory.EnumerateDirectories(chunksFolder))
        {
            files.AddRange(Directory.EnumerateFiles(folder));
        }

        foreach (string file in files)
        {
            string name = Path.GetFileName(file);
            bool chunk = HistoryVersion.IsHash(name);
            bool leftOver = name.EndsWith(".tmp", StringComparison.Ordinal);
            if (!(chunk && !named.Contains(name)) && !leftOver) { continue; }
            if (File.GetLastWriteTimeUtc(file) < before) { File.Delete(file); }
        }

        string media = Path.Join(Root, MediaFolder);
        if (!Directory.Exists(media)) { return; }
        foreach (string medium in Directory.EnumerateDirectories(media))
        {
            foreach (string file in Directory.EnumerateFiles(medium, "*.tmp"))
            {
                if (File.GetLastWriteTimeUtc(file) < before) { File.Delete(file); }
            }
        }

        void ReadNamed(string file)
        {
            ManifestRead?.Invoke(file);
            foreach (string hash in Named(file)) { named.Add(hash); }
        }
    }

    // The chunks a manifest names, read as leniently as they can be: each that is text that can be read, however
    // damaged the manifest's other values. A file that is not a JSON object, or larger than any the store writes, names
    // none. One name in the manifest given twice, or that cannot be read as text, leaves the whole object, and so its
    // chunks, unknown: it names none.
    private static List<string> Named(string file)
    {
        List<string> named = [];
        JsonArray? chunks;
        try
        {
            chunks = ReadShared(file, MostJsonBytes) is { } bytes && JsonNode.Parse(bytes) is JsonObject manifest ? manifest["chunks"] as JsonArray : null;
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException or JsonException or ArgumentException or InvalidOperationException)
        {
            return named;
        }

        foreach (JsonNode? chunk in chunks ?? [])
        {
            try
            {
                if (chunk is JsonValue value && value.TryGetValue(out string? hash)) { named.Add(hash); }
            }
            catch (InvalidOperationException)
            {
                // Not UTF-8, or an escaped lone surrogate: no chunk's name.
            }
        }

        return named;
    }
}