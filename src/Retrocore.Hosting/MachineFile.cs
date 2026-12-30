// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Project;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Hosting;

/// <summary>
///  A machine file, <c>*.machine.retrocore</c>: a machine described as JSON, which VS Code and Retrocore Desktop open
///  alike.
/// </summary>
/// <remarks>
///  <para>
///   The file gives the machine's id, name and description; its catalog machine, the settings that differ from their
///   defaults (<c>options</c>, by launch option), the library's title it was started from (<see cref="MachineTitle"/>) and what it runs (<c>run</c>), as a Start Machine setup has them; and
///   its cards, hardware settings and media, as <see cref="MachineConfiguration"/> captures them:
///  </para>
///  <code>
///   {
///     "format": 1,
///     "id": "0b7f…",
///     "name": "Apple IIe for Work",
///     "description": "ProDOS 2.4 with the 3.5 drive and a Mockingboard",
///     "machine": "apple2-iie-enhanced",
///     "title": { "library": "Masters", "id": "…", "release": "…" },
///     "options": { "sound": "mockingboard" },
///     "run": { "kind": "disk", "path": "C:\\Disks\\ProDOS.po" },
///     "cards": { "4": "mockingboard", "6": "diskII16" },
///     "settings": { "slot4": { "…": true } },
///     "media": { "disk1": { "path": "Disks/Work.po" }, "disk2": null },
///     "copies": [ { "path": "Disks/Work.po", "of": { "library": "Masters", "path": "Work.po", "sha256": "…" } } ]
///   }
///  </code>
///  <para>
///   The id is the machine's recovery id, so its journal and its built disks' histories carry on under it. A file
///   whose <c>format</c> is newer than this version's is read, and refused for writing (<see cref="IsReadOnly"/>).
///   What a later version writes and this one does not know is kept as it was when the file is written again: at the
///   top, inside <c>cards</c>, <c>settings</c> and <c>media</c> as long as <see cref="State"/> is the one read, and
///   inside <c>run</c> as long as it runs the same kind of thing from the same file. A run whose kind or file changes,
///   or that is taken out, keeps none of it once a save finds the file without it, even when it is put back. The file
///   is written atomically, and only when what it holds changes, however its text is laid out.
///  </para>
/// </remarks>
internal sealed partial class MachineFile
{
    /// <summary>
    ///  The format this version writes.
    /// </summary>
    internal const int CurrentFormat = 1;

    /// <summary>
    ///  The extension of a machine file's name.
    /// </summary>
    internal const string Extension = ".machine.retrocore";

    // Written for people to read: a name's apostrophe, or an ampersand in a path, is written as it is, not escaped.
    private static readonly JsonSerializerOptions s_indented = new()
    {
        WriteIndented = true,
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    };

    // Refuses an object that names a key twice, anywhere in the file, as JsonObject would throw for it later.
    private static readonly JsonDocumentOptions s_strict = new() { AllowDuplicateProperties = false };

    // The keys this version reads; any other is kept as it was read.
    private static readonly string[] s_stateParts = ["cards", "settings", "media", MachineHome.Key, RecoveryJournal.BlankReplacementsKey];
    private static readonly string[] s_keys = ["format", "id", "name", "description", "machine", MachineTitle.Key, LaunchedGame.Key, "options", "run", .. s_stateParts];

    // The file as it was last read or written, for the keys this version does not know.
    private JsonObject _read;

    private string _name;

    private MachineFile(JsonObject read, int format, string id, string name, string machine)
    {
        _read = read;
        _name = name;
        Format = format;
        Id = id;
        Machine = machine;
    }

    /// <summary>
    ///  Gets the format the file was read in, or this version's for a new one.
    /// </summary>
    internal int Format { get; }

    /// <summary>
    ///  Gets whether the file is of a newer format than this version writes, so it is read but not written.
    /// </summary>
    internal bool IsReadOnly => Format > CurrentFormat;

    /// <summary>
    ///  Gets the machine's id, which is its recovery id: ASCII letters, digits, <c>-</c> and <c>_</c>, at most 64.
    /// </summary>
    internal string Id { get; }

