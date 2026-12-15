// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Acorn;
using Retrocore.Media.Altair;
using Retrocore.Media.Atari;
using System.Globalization;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's <c>Unsaved\</c> folder: a copy of the media its recovery journal keeps, written beside its machine file
///  after a clean stop, so a backup of the machine's folder has them, and a PC with no journal for the machine starts it
///  with them.
/// </summary>
/// <remarks>
///  <para>
///   The folder holds the snapshots the journal's <c>journal.json</c> names, each named for its drive and its image and
///   given its image's extension where it is one (an <c>atari-disk</c> snapshot is an <c>.atr</c>), and
///   <c>unsaved.json</c>: the journal's entries, each naming its copy, with the machine's id, the id of the PC that
///   wrote it (kept in that PC's local data), the journal's revision and the time of the commit it copied, and each
///   source image's reference as the machine file would give it (<see cref="MediaReferences.Refer"/>), so another PC
///   finds it in its library or the machine's folder.
///  </para>
///  <para>
///   The copy does not open the journal, which a launch may take meanwhile: as snapshots are never rewritten, it reads
///   <c>journal.json</c>, copies what it names, and reads <c>journal.json</c> again, starting over when a commit came
///   meanwhile. It is written into a folder of its own beside <c>Unsaved\</c>, which then replaces it, so a copy is
///   never half one stop's and half another's. A journal that keeps nothing leaves no <c>Unsaved\</c>.
///  </para>
///  <para>
///   A copy another PC wrote is never replaced or removed until this PC takes that copy: a launch takes it
///   (<see cref="Adopt"/>) whole, when this PC keeps no unsaved media of its own for the machine and every file the
///   copy names has arrived, as its hash says, and only then is it this PC's to write; no clock decides whose it is. A
///   folder that is not the machine's copy, or whose <c>unsaved.json</c> cannot be read, is left too. Nor is a copy
///   made before this PC set aside the machine's journal as unreadable, which may hold what the journal lost, until the
///   set-aside journal is removed. A machine inside a git repository is never copied, so running it never changes the
///   repository; nor is a quick start, whose folder is in local data, which is not backed up; nor any machine when
///   <c>settings.json</c>'s <c>media.mirrorUnsaved</c> is false. A journal whose session has not ended cleanly is not
///   copied: a running machine's changes are not final, and a crashed one's are offered for recovery first.
///  </para>
/// </remarks>
internal static class UnsavedMirror
{
    /// <summary>
    ///  The folder beside a machine file that holds its unsaved media.
    /// </summary>
    internal const string FolderName = "Unsaved";

    /// <summary>
    ///  The file in it that names them.
    /// </summary>
    internal const string FileName = "unsaved.json";

    private const int Format = 1;

    // The file in local data that names this PC.
    private const string PcFile = "pc.json";

    // How many times a copy starts over for a commit that came while it copied, before it waits for the next stop.
    private const int Tries = 5;

    private static readonly JsonSerializerOptions s_indented = new() { WriteIndented = true };

