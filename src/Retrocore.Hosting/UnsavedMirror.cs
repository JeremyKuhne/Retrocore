// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;
using Retrocore.Media.Acorn;
using Retrocore.Media.Altair;
using Retrocore.Media.Atari;
using System.Collections.Concurrent;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's <c>Unsaved\</c> folder: a copy of the media its recovery journal keeps, written beside its machine file
///  after a clean stop, so a backup of the machine's folder has them, and another PC starts the machine with them.
/// </summary>
/// <remarks>
///  <para>
///   The folder holds the snapshots the journal's <c>journal.json</c> names, each named for its drive and its image and
///   given its image's extension where it is one (an <c>atari-disk</c> snapshot is an <c>.atr</c>), and
///   <c>unsaved.json</c>: the journal's entries, each naming its copy and the copy's SHA-256, with the machine's id;
///   the id of the PC that wrote it (<see cref="PcId"/>); the journal's revision; the revision of the copy the PC last
///   wrote or took before (<c>base</c>), which the journal comes from, if any; and each source image's reference as the
///   machine file would give it (<see cref="MediaReferences.Refer"/>), so another PC finds it in its library or the
///   machine's folder. A journal that keeps nothing writes no folder, and a copy of it, naming no media, where there is
///   one.
///  </para>
///  <para>
///   The copy does not open the journal, which a launch may take meanwhile: as snapshots are never rewritten, it reads
///   <c>journal.json</c>, copies what it names, and reads <c>journal.json</c> again, starting over when a commit came
///   meanwhile. It is written into a folder of its own beside <c>Unsaved\</c>, which then replaces it, so a copy is
///   never half one stop's and half another's. Each PC keeps, beside its journal, the revision of the copy it last
///   wrote or took and when, by its own clock (<see cref="RecoveryJournal.Shared(string)"/>).
///  </para>
///  <para>
///   A copy another PC wrote is never replaced until this PC takes it: a launch takes it (<see cref="Adopt"/>) whole,
///   as its hashes say, when this PC keeps no unsaved media of its own for the machine, or keeps only those the copy
///   came from (its <c>base</c>), which it replaces; no clock decides whose a copy is. A folder that is not the
///   machine's copy, or whose <c>unsaved.json</c> cannot be read, is left too, as is a copy this PC wrote or took
///   before it set the machine's journal aside as unreadable, until the set-aside journal is removed. A machine inside
///   a git repository is never copied, so running it never changes the repository; nor is a machine whose folder holds
///   another machine file, as the folder is not its own; nor a quick start, whose folder is in local data, which is not
///   backed up; nor any machine when <c>settings.json</c>'s <c>media.mirrorUnsaved</c> is false, or the file cannot be
///   read. A journal whose session has not ended cleanly is not copied: a running machine's changes are not final, and
///   a crashed one's are offered for recovery first.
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

    // One copy of a machine at a time in this process, as a stop's, a recovery decision's and the off machine's can
    // come together.
    private static readonly ConcurrentDictionary<string, Lock> s_machines = [];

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
    ///  What was done: <c>mirrored</c> or <c>unchanged</c>; or why not: <c>off</c> (by <c>media.mirrorUnsaved</c>),
    ///  <c>settings</c> (<c>settings.json</c> cannot be read), <c>repository</c>, <c>shared</c> (the folder holds
    ///  another machine file), <c>localData</c>, <c>pending</c> (the copy there is another PC's, not yet taken),
    ///  <c>foreign</c> (the folder there is not this machine's copy, or its <c>unsaved.json</c> cannot be read),
    ///  <c>changed</c> (it changed meanwhile, as by a sync), <c>setAside</c> (the journal was set aside after this PC
    ///  wrote or took the copy, until the set-aside journal is removed), <c>running</c>, <c>notClean</c>,
    ///  <c>unreadable</c> (the journal cannot be read), <c>missing</c> (a snapshot the journal names is gone) or
    ///  <c>changing</c> (commits kept coming).
    /// </returns>
    /// <exception cref="InvalidDataException">The machine file cannot be read.</exception>
    /// <exception cref="IOException">The copy cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The copy cannot be written.</exception>
    internal static string Mirror(string machineFile, RetrocorePlaces places, TimeSpan wait = default)
    {
        string path = Path.GetFullPath(machineFile);
        MachineFile file = MachineFile.Read(path);
        string folder = Path.GetDirectoryName(path) ?? "";
        // Settings that cannot be read may say false, so nothing is written into a folder the person kept it from.
        if (SharedSettings.MirrorUnsaved(places.Settings) is not { } on) { return "settings"; }
        if (!on) { return "off"; }
        if (MediaReferences.RepositoryOf(folder) is not null) { return "repository"; }
        if (Shared(folder, path)) { return "shared"; }
        if (MediaLibrary.Inside(Path.GetFullPath(places.LocalData), folder) is not null) { return "localData"; }
        lock (s_machines.GetOrAdd(file.Id, _ => new Lock()))
        {
            return MirrorAlone(path, file.Id, places, wait);
        }
    }

    // Copies a machine's unsaved media, as Mirror does, once no other copy of it runs here.
    private static string MirrorAlone(string path, string id, RetrocorePlaces places, TimeSpan wait)
    {
        string folder = Path.GetDirectoryName(path) ?? "";
        string pc = PcId(places.LocalData);
        string unsaved = Path.Join(folder, FolderName);
        string? seen = Seen(unsaved);
        JsonObject? existing = Read(Path.Join(unsaved, FileName));
        bool leftAside = Directory.EnumerateDirectories(folder, $"{FolderName}.*.old").Any();
        if (Directory.Exists(unsaved))
        {
            // A folder there that is not this machine's copy, or whose unsaved.json cannot be read, as one still
            // arriving from another PC, is left as it is; so is a copy this PC has not taken.
            if (existing is null || RecoveryJournal.Text(existing, "id") != id) { return "foreign"; }
            if (Pending(existing, id, pc)) { return "pending"; }
        }

        // A journal set aside since this PC wrote or took the copy, here or moved aside by a mirror that did not end,
        // held what the copy may still hold, which this PC's journal has lost: the copy stays, and no copy of nothing
        // is written, until the set-aside journal is removed. Both times are this PC's.
        if ((existing is not null || leftAside)
            && RecoveryJournal.LastSetAside(id) is { } setAside
            && (RecoveryJournal.Shared(id) is not { } shared || setAside >= shared.When))
        {
            return "setAside";
        }

        // A machine this PC has no journal for has nothing of its own to copy.
        if (RecoveryJournal.LastWritten(id) is null) { return "unchanged"; }

        string journal = RecoveryJournal.FolderFor(id);
        long until = Environment.TickCount64 + (long)wait.TotalMilliseconds;
        while (!Clean(journal))
        {
            if (!RecoveryJournal.InUse(id)) { return "notClean"; }
            if (Environment.TickCount64 >= until) { return "running"; }
            Thread.Sleep(100);
        }

        List<string> problems = [];
        MediaReferences references = MediaReferences.For(path, places.Folders, problems);
        for (int attempt = 0; attempt < Tries; attempt++)
        {
            // A launch may have taken the journal since; what it keeps while it runs is not copied.
            if (!Clean(journal)) { return "running"; }
            if (RecoveryJournal.SettingAside(id)) { return "unreadable"; }
            byte[]? named = ReadJournal(journal);
            string revision = RecoveryJournal.RevisionOf(named);
            if (Disks(named) is not { } disks) { return "unreadable"; }

            // Nothing kept and no copy: nothing to say. A copy there is replaced by one naming nothing, so another PC
            // that took the media lets them go too.
            if (disks.Count == 0 && existing is null && !leftAside) { return "unchanged"; }

            if (existing is not null && Current(existing, id, revision)) { return "unchanged"; }
            if (disks.OfType<JsonObject>().Any(disk => RecoveryJournal.Text(disk, "file") is not { } snapshot
                || !RecoveryJournal.IsLeaf(snapshot)
                || !File.Exists(Path.Join(journal, "Media", snapshot))))
            {
                // A snapshot removed by a commit since journal.json was read, to be copied again; or one gone from the
                // journal, which no attempt finds.
                if (RecoveryJournal.RevisionOf(ReadJournal(journal)) == revision) { return "missing"; }
                continue;
            }

            string writing = $"{unsaved}.{Guid.NewGuid():N}.writing";
            try
            {
                JsonObject written = Copy(journal, writing, disks, references);
                written["id"] = id;
                written["writer"] = pc;
                written["revision"] = revision;
                written["base"] = RecoveryJournal.Shared(id)?.Revision;
                WriteDurably(Path.Join(writing, FileName), System.Text.Encoding.UTF8.GetBytes(written.ToJsonString(s_indented)));

                // A commit meanwhile may have removed a snapshot this copied, or named a newer one: start over.
                if (RecoveryJournal.RevisionOf(ReadJournal(journal)) != revision || !Clean(journal))
                {
                    Delete(writing);
                    continue;
                }

                if (!Replace(unsaved, writing, seen)) { return "changed"; }

                // Kept as this PC's only while the journal is still as it was copied, as a launch here may have taken
                // another copy into it meanwhile; else the next stop copies it again.
                if (RecoveryJournal.RevisionOf(ReadJournal(journal)) == revision)
                {
                    RecoveryJournal.Share(id, revision, revision);
                }

                return "mirrored";
            }
            catch (Exception exception) when (exception is FileNotFoundException or DirectoryNotFoundException)
            {
                // A snapshot removed by a commit after it was looked for.
                Delete(writing);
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
                "settings" => $"Retrocore's settings.json cannot be read, and may turn the {FolderName} folder off, so "
                    + "the machine's unsaved media are not copied into it.",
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
    ///  Makes a machine's journal from its <c>Unsaved\</c> folder when the copy there is another PC's that this PC has
    ///  not taken, as on a PC its folder was copied or synced to, so it starts with its unsaved media, changed.
    /// </summary>
    /// <param name="machineFile">The machine file's path.</param>
    /// <param name="id">The machine's id, which its <c>unsaved.json</c> must give.</param>
    /// <param name="references">The machine file's references, which find each disk's image on this PC.</param>
    /// <param name="localData">Local data, which keeps this PC's id.</param>
    /// <param name="problems">Where to say what was taken, or why it could not be.</param>
    /// <returns>Whether the journal was made from the copy.</returns>
    internal static bool Adopt(
        string machineFile,
        string id,
        MediaReferences references,
        string localData,
        List<string> problems)
    {
        try
        {
            lock (s_machines.GetOrAdd(id, _ => new Lock()))
            {
                return AdoptAlone(machineFile, id, references, localData, problems);
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            problems.Add($"The unsaved media in the {FolderName} folder are not taken: {exception.Message}");
            return false;
        }
    }

    // Makes a machine's journal from its Unsaved folder, as Adopt does, once no copy of the machine runs here.
    private static bool AdoptAlone(
        string machineFile,
        string id,
        MediaReferences references,
        string localData,
        List<string> problems)
    {
        // A machine in a git repository, or whose folder holds another machine file, is never copied, so a folder
        // there is not its copy.
        string path = Path.GetFullPath(machineFile);
        string folder = Path.GetDirectoryName(path) ?? "";
        string unsaved = Path.Join(folder, FolderName);
        if (Read(Path.Join(unsaved, FileName)) is not { } mirror) { return false; }
        if (MediaReferences.RepositoryOf(folder) is not null || Shared(folder, path))
        {
            if (RecoveryJournal.Text(mirror, "id") == id)
            {
                problems.Add($"The {FolderName} folder beside the machine is not taken, as the machine is in a git "
                    + "repository or its folder holds another machine file, which are never copied.");
            }

            return false;
        }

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

        if (!Pending(mirror, id, pc)) { return false; }

        // A session that has the journal, as one relaunching, decides nothing; the next launch looks again.
        if (RecoveryJournal.InUse(id))
        {
            problems.Add($"A session has the machine's recovery journal, so the unsaved media in its {FolderName} "
                + "folder are looked at again at its next launch.");

            return false;
        }

        string revision = RecoveryJournal.Text(mirror, "revision") ?? "";

        // Taken by a launch that ended before it kept so: kept now.
        try
        {
            if (RecoveryJournal.FinishTaking(id, revision)) { return true; }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            problems.Add($"The machine's unsaved media were taken from its {FolderName} folder, but this PC cannot "
                + $"yet note that they were: {exception.Message}");

            return true;
        }


        // Unsaved media this PC keeps are replaced only when they are those the copy came from, which the other PC
        // took and changed, saved or let go since.
        string? replacing = null;
        if (RecoveryJournal.Keeps(id))
        {
            if (RecoveryJournal.Text(mirror, "base") is not { } from
                || RecoveryJournal.Shared(id) is not { } shared
                || shared.Revision != from
                || RecoveryJournal.CurrentRevision(id) != shared.Journal)
            {
                problems.Add($"The {FolderName} folder holds unsaved media from another PC, but this PC's recovery "
                    + "journal keeps unsaved media for the machine that the copy did not come from, so they are left "
                    + "there; save or discard this PC's to take them.");

                return false;
            }

            replacing = shared.Journal;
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

        try
        {
            if (!RecoveryJournal.Adopt(id, disks, revision, path, replacing))
            {
                problems.Add($"The machine's recovery journal changed, is in use, has a crashed session's media or is "
                    + $"being set aside, so the unsaved media in its {FolderName} folder are not taken now.");

                return false;
            }

        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or JsonException or InvalidDataException)
        {
            problems.Add($"The unsaved media in {FolderName} cannot be taken into this PC's recovery journal: "
                + exception.Message);

            return false;
        }

        if (disks.Count != 0)
        {
            problems.Add($"The machine's unsaved media were taken from its {FolderName} folder.");
        }
        else if (replacing is not null)
        {
            problems.Add($"The machine's unsaved media were saved or let go on another PC, as its {FolderName} folder "
                + "says, so this PC lets go of its own.");
        }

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
        DiabloPack.SnapshotKind => "dsk",
        AtariDisk.SnapshotKind => "atr",
        AtariTape.SnapshotKind => "cas",
        "" => "bin",
        _ => Safe(RecoveryJournal.ExtensionOf(kind)),
    };

    /// <summary>
    ///  Gets this PC's id, which names the PC that wrote a copy: kept in local data, which is this PC's alone, and made
    ///  the first time it is asked for.
    /// </summary>
    /// <param name="localData">Local data.</param>
    /// <returns>The id.</returns>
    /// <exception cref="IOException">The id cannot be kept.</exception>
    /// <exception cref="UnauthorizedAccessException">The id cannot be kept.</exception>
    internal static string PcId(string localData)
    {
        string path = Path.Join(localData, PcFile);
        if (Kept(path) is { } id) { return id; }

        // Written whole and moved in, so no host reads half of it. One another host moved in first is that host's; one
        // there that still cannot be read, after a moment for a reader that holds it, is replaced, and the file says
        // which id won.
        Directory.CreateDirectory(localData);
        string temporary = $"{path}.{Guid.NewGuid():N}.tmp";
        try
        {
            File.WriteAllText(temporary, new JsonObject { ["id"] = $"{Guid.NewGuid():N}" }.ToJsonString());
            try
            {
                File.Move(temporary, path, overwrite: false);
            }
            catch (IOException) when (File.Exists(path))
            {
                for (int attempt = 0; attempt < 3 && Kept(path) is null; attempt++) { Thread.Sleep(100); }
                if (Kept(path) is null) { File.Move(temporary, path, overwrite: true); }
            }

            return Kept(path) ?? throw new IOException($"{path} cannot be read back.");
        }
        finally
        {
            try
            {
                File.Delete(temporary);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // A file of no use; the next id made leaves another.
            }
        }
    }

    // The id a pc.json keeps, or null when it keeps none that can be read.
    private static string? Kept(string path) => Read(path) is { } kept ? RecoveryJournal.Text(kept, "id") : null;

    // Whether a copy is of the journal as it is: one this PC wrote of it, or wrote or took when it was at it.
    private static bool Current(JsonObject mirror, string id, string revision) =>
        RecoveryJournal.Text(mirror, "revision") is { } copied
            && (copied == revision
                || (RecoveryJournal.Shared(id) is { } shared && shared.Revision == copied && shared.Journal == revision));

    // Whether a machine file's folder holds another machine file, so it is not the machine's own.
    private static bool Shared(string folder, string path)
    {
        try
        {
            EnumerationOptions options = new() { MatchCasing = MatchCasing.PlatformDefault };
            StringComparison comparison = OperatingSystem.IsWindows() || OperatingSystem.IsMacOS()
                ? StringComparison.OrdinalIgnoreCase
                : StringComparison.Ordinal;

            return Directory.EnumerateFiles(folder, "*" + MachineFile.Extension, options)
                .Any(other => !string.Equals(Path.GetFullPath(other), path, comparison));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return true;
        }
    }

    // Whether a copy is another PC's that this PC has not taken: the machine's, written by another PC, and not the one
    // this PC last wrote or took. No clock is compared, as two PCs' need not agree.
    private static bool Pending(JsonObject mirror, string id, string pc) =>
        RecoveryJournal.Text(mirror, "id") == id
            && RecoveryJournal.Text(mirror, "writer") != pc
            && RecoveryJournal.Text(mirror, "revision") is { } revision
            && RecoveryJournal.Shared(id)?.Revision != revision;

    // What a folder holds as it was looked at: its unsaved.json's writer and revision, empty for no folder, or null for
    // one whose unsaved.json cannot be read.
    private static string? Seen(string unsaved)
    {
        if (!Directory.Exists(unsaved)) { return ""; }
        return Read(Path.Join(unsaved, FileName)) is { } mirror
            ? $"{RecoveryJournal.Text(mirror, "writer")}/{RecoveryJournal.Text(mirror, "revision")}"
            : null;
    }

    // A copy's bytes, when its file is there and is the one its entry names by hash; else null.
    private static byte[]? CopyOf(string unsaved, JsonObject entry)
    {
        string? copy = RecoveryJournal.Text(entry, "file");
        if (copy is null || !RecoveryJournal.IsLeaf(copy) || RecoveryJournal.Text(entry, "copySha256") is not { } sha256)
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

    // Copies each disk's snapshot into the folder being written, named for its drive and image, and gives the entries
    // that name the copies with their hashes.
    private static JsonObject Copy(string journal, string writing, JsonArray disks, MediaReferences references)
    {
        Directory.CreateDirectory(writing);
        JsonArray entries = [];
        HashSet<string> names = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (JsonObject disk in disks.OfType<JsonObject>())
        {
            string snapshot = RecoveryJournal.Text(disk, "file") ?? "";
            if (!RecoveryJournal.IsLeaf(snapshot))
            {
                throw new FileNotFoundException("A snapshot the journal names is not one.", snapshot);
            }

            string name = Name(disk, names);
            string target = Path.Join(writing, name);
            JsonObject entry = (JsonObject)disk.DeepClone();
            entry["snapshotId"] = RecoveryJournal.SnapshotIdOf(disk);
            entry["file"] = name;
            using (FileStream from = File.OpenRead(Path.Join(journal, "Media", snapshot)))
            using (FileStream to = new(target, FileMode.CreateNew, FileAccess.Write))
            using (IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256))
            {
                // Hashed as written, and on the disk before the copy replaces the old one, so a power cut leaves one.
                byte[] buffer = new byte[81920];
                for (int read; (read = from.Read(buffer)) > 0;)
                {
                    to.Write(buffer.AsSpan(0, read));
                    hash.AppendData(buffer.AsSpan(0, read));
                }

                to.Flush(flushToDisk: true);
                entry["copySha256"] = Convert.ToHexStringLower(hash.GetHashAndReset());
            }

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

    // Puts a folder written in place of Unsaved: the old one is moved aside first and looked at again, and moved back
    // when it is not the one seen before, as one another PC synced in meanwhile, or when the new one cannot take its
    // place; so an error leaves one whole copy, and a process that ends between the two moves leaves the old one as
    // Unsaved.<guid>.old, which no launch takes.
    private static bool Replace(string unsaved, string replacement, string? seen)
    {
        string? aside = null;
        if (Directory.Exists(unsaved))
        {
            aside = $"{unsaved}.{Guid.NewGuid():N}.old";
            Directory.Move(unsaved, aside);
            if (Seen(aside) != seen)
            {
                Delete(replacement);
                MoveBack(aside, unsaved);
                return false;
            }
        }
        else if (seen != "")
        {
            Delete(replacement);
            return false;
        }

        try
        {
            Directory.Move(replacement, unsaved);
        }
        catch (IOException) when (aside is null && Directory.Exists(unsaved))
        {
            // One came meanwhile, as another host's copy or a sync's.
            Delete(replacement);
            return false;
        }
        catch
        {
            Delete(replacement);
            if (aside is not null) { MoveBack(aside, unsaved); }
            throw;
        }

        if (aside is not null) { Delete(aside); }
        return true;
    }

    // Moves a folder moved aside back as Unsaved, saying where it is when it cannot be, as when a sync made another.
    private static void MoveBack(string aside, string unsaved)
    {
        try
        {
            Directory.Move(aside, unsaved);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            throw new IOException($"The {FolderName} folder that was there is left in {aside}.", exception);
        }
    }

    // Writes a file and puts it on the disk.
    private static void WriteDurably(string path, byte[] bytes)
    {
        using FileStream stream = new(path, FileMode.CreateNew, FileAccess.Write);
        stream.Write(bytes);
        stream.Flush(flushToDisk: true);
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
