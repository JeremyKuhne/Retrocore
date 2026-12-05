// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

/// <summary>
///  The history of every disk and tape on this PC, as Time Machine keeps a file's: versions of each medium, any of
///  which can come back, in local data under <c>History\</c>.
/// </summary>
/// <remarks>
///  <para>
///   Each version's snapshot, the lossless image a checkpoint takes (<see cref="MediumSnapshot"/>), is kept in 4 KB
///   chunks named by their SHA-256 in <c>Chunks\</c>, so versions, and media, share what they have in common; a
///   version is a small manifest of its chunks in <c>Media\&lt;history&gt;\</c>, beside the medium's
///   <c>medium.json</c>: the image it follows and whether its own history is on.
///  </para>
///  <para>
///   Several processes use it at once (the debug host, the language server and Retrocore Desktop), so a version writes
///   its chunks, then publishes its manifest in one step under a short store lock, <c>store.lock</c>. Thinning and
///   clearing take the same lock and delete only chunks no manifest names that are more than an hour old, so a version
///   still being written keeps its chunks. As one host's clock or a slow write can put a chunk, or its temporary file,
///   past that hour as another thins, the writes outside the lock are only a head start: a version that finds one of
///   its chunks gone as it publishes writes it again under the lock, where nothing can take it. So another host's
///   thinning or clearing never takes a chunk a version names, and fails a version being added only by holding the
///   lock longer than it waits for it. A version whose chunks are gone is told as such, not a failure of the history.
///  </para>
/// </remarks>
internal sealed partial class MediaHistory
{
    /// <summary>
    ///  The size of a chunk: 4 KB of a snapshot.
    /// </summary>
    internal const int ChunkSize = 4096;

    /// <summary>
    ///  How long a chunk no manifest names is kept, for a version still being written.
    /// </summary>
    internal static readonly TimeSpan Grace = TimeSpan.FromHours(1);

    private const string ChunksFolder = "Chunks";
    private const string MediaFolder = "Media";
    private const string LockFile = "store.lock";
    private const string MediumFile = "medium.json";
    private const string Manifest = ".json";

    // The most a manifest or medium.json read back may hold. The largest manifest the store writes, of a snapshot of
    // 2 GiB less a byte, names 524,288 chunks in under 40 MB; a file larger than this is damaged, and is not read
    // whole.
    private const int MostJsonBytes = 64 * 1024 * 1024;

    // How long a writer waits for the store lock, and how often it looks meanwhile.
    private const int LockWaitMilliseconds = 10_000;
    private const int LockLookMilliseconds = 15;

    private readonly Func<DateTime> _clock;

    /// <summary>
    ///  Gets or sets whether media keep a history, as <c>media.history.enabled</c> says; a disk's own choice wins.
    /// </summary>
    internal static bool Enabled { get; set; } = true;

    /// <summary>
    ///  Gets or sets the megabytes the history aims to stay within, as <c>media.history.size</c> says.
    /// </summary>
    internal static int TargetMegabytes { get; set; } = 1024;

    /// <summary>
    ///  Gets the bytes the history aims to stay within.
    /// </summary>
    internal static long TargetBytes => (long)Math.Max(1, TargetMegabytes) * 1024 * 1024;

    /// <summary>
    ///  Takes the history's settings from a request or launch: <c>{ enabled, size }</c>, either left out to keep it.
    /// </summary>
    /// <param name="settings">The settings, or null.</param>
    internal static void Configure(JsonObject? settings)
    {
        if (settings?.Bool("enabled") is { } enabled) { Enabled = enabled; }
        if (settings?.Int("size") is { } size and > 0) { TargetMegabytes = size; }
    }

    /// <summary>
    ///  Opens the history in a folder.
    /// </summary>
    /// <param name="root">The folder, or null for <see cref="DefaultRoot"/>.</param>
    /// <param name="clock">The time now, in UTC, for the tests; or null for the system's.</param>
    internal MediaHistory(string? root = null, Func<DateTime>? clock = null)
    {
        Root = root ?? DefaultRoot;
        _clock = clock ?? (() => DateTime.UtcNow);
    }