    /// <summary>
    ///  Copies a machine's unsaved media from its journal into its <c>Unsaved\</c> folder, when its session ended
    ///  cleanly and the copy there is not of the journal as it is now.
    /// </summary>
    /// <param name="machineFile">The machine file's path.</param>
    /// <param name="places">The user's places, for local data, the settings and the libraries.</param>
    /// <param name="wait">
    ///  How long to wait for a session still holding the journal to end cleanly, as one that has just stopped may.
    /// </param>
    /// <returns>
    ///  What was done: <c>mirrored</c>, <c>removed</c> (the journal keeps nothing), <c>unchanged</c>; or why not:
    ///  <c>off</c> (by <c>media.mirrorUnsaved</c>), <c>repository</c>, <c>localData</c>, <c>pending</c> (the copy there
    ///  is another PC's, not yet taken), <c>foreign</c> (the folder there is not this machine's copy, or its
    ///  <c>unsaved.json</c> cannot be read), <c>setAside</c> (the journal was set aside after the copy's commit, until
    ///  the set-aside journal is removed), <c>running</c>, <c>notClean</c>, <c>unreadable</c> (the journal cannot be
    ///  read) or <c>changing</c> (commits kept coming).
    /// </returns>
    /// <exception cref="InvalidDataException">The machine file cannot be read.</exception>
    /// <exception cref="IOException">The copy cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The copy cannot be written.</exception>
    internal static string Mirror(string machineFile, RetrocorePlaces places, TimeSpan wait = default)
    {
        string path = Path.GetFullPath(machineFile);
        MachineFile file = MachineFile.Read(path);
        string folder = Path.GetDirectoryName(path) ?? "";
        if (!SharedSettings.MirrorUnsaved(places.Settings)) { return "off"; }
        if (MediaReferences.RepositoryOf(folder) is not null) { return "repository"; }
        if (MediaLibrary.Inside(Path.GetFullPath(places.LocalData), folder) is not null) { return "localData"; }

        // A folder there that is not this machine's copy, or whose unsaved.json cannot be read, as one still arriving
        // from another PC, is left as it is; so is a copy this PC has not taken.
        string pc = PcId(places.LocalData);
        string unsaved = Path.Join(folder, FolderName);
        string? seen = Seen(unsaved);
        if (Directory.Exists(unsaved))
        {
            if (Read(Path.Join(unsaved, FileName)) is not { } existing || RecoveryJournal.Text(existing, "id") != file.Id)
            {
                return "foreign";
            }

            if (Pending(existing, file.Id, pc)) { return "pending"; }

            // A journal set aside since the copy was made held what the copy may still hold, which this PC's
            // journal has lost: the copy stays until the set-aside journal is removed.
            if (RecoveryJournal.LastSetAside(file.Id) is { } setAside
                && Committed(existing) is { } committed
                && setAside >= committed)
            {
                return "setAside";
            }
        }

        // A machine this PC has no journal for has nothing of its own to copy.
        if (RecoveryJournal.LastWritten(file.Id) is null) { return "unchanged"; }

        string journal = RecoveryJournal.FolderFor(file.Id);
        long until = Environment.TickCount64 + (long)wait.TotalMilliseconds;
        while (!Clean(journal))
        {
            bool inUse = RecoveryJournal.InUse(file.Id);
            if (!inUse) { return "notClean"; }
            if (Environment.TickCount64 >= until) { return "running"; }
            Thread.Sleep(100);
        }

        List<string> problems = [];
        MediaReferences references = MediaReferences.For(path, places.Folders, problems);
        for (int attempt = 0; attempt < Tries; attempt++)
        {
            // A launch may have taken the journal since; what it keeps while it runs is not copied.
            if (!Clean(journal)) { return "running"; }
            if (RecoveryJournal.SettingAside(file.Id)) { return "unreadable"; }
            byte[]? named = ReadJournal(journal);
            string revision = RecoveryJournal.RevisionOf(named);
            if (Disks(named) is not { } disks) { return "unreadable"; }
            if (disks.Count == 0)
            {
                if (!Directory.Exists(unsaved)) { return "unchanged"; }

                // A folder that came meanwhile, as from another PC, is not the one this looked at.
                if (Seen(unsaved) != seen) { return "foreign"; }
                Replace(unsaved, replacement: null);
                return "removed";
            }

            if (Read(Path.Join(unsaved, FileName)) is { } mirrored
                && RecoveryJournal.Text(mirrored, "id") == file.Id
                && RecoveryJournal.Text(mirrored, "revision") == revision)
            {
                return "unchanged";
            }

            string writing = $"{unsaved}.{Guid.NewGuid():N}.writing";
            try
            {
                DateTime committed = File.GetLastWriteTimeUtc(Path.Join(journal, "journal.json"));
                JsonObject written = Copy(journal, writing, disks, references);
                written["id"] = file.Id;
                written["writer"] = pc;
                written["revision"] = revision;
                written["committed"] = committed.ToString("O", CultureInfo.InvariantCulture);
                File.WriteAllText(Path.Join(writing, FileName), written.ToJsonString(s_indented));

                // A commit meanwhile may have removed a snapshot this copied, or named a newer one: start over.
                if (RecoveryJournal.RevisionOf(ReadJournal(journal)) != revision || !Clean(journal))
                {
                    Delete(writing);
                    continue;
                }

                if (Seen(unsaved) != seen)
                {
                    Delete(writing);
                    return "foreign";
                }

                Replace(unsaved, writing);
                return "mirrored";
            }
            catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
            {
                // A snapshot removed by a commit since journal.json was read, and copied again; or one missing from
                // the journal, which no attempt finds.
                Delete(writing);
                if (RecoveryJournal.RevisionOf(ReadJournal(journal)) == revision) { return "missing"; }
            }
            catch
            {
                Delete(writing);
                throw;
            }
        }

        return "changing";
    }

