// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

// A journal made from a machine's Unsaved folder, on a PC that keeps no other unsaved media for it, and what the
// folder's copy reads of a journal and keeps beside it.
internal sealed partial class RecoveryJournal
{
    /// <summary>
    ///  Gets a machine's journal folder, by its recovery id.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <returns>The folder, which may not be there.</returns>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    internal static string FolderFor(string id) => FolderOf(id);

    /// <summary>
    ///  Gets when a machine's journal last changed, as its <c>journal.json</c> or <c>session.json</c> was written, or
    ///  null when it has neither.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <returns>The time, in UTC.</returns>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    internal static DateTime? LastWritten(string id)
    {
        string folder = FolderOf(id);
        DateTime[] times = [.. new[] { JournalFile, SessionFile }
            .Select(name => Path.Join(folder, name))
            .Where(File.Exists)
            .Select(File.GetLastWriteTimeUtc)];

        return times.Length == 0 ? null : times.Max();
    }

    /// <summary>
    ///  Gets whether a machine's journal could not be read and is still being set aside, so what it keeps is not known.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <returns>Whether it is.</returns>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    internal static bool SettingAside(string id) => Directory.Exists(Path.Join(FolderOf(id), PendingAside));

    /// <summary>
    ///  Gets when a machine's journal last set aside a journal it could not read, with its snapshots, or null when it
    ///  never did.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <returns>The time, in UTC.</returns>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    internal static DateTime? LastSetAside(string id)
    {
        string folder = FolderOf(id);
        if (!Directory.Exists(folder)) { return null; }
        DateTime? last = null;
        foreach (string aside in Directory.EnumerateDirectories(folder, "Unreadable-*"))
        {
            if (DateTime.TryParseExact(
                Path.GetFileName(aside)["Unreadable-".Length..],
                "yyyyMMddHHmmssfff",
                CultureInfo.InvariantCulture,
                DateTimeStyles.AdjustToUniversal | DateTimeStyles.AssumeUniversal,
                out DateTime when)
                && (last is null || when > last))
            {
                last = when;
            }
        }

        return last;
    }

    /// <summary>
    ///  Gets the machine file a machine's journal's session names, or null for none.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <returns>The machine file's path.</returns>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    internal static string? MachineFileOf(string id) => SessionText(id, "machineFile");