    /// <summary>
    ///  Gets or initializes what is called with a chunk's temporary file once it is written, before it is moved to its
    ///  name; for the tests, to put another host's work between the two.
    /// </summary>
    internal Action<string>? ChunkStaged { get; init; }

    /// <summary>
    ///  Gets the history's folder in local data.
    /// </summary>
    internal static string DefaultRoot => Path.Join(LocalData.Root, "History");

    /// <summary>
    ///  Gets the history's folder.
    /// </summary>
    internal string Root { get; }

    /// <summary>
    ///  Gets the time now, in UTC.
    /// </summary>
    internal DateTime Now => _clock();

    /// <summary>
    ///  Finds the history of the image at a path: the medium whose <c>medium.json</c> names it, last used.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>The history's id, or null when there is none.</returns>
    internal Guid? Find(string path)
    {
        string folder = Path.Join(Root, MediaFolder);
        if (!Directory.Exists(folder)) { return null; }

        Guid? found = null;
        DateTime newest = DateTime.MinValue;
        foreach (string medium in SafeEnumerate(() => Directory.EnumerateDirectories(folder)))
        {
            if (!Guid.TryParseExact(Path.GetFileName(medium), "N", out Guid id)) { continue; }
            if (TryReadJson(Path.Join(medium, MediumFile)) is not { } described || Text(described, "path") is not { } named)
            {
                continue;
            }

            if (!SamePath(named, path)) { continue; }
            DateTime used = File.GetLastWriteTimeUtc(Path.Join(medium, MediumFile));
            if (used > newest)
            {
                newest = used;
                found = id;
            }
        }

        return found;
    }

    /// <summary>
    ///  Gets the disk's own choice of whether its history is on: true or false, or null to follow the setting.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <returns>The choice.</returns>
    internal bool? OwnChoice(Guid medium) =>
        TryReadJson(MediumPath(medium))?["history"] is JsonValue value && value.TryGetValue(out bool own) ? own : null;

    /// <summary>
    ///  Records what image a history follows, and the disk's own choice of whether it is on.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="path">The image's full path, or null for a disk no image gave.</param>
    /// <param name="own">The choice to keep, or null to keep the one there; see <paramref name="follow"/>.</param>
    /// <param name="follow">Whether to drop the disk's own choice, so it follows the setting.</param>
    internal void Describe(Guid medium, string? path, bool? own = null, bool follow = false)
    {
        using FileStream held = TakeLock();
        string file = MediumPath(medium);
        JsonObject described = ReadJson(file) ?? [];
        if (path is not null) { described["path"] = path; }
        if (own is not null) { described["history"] = own; }
        if (follow) { described.Remove("history"); }
        Directory.CreateDirectory(MediumFolder(medium));
        WriteAtomically(file, Utf8(described));
    }