    /// <summary>
    ///  Answers the language server's <c>retrocore/machines/mirror</c>, which a host sends as a machine file's debug
    ///  session ends: copies the machine's unsaved media, waiting a moment for the session to let go of its journal.
    /// </summary>
    /// <param name="args"><c>{ machineFile }</c>: the machine file's path.</param>
    /// <returns>
    ///  <c>{ outcome, error }</c>: what <see cref="Mirror"/> did, or <c>failed</c>; and, when it failed or left the
    ///  folder for a reason the person can act on, why.
    /// </returns>
    /// <exception cref="ArgumentException">machineFile is not given.</exception>
    internal static JsonObject Request(JsonObject args)
    {
        string machineFile = args.String("machineFile") ?? throw new ArgumentException("machineFile is required.");
        return TryMirror(machineFile, RetrocorePlaces.Current, out string outcome, TimeSpan.FromSeconds(5)) is { } failed
            ? new JsonObject { ["outcome"] = outcome, ["error"] = failed }
            : new JsonObject { ["outcome"] = outcome };
    }

    /// <summary>
    ///  Copies the unsaved media of the machine whose journal a person just decided for, as the journal's session
    ///  names its machine file.
    /// </summary>
    /// <param name="id">The machine's recovery id.</param>
    /// <returns>Why the copy failed, or null.</returns>
    internal static string? AfterResolve(string? id)
    {
        if (id is null || !RecoveryJournal.IsId(id)) { return null; }
        return RecoveryJournal.MachineFileOf(id) is { } machineFile && File.Exists(machineFile)
            ? TryMirror(machineFile, RetrocorePlaces.Current, out _)
            : null;
    }

    /// <summary>
    ///  Copies a machine's unsaved media, as <see cref="Mirror"/> does, saying why when it cannot.
    /// </summary>
    /// <param name="machineFile">The machine file's path.</param>
    /// <param name="places">The user's places.</param>
    /// <param name="outcome">What <see cref="Mirror"/> did, or <c>failed</c>.</param>
    /// <param name="wait">How long to wait for a session to end cleanly.</param>
    /// <returns>Why the copy failed, or null.</returns>
    internal static string? TryMirror(string machineFile, RetrocorePlaces places, out string outcome, TimeSpan wait = default)
    {
        outcome = "failed";
        try
        {
            outcome = Mirror(machineFile, places, wait);
            return outcome switch
            {
                "foreign" => $"The machine's {FolderName} folder is not its copy of its unsaved media, or its {FileName} "
                    + "cannot be read, so it is left as it is and this PC's are not copied into it.",
                "setAside" => $"The machine's recovery journal could not be read and was set aside, in an Unreadable "
                    + $"folder in {RecoveryJournal.FolderFor(MachineFile.Read(machineFile).Id)}, after its "
                    + $"{FolderName} folder was copied; that copy is kept as it is until the Unreadable folders are "
                    + "removed.",
                "unreadable" => $"The machine's recovery journal cannot be read, so its {FolderName} folder is left "
                    + "as it is.",
                "missing" => $"A snapshot the machine's recovery journal names is missing, so its unsaved media are not "
                    + $"copied into its {FolderName} folder.",
                _ => null,
            };
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException or ArgumentException)
        {
            return $"The unsaved media are not copied into the machine's {FolderName} folder: {exception.Message}";
        }
    }