    /// <summary>
    ///  Gets or sets the machine's name.
    /// </summary>
    /// <exception cref="ArgumentException">The name is empty or only spaces.</exception>
    internal string Name
    {
        get => _name;
        set
        {
            ArgumentException.ThrowIfNullOrWhiteSpace(value);
            _name = value;
        }
    }

    /// <summary>
    ///  Gets or sets what the machine is for, or null.
    /// </summary>
    internal string? Description { get; set; }

    /// <summary>
    ///  Gets or sets the catalog machine (<see cref="CatalogMachine"/>), such as <c>apple2-iie-enhanced</c>.
    /// </summary>
    internal string Machine { get; set; }

    /// <summary>
    ///  Gets or sets the library's title the machine was started from, or null for none.
    /// </summary>
    internal MachineTitle? Title { get; set; }

    /// <summary>
    ///  Gets or sets the game a launcher started the machine for, or null for none.
    /// </summary>
    internal LaunchedGame? Launched { get; set; }

    /// <summary>
    ///  Gets or sets the machine's settings that differ from their defaults, by launch option, or null for none.
    /// </summary>
    internal JsonObject? Options { get; set; }

    /// <summary>
    ///  Gets or sets what the machine runs, or null for a machine that runs nothing.
    /// </summary>
    internal MachineRun? Run { get; set; }

    /// <summary>
    ///  Gets or sets the machine's cards, hardware settings and media, as <see cref="MachineConfiguration.Capture"/>
    ///  gives them and a launch's <c>machineState</c> takes them, or null when the file records none, so the machine is
    ///  as its launch builds it.
    /// </summary>
    internal JsonObject? State { get; set; }

    /// <summary>
    ///  Makes a new machine, with an id of its own.
    /// </summary>
    /// <param name="name">Its name.</param>
    /// <param name="machine">Its catalog machine.</param>
    /// <returns>The machine, not yet written.</returns>
    /// <exception cref="ArgumentException">
    ///  The name is empty or only spaces, or the catalog has no such machine.
    /// </exception>
    internal static MachineFile Create(string name, string machine) => Create(name, machine, Guid.NewGuid().ToString("D"));

    /// <summary>
    ///  Makes a new machine with a given id, as a machine saved from a launch configuration or a quick start keeps the
    ///  recovery id it had.
    /// </summary>
    /// <param name="name">Its name.</param>
    /// <param name="machine">Its catalog machine.</param>
    /// <param name="id">Its id.</param>
    /// <returns>The machine, not yet written.</returns>
    /// <exception cref="ArgumentException">
    ///  The name is empty or only spaces, the catalog has no such machine, or the id is not one a journal takes.
    /// </exception>
    internal static MachineFile Create(string name, string machine, string id)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        if (CatalogMachine.Find(machine) is null)
        {
            throw new ArgumentException($"There is no machine '{machine}'.", nameof(machine));
        }

        if (!RecoveryJournal.IsId(id))
        {
            throw new ArgumentException("A machine's id is letters, digits, - and _, at most 64.", nameof(id));
        }