    /// <summary>
    ///  Adds a version of a medium: its chunks first, then its manifest, published under the store lock.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="type">What kind of medium it is, such as <c>WozDisk</c>.</param>
    /// <param name="snapshot">The medium's snapshot.</param>
    /// <param name="why">What took it, such as <c>checkpoint</c>.</param>
    /// <param name="facts">The machine, drive, disk's label and image it matches.</param>
    /// <returns>
    ///  The version; or null when the medium's newest version is the same snapshot already, as it then needs no other.
    /// </returns>
    /// <exception cref="IOException">The store could not be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal HistoryVersion? Add(Guid medium, string type, MediumSnapshot snapshot, string why, HistoryVersion? facts = null)
    {
        ReadOnlySpan<byte> image = snapshot.Image.Span;
        List<string> chunks = [with((image.Length + ChunkSize - 1) / ChunkSize)];
        for (int offset = 0; offset < image.Length; offset += ChunkSize)
        {
            chunks.Add(Convert.ToHexStringLower(SHA256.HashData(image.Slice(offset, Math.Min(ChunkSize, image.Length - offset)))));
        }

        HistoryVersion? newest = Versions(medium).FirstOrDefault();
        bool same = newest is not null
            && newest.Type == type
            && newest.Kind == snapshot.Kind
            && newest.WriteProtected == snapshot.WriteProtected
            && newest.Chunks.SequenceEqual(chunks);

        // The same snapshot again needs no version, unless it now matches an image the newest did not.
        if (same && (facts?.Image is null || facts.Image == newest?.Image)) { return null; }

        // The chunks, outside the lock: one already there is touched, so thinning's grace keeps it for this version, and
        // what is taken meanwhile is written again under the lock.
        WriteChunks(chunks, image);

        DateTime now = Now;
        JsonObject? differences = null;
        if (newest is not null && !same)
        {
            try
            {
                byte[] older = Assemble(newest, chunks, image);
                differences = HistoryDifferences.Summary(HistoryDifferences.Compare(snapshot.Kind, older, image));
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                // The version before is missing chunks, so what changed since it cannot be said.
            }
        }

        // A version taken in the same millisecond as the newest (as a fresh build after the last run's disk kept again
        // as rebuilt), or after the clock went back, still sorts after it. A newest in the last millisecond before
        // Latest, which only a hostile file or a clock wildly ahead leaves, cannot be followed: the version is taken at
        // its own time and sorts before it, so that one stays the newest the next version is compared with.
        string id = HistoryVersion.NewId(now);
        if (newest is not null && string.CompareOrdinal(id, newest.Id) <= 0 && HistoryVersion.CanFollow(newest))
        {
            now = newest.When.AddMilliseconds(1);
            id = HistoryVersion.NewId(now);
        }

        HistoryVersion version = new(id, medium, now, why, type, snapshot.Kind, snapshot.WriteProtected, image.Length, chunks)
        {
            Machine = facts?.Machine,
            Drive = facts?.Drive,
            Disk = facts?.Disk,
            Image = facts?.Image,
            Differences = differences,
        };

        using FileStream held = TakeLock();

        // A chunk thinning took meanwhile, as one more than an hour old that no manifest named, is written again.
        for (int index = 0; index < chunks.Count; index++)
        {
            if (!File.Exists(ChunkPath(chunks[index])))
            {
                int offset = index * ChunkSize;
                WriteChunk(chunks[index], image.Slice(offset, Math.Min(ChunkSize, image.Length - offset)));
            }
        }

        string folder = MediumFolder(medium);
        Directory.CreateDirectory(folder);
        WriteAtomically(Path.Join(folder, version.Id + Manifest), Utf8(version.ToManifest()));
        // The image a history follows is the one it last matched, and its medium.json's time when it last did.
        JsonObject? described = ReadJson(MediumPath(medium));
        if (described is null || facts?.Image is not null)
        {
            described ??= [];
            if (facts?.Image is { } matched) { described["path"] = matched.Path; }
            WriteAtomically(MediumPath(medium), Utf8(described));
        }

        return version;
    }

    /// <summary>
    ///  Takes one of a medium's versions again, as a new version for another reason, such as the last run's disk as a
    ///  launch rebuilds it: a manifest naming the same chunks, so nothing is written but the manifest.
    /// </summary>
    /// <param name="version">The version to take again.</param>
    /// <param name="why">What takes it now, such as <c>rebuilt</c>.</param>
    /// <returns>The new version; or null when a chunk of it is gone, as it then cannot be read back.</returns>
    /// <exception cref="IOException">The store could not be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal HistoryVersion? AddAgain(HistoryVersion version, string why)
    {
        // After the version it takes again, the newest a keeper found, even if the clock went back since; unless it is
        // in the last millisecond before Latest, when it is taken at its own time.
        DateTime now = Now;
        string id = HistoryVersion.NewId(now);
        if (string.CompareOrdinal(id, version.Id) <= 0 && HistoryVersion.CanFollow(version))
        {
            now = version.When.AddMilliseconds(1);
            id = HistoryVersion.NewId(now);
        }

        HistoryVersion again = version with
        {
            Id = id,
            When = now,
            Why = why,
            Pinned = false,
            Label = null,
            Image = null,
            Differences = null,
        };

        // Under the lock, so thinning cannot take a chunk no other manifest names between the look and the write.
        using FileStream held = TakeLock();
        if (version.Chunks.Any(chunk => !HasChunk(chunk))) { return null; }
        string folder = MediumFolder(version.Medium);
        Directory.CreateDirectory(folder);
        WriteAtomically(Path.Join(folder, again.Id + Manifest), Utf8(again.ToManifest()));
        return again;
    }