    /// <summary>
    ///  Makes a machine's journal from its <c>Unsaved\</c> folder when the copy there is one this PC has not taken, as
    ///  on a PC its folder was copied to, so it starts with its unsaved media, changed.
    /// </summary>
    /// <param name="machineFile">The machine file's path.</param>
    /// <param name="id">The machine's id, which its <c>unsaved.json</c> must give.</param>
    /// <param name="references">The machine file's references, which find each disk's image on this PC.</param>
    /// <param name="localData">Local data, which keeps this PC's id.</param>
    /// <param name="problems">Where to say what was taken, or why it could not be.</param>
    /// <returns>Whether a journal was made.</returns>
    internal static bool Adopt(
        string machineFile,
        string id,
        MediaReferences references,
        string localData,
        List<string> problems)
    {
        // A machine in a git repository is never copied, so a folder there is not its copy.
        string folder = Path.GetDirectoryName(Path.GetFullPath(machineFile)) ?? "";
        if (MediaReferences.RepositoryOf(folder) is not null) { return false; }
        string unsaved = Path.Join(folder, FolderName);
        string pc;
        try
        {
            pc = PcId(localData);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            problems.Add($"This PC's id cannot be kept in local data, so the {FolderName} folder is not looked at: "
                + exception.Message);

            return false;
        }

        if (Read(Path.Join(unsaved, FileName)) is not { } mirror || !Pending(mirror, id, pc)) { return false; }

        string revision = RecoveryJournal.Text(mirror, "revision") ?? "";
        if (RecoveryJournal.Keeps(id))
        {
            problems.Add($"The {FolderName} folder holds unsaved media from another PC, but this PC keeps unsaved media "
                + $"of its own for the machine, so they are left there; save or discard this PC's to take them.");

            return false;
        }

        List<(JsonObject Entry, byte[] Snapshot)> disks = [];
        foreach (JsonObject entry in (mirror["disks"] as JsonArray ?? []).OfType<JsonObject>())
        {
            // Taken whole or not at all, and only as the copy's file says each one is: a copy still arriving, as by a
            // sync, or an older one of the same name, would be lost or taken in its place.
            if (CopyOf(unsaved, entry) is not { } snapshot)
            {
                string label = RecoveryJournal.Text(entry, "label") ?? "A disk";
                problems.Add($"{label} in {FolderName} has not all arrived there yet, so the unsaved media there are not "
                    + "taken.");

                return false;
            }

            JsonObject taken = (JsonObject)entry.DeepClone();
            taken.Remove("copySha256");
            if (taken["source"] is JsonObject source && source["reference"] is JsonObject reference)
            {
                // The image as this PC has it: in its library here, or in the machine's folder where it was copied.
                if (references.Resolve(reference, search: false).Path is { } here) { source["path"] = here; }
                source.Remove("reference");
            }

            disks.Add((taken, snapshot));
        }

        if (disks.Count == 0) { return false; }
        try
        {
            if (!RecoveryJournal.Adopt(id, disks, revision, Path.GetFullPath(machineFile))) { return false; }
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or JsonException or InvalidDataException)
        {
            problems.Add($"The unsaved media in {FolderName} cannot be taken into this PC's recovery journal: "
                + exception.Message);

            return false;
        }

        problems.Add($"The machine's unsaved media were taken from its {FolderName} folder.");
        return true;
    }

    /// <summary>
    ///  Gets the extension of a copy of a snapshot of a kind: its image's, where the snapshot is an image file, or the
    ///  journal's own.
    /// </summary>
    /// <param name="kind">The snapshot's kind, as the journal names it.</param>
    /// <returns>The extension, without its dot.</returns>
    internal static string ExtensionOf(string kind) => kind switch
    {
        AcornTape.SnapshotKind => "uef",
        AltairDisk.SnapshotKind => "dsk",
        AtariDisk.SnapshotKind => "atr",
        AtariTape.SnapshotKind => "cas",
        "" => "bin",
        _ => Safe(RecoveryJournal.ExtensionOf(kind)),
    };