        return new MachineFile([], CurrentFormat, id, name, machine);
    }

    /// <summary>
    ///  Reads a machine file.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The machine.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file is not JSON, names a key twice in an object, or is not a machine file this version can read.
    /// </exception>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read.</exception>
    internal static MachineFile Read(string path)
    {
        try
        {
            return Parse(File.ReadAllText(path));
        }
        catch (InvalidDataException exception)
        {
            throw new InvalidDataException($"{path}: {exception.Message}", exception);
        }
    }

    /// <summary>
    ///  Reads a machine file's text.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The machine.</returns>
    /// <exception cref="InvalidDataException">
    ///  The text is not JSON, names a key twice in an object, or is not a machine file this version can read.
    /// </exception>
    internal static MachineFile Parse(string text)
    {
        JsonObject read;
        try
        {
            read = JsonNode.Parse(text, documentOptions: s_strict) as JsonObject
                ?? throw new InvalidDataException("A machine file is a JSON object.");
        }
        catch (JsonException exception)
        {
            throw new InvalidDataException($"It is not JSON: {exception.Message}", exception);
        }

        int format = read["format"] is JsonValue formatValue && formatValue.TryGetValue(out int number) && number >= 1
            ? number
            : throw new InvalidDataException("format must be a whole number, 1 or more.");

        string id = Text(read, "id") ?? throw new InvalidDataException("It has no id.");
        if (!RecoveryJournal.IsId(id))
        {
            throw new InvalidDataException("id must be letters, digits, - and _, at most 64.");
        }

        string name = Text(read, "name") ?? "";
        if (string.IsNullOrWhiteSpace(name))
        {
            throw new InvalidDataException("It has no name.");
        }

        string machine = Text(read, "machine") ?? throw new InvalidDataException("It has no machine.");
        MachineFile file = new(read, format, id, name, machine)
        {
            Description = Text(read, "description"),
            Title = MachineTitle.Read(read[MachineTitle.Key]),
            Launched = LaunchedGame.Read(read[LaunchedGame.Key]),
            Options = Object(read, "options"),
            Run = Object(read, "run") is { } run ? MachineRun.Read(run, strict: format <= CurrentFormat) : null,
        };

        JsonObject state = [];
        foreach (string part in s_stateParts)
        {
            JsonNode? value = part == MachineHome.Key ? Array(read, part) : Object(read, part);
            if (value is not null) { state[part] = value.DeepClone(); }
        }

        if (state.Count != 0) { file.State = state; }
        if (file.Options is not null) { file.Options = (JsonObject)file.Options.DeepClone(); }
        return file;
    }

    /// <summary>
    ///  Gets the file's text as this version writes it: the keys it knows in their order, then what the file had when it
    ///  was last read or written and this version does not know.
    /// </summary>
    /// <returns>The text.</returns>
    internal string ToText() => ToJson().ToJsonString(s_indented);

    /// <summary>
    ///  Gets the same machine data as <see cref="ToText"/>, without serializing and parsing it for library entries.
    /// </summary>
    /// <returns>The machine's data as a new object.</returns>
    internal JsonObject ToJson()
    {
        JsonObject root = new()
        {
            ["format"] = CurrentFormat,
            ["id"] = Id,
            ["name"] = Name,
        };

        if (Description is not null) { root["description"] = Description; }
        root["machine"] = Machine;

        // What the file has stays as it is, with what a later version wrote in it: a machine's title never changes.
        if ((_read[MachineTitle.Key]?.DeepClone() ?? Title?.ToJson()) is { } title) { root[MachineTitle.Key] = title; }
        if (Launched is not null) { root[LaunchedGame.Key] = Launched.ToJson(); }
        if (Options is { Count: > 0 }) { root["options"] = Options.DeepClone(); }
        if (Run is not null) { root["run"] = RunToJson(Run); }
        foreach (string part in s_stateParts)
        {
            if (State?[part] is { } value) { root[part] = value.DeepClone(); }
        }

        foreach ((string key, JsonNode? value) in _read)
        {
            if (!s_keys.Contains(key)) { root[key] = value?.DeepClone(); }
        }

        return root;
    }

    // The run as it is written, keeping what a later version wrote in the run the file last had while it runs the same
    // kind of thing from the same file, so nothing said of an old file, such as its hash, follows a new one.
    private JsonObject RunToJson(MachineRun run)
    {
        JsonObject written = run.ToJson();
        if (_read["run"] is JsonObject read && (string?)read["kind"] == run.Kind && (string?)read["path"] == run.Path)
        {
            foreach ((string key, JsonNode? value) in read)
            {
                if (!written.ContainsKey(key) && key is not ("path" or "basicDisk" or "basicTape" or "basicModule" or "basicImage" or "dos"))
                {
                    written[key] = value?.DeepClone();
                }
            }
        }

        return written;
    }

    /// <summary>
    ///  Writes the machine file atomically, when what it holds differs from what the file has: a machine's file is
    ///  rewritten only when its configuration changes, never by running it.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Whether it was written.</returns>
    /// <exception cref="InvalidOperationException">The file is of a newer format than this version writes.</exception>
    /// <exception cref="IOException">The file cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal bool Save(string path)
    {
        if (IsReadOnly)
        {
            throw new InvalidOperationException(
                $"{Path.GetFileName(path)} is of a newer format ({Format}) than this version of Retrocore writes ({CurrentFormat}), so it is only read.");
        }

        string text = ToText();
        JsonObject written = JsonNode.Parse(text) as JsonObject ?? [];

        // Once the file is as written, whether this save wrote it or found it so, what it no longer has is gone, so a run
        // put back later does not bring it back; a save that fails changes nothing.
        if (Holds(path, written))
        {
            _read = written;
            return false;
        }

        AtomicFile.WriteAllText(path, text);
        _read = written;
        return true;
    }

    // Whether a file already holds what would be written, however its text is laid out: another system's line endings,
    // or a hand's own spacing and order, is no change, so a file shared between systems is not written back and forth.
    private static bool Holds(string path, JsonNode written)
    {
        if (!File.Exists(path)) { return false; }
        try
        {
            return JsonNode.DeepEquals(JsonNode.Parse(File.ReadAllText(path), documentOptions: s_strict), written);
        }
        catch (JsonException)
        {
            return false;
        }
    }

    /// <summary>
    ///  Gets the launch options that start the machine, as the extension's Start Machine makes them for a setup: its
    ///  catalog machine's, then its options, then its run; with its name, its id as the <c>recoveryId</c>, and its
    ///  cards, settings and media as the <c>machineState</c>. The variables a machine file's paths can hold are put in,
    ///  as VS Code puts them in a launch: <c>${workspaceFolder}</c>, <c>${workspaceFolderBasename}</c>,
    ///  <c>${userHome}</c> and <c>${env:NAME}</c>; any other is left as it is. The launch's <c>type</c> and
    ///  <c>request</c>, which VS Code reads and the debug host does not, are not added.
    /// </summary>
    /// <param name="folders">The user's folders and variables, for <c>${userHome}</c> and <c>${env:NAME}</c>.</param>
    /// <param name="workspaceFolder">The workspace's folder, or null when there is none.</param>
    /// <param name="withRun">
    ///  Whether to give the file's <see cref="Run"/>: a project launch leaves it out, its target's build giving what
    ///  runs.
    /// </param>
    /// <returns>The launch options.</returns>
    /// <exception cref="InvalidDataException">
    ///  The catalog has no such machine, or the run is not one this version can make: of a kind it does not know, as a
    ///  newer version's may be, without a file, or with a DOS other than 3.2.
    /// </exception>
    internal JsonObject Launch(PlaceFolders folders, string? workspaceFolder, bool withRun = true)
    {
        CatalogMachine machine = CatalogMachine.Find(Machine)
            ?? throw new InvalidDataException($"There is no machine '{Machine}': it may be one a newer version of Retrocore has.");

        JsonObject launch = new() { ["name"] = Name, ["machine"] = machine.Machine };
        if (machine.Model is { } model) { launch["model"] = model; }
        if (machine.Rom is { } rom) { launch["rom"] = rom; }
        // A machine is started, not debugged, unless its run is a program to debug; a project launch, without the run,
        // stops at the entry as the launch says, or by default.
        if (withRun) { launch["stopOnEntry"] = false; }
        foreach ((string key, JsonNode? value) in Options ?? [])
        {
            launch[key] = value?.DeepClone();
        }

        if (withRun) { Run?.Apply(machine, launch); }
        launch["recoveryId"] = Id;
        if (State is not null) { launch["machineState"] = State.DeepClone(); }
        return (JsonObject)Substitute(launch, folders, workspaceFolder);
    }

    /// <summary>
    ///  Takes the machine's cards, hardware settings and media as a running or off machine captures them
    ///  (<see cref="MachineConfiguration.Capture"/>), keeping what the file says of each where it is the same: a
    ///  drive's entry whose image, found as its reference says (<see cref="MediaReferences"/>), is the captured one stays
    ///  as written, with its variables and what a later version wrote in it, taking the captured lock in place of its
    ///  lock or an older file's <c>writeProtected</c>, and the image's hash now when it is in a library; and so do cards
    ///  and settings that are the same. A drive's new image is referred to as <see cref="MediaReferences.Refer"/> says.
    ///  A drive's entry whose image cannot be found now also stays, though the machine has the drive empty or did not
    ///  capture it, as the machine could not have put it in: the image may be on a drive not plugged in, in a library
    ///  not on this PC, or on another computer.
    /// </summary>
    /// <param name="captured">The captured configuration.</param>
    /// <param name="folders">The user's folders and variables, as <see cref="Launch"/> takes them.</param>
    /// <param name="workspaceFolder">The workspace's folder, as <see cref="Launch"/> takes it.</param>
    /// <param name="references">
    ///  How the file refers to its images, or null to take each image by its full path, as captured.
    /// </param>
    internal void TakeState(JsonObject captured, PlaceFolders folders, string? workspaceFolder, MediaReferences? references = null)
    {
        JsonObject state = [];
        foreach ((string part, JsonNode? value) in captured)
        {
            JsonNode? was = State?[part];
            if (part == "media" && value is JsonObject media)
            {
                JsonObject wasMedia = was as JsonObject ?? [];
                JsonObject drives = [];
                foreach ((string drive, JsonNode? entry) in media)
                {
                    JsonNode? wasEntry = wasMedia[drive];
                    drives[drive] = entry is null && Unfound(wasEntry, folders, workspaceFolder, references)
                        ? wasEntry?.DeepClone()
                        : Medium(wasEntry, entry, folders, workspaceFolder, references);
                }

                // A drive the machine did not capture holds a medium it cannot put back, or is gone with its card.
                foreach ((string drive, JsonNode? wasEntry) in wasMedia)
                {
                    if (!drives.ContainsKey(drive) && Unfound(wasEntry, folders, workspaceFolder, references))
                    {
                        drives[drive] = wasEntry?.DeepClone();
                    }
                }

                state[part] = drives;
            }
            else
            {
                bool same = was is not null && JsonNode.DeepEquals(Substitute(was.DeepClone(), folders, workspaceFolder), value);
                state[part] = same ? was?.DeepClone() : value?.DeepClone();
            }
        }

        // The copies the machine has stay known when a client that does not know of them gives its state.
        if (!state.ContainsKey(MachineHome.Key) && State?[MachineHome.Key] is { } copies)
        {
            state[MachineHome.Key] = copies.DeepClone();
        }

        State = state;
    }

    /// <summary>
    ///  Puts in each drive's image where it is, as a launch gives it: each entry's path, its variables put in, found as
    ///  its reference says; and an image found elsewhere in its library by its hash is given its new path in the file's
    ///  own entry.
    /// </summary>
    /// <param name="launch">
    ///  The launch options <see cref="Launch"/> gave, whose <c>machineState</c> this changes.
    /// </param>
    /// <param name="references">How the file refers to its images.</param>
    /// <param name="problems">
    ///  Where to say an image that cannot be found; its drive is left out of the launch, so it is as the launch gives
    ///  it.
    /// </param>
    /// <returns>
    ///  The drives whose image was found by its hash, whose entries in the file changed, so it is to be written.
    /// </returns>
    internal List<string> PlaceMedia(JsonObject launch, MediaReferences references, List<string> problems)
    {
        List<string> moved = [];
        if (launch["machineState"]?["media"] is not JsonObject media) { return moved; }
        foreach (string drive in media.Select(pair => pair.Key).ToList())
        {
            if (media[drive] is not JsonObject entry) { continue; }
            MediumPlace place = references.Resolve(entry);
            if (place.Path is null)
            {
                if (place.Problem is not null)
                {
                    media.Remove(drive);
                    problems.Add($"{drive}: {place.Problem}");
                }

                continue;
            }

            // A drive has the unpacked copy of a compressed image.
            entry["path"] = PackedImage.IsCompressed(place.Path) ? ArchivedImages.InDrive(place.Path) : place.Path;
            entry.Remove("library");
            entry.Remove("sha256");
            if (place.Moved is { } inside && State?["media"]?[drive] is JsonObject own)
            {
                own["path"] = inside;
                moved.Add(drive);
                problems.Add($"{drive}: its image was not at its path in its library, and was found by its hash at {inside}.");
            }
        }

        return moved;
    }

    // A drive's entry as it goes in the file: the file's own, with the captured lock and no older writeProtected, when
    // its image is the captured one; otherwise a captured image's full path as the references refer to it, and an entry
    // that is already a reference as it is given.
    private static JsonNode? Medium(JsonNode? was, JsonNode? captured, PlaceFolders folders, string? workspaceFolder, MediaReferences? references)
    {
        if (captured is not JsonObject entry) { return captured?.DeepClone(); }
        JsonNode? path = was is JsonObject wasEntry ? PathOf(wasEntry, folders, workspaceFolder, references) : null;
        JsonObject kept;
        if (was is JsonObject wasObject && SamePath(path, entry["path"]))
        {
            kept = (JsonObject)wasObject.DeepClone();
            // An older file's writeProtected, which a missing lock falls back to, goes with the lock it stood for.
            kept.Remove("writeProtected");

            // A save changes an image in a library, and its hash with it.
            if (MediaReferences.InLibrary(kept)
                && path is JsonValue full
                && full.TryGetValue(out string? image)
                && ImageHashes.Of(image) is { } sha256)
            {
                kept["sha256"] = sha256;
            }
        }
        else if (references is not null
            && !MediaReferences.InLibrary(entry)
            && entry["path"] is JsonValue capturedPath
            && capturedPath.TryGetValue(out string? image)
            && System.IO.Path.IsPathFullyQualified(image))
        {
            kept = references.Refer(image);

            // One that is gone from its library keeps the hash that finds it again.
            if (was is JsonObject before
                && MediaReferences.InLibrary(kept)
                && kept["sha256"] is null
                && before["sha256"] is { } hash
                && JsonNode.DeepEquals(before["library"], kept["library"])
                && JsonNode.DeepEquals(before["path"], kept["path"]))
            {
                kept["sha256"] = hash.DeepClone();
            }
        }
        else
        {
            return entry.DeepClone();
        }

        // The captured lock is given only where it is not the medium's own.
        if (entry["lock"] is { } locked)
        {
            kept["lock"] = locked.DeepClone();
        }
        else
        {
            kept.Remove("lock");
        }

        return kept;
    }

    // The path a drive's entry names, its variables put in and found as its reference says without searching a library,
    // or as given without references.
    private static JsonNode? PathOf(JsonObject entry, PlaceFolders folders, string? workspaceFolder, MediaReferences? references)
    {
        if (entry["path"] is not { } given) { return null; }
        JsonNode substituted = Substitute(given.DeepClone(), folders, workspaceFolder);
        if (references is null) { return substituted; }
        JsonObject resolving = (JsonObject)entry.DeepClone();
        resolving["path"] = substituted;
        return references.Resolve(resolving, search: false).Path is { } found ? JsonValue.Create(found) : substituted;
    }

    // Whether two paths name one file as the system compares file names, so that a path written with / in a file
    // shared with Windows is the path the machine captured there.
    private static bool SamePath(JsonNode? was, JsonNode? captured)
    {
        string? wasPath = was is JsonValue wasValue && wasValue.TryGetValue(out string? wasText) ? wasText : null;
        string? capturedPath = captured is JsonValue capturedValue && capturedValue.TryGetValue(out string? capturedText)
            ? capturedText
            : null;

        if (wasPath is null || capturedPath is null) { return JsonNode.DeepEquals(was, captured); }
        if (!Path.IsPathFullyQualified(wasPath) || !Path.IsPathFullyQualified(capturedPath))
        {
            return wasPath == capturedPath;
        }

        try
        {
            return string.Equals(Path.GetFullPath(wasPath), Path.GetFullPath(capturedPath), LaunchMedia.PathComparison);
        }
        catch (ArgumentException)
        {
            // A path no file can have, written into the file by hand.
            return false;
        }
    }

    // Whether a drive's entry as the file has it names an image that cannot be found now: one whose path, with its
    // variables put in and found as its reference says, is not a full path, or not a file or folder that is there.
    private static bool Unfound(JsonNode? was, PlaceFolders folders, string? workspaceFolder, MediaReferences? references)
    {
        if (was is not JsonObject { } entry || entry["path"] is null) { return false; }
        string? path = PathOf(entry, folders, workspaceFolder, references) is JsonValue value
            && value.TryGetValue(out string? text)
                ? text
                : null;

        if (references is not null && MediaReferences.InLibrary(entry) && path is not null && MediaReferences.IsRelative(path))
        {
            // A library not on this PC, or an image no longer at its path in it.
            return true;
        }

        return path is null
            || !Path.IsPathFullyQualified(path)
            || !(File.Exists(path) || Directory.Exists(path));
    }

    /// <summary>
    ///  Gets a copy of a value from a machine file with its variables put in, as a launch from the file has them.
    /// </summary>
    /// <param name="node">The value.</param>
    /// <param name="folders">The user's folders and variables.</param>
    /// <param name="workspaceFolder">What <c>${workspaceFolder}</c> stands for, or null to leave it.</param>
    /// <returns>The copy.</returns>
    internal static JsonNode WithVariables(JsonNode node, PlaceFolders folders, string? workspaceFolder) =>
        Substitute(node.DeepClone(), folders, workspaceFolder);

    // Puts the variables in every text in a value, in place: a text is a value of its own, so it is replaced.
    private static JsonNode Substitute(JsonNode node, PlaceFolders folders, string? workspaceFolder)
    {
        switch (node)
        {
            case JsonObject value:
                foreach (string key in value.Select(pair => pair.Key).ToList())
                {
                    // What a file has typed into the machine is not told of this computer.
                    if (key != StartupScript.Option && value[key] is { } item)
                    {
                        value[key] = Substitute(item, folders, workspaceFolder);
                    }
                }

                return value;
            case JsonArray list:
                for (int index = 0; index < list.Count; index++)
                {
                    // An array, unlike an object, doesn't take an item it already has.
                    if (list[index] is { } item
                        && Substitute(item, folders, workspaceFolder) is { } substituted
                        && substituted != item)
                    {
                        list[index] = substituted;
                    }
                }

                return list;
            case JsonValue text when text.TryGetValue(out string? value):
                return JsonValue.Create(Variable().Replace(value, match => Resolve(match, folders, workspaceFolder)));
            default:
                return node;
        }
    }

    // A variable's value, or the variable as it is when it is not one this puts in.
    private static string Resolve(Match match, PlaceFolders folders, string? workspaceFolder)
    {
        string name = match.Groups["name"].Value;
        if (name == "workspaceFolder" && workspaceFolder is not null) { return workspaceFolder; }
        if (name == "workspaceFolderBasename" && workspaceFolder is not null)
        {
            // As the extension has it (launchVariables.ts, resolveVariables): the text after the last separator,
            // either one, on any system, so a folder given with a separator at its end has none.
            return workspaceFolder.Split('/', '\\')[^1];
        }

        if (name == "userHome") { return folders.UserProfile; }
        return name.StartsWith("env:", StringComparison.Ordinal) ? folders.Variable(name[4..]) ?? "" : match.Value;
    }

    // A key's text, or null when it has none.
    private static string? Text(JsonObject read, string name) => read[name] switch
    {
        null => null,
        JsonValue value when value.TryGetValue(out string? text) => text,
        _ => throw new InvalidDataException($"{name} must be text."),
    };

    // A key's object, or null when it has none.
    private static JsonObject? Object(JsonObject read, string name) => read[name] switch
    {
        null => null,
        JsonObject value => value,
        _ => throw new InvalidDataException($"{name} must be an object."),
    };

    private static JsonArray? Array(JsonObject read, string key) => read[key] switch
    {
        null => null,
        JsonArray value => value,
        _ => throw new InvalidDataException($"{key} must be an array."),
    };

    [GeneratedRegex(@"\$\{(?<name>[^}]+)\}")]
    private static partial Regex Variable();
}