    /// <summary>
    ///  Gets the revision of the <c>Unsaved\</c> copy this PC last wrote or took for a machine, the revision of its
    ///  journal then, and when, by this PC's clock; or null when it has neither.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <returns>The copy's revision, the journal's, and the time, in UTC.</returns>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    internal static (string Revision, string Journal, DateTime When)? Shared(string id)
    {
        try
        {
            if (Read(Path.Join(FolderOf(id), SharedFile)) is { } shared
                && Text(shared, "revision") is { } revision
                && Text(shared, "journal") is { } journal
                && DateTime.TryParse(
                    Text(shared, "when"),
                    CultureInfo.InvariantCulture,
                    DateTimeStyles.RoundtripKind,
                    out DateTime when))
            {
                return (revision, journal, when.ToUniversalTime());
            }

            return null;
        }
        catch (Exception exception)
            when (exception is System.Text.Json.JsonException or IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Keeps the revision of the <c>Unsaved\</c> copy this PC just wrote or took for a machine, the revision of its
    ///  journal as it now is, and when.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <param name="revision">The copy's revision.</param>
    /// <param name="journal">The journal's revision.</param>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    /// <exception cref="IOException">It cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static void Share(string id, string revision, string journal)
    {
        string folder = FolderOf(id);
        Directory.CreateDirectory(folder);
        JsonObject shared = new()
        {
            ["revision"] = revision,
            ["journal"] = journal,
            ["when"] = DateTime.UtcNow.ToString("O", CultureInfo.InvariantCulture),
        };

        string temporary = Path.Join(folder, SharedFile + ".tmp");
        WriteDurably(temporary, Utf8(shared));
        File.Move(temporary, Path.Join(folder, SharedFile), overwrite: true);
    }

    /// <summary>
    ///  Gets the revision of a machine's journal as it is now, as <see cref="Revision()"/> gives it.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <returns>The revision, empty for no journal.</returns>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    internal static string CurrentRevision(string id) => Revision(FolderOf(id));

    // A field of a journal's session.json, or null when it has none or cannot be read.
    private static string? SessionText(string id, string name)
    {
        try
        {
            return Read(Path.Join(FolderOf(id), SessionFile)) is { } session ? Text(session, name) : null;
        }
        catch (Exception exception)
            when (exception is System.Text.Json.JsonException or IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Makes a machine's journal from copies of its snapshots, as its <c>Unsaved\</c> folder holds them, when this PC
    ///  has none for it that keeps anything, or only the one the copy came from, whose snapshots it then lets go.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <param name="disks">Each disk's entry, as the journal names it, and its snapshot.</param>
    /// <param name="revision">The copy's revision, kept (<see cref="Shared"/>) so it is taken once.</param>
    /// <param name="machineFile">The machine file, which the session names.</param>
    /// <param name="replacing">
    ///  The revision the journal must be at, as when this PC wrote or took the copy the one taken came from, which it
    ///  then replaces; or null when the journal must keep nothing.
    /// </param>
    /// <returns>
    ///  Whether the journal was made; false when another session has it, it is not as <paramref name="replacing"/>
    ///  says or its session did not end cleanly, or a journal of it that could not be read is still being set aside.
    /// </returns>
    /// <remarks>
    ///  <para>
    ///   The snapshots, then a clean session, then the journal, which names the copy it was taken from, and last that
    ///   the copy was taken (<see cref="Share"/>): a process that ends before the journal leaves it as it was, and one
    ///   that ends after it leaves a journal <see cref="FinishTaking"/> knows was taken.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    /// <exception cref="InvalidDataException">A disk names no medium or kind; nothing is taken.</exception>
    /// <exception cref="IOException">The journal cannot be written; it is left as it was.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static bool Adopt(
        string id,
        IReadOnlyList<(JsonObject Entry, byte[] Snapshot)> disks,
        string revision,
        string machineFile,
        string? replacing = null)
    {
        string folder = FolderOf(id);
        Directory.CreateDirectory(Path.Join(folder, MediaFolder));
        using FileStream? held = Take(folder, GlanceMilliseconds);
        if (held is null) { return false; }

        string journal = Path.Join(folder, JournalFile);
        string session = Path.Join(folder, SessionFile);
        if (Directory.Exists(Path.Join(folder, PendingAside))) { return false; }
        if (replacing is null ? NamesDisks(journal) : Revision(folder) != replacing) { return false; }

        // Media a crashed session left are offered for recovery first, not replaced.
        if (replacing is not null && !(Read(session)?["clean"] is JsonValue clean && clean.TryGetValue(out bool ended) && ended))
        {
            return false;
        }

        // The snapshots of the journal replaced, let go once the new one is in.
        string[] replaced = replacing is null || Read(journal)?["disks"] is not JsonArray old
            ? []
            : [.. old.OfType<JsonObject>().Select(FileOf).Where(IsLeaf)];

        int next = Directory.EnumerateFiles(Path.Join(folder, MediaFolder))
            .Select(file => Number(Path.GetFileName(file)))
            .DefaultIfEmpty(0)
            .Max() + 1;

        JsonArray entries = [];
        List<string> written = [];
        string temporary = Path.Join(folder, JournalFile + ".tmp");
        try
        {
            foreach ((JsonObject entry, byte[] snapshot) in disks)
            {
                // What names the snapshot comes from another PC's file: a medium id and a kind, or nothing is taken.
                string medium = Text(entry, "medium") is { } given && Guid.TryParseExact(given, "N", out _)
                    ? given
                    : throw new InvalidDataException("A disk in it names no medium.");

                string kind = Text(entry, "kind") is { } named && IsKind(named)
                    ? named
                    : throw new InvalidDataException("A disk in it names no kind of snapshot.");

                string file = $"{medium}-{next++}.{Extension(kind)}";
                string target = Path.Join(folder, MediaFolder, file);
                WriteDurably(target, snapshot);
                written.Add(target);
                JsonObject copied = (JsonObject)entry.DeepClone();
                copied["file"] = file;
                entries.Add((JsonNode)copied);
            }

            // Ended cleanly, as the session the copies were made after did, so the next launch puts the disks back and
            // nothing is offered as a crash's.
            JsonObject stopped = new()
            {
                ["clean"] = true,
                ["machineFile"] = machineFile,
                ["ended"] = DateTime.UtcNow.ToString("O", CultureInfo.InvariantCulture),
            };

            string sessionTemporary = Path.Join(folder, SessionFile + ".tmp");
            WriteDurably(sessionTemporary, Utf8(stopped));
            File.Move(sessionTemporary, session, overwrite: true);

            WriteDurably(temporary, Utf8(new JsonObject { ["disks"] = entries, [TakenKey] = revision }));
            File.Move(temporary, journal, overwrite: true);
        }
        catch
        {
            foreach (string file in written) { TryDelete(file); }
            TryDelete(temporary);
            throw;
        }

        foreach (string file in replaced) { TryDelete(Path.Join(folder, MediaFolder, file)); }

        // Taken; when that cannot be kept now, the journal says so, and the next launch (FinishTaking) or the session
        // that opens it (KeepTaken) keeps it.
        try
        {
            Share(id, revision, Revision(folder));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // Kept by the next launch.
        }

        return true;
    }

    /// <summary>
    ///  Keeps that a machine's journal was taken from a copy, when the journal says it was and the process that took
    ///  it ended before it kept so.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <param name="revision">The copy's revision.</param>
    /// <returns>Whether the journal was taken from it.</returns>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    /// <exception cref="IOException">It cannot be kept.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static bool FinishTaking(string id, string revision)
    {
        string folder = FolderOf(id);
        if (!Directory.Exists(folder)) { return false; }
        using FileStream? held = Take(folder, GlanceMilliseconds);
        if (held is null || Directory.Exists(Path.Join(folder, PendingAside))) { return false; }
        try
        {
            if (Read(Path.Join(folder, JournalFile)) is not { } journal || Text(journal, TakenKey) != revision)
            {
                return false;
            }
        }
        catch (System.Text.Json.JsonException)
        {
            return false;
        }

        Share(id, revision, Revision(folder));
        return true;
    }

    // Keeps that a journal, whose lock is held, was taken from the copy it names, when shared.json does not say so yet;
    // one that cannot be kept now is kept by a later open, until a commit writes the journal without the name, after
    // which the copy is said to be pending until this PC saves or discards.
    private static void KeepTaken(string folder, string id)
    {
        try
        {
            if (Read(Path.Join(folder, JournalFile)) is { } journal
                && Text(journal, TakenKey) is { } taken
                && Shared(id)?.Revision != taken)
            {
                Share(id, taken, Revision(folder));
            }
        }
        catch (Exception exception)
            when (exception is System.Text.Json.JsonException or IOException or UnauthorizedAccessException)
        {
            // Kept by a later open.
        }
    }

    /// <summary>
    ///  Gets whether a name is a file's alone, in the folder it is named in: not empty, <c>.</c> or <c>..</c>, and
    ///  with no folder.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsLeaf(string name) =>
        name.Length != 0 && name is not ("." or "..") && Path.GetFileName(name) == name;

    /// <summary>
    ///  Gets the revision of a journal's <c>journal.json</c>, as <see cref="Revision()"/> gives it.
    /// </summary>
    /// <param name="journal">The file's bytes, or null for none.</param>
    /// <returns>The revision, empty for none.</returns>
    internal static string RevisionOf(byte[]? journal) =>
        journal is null ? "" : Convert.ToHexStringLower(SHA256.HashData(journal))[..16];

    /// <summary>
    ///  Gets the extension of a snapshot of a kind, as the journal names it.
    /// </summary>
    /// <param name="kind">The snapshot's kind.</param>
    /// <returns>The extension, without its dot.</returns>
    internal static string ExtensionOf(string kind) => Extension(kind);

    // Whether a text can be a snapshot's kind, which names its file's extension: letters, digits and -.
    private static bool IsKind(string kind) =>
        kind.Length is > 0 and <= 32 && kind.All(character => char.IsAsciiLetterOrDigit(character) || character == '-');

    // Whether a journal.json may name a disk: one that names any, or one Open would set aside as unreadable.
    private static bool NamesDisks(string journal)
    {
        if (!File.Exists(journal)) { return false; }
        try
        {
            return Read(journal)?["disks"] is not JsonArray disks || disks.Count != 0;
        }
        catch (System.Text.Json.JsonException)
        {
            return true;
        }
    }
}
