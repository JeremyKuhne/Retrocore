// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's recovery journal in local data: the changed disks it has not saved, kept past its session so that a
///  stop or a relaunch loses none of them, and put back in their drives the next time the machine starts.
/// </summary>
/// <remarks>
///  <para>
///   It is <c>Recovery\&lt;id&gt;\</c> under <see cref="LocalData.Root"/>: <c>session.json</c> says which process
///   has it, whether that session ended cleanly, and the machine's name and machine file; <c>Media\</c> holds each disk's snapshots, lossless images (WOZ2,
///   2MG or DMK) numbered and never rewritten; and <c>journal.json</c> names the latest snapshot of each disk with
///   its drive, its image and the image's baseline. A commit writes the snapshots first and <c>journal.json</c>
///   after them, replacing it in one step, so a crash at any point leaves the previous commit whole.
///  </para>
///  <para>
///   A disk it held that cannot go back in its drive, as when the drive is gone, stays in the journal untouched:
///   nothing in it is dropped but by saving or letting go of the disk. A journal that cannot be read is moved aside
///   with its snapshots, into an <c>Unreadable-&lt;time&gt;\</c> folder beside them; a crash as it moves can leave the
///   two in separate such folders, but deletes neither.
///  </para>
///  <para>
///   One process has a journal at a time: it holds <c>journal.lock</c> open, unshared, from opening the journal to
///   closing it, and the system lets go of it if the process ends without closing.
///  </para>
/// </remarks>
internal sealed partial class RecoveryJournal
{
    /// <summary>
    ///  The saved-state property mapping a drive to its snapshot replaced by a blank image.
    /// </summary>
    internal const string BlankReplacementsKey = "blankReplacements";

    private const string SessionFile = "session.json";
    private const string LockFile = "journal.lock";

    // A set-aside folder's time, to the tick, so two set aside close together are named apart.
    private const string AsideTime = "yyyyMMddHHmmssfffffff";

    private const string JournalFile = "journal.json";

    private const string MediaFolder = "Media";

    private readonly string _folder;

    // Held from opening the journal to closing it, so no other process opens it meanwhile.
    private readonly FileStream _lock;

    // Commits run one at a time, off the machine's thread, and none after the journal is closed.
    private readonly Lock _writing = new();
    private bool _closed;
    private int _next;

    // The snapshot each disk's journaled version is in, so a disk unchanged since it was last kept is not copied again.
    private readonly ConcurrentDictionary<Guid, Written> _written = [];

    // Each disk's version as the last commit holds it, and when that commit was written; a snapshot written by a
    // commit that failed is not here.
    private readonly ConcurrentDictionary<Guid, JournalKept> _committed = [];

    // What the journal held when opened that could not go back in a drive, carried into every commit as it was.
    private readonly List<JsonObject> _unplaced = [];

    // The snapshots a commit may remove once none is named: those this journal wrote, and those of the disks it put
    // back. Any other file is left alone, as the snapshot of an entry kept as it was, whatever it names.
    private readonly HashSet<string> _removable = [with(StringComparer.OrdinalIgnoreCase)];

    private readonly DateTime _started = DateTime.UtcNow;

    // Whether a session has the journal, which says so in session.json; the off machine only looks and saves.
    private bool _claimed;
    private string? _name;
    private string? _machineFile;

    private RecoveryJournal(string id, string folder, FileStream held, IReadOnlyList<JsonObject> kept, int next)
    {
        Id = id;
        _folder = folder;
        _lock = held;
        Kept = kept;
        _next = next;
    }

    /// <summary>
    ///  Gets the journal's id: the machine's, as its launch gave it.
    /// </summary>
    internal string Id { get; }

    /// <summary>
    ///  Gets the machine's name, as its launch configuration or settings call it, or null.
    /// </summary>
    internal string? Name => _name;

    /// <summary>
    ///  Gets the disks the journal held when it was opened, which the launch puts back.
    /// </summary>
    internal IReadOnlyList<JsonObject> Kept { get; }

    /// <summary>
    ///  Gets the disks the journal names now: those it held when opened, until a commit names others.
    /// </summary>
    internal IReadOnlyList<JsonObject> Named => _named ?? Kept;

    private IReadOnlyList<JsonObject>? _named;