    // Whether a copy is another PC's that this PC has not taken: the machine's, written by another PC, and not the one
    // this PC's journal was made from. No clock is compared, as two PCs' need not agree.
    private static bool Pending(JsonObject mirror, string id, string pc) =>
        RecoveryJournal.Text(mirror, "id") == id
            && RecoveryJournal.Text(mirror, "writer") != pc
            && RecoveryJournal.Text(mirror, "revision") is { } revision
            && RecoveryJournal.Adopted(id) != revision;

    // What a folder holds as it was looked at: its unsaved.json's writer and revision, empty for no folder, or null for
    // one whose unsaved.json cannot be read.
    private static string? Seen(string unsaved)
    {
        if (!Directory.Exists(unsaved)) { return ""; }
        return Read(Path.Join(unsaved, FileName)) is { } mirror
            ? $"{RecoveryJournal.Text(mirror, "writer")}/{RecoveryJournal.Text(mirror, "revision")}"
            : null;
    }

    /// <summary>
    ///  Gets this PC's id, which names the PC that wrote a copy: kept in local data, which is this PC's alone, and made
    ///  the first time it is asked for.
    /// </summary>
    /// <param name="localData">Local data.</param>
    /// <returns>The id.</returns>
    internal static string PcId(string localData)
    {
        string path = Path.Join(localData, PcFile);
        if (Read(path) is { } kept && RecoveryJournal.Text(kept, "id") is { } id) { return id; }

        // Written whole and moved in, so no host reads half of it; one there that cannot be read is replaced, and one
        // another host moved in first is that host's.
        string made = $"{Guid.NewGuid():N}";
        Directory.CreateDirectory(localData);
        string temporary = $"{path}.{Guid.NewGuid():N}.tmp";
        try
        {
            File.WriteAllText(temporary, new JsonObject { ["id"] = made }.ToJsonString());
            try
            {
                File.Move(temporary, path, overwrite: false);
                return made;
            }
            catch (IOException) when (Read(path) is { } other && RecoveryJournal.Text(other, "id") is { } theirs)
            {
                return theirs;
            }
            catch (IOException) when (File.Exists(path))
            {
                File.Move(temporary, path, overwrite: true);
                return made;
            }
        }
        finally
        {
            File.Delete(temporary);
        }
    }

