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
    /// <summary>
    ///  Thins every medium's history: it keeps every version from the last hour, the newest of each hour for the last
    ///  day, of each day for the last month and of each week before that; then, while the history is over its target,
    ///  drops the oldest versions it may. It never drops a pinned version, a medium's newest, or the newest that matches
    ///  an image as it was loaded or saved.
    /// </summary>
    /// <param name="target">The size the history aims to stay within, in bytes.</param>
    /// <returns>How large the history is now, its target, and how far over it what must be kept is.</returns>
    internal HistorySize Thin(long target)
    {
        using FileStream held = TakeLock();
        DateTime now = Now;
        List<HistoryVersion> all = [];
        foreach (Guid medium in Media())
        {
            all.AddRange(Versions(medium));
        }

        HashSet<HistoryVersion> kept = [];
        HashSet<HistoryVersion> protectedOnes = [];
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
                if (version.Pinned) { protectedOnes.Add(version); }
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
            TryDelete(Path.Join(MediumFolder(version.Medium), version.Id + Manifest));
        }

        Collect(held);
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
            foreach (HistoryVersion version in Versions(medium))
            {
                for (int index = 0; index < version.Chunks.Count; index++)
                {
                    chunks.TryAdd(version.Chunks[index], Math.Min(ChunkSize, version.Length - ((long)index * ChunkSize)));
                }
            }
        }

        long size = chunks.Values.Sum();
        return new(size, target, Math.Max(0, size - target), 0);
    }

    /// <summary>
    ///  Gets the size of one medium's history: the chunks its versions name, each once.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <returns>Its size in bytes.</returns>
    internal long SizeOf(Guid medium)
    {
        Dictionary<string, long> chunks = [];
        foreach (HistoryVersion version in Versions(medium))
        {
            for (int index = 0; index < version.Chunks.Count; index++)
            {
                chunks.TryAdd(version.Chunks[index], Math.Min(ChunkSize, version.Length - ((long)index * ChunkSize)));
            }
        }

        return chunks.Values.Sum();
    }

    // The histories in the store, by their ids.
    private List<Guid> Media()
    {
        string folder = Path.Join(Root, MediaFolder);
        if (!Directory.Exists(folder)) { return []; }
        List<Guid> media = [];
        foreach (string medium in SafeEnumerate(() => Directory.EnumerateDirectories(folder)))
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
    private void Collect(FileStream held)
    {
        _ = held;
        HashSet<string> named = [];
        foreach (Guid medium in Media())
        {
            foreach (string file in SafeEnumerate(() => Directory.EnumerateFiles(MediumFolder(medium), "*" + Manifest)))
            {
                if (!HistoryVersion.IsId(Path.GetFileNameWithoutExtension(file))) { continue; }
                try
                {
                    foreach (string hash in Named(file)) { named.Add(hash); }
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    // A manifest that cannot be read now may be read later: nothing is removed this time.
                    return;
                }
            }
        }

        DateTime before = Now - Grace;
        string chunksFolder = Path.Join(Root, ChunksFolder);
        if (!Directory.Exists(chunksFolder)) { return; }
        // The chunks are in two-letter folders; a link where one should be, or anything in a folder where a chunk should
        // be, is not walked into, so nothing outside the store is removed.
        List<string> files = SafeEnumerate(() => Directory.EnumerateFiles(chunksFolder));
        foreach (string folder in SafeEnumerate(() => Directory.EnumerateDirectories(chunksFolder)))
        {
            if (new DirectoryInfo(folder).LinkTarget is null)
            {
                files.AddRange(SafeEnumerate(() => Directory.EnumerateFiles(folder)));
            }
        }

        foreach (string file in files)
        {
            string name = Path.GetFileName(file);
            bool chunk = HistoryVersion.IsHash(name);
            bool leftOver = name.EndsWith(".tmp", StringComparison.Ordinal);
            if (!(chunk && !named.Contains(name)) && !leftOver) { continue; }
            try
            {
                if (File.GetLastWriteTimeUtc(file) < before) { File.Delete(file); }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // The next thinning removes it.
            }
        }

        foreach (string medium in SafeEnumerate(() => Directory.EnumerateDirectories(Path.Join(Root, MediaFolder))))
        {
            foreach (string file in SafeEnumerate(() => Directory.EnumerateFiles(medium, "*.tmp")))
            {
                try
                {
                    if (File.GetLastWriteTimeUtc(file) < before) { File.Delete(file); }
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    // The next thinning removes it.
                }
            }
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