    /// <summary>
    ///  Gets why the last commit failed, or null when it went through: the previous commit stands meanwhile.
    /// </summary>
    internal string? Failure { get; private set; }

    /// <summary>
    ///  Records a checkpoint that failed before it could commit, as a snapshot that could not be taken.
    /// </summary>
    /// <param name="failure">Why the checkpoint failed.</param>
    internal void FailedCheckpoint(string failure) => Failure = failure;

    /// <summary>
    ///  Gets when the last commit went through, in UTC, or when the journal was opened before any did.
    /// </summary>
    internal DateTime LastCommitted { get; private set; } = DateTime.UtcNow;

    /// <summary>
    ///  Gets a disk's version as the journal's last commit holds it.
    /// </summary>
    /// <param name="medium">The disk's medium id.</param>
    /// <returns>Its version, when it was kept and whether mid-write; or null when the journal holds none.</returns>
    internal JournalKept? KeptOf(Guid medium) => _committed.TryGetValue(medium, out JournalKept? kept) ? kept : null;

    /// <summary>
    ///  Gets the folder of the recovery journals, under local data.
    /// </summary>
    internal static string Root => Path.Join(LocalData.Root, "Recovery");

    /// <summary>
    ///  Opens a machine's journal, taking it for this process.
    /// </summary>
    /// <param name="id">The machine's recovery id: letters, digits, <c>-</c> and <c>_</c>, at most 64.</param>
    /// <param name="problems">What it found wrong, such as a journal it could not read, which it set aside.</param>
    /// <param name="name">
    ///  The machine's name, as its launch configuration calls it, for a notice about it later.
    /// </param>
    /// <param name="machineFile">
    ///  The machine file the machine was launched from, for a notice about it later; or null.
    /// </param>
    /// <param name="claim">
    ///  Whether a session takes it, marking it not yet ended cleanly until its last commit; the off machine opens it
    ///  only to show and save its disks, and a launch only to look at it before it builds its machine
    ///  (<see cref="Claim"/>), and each leaves what its last session said.
    /// </param>
    /// <returns>
    ///  The journal; or null when another session has it, after waiting a moment for one that is closing.
    /// </returns>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    /// <exception cref="IOException">Local data cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Local data cannot be written.</exception>
    internal static RecoveryJournal? Open(string id, List<string> problems, string? name = null, bool claim = true, string? machineFile = null)
    {
        string folder = FolderOf(id);
        Directory.CreateDirectory(Path.Join(folder, MediaFolder));
        if (Take(folder) is not { } held) { return null; }
        try
        {
            RecoveryJournal opened = Read(folder, held, id, problems);
            opened._claimed = claim;
            opened._name = name;
            opened._machineFile = machineFile;
            if (claim) { opened.WriteSession(clean: false); }
            return opened;
        }
        catch
        {
            held.Dispose();
            throw;
        }
    }

    // Reads the journal's disks, under its lock.
    private static RecoveryJournal Read(string folder, FileStream held, string id, List<string> problems)
    {
        List<JsonObject> kept = [];
        string journal = Path.Join(folder, JournalFile);
        if (File.Exists(journal))
        {
            try
            {
                // Anything but an object whose disks are all objects is unreadable, never an empty journal: a commit
                // would then remove the snapshots it names.
                JsonArray disks = Read(journal)?["disks"] as JsonArray
                    ?? throw new JsonException("It has no list of disks.");

                if (disks.Any(disk => disk is not JsonObject))
                {
                    throw new JsonException("A disk in it is not one.");
                }

                kept.AddRange(disks.OfType<JsonObject>().Select(disk => (JsonObject)disk.DeepClone()));
            }
            catch (JsonException exception)
            {
                problems.Add(SetAside(folder, exception.Message));
            }
        }

        int next = Directory.EnumerateFiles(Path.Join(folder, MediaFolder))
            .Select(file => Number(Path.GetFileName(file)))
            .DefaultIfEmpty(0)
            .Max() + 1;

        return new(id, folder, held, kept, next);
    }