    // A copy's bytes, when its file is there and is the one its entry names by hash; else null.
    private static byte[]? CopyOf(string unsaved, JsonObject entry)
    {
        string? copy = RecoveryJournal.Text(entry, "file");
        if (copy is null || Path.GetFileName(copy) != copy || RecoveryJournal.Text(entry, "copySha256") is not { } sha256)
        {
            return null;
        }

        try
        {
            byte[] bytes = File.ReadAllBytes(Path.Join(unsaved, copy));
            return Convert.ToHexStringLower(SHA256.HashData(bytes)) == sha256 ? bytes : null;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    // When the commit a copy is of was made, in UTC, or null when it does not say.
    private static DateTime? Committed(JsonObject mirror) => DateTime.TryParse(
        RecoveryJournal.Text(mirror, "committed"),
        CultureInfo.InvariantCulture,
        DateTimeStyles.RoundtripKind,
        out DateTime committed)
            ? committed.ToUniversalTime()
            : null;

    // Copies each disk's snapshot into the folder being written, named for its drive and image, and gives the entries
    // that name the copies.
    private static JsonObject Copy(string journal, string writing, JsonArray disks, MediaReferences references)
    {
        Directory.CreateDirectory(writing);
        JsonArray entries = [];
        HashSet<string> names = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (JsonObject disk in disks.OfType<JsonObject>())
        {
            string? snapshot = RecoveryJournal.Text(disk, "file");
            if (snapshot is null || Path.GetFileName(snapshot) != snapshot) { continue; }
            string name = Name(disk, names);
            byte[] bytes = File.ReadAllBytes(Path.Join(journal, "Media", snapshot));
            File.WriteAllBytes(Path.Join(writing, name), bytes);
            JsonObject entry = (JsonObject)disk.DeepClone();
            entry["file"] = name;
            entry["copySha256"] = Convert.ToHexStringLower(SHA256.HashData(bytes));
            if (entry["source"] is JsonObject source
                && source["path"] is JsonValue value
                && value.TryGetValue(out string? image)
                && Path.IsPathFullyQualified(image))
            {
                source["reference"] = references.Refer(image);
            }

            entries.Add((JsonNode)entry);
        }

        return new JsonObject { ["format"] = Format, ["disks"] = entries };
    }

    // A copy's name: its drive, its image's name, and its extension, once in the folder.
    private static string Name(JsonObject disk, HashSet<string> names)
    {
        string drive = Safe(RecoveryJournal.Text(disk, "drive") ?? "drive");
        string label = Safe(Path.GetFileNameWithoutExtension(RecoveryJournal.Text(disk, "label") ?? ""));
        string stem = disk["ejected"] is null ? $"{drive} {label}".Trim() : $"{drive} ejected {label}".Trim();
        string extension = ExtensionOf(RecoveryJournal.Text(disk, "kind") ?? "");
        string name = $"{stem}.{extension}";
        for (int number = 2; !names.Add(name); number++) { name = $"{stem} {number}.{extension}"; }
        return name;
    }

    // A name with the characters a file name cannot have, on any system, made _.
    private static string Safe(string text) =>
        new([.. text.Select(character => character < ' ' || "\\/:*?\"<>|".Contains(character) ? '_' : character)]);

    // Whether a journal's session ended cleanly: as the last session stopped, or as recovered or discarded since.
    private static bool Clean(string journal) =>
        Read(Path.Join(journal, "session.json")) is { } session
            && session["clean"] is JsonValue clean
            && clean.TryGetValue(out bool ended)
            && ended;

    // journal.json's bytes, or null when there is none.
    private static byte[]? ReadJournal(string journal)
    {
        try
        {
            return File.ReadAllBytes(Path.Join(journal, "journal.json"));
        }
        catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
        {
            return null;
        }
    }

    // The disks journal.json names, none when there is none, or null when it cannot be read, which may keep some.
    private static JsonArray? Disks(byte[]? journal)
    {
        if (journal is null) { return []; }
        try
        {
            return JsonNode.Parse(journal)?["disks"] is JsonArray disks && disks.All(disk => disk is JsonObject)
                ? (JsonArray)disks.DeepClone()
                : null;
        }
        catch (JsonException)
        {
            return null;
        }
    }

    // Puts a folder written in place of Unsaved, or removes Unsaved: the old one is moved aside first, and back when
    // the new one cannot take its place, so an error leaves one whole copy; a process that ends between the two leaves
    // the old one as Unsaved.<guid>.old, which no launch takes.
    private static void Replace(string unsaved, string? replacement)
    {
        string? aside = null;
        if (Directory.Exists(unsaved))
        {
            aside = $"{unsaved}.{Guid.NewGuid():N}.old";
            Directory.Move(unsaved, aside);
        }

        if (replacement is not null)
        {
            try
            {
                Directory.Move(replacement, unsaved);
            }
            catch
            {
                if (aside is not null) { Directory.Move(aside, unsaved); }
                throw;
            }
        }

        if (aside is not null) { Delete(aside); }
    }

    private static void Delete(string folder)
    {
        try
        {
            if (Directory.Exists(folder)) { Directory.Delete(folder, recursive: true); }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // Left beside Unsaved; nothing names it.
        }
    }

    private static JsonObject? Read(string path)
    {
        try
        {
            return File.Exists(path) ? JsonNode.Parse(File.ReadAllBytes(path)) as JsonObject : null;
        }
        catch (Exception exception) when (exception is JsonException or IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }
}