    /// <summary>
    ///  Lists a medium's versions, newest first. A manifest that cannot be read is left out, and listed in
    ///  <paramref name="unreadable"/> when given.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="unreadable">Where to list the manifests that could not be read, or null.</param>
    /// <returns>The versions.</returns>
    internal List<HistoryVersion> Versions(Guid medium, List<string>? unreadable = null)
    {
        string folder = MediumFolder(medium);
        List<HistoryVersion> versions = [];
        if (!Directory.Exists(folder)) { return versions; }
        foreach (string file in SafeEnumerate(() => Directory.EnumerateFiles(folder, "*" + Manifest)))
        {
            string name = Path.GetFileNameWithoutExtension(file);
            if (!HistoryVersion.IsId(name)) { continue; }
            try
            {
                HistoryVersion version = HistoryVersion.FromManifest(ReadJson(file) ?? throw new InvalidDataException("It is not a manifest."));
                if (version.Id != name || version.Medium != medium)
                {
                    throw new InvalidDataException("It names another version.");
                }

                versions.Add(version);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException or JsonException)
            {
                // One deleted since it was listed, as another host's thinning or clearing does, or being deleted as it is
                // read, which Windows can refuse rather than not find, is gone, not unreadable.
                if (!File.Exists(file)) { continue; }
                unreadable?.Add($"{name}: {exception.Message}");
            }
        }

        versions.Sort((first, second) => string.CompareOrdinal(second.Id, first.Id));
        return versions;
    }