    // Sets an unreadable journal aside with its snapshots, never deleting them: its snapshots first, then the journal,
    // into an Unreadable-<time> folder. Interrupted between the two, the snapshots stay in that folder and the journal,
    // still unreadable, goes into another at the next open; nothing is deleted.
    private static string SetAside(string folder, string why)
    {
        string time = DateTime.UtcNow.ToString(AsideTime, CultureInfo.InvariantCulture);
        string aside = Path.Join(folder, $"Unreadable-{time}");
        Directory.CreateDirectory(aside);
        string media = Path.Join(folder, MediaFolder);
        if (Directory.Exists(media)) { Directory.Move(media, Path.Join(aside, MediaFolder)); }
        File.Move(Path.Join(folder, JournalFile), Path.Join(aside, JournalFile));
        Directory.CreateDirectory(media);
        return $"The recovery journal could not be read ({why}); it is kept in {aside}.";
    }

    /// <summary>
    ///  Gets whether the journal holds a disk's version already, so a checkpoint need not copy the disk again.
    /// </summary>
    /// <param name="medium">The disk's medium id.</param>
    /// <param name="version">Its version now.</param>
    /// <returns>True when that version is kept.</returns>
    internal bool Holds(Guid medium, long version) => _written.TryGetValue(medium, out Written? written) && written.Version == version;

    /// <summary>
    ///  Reads the image a disk the journal held was kept as.
    /// </summary>
    /// <param name="disk">The disk, one of <see cref="Kept"/>.</param>
    /// <returns>The snapshot's image.</returns>
    /// <exception cref="InvalidDataException">The entry names no snapshot.</exception>
    /// <exception cref="IOException">The snapshot cannot be read.</exception>
    internal byte[] Image(JsonObject disk)
    {
        string file = disk.String("file") ?? throw new InvalidDataException("A kept disk names no snapshot.");
        if (Path.GetFileName(file) != file)
        {
            throw new InvalidDataException("A kept disk's snapshot is not in the journal.");
        }

        return File.ReadAllBytes(Path.Join(_folder, MediaFolder, file));
    }

    /// <summary>
    ///  Records that a disk the journal held is back in the machine, as the medium it now is, so the next checkpoint
    ///  keeps the same snapshot until the machine changes it.
    /// </summary>
    /// <param name="disk">The disk, one of <see cref="Kept"/>.</param>
    /// <param name="medium">Its medium id.</param>
    /// <param name="version">The version of the medium it was put back as.</param>
    internal void Placed(JsonObject disk, Guid medium, long version)
    {
        string file = disk.String("file") ?? "";
        bool midWrite = disk.Bool("midWrite") == true;
        _written[medium] = new(version, file, SnapshotIdOf(disk), disk.String("kind") ?? "", disk.Bool("writeProtected") == true, midWrite);
        DateTime when = DateTime.TryParse(Text(disk, "kept"), CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out DateTime kept)
            ? kept.ToUniversalTime()
            : DateTime.UtcNow;

        _committed[medium] = new(version, when, midWrite);
        lock (_writing) { _removable.Add(file); }
    }

    /// <summary>
    ///  Records that a disk the journal held could not go back in the machine, so it stays in the journal as it was.
    /// </summary>
    /// <param name="disk">The disk, one of <see cref="Kept"/>.</param>
    internal void Unplaced(JsonObject disk)
    {
        lock (_writing) { _unplaced.Add(disk); }
    }

    /// <summary>
    ///  Gets the blank-image retirement receipts kept with saved machine state.
    /// </summary>
    /// <param name="state">The saved machine state.</param>
    /// <returns>The receipts, or null if it keeps none.</returns>
    internal static JsonObject? BlankReplacements(JsonNode? state)
    {
        return state is JsonObject saved && saved[BlankReplacementsKey] is JsonObject { Count: > 0 } replacements
            ? replacements
            : null;
    }

    /// <summary>
    ///  Records the old mount's snapshot in the state that is saved atomically with the new attachment.
    /// </summary>
    /// <param name="captured">The new state to save.</param>
    /// <param name="drive">The drive receiving the blank.</param>
    /// <param name="medium">The outgoing medium's journal id.</param>
    internal void NoteBlankReplacement(JsonObject captured, string drive, Guid medium)
    {
        string id = medium.ToString("N");
        foreach (JsonObject disk in Named)
        {
            if (disk["ejected"] is null
                && Text(disk, "drive") == drive
                && Text(disk, "medium") == id
                && SnapshotIdOf(disk) is { Length: > 0 } snapshot)
            {
                captured[BlankReplacementsKey] = new JsonObject { [drive] = snapshot };
                return;
            }
        }
    }

