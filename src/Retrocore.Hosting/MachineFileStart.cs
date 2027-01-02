// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A launch from a machine file: the launch options it starts with, the file, and whether the machine may write it.
/// </summary>
/// <param name="Arguments">
///  The launch options: the machine file's (<see cref="MachineFile.Launch"/>), with the launch's own over them and its
///  <c>machineFile</c> as the full path.
/// </param>
/// <param name="File">The machine file as it was read for the launch.</param>
/// <param name="Path">The machine file's full path.</param>
/// <param name="WorkspaceFolder">The workspace's folder the launch gave, for the file's variables; or null.</param>
/// <param name="Overrides">
///  The launch's options that shape the machine other than its file does, which win for this launch only; while there
///  are any, the machine does not write the file, so nothing they bring is kept.
/// </param>
/// <param name="References">How the file refers to its images, and the libraries on this PC.</param>
/// <param name="Problems">
///  What the launch is to say: images that cannot be found, whose drives are as the launch gives them, an image found
///  again by its hash, and libraries that cannot be read.
/// </param>
internal sealed record MachineFileStart(
    JsonObject Arguments,
    MachineFile File,
    string Path,
    string? WorkspaceFolder,
    IReadOnlyList<string> Overrides,
    MediaReferences References,
    IReadOnlyList<string> Problems)
{
    // The launch's options of its own, which say where the file is rather than what the machine is.
    private static readonly string[] s_own = ["machineFile", "workspaceFolder"];

    // The launch's options that give a program to debug.
    private static readonly string[] s_programs = ["source", "program", "basic", "basicSource", "executable", "bcpl", "forth"];

    // The launch's options that do not shape the machine's cards and media: the debugger's, the extension's own (its
    // media speeds, and what started it), VS Code's, how fast and how the machine runs and looks, and what it runs. Any other the
    // launch gives another value for than its file's launch does is an override, whether or not the file gives it: a
    // launch's sound, say, can add a card the file would then keep.
    private static readonly HashSet<string> s_debugger =
    [
        "type", "request", "name", "stopOnEntry", "noDebug", "logpointLimit", "debugHost", "hints", "checkContracts",
        "checkUses", "memoryGuard", "breakpoints", "sdkRoms", "project", "target", "recoveryId", "source", "program", "debugFile",
        "basic", "basicSource", "executable", "forth", "run", "dialect", "linkerConfiguration", "loadAddress", "entryAddress",
        "preLaunchTask", "postDebugTask", "presentation", "internalConsoleOptions", "debugServer",
        "suppressMultipleSessionWarning", "retrocoreTarget", "retrocoreOrigin", "mediaSpeedDefaults", "printSpeed",
        "speed", "ioMode", "textOnly", "bootSeconds", "screen", "hiresColors", "tapeSpeed", "diskSpeed", "fastCassette", "fastDisk",
        "pasteSpeed", StartupScript.Option,
        "command", "commandLine", "programFiles"
    ];

    /// <summary>
    ///  Gets whether the machine writes its file as its cards and media change: when the file is of a format this
    ///  version writes and the launch overrides none of its settings.
    /// </summary>
    internal bool Writes => !File.IsReadOnly && Overrides.Count == 0;

    /// <summary>
    ///  Gets the machine's own folder, for its copies of archives' disks, or null when it does not write its file, which
    ///  could then not name them, or its folder is itself in an archive or a read-only library.
    /// </summary>
    internal MachineHome? Home { get; } =
        File.IsReadOnly || Overrides.Count != 0 || MediaLibraries.TakesNothing(Path)
            ? null
            : new MachineHome(System.IO.Path.GetDirectoryName(Path) ?? Path, File.State);

    /// <summary>
    ///  Gets whether a launch gives a program to run on the machine, in place of what the machine starts with.
    /// </summary>
    /// <param name="args">The launch's own arguments.</param>
    /// <returns>True when it does.</returns>
    internal static bool GivesProgram(JsonObject args) => s_programs.Any(key => args[key] is not null);

    /// <summary>
    ///  Starts a launch that gives <c>machineFile</c>: reads the file and puts the launch's own options over the
    ///  file's, and, for a launch that writes the file, writes into it where an image no longer at its path in its
    ///  library was found by its hash. The launch adds the debugger's options, such as <c>stopOnEntry</c> and a <c>source</c>; an option that
    ///  shapes the machine other than the file's launch does, such as a <c>sound</c> or <c>disks</c>, wins for this
    ///  launch only. A project launch leaves out the file's run, its target's build giving what runs.
    /// </summary>
    /// <param name="args">
    ///  The launch's arguments: <c>machineFile</c>, the file, relative to <c>workspaceFolder</c> when it is not a full
    ///  path, and <c>workspaceFolder</c>, the folder <c>${workspaceFolder}</c> in the file stands for.
    /// </param>
    /// <param name="folders">The user's folders and variables, for the file's variables.</param>
    /// <param name="project">Whether the launch is a project target's, which its build has prepared.</param>
    /// <returns>The launch.</returns>
    /// <exception cref="ArgumentException">
    ///  The file cannot be read or launched, or the launch gives a <c>machine</c> other than the file's, a
    ///  <c>recoveryId</c> other than its id, or a <c>machineState</c>, which the file keeps itself.
    /// </exception>
    internal static MachineFileStart From(JsonObject args, PlaceFolders folders, bool project = false)
    {
        string given = args.String("machineFile") ?? throw new ArgumentException("machineFile is the machine file to launch.");
        string? workspace = args.String("workspaceFolder");
        string path = System.IO.Path.IsPathFullyQualified(given)
            ? given
            : System.IO.Path.GetFullPath(given, workspace ?? Environment.CurrentDirectory);

        MachineFile file;
        JsonObject launch;
        List<string> problems = [];
        MediaReferences references;
        try
        {
            file = MachineFile.Read(path);
            launch = file.Launch(folders, workspace, withRun: !project);
            LaunchMedia.Place(launch, System.IO.Path.GetDirectoryName(path) ?? path, workspace);
            references = MediaReferences.For(path, folders, problems);
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            throw new ArgumentException($"The machine file cannot be launched: {exception.Message}", exception);
        }

        List<string> moved = file.PlaceMedia(launch, references, problems);

        if (args.String("machine") is { } machine && machine != launch.String("machine"))
        {
            throw new ArgumentException(
                $"The launch gives machine '{machine}', but its machine file is a '{launch.String("machine")}' ({file.Machine}); leave machine out, or give the same, or for a project target, change the target's machine to the file's.");
        }

        if (args.String("recoveryId") is { } recoveryId && recoveryId != file.Id)
        {
            throw new ArgumentException(
                $"The launch gives recoveryId '{recoveryId}', but its machine file's id, which is its recovery id, is '{file.Id}'; leave recoveryId out.");
        }

        if (args.ContainsKey("machineState"))
        {
            throw new ArgumentException("A machine file keeps its own cards and media, so its launch cannot give machineState.");
        }

        List<string> overrides = [];
        foreach ((string key, JsonNode? value) in args)
        {
            if (s_own.Contains(key)) { continue; }
            bool shapes = !s_debugger.Contains(key) && !key.StartsWith("__", StringComparison.Ordinal);
            if (shapes && !JsonNode.DeepEquals(launch[key], value)) { overrides.Add(key); }
            launch[key] = value?.DeepClone();
        }

        // A launch that gives a program to debug stops at its entry, unless it says otherwise, as any launch does.
        if (!args.ContainsKey("stopOnEntry") && GivesProgram(args))
        {
            launch.Remove("stopOnEntry");
        }

        launch["machineFile"] = path;
        MachineFileStart start = new(launch, file, path, workspace, overrides, references, problems);

        // An image found again in its library by its hash is written into the file at once, so the next launch finds it
        // by its path; once the launch is known to be one, and only by a launch that writes the file.
        if (moved.Count != 0)
        {
            string name = System.IO.Path.GetFileName(path);
            if (start.NotWritten() is not null)
            {
                // The host says once why the file is not written.
                problems.Add($"Where it was found is not kept in {name}.");
            }
            else
            {
                try
                {
                    start.KeepFound(file, moved);
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    problems.Add($"Where it was found is not kept in {name}: {exception.Message}");
                }
            }
        }

        start.SeeLibraryImages();
        return start;
    }

    // The length and time of each library image the launch put in, by its full path, as last seen.
    private readonly Dictionary<string, (long Length, DateTime Written)?> _libraryImages = [];
    private JsonObject? _expectedState = File.State;

    /// <summary>
    ///  Takes the file's state as this launch has it, after the machine's own session changed it in the file itself.
    /// </summary>
    /// <param name="state">The state now in the file.</param>
    internal void Expect(JsonObject? state) => _expectedState = state;

    /// <summary>
    ///  Gets whether an image in a library the machine was launched with was written since the file last kept its
    ///  hash, as by a save, so the file is to keep its new hash though the machine's configuration is the same.
    /// </summary>
    /// <returns>Whether one was.</returns>
    internal bool LibraryImagesChanged() => LibraryImages(see: false);

    // Records the library images' lengths and times as the file keeps them.
    private void SeeLibraryImages() => LibraryImages(see: true);

    // Whether a library image changed since it was seen, and, when asked, sees each as it is now.
    private bool LibraryImages(bool see)
    {
        bool changed = false;
        foreach ((string drive, JsonNode? entry) in File.State?["media"] as JsonObject ?? [])
        {
            if (!MediaReferences.InLibrary(entry)
                || Arguments["machineState"]?["media"]?[drive]?["path"] is not JsonValue value
                || !value.TryGetValue(out string? image))
            {
                continue;
            }

            (long, DateTime)? stamp = ImageHashes.Stamp(image);
            if (_libraryImages.TryGetValue(image, out (long, DateTime)? seen) && seen != stamp) { changed = true; }
            if (see) { _libraryImages[image] = stamp; }
        }

        return changed;
    }

    /// <summary>
    ///  Takes the machine's cards, hardware settings and media, as it captures them, into its file and writes it, when
    ///  the machine <see cref="Writes"/> it and they changed. The file is read again first, so what else was changed in
    ///  it since the launch, such as its name or options, stays.
    /// </summary>
    /// <param name="captured">The machine's configuration (<see cref="MachineConfiguration.Capture"/>).</param>
    /// <param name="folders">The user's folders and variables, for the file's variables.</param>
    /// <param name="requireSameState">
    ///  Whether to refuse to replace media state that changed since this request read it.
    /// </param>
    /// <returns>Whether the file was written.</returns>
    /// <exception cref="IOException">
    ///  The file cannot be read or written, or is now another machine's or of a newer format.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read or written.</exception>
    internal bool Keep(JsonObject captured, PlaceFolders folders, bool requireSameState = false)
    {
        if (!Writes) { return false; }
        MachineFile now;
        try
        {
            now = MachineFile.Read(Path);
        }
        catch (InvalidDataException exception)
        {
            throw new IOException(exception.Message, exception);
        }

        if (now.Id != File.Id || now.Machine != File.Machine || now.IsReadOnly)
        {
            throw new IOException(
                $"{Path} has changed since the machine was launched from it, to another machine or a newer format, so the machine's changes are not kept in it.");
        }

        if (requireSameState && !JsonNode.DeepEquals(now.State, _expectedState))
        {
            throw new IOException($"{Path} has newer saved machine state. Refresh the drive and try again.");
        }

        // A failed journal update may leave the old snapshot named after later saves. Keep its receipt with the state.
        if (RecoveryJournal.BlankReplacements(now.State) is { } previous)
        {
            JsonObject replacements = (JsonObject)previous.DeepClone();
            foreach ((string drive, JsonNode? snapshot) in RecoveryJournal.BlankReplacements(captured) ?? [])
            {
                replacements[drive] = snapshot?.DeepClone();
            }

            captured[RecoveryJournal.BlankReplacementsKey] = replacements;
        }

        now.TakeState(captured, folders, WorkspaceFolder, References);
        bool written = now.Save(Path);
        _expectedState = now.State;
        SeeLibraryImages();
        return written;
    }

    // Writes the paths a launch found images at by their hash into the file, read again first, as Keep does, so what was
    // changed in it meanwhile, as while the library was searched, stays.
    private void KeepFound(MachineFile launched, List<string> moved)
    {
        MachineFile now;
        try
        {
            now = MachineFile.Read(Path);
        }
        catch (InvalidDataException exception)
        {
            throw new IOException(exception.Message, exception);
        }

        if (now.Id != launched.Id || now.Machine != launched.Machine || now.IsReadOnly)
        {
            throw new IOException($"{Path} has changed since it was read, to another machine or a newer format.");
        }

        bool changed = false;
        JsonObject? expected = _expectedState is null ? null : (JsonObject)_expectedState.DeepClone();
        foreach (string drive in moved)
        {
            // Only an entry that still names the image's library, with the hash it was found by, takes its new path.
            if (launched.State?["media"]?[drive] is JsonObject found
                && now.State?["media"]?[drive] is JsonObject own
                && JsonNode.DeepEquals(own["library"], found["library"])
                && JsonNode.DeepEquals(own["sha256"], found["sha256"])
                && !JsonNode.DeepEquals(own["path"], found["path"]))
            {
                own["path"] = found["path"]?.DeepClone();
                if (expected?["media"]?[drive] is JsonObject expectedEntry)
                {
                    expectedEntry["path"] = own["path"]?.DeepClone();
                }

                changed = true;
            }
        }

        if (changed) { now.Save(Path); }
        _expectedState = expected;
    }

    /// <summary>
    ///  Gets why the machine does not write its file, for the console, or null when it does.
    /// </summary>
    /// <returns>Why not.</returns>
    internal string? NotWritten() => File.IsReadOnly
        ? $"{System.IO.Path.GetFileName(Path)} is of a newer format than this version of Retrocore writes, so changes to the machine are not kept in it."
        : Overrides.Count != 0
            ? $"This launch gives its own {string.Join(", ", Overrides)}, other than its machine file does, so changes to the machine are not kept in the file while it runs."
            : null;
}
