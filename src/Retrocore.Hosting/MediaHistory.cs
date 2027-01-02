// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using System.Collections.Concurrent;
using System.Runtime.ExceptionServices;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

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
///   still being written, which touches each chunk it shares with the store, keeps its chunks; and as it publishes,
///   under the lock, it writes again any chunk a thinning already under way deleted as it was touched.
///  </para>
///  <para>
///   The store is in this PC's local data and is not guarded against other software changing it. A chunk that is gone,
///   or not of its length, is told as gone wherever a chunk is looked for, as the listing does; one whose bytes are
///   wrong is found as a version is read back or restored, which then fails saying so. A version whose chunks are gone
///   is told as such, not a failure of the history, and is deleted as any is.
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
    private static StringComparer PathComparer =>
        OperatingSystem.IsWindows() || OperatingSystem.IsMacOS() ? StringComparer.OrdinalIgnoreCase : StringComparer.Ordinal;
    // A timed-out keeper can finish a write after a new host in this process opens the same history store.
    private static readonly ConcurrentDictionary<string, MediaHistoryAssociationState> s_associationStores = new(PathComparer);
    private readonly MediaHistoryAssociationState _associations;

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
    ///  Gets or sets whether <see cref="Configure"/> reads the settings file; false for Retrocore Desktop's smoke runs
    ///  and tours, which do not read the user's settings (nor show the options that write them).
    /// </summary>
    internal static bool ReadsSettings { get; set; } = true;

    /// <summary>
    ///  Takes the history's settings from the roaming <c>settings.json</c>, which owns them: <c>media.history</c>'s
    ///  <c>enabled</c> and <c>size</c>, each its default when the file is not there or does not give it.
    /// </summary>
    /// <param name="settingsPath">The settings file, or null for <see cref="RetrocorePlaces.Settings"/>.</param>
    /// <remarks>
    ///  <para>
    ///   Every host reads the file itself: a launch, each <c>retro/mediaHistory</c> request and Retrocore Desktop as it
    ///   starts, so a change one host writes reaches another at its next history request. A file that cannot be read,
    ///   after a moment for one being replaced, leaves the settings as they were, so a hand edit's typo never turns a
    ///   history the user turned off back on, or shrinks its size and thins it.
    ///  </para>
    /// </remarks>
    internal static void Configure(string? settingsPath = null)
    {
        if (!ReadsSettings) { return; }
        string path = settingsPath ?? RetrocorePlaces.Current.Settings;
        JsonObject answer = SharedSettings.Describe(path);
        for (int attempt = 0; answer["error"] is not null && attempt < 3; attempt++)
        {
            Thread.Sleep(100);
            answer = SharedSettings.Describe(path);
        }

        if (answer["error"] is not null) { return; }
        JsonObject? history = answer["media"]?["history"] as JsonObject;
        Enabled = history?.Bool("enabled") ?? true;
        TargetMegabytes = history?.Int("size") ?? 1024;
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
        string key = Path.TrimEndingDirectorySeparator(Path.GetFullPath(Root));
        _associations = s_associationStores.GetOrAdd(key, static _ => new MediaHistoryAssociationState(PathComparer));
    }

    /// <summary>
    ///  Gets or initializes what is called with a chunk's temporary file once it is written, before it is moved to its
    ///  name; for the tests, to put another host's work between the two. It may run concurrently for different chunks.
    /// </summary>
    internal Action<string>? ChunkStaged { get; init; }

    /// <summary>
    ///  Gets the maximum number of concurrent chunk writers for a snapshot.
    /// </summary>
    internal int ChunkWriteParallelism { get; init; } = 8;

    /// <summary>
    ///  Gets the test hook that can decline a native flush, requiring a per-file fallback.
    /// </summary>
    internal Func<bool, bool>? NativeChunkFlush { get; init; }

    /// <summary>
    ///  Gets or initializes what is called with an atomic file's temporary path before it is published; for tests.
    /// </summary>
    internal Action<string>? AtomicStaged { get; init; }

    /// <summary>
    ///  Gets or initializes what is called after an inserted manifest is published and before successor repair locks.
    /// </summary>
    internal Action<HistoryVersion>? VersionPublished { get; init; }

    /// <summary>
    ///  Gets or initializes what is called before reading a history's versions; for tests.
    /// </summary>
    internal Action<Guid>? VersionsRead { get; init; }

    /// <summary>
    ///  Gets or initializes what is called before reading a history's latest capture, for tests.
    /// </summary>
    internal Action<Guid>? CaptureRead { get; init; }

    /// <summary>
    ///  Gets or initializes what is called immediately after an association order is reserved, for tests.
    /// </summary>
    internal Action? AssociationReservedStaged { get; init; }

    /// <summary>
    ///  Gets or initializes what is called immediately before Clear deletes a manifest, for tests.
    /// </summary>
    internal Action<string>? ClearDeleteStaged { get; init; }

    /// <summary>
    ///  Gets or initializes what is called before orphaned chunks are collected, for tests.
    /// </summary>
    internal Action? CollectionStaged { get; init; }

    /// <summary>
    ///  Observes a completed in-memory association reservation.
    /// </summary>
    internal void AssociationReserved() => AssociationReservedStaged?.Invoke();

    /// <summary>
    ///  Gets or initializes what is called immediately before a manifest read, for tests.
    /// </summary>
    internal Action<string>? ManifestRead { get; init; }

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
            if (described["associated"] is JsonValue value && value.TryGetValue(out DateTime at)) { used = at; }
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
    /// <param name="captured">When an accepted keeper write was captured, or null to use the store's clock.</param>
    /// <param name="allowPredecessorDedup">Whether to deduplicate a captured write with its predecessor.</param>
    /// <param name="associationOrder">An image association reserved and released by the caller, or zero.</param>
    /// <returns>
    ///  The version; or null when the medium's newest version is the same snapshot already, as it then needs no other.
    /// </returns>
    /// <exception cref="IOException">The store could not be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal HistoryVersion? Add(
        Guid medium,
        string type,
        MediumSnapshot snapshot,
        string why,
        HistoryVersion? facts = null,
        DateTime? captured = null,
        bool allowPredecessorDedup = true,
        long associationOrder = 0)
    {
        if (associationOrder != 0 || facts?.Image is not { } image)
        {
            return AddVersion(medium, type, snapshot, why, facts, captured, allowPredecessorDedup, associationOrder);
        }

        long association = ReserveAssociation(medium, image.Path);
        try
        {
            return AddVersion(medium, type, snapshot, why, facts, captured, allowPredecessorDedup, association);
        }
        finally
        {
            ReleaseAssociation(medium, image.Path, association);
        }
    }

    private HistoryVersion? AddVersion(
        Guid medium,
        string type,
        MediumSnapshot snapshot,
        string why,
        HistoryVersion? facts,
        DateTime? captured,
        bool allowPredecessorDedup,
        long association)
    {
        ReadOnlyMemory<byte> image = snapshot.Image;
        string[] chunks = new string[(int)(((long)image.Length + ChunkSize - 1) / ChunkSize)];
        if (image.Length > 1024 * 1024 && ChunkWriteParallelism > 1)
        {
            ParallelOptions options = new() { MaxDegreeOfParallelism = ChunkWriteParallelism };
            Parallel.For(0, chunks.Length, options, index => chunks[index] = HashChunk(image.Span, index));
        }
        else
        {
            for (int index = 0; index < chunks.Length; index++) { chunks[index] = HashChunk(image.Span, index); }
        }

        using IEnumerator<HistoryVersion> versions = ReadVersions(medium, strict: true, ordered: true).GetEnumerator();
        HistoryVersion? newest = versions.MoveNext() ? versions.Current : null;
        DateTime now = captured ?? Now;
        HistoryVersion? matching = null;
        HistoryVersion? previous = newest;
        if (captured is null)
        {
            if (newest is not null && Matches(newest)) { matching = newest; }
        }
        else
        {
            bool exactCaptureSeen = false;
            previous = null;
            for (HistoryVersion? candidate = newest; candidate is not null; candidate = versions.MoveNext() ? versions.Current : null)
            {
                if (candidate.When == now && !exactCaptureSeen)
                {
                    exactCaptureSeen = true;
                    if (Matches(candidate))
                    {
                        matching = candidate;
                        break;
                    }
                }

                if (candidate.When < now)
                {
                    previous ??= candidate;
                    // Within one millisecond the id suffix, not the sub-millisecond capture time, orders the rows.
                    if (HistoryVersion.CompareIdTimes(candidate.Id, now) < 0) { break; }
                }
            }

            if (matching is null && allowPredecessorDedup && previous is not null && Matches(previous))
            {
                matching = previous;
            }
        }

        bool Matches(HistoryVersion version) => version.Type == type
            && version.Kind == snapshot.Kind
            && version.WriteProtected == snapshot.WriteProtected
            && version.Chunks.SequenceEqual(chunks)
            && (facts?.Image is null || version.Image == facts.Image);

        // The chunks, outside the lock: one already there is touched, so thinning's grace keeps it for this version; one
        // a thinning deleted as it was touched is written again as the version publishes.
        WriteChunks(chunks, image, touch: true);

        // The same snapshot again needs no version, unless it now matches an image the newest did not.
        if (matching is not null)
        {
            if (facts?.Image is { } imageFacts)
            {
                TryClaimImage(medium, imageFacts.Path, now, association);
            }

            RepairSuccessors(matching);
            return null;
        }

        JsonObject? differences = null;
        if (previous is not null && !previous.Chunks.SequenceEqual(chunks))
        {
            try
            {
                byte[] older = Assemble(previous, chunks, image.Span);
                differences = HistoryDifferences.Summary(HistoryDifferences.Compare(snapshot.Kind, older, image.Span));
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
        if (captured is null
            && newest is not null
            && string.CompareOrdinal(id, newest.Id) <= 0
            && HistoryVersion.CanFollow(newest))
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

        using (FileStream held = TakeLock())
        {
            WriteChunks(chunks, image, touch: false);
            string folder = MediumFolder(medium);
            Directory.CreateDirectory(folder);
            WriteAtomically(Path.Join(folder, version.Id + Manifest), Utf8(version.ToManifest()));
            bool associated = facts?.Image is { } matched && TryClaimImageHeld(medium, matched.Path, now, association);
            if (!associated && ReadJson(MediumPath(medium)) is null)
            {
                Directory.CreateDirectory(MediumFolder(medium));
                WriteAtomically(MediumPath(medium), Utf8([]));
            }
        }

        VersionPublished?.Invoke(version);
        RepairSuccessors(version);

        return version;
    }

    /// <summary>
    ///  Takes one of a medium's versions again, as a new version for another reason, such as the last run's disk as a
    ///  launch rebuilds it: a manifest naming the same chunks, so nothing is written but the manifest.
    /// </summary>
    /// <param name="version">The version to take again.</param>
    /// <param name="why">What takes it now, such as <c>rebuilt</c>.</param>
    /// <param name="captured">When an accepted keeper write was captured, or null to use the store's clock.</param>
    /// <returns>The new version; or null when a chunk of it is gone, as it then cannot be read back.</returns>
    /// <exception cref="IOException">The store could not be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal HistoryVersion? AddAgain(HistoryVersion version, string why, DateTime? captured = null)
    {
        // After the version it takes again, the newest a keeper found, even if the clock went back since; unless it is
        // in the last millisecond before Latest, when it is taken at its own time.
        DateTime now = captured ?? Now;
        string id = HistoryVersion.NewId(now);
        if (captured is null
            && string.CompareOrdinal(id, version.Id) <= 0
            && HistoryVersion.CanFollow(version))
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
            States = [],
            Label = null,
            Image = null,
            Differences = null,
        };

        // Under the lock, so thinning cannot take a chunk no other manifest names between the look and the write.
        using FileStream held = TakeLock();
        if (Gone([version]).Count != 0) { return null; }
        string folder = MediumFolder(version.Medium);
        Directory.CreateDirectory(folder);
        WriteAtomically(Path.Join(folder, again.Id + Manifest), Utf8(again.ToManifest()));
        return again;
    }

    /// <summary>
    ///  Lists a medium's versions, newest first. A manifest that cannot be read is left out, and listed in
    ///  <paramref name="unreadable"/> and <paramref name="damaged"/> when given.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="unreadable">Where to list the manifests that could not be read, as id: why, or null.</param>
    /// <param name="damaged">Where to list them by id and why, newest first, so each can be deleted; or null.</param>
    /// <param name="strict">Whether transient I/O failures must be propagated for write decisions.</param>
    /// <returns>The versions.</returns>
    internal List<HistoryVersion> Versions(
        Guid medium,
        List<string>? unreadable = null,
        List<(string Id, string Reason)>? damaged = null,
        bool strict = false)
    {
        List<HistoryVersion> versions = [.. ReadVersions(medium, strict, unreadable: unreadable, damaged: damaged)];
        damaged?.Sort((first, second) => string.CompareOrdinal(second.Id, first.Id));
        versions.Sort((first, second) => string.CompareOrdinal(second.Id, first.Id));
        return versions;
    }

    private IEnumerable<HistoryVersion> ReadVersions(
        Guid medium,
        bool strict,
        bool ordered = false,
        Func<string, bool>? include = null,
        List<string>? unreadable = null,
        List<(string Id, string Reason)>? damaged = null)
    {
        VersionsRead?.Invoke(medium);
        string folder = MediumFolder(medium);
        if (!Directory.Exists(folder)) { yield break; }
        IEnumerable<string> files = strict
            ? Directory.EnumerateFiles(folder, "*" + Manifest)
            : SafeEnumerate(() => Directory.EnumerateFiles(folder, "*" + Manifest));

        if (ordered) { files = files.OrderDescending(StringComparer.Ordinal); }
        foreach (string file in files)
        {
            string name = Path.GetFileNameWithoutExtension(file);
            if (!HistoryVersion.IsId(name) || include?.Invoke(name) == false) { continue; }
            HistoryVersion version;
            try
            {
                ManifestRead?.Invoke(file);
                version = HistoryVersion.FromManifest(ReadJson(file) ?? throw new InvalidDataException("It is not a manifest."));
                if (version.Id != name || version.Medium != medium)
                {
                    throw new InvalidDataException("It names another version.");
                }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException or JsonException)
            {
                if (strict && exception is IOException or UnauthorizedAccessException) { throw; }
                // One deleted since it was listed, as another host's thinning or clearing does, or being deleted as it is
                // read, which Windows can refuse rather than not find, is gone, not unreadable.
                if (!File.Exists(file)) { continue; }
                unreadable?.Add($"{name}: {exception.Message}");
                damaged?.Add((name, exception.Message));
                continue;
            }

            yield return version;
        }
    }

    /// <summary>
    ///  Gets the latest capture from a valid persisted version.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <returns>The latest capture, or null when the history has no versions.</returns>
    internal DateTime? NewestCaptured(Guid medium)
    {
        CaptureRead?.Invoke(medium);
        return ReadVersions(medium, strict: true, ordered: true).FirstOrDefault()?.When;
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
    ///  Counts the chunks of a version that are gone from the store, or plainly damaged; see <see cref="HasChunk"/>.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <returns>How many are gone.</returns>
    internal int Missing(HistoryVersion version) => Gone([version]).Count;

    /// <summary>
    ///  Gets the chunks of some versions that are gone from the store, or plainly damaged, each looked for once however
    ///  many of them name it; see <see cref="HasChunk"/>.
    /// </summary>
    /// <param name="versions">The versions.</param>
    /// <returns>The chunks, by their SHA-256.</returns>
    internal HashSet<string> Gone(IEnumerable<HistoryVersion> versions)
    {
        Dictionary<string, bool> looked = [];
        HashSet<string> gone = [];
        foreach (HistoryVersion version in versions)
        {
            for (int index = 0; index < version.Chunks.Count; index++)
            {
                string chunk = version.Chunks[index];
                if (looked.ContainsKey(chunk)) { continue; }
                bool has = HasChunk(chunk, LengthOf(version, index));
                looked[chunk] = has;
                if (!has) { gone.Add(chunk); }
            }
        }

        return gone;
    }

    /// <summary>
    ///  Gets whether the store has a chunk, as far as the file system tells without reading it: a file of the chunk's
    ///  length at its name. A chunk of that length whose bytes are damaged is found only when it is read back.
    /// </summary>
    /// <param name="chunk">The chunk's SHA-256.</param>
    /// <param name="length">The chunk's length: <see cref="ChunkSize"/>, or less for a snapshot's last.</param>
    /// <returns>True when it does; false for a name that is no SHA-256, which names no file.</returns>
    internal bool HasChunk(string chunk, int length = ChunkSize) => HistoryVersion.IsHash(chunk) && IsChunkFile(ChunkPath(chunk), length);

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
    ///  Keeps a version for a saved state, or lets it go again.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="id">The version's id.</param>
    /// <param name="state">The state's id.</param>
    /// <param name="needed">Whether the state needs it.</param>
    internal void KeepForState(Guid medium, string id, string state, bool needed)
    {
        using FileStream held = TakeLock();
        HistoryVersion version = Version(medium, id);
        List<string> states = [.. version.States.Where(one => one != state)];
        if (needed) { states.Add(state); }
        version = version with { States = states };
        WriteAtomically(Path.Join(MediumFolder(medium), version.Id + Manifest), Utf8(version.ToManifest()));
    }

    /// <summary>
    ///  Deletes a version, readable or damaged; its chunks go once no other version names them and the grace window has
    ///  passed.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="id">The version's id, as the listing gives it or as it lists an unreadable one.</param>
    /// <exception cref="ArgumentException">The id is not a version's.</exception>
    /// <exception cref="InvalidOperationException">The medium's history has no such version.</exception>
    internal void Delete(Guid medium, string? id)
    {
        // Only the manifest's name is looked at, so one that cannot be read goes as one that can; the id names no other
        // file, and the manifests that are left keep their chunks from collection.
        if (!HistoryVersion.IsId(id)) { throw new ArgumentException($"{id} is not a version."); }
        using FileStream held = TakeLock();
        string file = Path.Join(MediumFolder(medium), id + Manifest);
        if (!File.Exists(file) || Directory.Exists(file))
        {
            throw new InvalidOperationException($"The history has no version {id}; it was deleted or thinned.");
        }

        File.Delete(file);
    }

    /// <summary>
    ///  Clears one medium's history, or every one, keeping each disk's own choice of whether its history is on.
    /// </summary>
    /// <param name="medium">The history's id, or null for all of them.</param>
    /// <param name="manifestDeleted">Optional callback after one history manifest was deleted.</param>
    /// <returns>How many versions went.</returns>
    internal int Clear(Guid? medium, Action<Guid>? manifestDeleted = null)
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
                    ClearDeleteStaged?.Invoke(file);
                    File.Delete(file);
                    if (Guid.TryParseExact(Path.GetFileName(folder), "N", out Guid deleted))
                    {
                        manifestDeleted?.Invoke(deleted);
                    }

                    cleared++;
                }
            }

            Collect(held);
        }

        return cleared;
    }

    // Writes each chunk not in the store yet, and touches each that is, so thinning's grace window keeps it until the
    // version's manifest names it; WriteMissing covers one a thinning already under way deletes.
    private static ReadOnlySpan<byte> ChunkAt(ReadOnlySpan<byte> image, int index)
    {
        int offset = index * ChunkSize;
        return image.Slice(offset, Math.Min(ChunkSize, image.Length - offset));
    }

    private static string HashChunk(ReadOnlySpan<byte> image, int index) =>
        Convert.ToHexStringLower(SHA256.HashData(ChunkAt(image, index)));

    // Under the store lock (touch: false), repair any chunks a thinning already in progress took.
    private void WriteChunks(string[] chunks, ReadOnlyMemory<byte> image, bool touch)
    {
        HashSet<string> done = [];
        HashSet<string> folders = [];
        List<(string Path, int Index)> missing = [];
        for (int index = 0; index < chunks.Length; index++)
        {
            string chunk = chunks[index];
            if (!done.Add(chunk)) { continue; }
            string path = ChunkPath(chunk);
            if (IsChunkFile(path, ChunkAt(image.Span, index).Length))
            {
                if (!touch) { continue; }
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

            string folder = Path.Join(Root, ChunksFolder, chunk[..2]);
            if (folders.Add(folder)) { Directory.CreateDirectory(folder); }
            missing.Add((path, index));
        }

        if (missing.Count > 1 && NtfsChunkFlush.CanBatch(folders))
        {
            WriteChunkBatch(missing, image);
        }
        else
        {
            RunChunkWrites(missing.Count, Write);
        }

        void Write(int entry)
        {
            (string path, int index) = missing[entry];
            WriteChunk(path, ChunkAt(image.Span, index));
        }
    }

    private void WriteChunkBatch(List<(string Path, int Index)> missing, ReadOnlyMemory<byte> image)
    {
        string?[] staged = new string[missing.Count];
        int last = staged.Length - 1;
        bool[] needsSync = new bool[last];
        try
        {
            RunChunkWrites(last, entry => needsSync[entry] = Stage(entry, syncDevice: false));
            // NO_SYNC writes each file's data and metadata. The final normal flush synchronizes the same device
            // cache (not just the last file): see Microsoft Learn, NtFlushBuffersFileEx and IRP_MJ_FLUSH_BUFFERS.
            if (!Stage(last, syncDevice: true)) { RunChunkWrites(last, FlushStaged); }
            RunChunkWrites(staged.Length, Publish);
        }
        finally
        {
            foreach (string? temporary in staged)
            {
                if (temporary is not null && File.Exists(temporary)) { TryDelete(temporary); }
            }
        }

        bool Stage(int entry, bool syncDevice)
        {
            (string path, int index) = missing[entry];
            string temporary = $"{path}.{Guid.NewGuid():N}.tmp";
            int length = ChunkAt(image.Span, index).Length;
            staged[entry] = temporary;
            try
            {
                using FileStream stream = new(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None);
                stream.Write(ChunkAt(image.Span, index));
                stream.Flush();
                bool flushed = NativeChunkFlush?.Invoke(syncDevice) != false
                    && NtfsChunkFlush.TryFlush(stream.SafeFileHandle, syncDevice);

                if (!flushed) { stream.Flush(flushToDisk: true); }
                return flushed;
            }
            catch (Exception exception) when (OtherWriterWon(exception, path, length))
            {
                TryDelete(temporary);
                staged[entry] = null;
                return false;
            }
        }

        void FlushStaged(int entry)
        {
            if (!needsSync[entry] || staged[entry] is not { } temporary) { return; }
            using FileStream stream = new(temporary, FileMode.Open, FileAccess.Write, FileShare.None);
            stream.Flush(flushToDisk: true);
        }

        void Publish(int entry)
        {
            if (staged[entry] is not { } temporary) { return; }
            (string path, int index) = missing[entry];
            try
            {
                PublishChunk(temporary, path);
            }
            catch (Exception exception) when (OtherWriterWon(exception, path, ChunkAt(image.Span, index).Length))
            {
            }
        }
    }

    private void RunChunkWrites(int count, Action<int> write)
    {
        if (count < 2 || ChunkWriteParallelism == 1)
        {
            for (int index = 0; index < count; index++) { write(index); }
            return;
        }

        try
        {
            ParallelOptions options = new() { MaxDegreeOfParallelism = ChunkWriteParallelism };
            Parallel.For(0, count, options, write);
        }
        catch (AggregateException failure) when (failure.InnerExceptions.All(IsChunkWriteFailure))
        {
            // The keeper retries store errors, not an AggregateException from the parallel loop.
            ExceptionDispatchInfo.Throw(failure.InnerExceptions[0]);
        }

        static bool IsChunkWriteFailure(Exception exception) =>
            exception is IOException or UnauthorizedAccessException or InvalidDataException;
    }

    // Writes one chunk to a file of its own and moves it to its name, so a chunk is never seen half written. What is
    // there, a file of the wrong length or the same chunk another host has just written, is replaced.
    private void WriteChunk(string path, ReadOnlySpan<byte> bytes)
    {
        string temporary = $"{path}.{Guid.NewGuid():N}.tmp";
        try
        {
            using (FileStream stream = new(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
            {
                stream.Write(bytes);
                stream.Flush(flushToDisk: true);
            }

            PublishChunk(temporary, path);
        }
        catch (Exception exception) when (OtherWriterWon(exception, path, bytes.Length))
        {
            // Another process wrote the same chunk first, or was writing it as this one moved: the chunk is there.
        }
        finally
        {
            // Left by a move that did not happen, or gone with it.
            if (File.Exists(temporary)) { TryDelete(temporary); }
        }
    }

    private void PublishChunk(string temporary, string path)
    {
        ChunkStaged?.Invoke(temporary);
        File.Move(temporary, path, overwrite: true);
    }

    private static bool OtherWriterWon(Exception exception, string path, int length) =>
        (exception is IOException or UnauthorizedAccessException) && IsChunkFile(path, length);

    /// <summary>
    ///  Reserves accepted association order before later fallible history I/O.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="path">The accepted image path.</param>
    /// <returns>The reserved monotonic order.</returns>
    internal long ReserveAssociation(Guid medium, string path) =>
        ReserveAssociation(medium, path, static _ => true);

    /// <summary>
    ///  Reserves accepted association order and publishes it only when the work is accepted.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="path">The accepted image path.</param>
    /// <param name="accept">Adds the work with its reserved order, or returns false if it was not accepted.</param>
    /// <returns>The reserved order, or zero when the work was not accepted.</returns>
    internal long ReserveAssociation(Guid medium, string path, Func<long, bool> accept)
    {
        lock (_associations.OrderGate)
        {
            long order = ++_associations.NextOrder;
            if (!accept(order)) { return 0; }

            _associations.Paths[path] = order;
            _associations.Latest[medium] = order;
            return order;
        }
    }

    /// <summary>
    ///  Releases a completed or abandoned reservation without restoring any order it superseded.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="path">The accepted image path.</param>
    /// <param name="order">The order being released.</param>
    internal void ReleaseAssociation(Guid medium, string path, long order)
    {
        lock (_associations.OrderGate)
        {
            if (_associations.Paths.GetValueOrDefault(path) == order) { _associations.Paths.Remove(path); }
            if (_associations.Latest.GetValueOrDefault(medium) == order) { _associations.Latest.Remove(medium); }
        }
    }

    /// <summary>
    ///  Gets the pending association entry counts for tests, not the associations persisted on disk.
    /// </summary>
    internal (int Paths, int Histories) PendingAssociations
    {
        get
        {
            lock (_associations.OrderGate) { return (_associations.Paths.Count, _associations.Latest.Count); }
        }
    }

    // Whether a chunk's file could be the chunk, by what the file system tells without reading it: a file of the
    // chunk's length.
    private static bool IsChunkFile(string path, int length)
    {
        try
        {
            FileInfo info = new(path);
            return info.Exists && info.Length == length;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return false;
        }
    }

    // A version's snapshot from its chunks: those it shares, at the same place, with an image in memory are taken from
    // there, and the rest read from the store.
    private byte[] Assemble(HistoryVersion version, string[]? known, ReadOnlySpan<byte> image)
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
            if (known is not null && index < known.Length && known[index] == chunk && offset + length <= image.Length)
            {
                image.Slice(offset, length).CopyTo(bytes.AsSpan(offset));
                continue;
            }

            // A name that is no SHA-256 names no file in the store, and a chunk of another length or bytes is not the
            // chunk; none is read past the length it should have.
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
                $"{missing} of the {version.Chunks.Count} parts of this version are gone from the history or damaged, so it cannot be read back.");
        }

        return bytes;
    }

    // Reads a chunk into the bytes it should fill: false when it is gone or of another length. What it holds is compared
    // with the chunk by the caller (Assemble).
    private static bool ReadChunk(string path, Span<byte> into)
    {
        try
        {
            if (!IsChunkFile(path, into.Length)) { return false; }
            using FileStream stream = new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            if (stream.Length != into.Length) { return false; }
            stream.ReadExactly(into);
            return true;
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException or EndOfStreamException)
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

    // A chunk's length: the snapshot's last is what is left of it.
    private static int LengthOf(HistoryVersion version, int index) => (int)Math.Clamp(version.Length - ((long)index * ChunkSize), 0, ChunkSize);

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
    private void WriteAtomically(string path, ReadOnlySpan<byte> bytes)
    {
        string temporary = $"{path}.{Guid.NewGuid():N}.tmp";
        using (FileStream stream = new(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
        {
            stream.Write(bytes);
            stream.Flush(flushToDisk: true);
        }

        AtomicStaged?.Invoke(temporary);
        File.Move(temporary, path, overwrite: true);
    }

    private bool WriteAssociationAtomically(string target, ReadOnlySpan<byte> bytes, Guid medium, string imagePath, long association)
    {
        string temporary = $"{target}.{Guid.NewGuid():N}.tmp";
        try
        {
            using (FileStream stream = new(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
            {
                stream.Write(bytes);
                stream.Flush(flushToDisk: true);
            }

            AtomicStaged?.Invoke(temporary);
            lock (_associations.OrderGate)
            {
                if (!CanClaimAssociation(medium, imagePath, association)) { return false; }
                File.Move(temporary, target, overwrite: true);
                return true;
            }
        }
        finally
        {
            if (File.Exists(temporary)) { TryDelete(temporary); }
        }
    }

    private bool AssociateImage(Guid medium, string path, DateTime captured, long association)
    {
        Directory.CreateDirectory(MediumFolder(medium));
        JsonObject? described = ReadJson(MediumPath(medium));
        described ??= [];
        described["path"] = path;
        described["associated"] = captured;
        if (association != 0) { described["association"] = association; }
        bool associated = WriteAssociationAtomically(
            MediumPath(medium),
            Utf8(described),
            medium,
            path,
            association);

        if (!associated) { return false; }

        string media = Path.Join(Root, MediaFolder);
        foreach (string folder in Directory.Exists(media) ? Directory.EnumerateDirectories(media) : [])
        {
            if (!Guid.TryParseExact(Path.GetFileName(folder), "N", out Guid other) || other == medium) { continue; }
            string otherFile = Path.Join(folder, MediumFile);
            JsonObject? otherDescription = TryReadJson(otherFile);
            if (otherDescription is null
                || Text(otherDescription, "path") is not { } owner
                || !SamePath(owner, path))
            {
                continue;
            }

            otherDescription.Remove("path");
            otherDescription.Remove("associated");
            otherDescription.Remove("association");
            WriteAtomically(otherFile, Utf8(otherDescription));
        }

        return true;
    }

    /// <summary>
    ///  Records an accepted image association before its version is published.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="path">The image path.</param>
    /// <param name="captured">The accepted capture time.</param>
    /// <param name="association">The accepted association order.</param>
    /// <returns>True, after the association was claimed.</returns>
    internal bool ClaimImage(Guid medium, string path, DateTime captured, long association) =>
        TryClaimImage(medium, path, captured, association);

    /// <summary>
    ///  Claims an image only while its reservation is still current for both the path and the history.
    /// </summary>
    /// <param name="medium">The history's id.</param>
    /// <param name="path">The image path.</param>
    /// <param name="captured">The accepted capture time.</param>
    /// <param name="association">The accepted association order.</param>
    /// <returns>Whether the retry owns the association.</returns>
    internal bool TryClaimImage(Guid medium, string path, DateTime captured, long association)
    {
        using FileStream held = TakeLock();
        return TryClaimImageHeld(medium, path, captured, association);
    }

    private bool TryClaimImageHeld(Guid medium, string path, DateTime captured, long association)
    {
        lock (_associations.OrderGate)
        {
            if (!CanClaimAssociation(medium, path, association)) { return false; }
        }

        return AssociateImage(medium, path, captured, association);
    }

    private bool CanClaimAssociation(Guid medium, string path, long association)
    {
        // A missing reservation is stale too: releasing a newer write must not revive an older one.
        return association != 0
            && _associations.Latest.GetValueOrDefault(medium) == association
            && _associations.Paths.GetValueOrDefault(path) == association;
    }

    private void RepairSuccessors(HistoryVersion inserted)
    {
        using FileStream held = TakeLock();
        string insertedManifest = Path.Join(MediumFolder(inserted.Medium), inserted.Id + Manifest);
        if (!File.Exists(insertedManifest)) { return; }
        HistoryVersion? successor = ReadVersions(inserted.Medium, strict: true, ordered: true, include: Candidate)
            .Where(Later).MinBy(version => version.When);

        bool Candidate(string id) => id != inserted.Id && HistoryVersion.CompareIdTimes(id, inserted.Id) >= 0;
        bool Later(HistoryVersion version) => version.When > inserted.When;
        if (successor is null) { return; }
        string manifest = Path.Join(MediumFolder(inserted.Medium), successor.Id + Manifest);
        if (!File.Exists(manifest)) { return; }
        HistoryVersion current = HistoryVersion.FromManifest(ReadJson(manifest) ?? []);
        byte[] older;
        byte[] newer;
        try
        {
            older = Read(inserted).Image.ToArray();
            newer = Read(current).Image.ToArray();
        }
        catch (InvalidDataException)
        {
            // A damaged or temporarily missing predecessor/successor leaves its old differences alone; it must not
            // turn a successfully published version into a failed write.
            return;
        }

        HistoryVersion repaired = current with
        {
            Differences = HistoryDifferences.Summary(HistoryDifferences.Compare(successor.Kind, older, newer)),
        };

        WriteAtomically(manifest, Utf8(repaired.ToManifest()));
    }

    private bool NewerPathOwner(string path, Guid medium, DateTime captured)
    {
        JsonObject? own = TryReadJson(MediumPath(medium));
        if (own is not null && Text(own, "path") is { } claimed && SamePath(claimed, path)) { return false; }

        string media = Path.Join(Root, MediaFolder);
        if (!Directory.Exists(media)) { return false; }
        foreach (string folder in SafeEnumerate(() => Directory.EnumerateDirectories(media)))
        {
            if (!Guid.TryParseExact(Path.GetFileName(folder), "N", out Guid other) || other == medium) { continue; }
            HistoryVersion? candidate = Versions(other, strict: true).FirstOrDefault(PathMatches);

            bool PathMatches(HistoryVersion version) =>
                version.Image is { } image && SamePath(image.Path, path);

            JsonObject? described = TryReadJson(Path.Join(folder, MediumFile));
            if (candidate is not null
                || (Text(described ?? [], "path") is { } owner && SamePath(owner, path)))
            {
                return true;
            }
        }

        return false;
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