    /// <summary>
    ///  Before recovering any mounts, replays the receipts from durable state, matching the exact journal entry.
    /// </summary>
    /// <param name="replacements">The drives and replaced snapshots.</param>
    /// <param name="saved">
    ///  The saved state when replaying at startup, or null for the editor's immediate acknowledgment.
    /// </param>
    internal void RetireBlankReplacements(JsonObject replacements, JsonObject? saved = null)
    {
        JsonArray remaining = [];
        HashSet<string> retired = [with(StringComparer.OrdinalIgnoreCase)];
        JsonObject? savedMedia = saved?.Object("media");
        foreach (JsonObject disk in Named)
        {
            string snapshot = FileOf(disk);
            if (IsLeaf(snapshot)
                && disk["ejected"] is null
                && Text(disk, "drive") is { } drive
                && Text(replacements, drive) == SnapshotIdOf(disk)
                && !IsRestored(disk, savedMedia?.Object(drive)))
            {
                retired.Add(snapshot);
            }
            else
            {
                remaining.Add(disk.DeepClone());
            }
        }

        if (retired.Count == 0) { return; }
        WriteIndex(remaining);
        retired.ExceptWith(Named.Select(FileOf));
        foreach (string snapshot in retired) { TryDelete(Path.Join(_folder, MediaFolder, snapshot)); }

        // Desktop Undo can put the old medium back and save that attachment even while the journal cannot be written.
        static bool IsRestored(JsonObject disk, JsonObject? mount) =>
            mount?.String("path") is { } path && string.Equals(path, disk.Object("source")?.String("path"), LaunchMedia.PathComparison);
    }

    /// <summary>
    ///  Commits a checkpoint: each changed disk's snapshot, then the journal naming them, then removes the snapshots no
    ///  longer named.
    /// </summary>
    /// <param name="disks">The changed disks, as <see cref="MediaActions.Journal"/> takes them.</param>
    /// <param name="close">
    ///  Whether this is the last commit, as the session ends cleanly: the journal is closed with it, so no checkpoint
    ///  still being written can follow it with older disks.
    /// </param>
    /// <exception cref="IOException">A file could not be written; the previous commit stands.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void Commit(IReadOnlyList<JournalDisk> disks, bool close = false)
    {
        lock (_writing)
        {
            if (_closed) { return; }
            if (close) { _closed = true; }
            try
            {
                Write(disks);

                // What the last commit holds is the machine's unsaved state.
                if (close && _claimed) { WriteSession(clean: true); }
                Failure = null;
                LastCommitted = DateTime.UtcNow;
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                Failure = exception.Message;
                throw;
            }
            finally
            {
                // Closed, whether or not its last commit went through, the journal is free for the next session.
                if (close) { _lock.Dispose(); }
            }
        }
    }