    /// <summary>
    ///  Gets one of a medium's versions.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="id">The version's id.</param>
    /// <returns>The version.</returns>
    /// <exception cref="ArgumentException">The id is not a version's.</exception>
    /// <exception cref="InvalidOperationException">The medium's history has no such version.</exception>
    /// <exception cref="InvalidDataException">Its manifest cannot be read.</exception>
    internal HistoryVersion Version(Guid medium, string? id)
    {
        if (!HistoryVersion.IsId(id)) { throw new ArgumentException($"{id} is not a version."); }
        string file = Path.Join(MediumFolder(medium), id + Manifest);
        if (!File.Exists(file))
        {
            throw new InvalidOperationException($"The history has no version {id}; it was deleted or thinned.");
        }

        try
        {
            HistoryVersion version = HistoryVersion.FromManifest(ReadJson(file) ?? throw new InvalidDataException($"Version {id}'s manifest cannot be read."));
            return version.Id == id && version.Medium == medium ? version : throw new InvalidDataException($"Version {id}'s manifest names another version.");
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
        {
            throw new InvalidOperationException($"The history has no version {id}; it was deleted or thinned.", exception);
        }
    }

    /// <summary>
    ///  Counts the chunks of a version that are gone from the store.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <returns>How many are gone.</returns>
    internal int Missing(HistoryVersion version) => version.Chunks.Distinct().Count(chunk => !HasChunk(chunk));

    /// <summary>
    ///  Gets whether the store has a chunk.
    /// </summary>
    /// <param name="chunk">The chunk's SHA-256.</param>
    /// <returns>True when it does; false for a name that is no SHA-256, which names no file.</returns>
    internal bool HasChunk(string chunk) => HistoryVersion.IsHash(chunk) && File.Exists(ChunkPath(chunk));

    /// <summary>
    ///  Reads a version's snapshot back from its chunks.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <returns>Its snapshot.</returns>
    /// <exception cref="InvalidDataException">Chunks of it are gone or damaged, which the message says.</exception>
    internal MediumSnapshot Read(HistoryVersion version)
    {
        byte[] image = Assemble(version, known: null, []);
        return new MediumSnapshot(version.Kind, 0, version.WriteProtected, image);
    }

    /// <summary>
    ///  Pins or labels a version.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="id">The version's id.</param>
    /// <param name="pinned">Whether to pin it, or null to leave it.</param>
    /// <param name="label">Its label, empty to remove it, or null to leave it.</param>
    /// <returns>The version as it now is.</returns>
    internal HistoryVersion Pin(Guid medium, string? id, bool? pinned, string? label)
    {
        using FileStream held = TakeLock();
        HistoryVersion version = Version(medium, id);
        version = version with
        {
            Pinned = pinned ?? version.Pinned,
            Label = label is null ? version.Label : label.Length == 0 ? null : label,
        };

        WriteAtomically(Path.Join(MediumFolder(medium), version.Id + Manifest), Utf8(version.ToManifest()));
        return version;
    }

    /// <summary>
    ///  Deletes a version; its chunks go once no other version names them and the grace window has passed.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="id">The version's id.</param>
    internal void Delete(Guid medium, string? id)
    {
        using FileStream held = TakeLock();
        _ = Version(medium, id);
        File.Delete(Path.Join(MediumFolder(medium), id + Manifest));
    }

    /// <summary>
    ///  Clears one medium's history, or every one, keeping each disk's own choice of whether its history is on.
    /// </summary>
    /// <param name="medium">The history's id, or null for all of them.</param>
    /// <returns>How many versions went.</returns>
    internal int Clear(Guid? medium)
    {
        int cleared = 0;
        using (FileStream held = TakeLock())
        {
            string media = Path.Join(Root, MediaFolder);
            IEnumerable<string> folders = medium is { } one
                ? [MediumFolder(one)]
                : Directory.Exists(media) ? SafeEnumerate(() => Directory.EnumerateDirectories(media)) : [];

            foreach (string folder in folders.Where(Directory.Exists))
            {
                foreach (string file in SafeEnumerate(() => Directory.EnumerateFiles(folder, "*" + Manifest)))
                {
                    if (!HistoryVersion.IsId(Path.GetFileNameWithoutExtension(file))) { continue; }
                    if (TryDelete(file)) { cleared++; }
                }
            }

            Collect(held);
        }

        return cleared;
    }

    // Writes each chunk not in the store yet, and touches each that is, so thinning's grace window keeps it; a head start
    // for the pass under the lock, which writes again what another host's clock or a slow write let thinning take.
    private void WriteChunks(List<string> chunks, ReadOnlySpan<byte> image)
    {
        HashSet<string> done = [];
        for (int index = 0; index < chunks.Count; index++)
        {
            string chunk = chunks[index];
            if (!done.Add(chunk)) { continue; }
            string path = ChunkPath(chunk);
            if (File.Exists(path))
            {
                try
                {
                    File.SetLastWriteTimeUtc(path, Now);
                    continue;
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    // Thinning took it meanwhile; it is written again below.
                }
            }

            int offset = index * ChunkSize;
            ReadOnlySpan<byte> bytes = image.Slice(offset, Math.Min(ChunkSize, image.Length - offset));
            try
            {
                WriteChunk(chunk, bytes);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // Outside the lock another host's thinning may take the chunk, or its temporary file, as one more than
                // an hour old that no manifest names, as it is written. The pass under the lock writes what is missing
                // again, where nothing can take it, and there a failure of the store is told.
            }
        }
    }

    // Writes one chunk to a file of its own and moves it to its name, so a chunk is never seen half written.
    private void WriteChunk(string chunk, ReadOnlySpan<byte> bytes)
    {
        string path = ChunkPath(chunk);
        Directory.CreateDirectory(Path.Join(Root, ChunksFolder, chunk[..2]));
        string temporary = $"{path}.{Guid.NewGuid():N}.tmp";
        try
        {
            using (FileStream stream = new(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
            {
                stream.Write(bytes);
                stream.Flush(flushToDisk: true);
            }

            ChunkStaged?.Invoke(temporary);

            // A folder where the chunk should be, as damage left, is no chunk: the chunk takes its place. A link to a
            // folder is removed as a link, leaving what it links to; one another host removed first is gone already.
            if (Directory.Exists(path))
            {
                try
                {
                    Directory.Delete(path, recursive: new DirectoryInfo(path).LinkTarget is null);
                }
                catch (DirectoryNotFoundException)
                {
                    // Gone already.
                }
            }

            File.Move(temporary, path, overwrite: false);
        }
        catch (IOException) when (File.Exists(path))
        {
            // Another process wrote the same chunk first; it has the same bytes.
        }
        finally
        {
            // Left by a move that did not happen, or gone with it.
            if (File.Exists(temporary)) { TryDelete(temporary); }
        }
    }

    // A version's snapshot from its chunks: those it shares, at the same place, with an image in memory are taken from
    // there, and the rest read from the store.
    private byte[] Assemble(HistoryVersion version, List<string>? known, ReadOnlySpan<byte> image)
    {
        if (version.Length > int.MaxValue) { throw new InvalidDataException("The version is too large to read."); }
        byte[] bytes = new byte[version.Length];
        int missing = 0;
        for (int index = 0; index < version.Chunks.Count; index++)
        {
            int offset = index * ChunkSize;
            int length = (int)Math.Min(ChunkSize, version.Length - offset);
            if (length <= 0) { throw new InvalidDataException("The version names more chunks than its length holds."); }
            string chunk = version.Chunks[index];
            if (known is not null && index < known.Count && known[index] == chunk && offset + length <= image.Length)
            {
                image.Slice(offset, length).CopyTo(bytes.AsSpan(offset));
                continue;
            }

            // A name that is no SHA-256 names no file in the store, and a chunk of another length, or a folder where it
            // should be, is not the chunk; none is read past the length it should have.
            Span<byte> into = bytes.AsSpan(offset, length);
            if (!HistoryVersion.IsHash(chunk) || !ReadChunk(ChunkPath(chunk), into) || Convert.ToHexStringLower(SHA256.HashData(into)) != chunk)
            {
                missing++;
                continue;
            }
        }

        if ((long)version.Chunks.Count * ChunkSize < version.Length)
        {
            throw new InvalidDataException("The version names fewer chunks than its length holds.");
        }

        if (missing != 0)
        {
            throw new InvalidDataException(
                $"{missing} of the {version.Chunks.Count} parts of this version are gone from the history, so it cannot be read back.");
        }

        return bytes;
    }

    // Reads a chunk into the bytes it should fill: false when it is gone, a folder or of another length.
    private static bool ReadChunk(string path, Span<byte> into)
    {
        try
        {
            using FileStream stream = new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            if (stream.Length != into.Length) { return false; }
            stream.ReadExactly(into);
            return true;
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException or EndOfStreamException)
        {
            return false;
        }
        catch (UnauthorizedAccessException) when (Directory.Exists(path))
        {
            return false;
        }
    }

    // Takes the store lock, waiting while another process has it.
    private FileStream TakeLock()
    {
        Directory.CreateDirectory(Root);
        string path = Path.Join(Root, LockFile);
        long deadline = Environment.TickCount64 + LockWaitMilliseconds;
        while (true)
        {
            try
            {
                return new FileStream(path, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None);
            }
            catch (IOException) when (Environment.TickCount64 < deadline)
            {
                Thread.Sleep(LockLookMilliseconds);
            }
        }
    }

    private string MediumFolder(Guid medium) => Path.Join(Root, MediaFolder, $"{medium:N}");

    private string MediumPath(Guid medium) => Path.Join(MediumFolder(medium), MediumFile);

    // A chunk's file. Only a SHA-256 names one, so a name read from a manifest never leads out of the Chunks folder.
    private string ChunkPath(string chunk) => HistoryVersion.IsHash(chunk)
        ? Path.Join(Root, ChunksFolder, chunk[..2], chunk)
        : throw new InvalidDataException($"{chunk} is not a chunk's name.");

    // Whether two paths name one image: without case where the file system ignores it.
    private static bool SamePath(string first, string second) => string.Equals(
        first,
        second,
        OperatingSystem.IsWindows() || OperatingSystem.IsMacOS() ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal);

    // A JSON object from a file of the store, or null for none or one that is damaged: not JSON, not an object, larger
    // than any the store writes, or holding what cannot be read back as text, such as bytes that are not UTF-8, an
    // escaped lone surrogate or a name given twice. What it returns reads throughout without throwing for how the file
    // was written; only its values' JSON types are left to the reader to check. It is read sharing every access, so a
    // writer in another process can replace or delete it meanwhile, as a manifest is replaced by a pin; a file that
    // cannot be read now throws IOException or UnauthorizedAccessException.
    private static JsonObject? ReadJson(string path)
    {
        try
        {
            return ReadShared(path, MostJsonBytes) is { } bytes && JsonNode.Parse(bytes) is JsonObject json && Readable(json) ? json : null;
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException or JsonException)
        {
            return null;
        }
    }

    // Reads a file sharing every access, so a writer's replace or delete of it is never refused by this read; null when
    // it is larger than most, which is not read.
    private static byte[]? ReadShared(string path, int most)
    {
        using FileStream stream = new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
        if (stream.Length > most) { return null; }
        byte[] bytes = new byte[stream.Length];
        stream.ReadExactly(bytes);
        return bytes;
    }

    // Whether every name and string in a parsed document can be read: System.Text.Json decodes them only when they are
    // first read, and throws then for bytes that are not UTF-8 or an escaped lone surrogate, and for a name given twice
    // in an object. Its reader allows 64 levels, so the walk goes no deeper.
    private static bool Readable(JsonNode? node)
    {
        try
        {
            switch (node)
            {
                case JsonObject json:
                    foreach (KeyValuePair<string, JsonNode?> property in json)
                    {
                        if (!Readable(property.Value)) { return false; }
                    }

                    return true;
                case JsonArray array:
                    foreach (JsonNode? item in array)
                    {
                        if (!Readable(item)) { return false; }
                    }

                    return true;
                case JsonValue value when value.GetValueKind() == JsonValueKind.String:
                    _ = value.GetValue<string>();
                    return true;
                default:
                    return true;
            }
        }
        catch (Exception exception) when (exception is InvalidOperationException or ArgumentException)
        {
            return false;
        }
    }

    // A text value of a JSON object, or null when it is missing or not text.
    private static string? Text(JsonObject json, string name) =>
        json[name] is JsonValue value && value.TryGetValue(out string? text) ? text : null;

    // A file a host reads only to show, such as medium.json, or null when it cannot be read now.
    private static JsonObject? TryReadJson(string path)
    {
        try
        {
            return ReadJson(path);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    // A JSON file as people read it, indented.
    private static byte[] Utf8(JsonObject json)
    {
        using MemoryStream stream = new();
        using (Utf8JsonWriter writer = new(stream, new JsonWriterOptions { Indented = true }))
        {
            json.WriteTo(writer);
        }

        return stream.ToArray();
    }

    // Writes a file in one step: a temporary file, flushed, then moved over it.
    private static void WriteAtomically(string path, ReadOnlySpan<byte> bytes)
    {
        string temporary = $"{path}.{Guid.NewGuid():N}.tmp";
        using (FileStream stream = new(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
        {
            stream.Write(bytes);
            stream.Flush(flushToDisk: true);
        }

        File.Move(temporary, path, overwrite: true);
    }

    private static bool TryDelete(string file)
    {
        try
        {
            File.Delete(file);
            return true;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return false;
        }
    }

    // A folder's entries, or none for a folder that went meanwhile.
    private static List<string> SafeEnumerate(Func<IEnumerable<string>> enumerate)
    {
        try
        {
            return [.. enumerate()];
        }
        catch (Exception exception) when (exception is DirectoryNotFoundException or IOException or UnauthorizedAccessException)
        {
            return [];
        }
    }
}