    // Writes a commit's snapshots, then the journal naming them, then removes the snapshots no longer named.
    private void Write(IReadOnlyList<JournalDisk> disks)
    {
        DateTime now = DateTime.UtcNow;
        JsonArray entries = [];
        Dictionary<Guid, JournalKept> committed = [];
        foreach (JournalDisk disk in disks)
        {
            Written? written;
            JournalKept kept;
            if (disk.Snapshot is { } snapshot)
            {
                string file = $"{disk.Medium:N}-{_next++}.{Extension(snapshot.Kind)}";
                WriteDurably(Path.Join(_folder, MediaFolder, file), snapshot.Image.Span);
                _removable.Add(file);
                written = new(disk.Version, file, Guid.NewGuid().ToString("N"), snapshot.Kind, snapshot.WriteProtected, disk.MidWrite);
                _written[disk.Medium] = written;
                kept = new(disk.Version, now, disk.MidWrite);
            }
            else if (!_written.TryGetValue(disk.Medium, out written))
            {
                continue;
            }
            else
            {
                // A snapshot an earlier commit wrote: as of when that commit kept it, or now, when that commit failed
                // and this one is the first to name it.
                kept = _committed.TryGetValue(disk.Medium, out JournalKept? before) && before.Version == written.Version
                    ? before
                    : new(written.Version, now, written.MidWrite);
            }

            JsonObject entry = (JsonObject)disk.Entry.DeepClone();
            entry["medium"] = $"{disk.Medium:N}";
            entry["type"] = disk.Type;
            entry["kind"] = written.Kind;
            entry["writeProtected"] = written.WriteProtected;
            entry["file"] = written.File;
            entry["snapshotId"] = written.Id;
            entry["kept"] = kept.When.ToString("O", CultureInfo.InvariantCulture);
            if (written.MidWrite) { entry["midWrite"] = true; }
            entries.Add((JsonNode)entry);
            committed[disk.Medium] = kept;
        }

        foreach (JsonObject unplaced in _unplaced) { entries.Add((JsonNode)unplaced.DeepClone()); }

        WriteIndex(entries);

        // What the journal holds now, for the drives' rows.
        foreach (Guid gone in _committed.Keys.Where(medium => !committed.ContainsKey(medium)).ToList())
        {
            _committed.TryRemove(gone, out _);
        }

        foreach ((Guid medium, JournalKept kept) in committed) { _committed[medium] = kept; }

        // Only now is an older snapshot no longer needed; a disk saved or let go leaves the journal with them.
        // An entry kept as it was may hold anything; only a file name it gives as text keeps a snapshot.
        HashSet<string> named = new(entries.OfType<JsonObject>().Select(FileOf), StringComparer.OrdinalIgnoreCase);
        foreach (string file in _removable.Where(file => !named.Contains(file)).ToList())
        {
            if (TryDelete(Path.Join(_folder, MediaFolder, file))) { _removable.Remove(file); }
        }

        foreach (Guid gone in _written.Keys.Where(medium => !disks.Any(disk => disk.Medium == medium)).ToList())
        {
            _written.TryRemove(gone, out _);
        }
    }

    private void WriteIndex(JsonArray entries)
    {
        string temporary = Path.Join(_folder, JournalFile + ".tmp");
        WriteDurably(temporary, Utf8(new JsonObject { ["disks"] = entries }));
        File.Move(temporary, Path.Join(_folder, JournalFile), overwrite: true);
        _named = [.. entries.OfType<JsonObject>()];
    }

    /// <summary>
    ///  Has a machine's journal name the disks in its folder where the folder is now, so what it keeps of a machine's
    ///  own disk goes back over it. A journal another session has, or that cannot be written, stays as it is, and its
    ///  disks are asked about when the machine starts.
    /// </summary>
    /// <param name="id">The machine's id.</param>
    /// <param name="from">The folder's full path before.</param>
    /// <param name="to">Its full path now.</param>
    internal static void Moved(string id, string from, string to)
    {
        if (string.Equals(from, to, StringComparison.Ordinal) || !File.Exists(Path.Join(FolderOf(id), JournalFile)))
        {
            return;
        }

        try
        {
            if (Open(id, [], claim: false) is not { } journal) { return; }
            try
            {
                JsonArray disks = [.. journal.Named.Select(disk => (JsonNode?)disk.DeepClone())];
                if (MovePaths(disks, from, to)) { journal.WriteIndex(disks); }
            }
            finally
            {
                journal.Release();
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
        }
    }

    /// <summary>
    ///  Changes each full path in a moved folder that JSON gives, wherever it gives one, to where the file is now.
    /// </summary>
    /// <param name="node">The JSON.</param>
    /// <param name="from">The folder's full path before.</param>
    /// <param name="to">Its full path now.</param>
    /// <returns>Whether any was changed.</returns>
    internal static bool MovePaths(JsonNode? node, string from, string to)
    {
        bool changed = false;
        if (node is JsonObject properties)
        {
            foreach ((string key, JsonNode? value) in properties.ToList())
            {
                if (Now(value) is { } now)
                {
                    properties[key] = now;
                    changed = true;
                }
                else
                {
                    changed |= MovePaths(value, from, to);
                }
            }
        }
        else if (node is JsonArray items)
        {
            for (int index = 0; index < items.Count; index++)
            {
                if (Now(items[index]) is { } now)
                {
                    items[index] = now;
                    changed = true;
                }
                else
                {
                    changed |= MovePaths(items[index], from, to);
                }
            }
        }

        return changed;

        string? Now(JsonNode? value) => value is JsonValue text
            && text.TryGetValue(out string? path)
            && Path.IsPathFullyQualified(path)
            && MediaLibrary.Inside(from, path) is { } inside
                ? Path.Join(to, MediaReferences.Separated(inside))
                : null;
    }

    /// <summary>
    ///  Takes a journal opened only to look at for a session, as <see cref="Open"/> does when it claims one: a launch
    ///  looks at it before it builds its machine, and holds it, so no other session takes it meanwhile.
    /// </summary>
    /// <param name="name">The machine's name, as its launch configuration calls it.</param>
    /// <param name="machineFile">The machine file the machine was launched from; or null.</param>
    /// <returns>The journal.</returns>
    /// <exception cref="IOException">Local data cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Local data cannot be written.</exception>
    internal RecoveryJournal Claim(string? name, string? machineFile = null)
    {
        _name = name;
        _machineFile = machineFile;
        WriteSession(clean: false);
        _claimed = true;
        return this;
    }

    /// <summary>
    ///  Lets go of the journal without a commit, as the off machine does after only showing its disks.
    /// </summary>
    internal void Release()
    {
        lock (_writing)
        {
            if (_closed) { return; }
            _closed = true;
            _lock.Dispose();
        }
    }

    private void WriteSession(bool clean)
    {
        using Process process = Process.GetCurrentProcess();
        JsonObject session = new()
        {
            ["processId"] = Environment.ProcessId,
            ["processStart"] = process.StartTime.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture),
            ["started"] = _started.ToString("O", CultureInfo.InvariantCulture),
            ["name"] = _name,
            ["clean"] = clean,
        };

        if (_machineFile is not null) { session["machineFile"] = _machineFile; }

        if (clean) { session["ended"] = DateTime.UtcNow.ToString("O", CultureInfo.InvariantCulture); }
        string temporary = Path.Join(_folder, SessionFile + ".tmp");
        WriteDurably(temporary, Utf8(session));
        File.Move(temporary, Path.Join(_folder, SessionFile), overwrite: true);
    }

    // The snapshot an entry names, or nothing for an entry that names none as text.
    private static string FileOf(JsonObject entry) =>
        entry["file"] is JsonValue value && value.TryGetValue(out string? file) ? file : "";

    /// <summary>
    ///  Gets the snapshot's identity, unchanged when a portable copy renames its file.
    /// </summary>
    /// <param name="entry">The journal entry for the snapshot.</param>
    /// <returns>The id, or the original file name for snapshots written before ids were recorded.</returns>
    internal static string SnapshotIdOf(JsonObject entry) => Text(entry, "snapshotId") ?? FileOf(entry);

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

    private static JsonObject? Read(string path) => File.Exists(path) ? JsonNode.Parse(File.ReadAllBytes(path)) as JsonObject : null;

    // A snapshot's number, from its name: <medium>-<number>.<extension>.
    private static int Number(string file)
    {
        string name = Path.GetFileNameWithoutExtension(file);
        int dash = name.LastIndexOf('-');
        return dash >= 0 && int.TryParse(name.AsSpan(dash + 1), NumberStyles.None, CultureInfo.InvariantCulture, out int number) ? number : 0;
    }

    private static string Extension(string kind) => kind switch
    {
        WozDisk.SnapshotKind or RecordedDisk35.WozSnapshotKind => "woz",
        TwoImgContainer.SnapshotKind => "2mg",
        Media.Commodore.CommodoreDisk.SnapshotKind => "g64",
        Media.Altair.AltairTape.SnapshotKind => "tap",
        Media.Sinclair.SpectrumTape.SnapshotKind => "tzx",
        _ => kind,
    };

    // Writes a file and flushes it to the disk, so a commit that names it never names a file still in the cache.
    private static void WriteDurably(string path, ReadOnlySpan<byte> bytes)
    {
        using FileStream stream = new(path, FileMode.Create, FileAccess.Write, FileShare.None);
        stream.Write(bytes);
        stream.Flush(flushToDisk: true);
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
            // The next commit removes it.
            return false;
        }
    }
}
