// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Project;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The machines a host can list and keep: the machine files in the data folders' <c>Machines</c>, any others it is
///  given (a workspace's), and the recent quick starts in local data's <c>Recent</c>; with the ones starred.
/// </summary>
/// <remarks>
///  <para>
///   A data folder keeps one folder per machine, with the machine file inside named as the folder is:
///   <c>Machines\Work\Work.machine.retrocore</c>; renaming the machine renames the folder too while it holds no other
///   machine file. A quick start is a machine file of its own in
///   <c>Recent\&lt;id&gt;\</c>, so it launches, keeps its journal and is shown as any machine is, without filling the
///   folder people browse and back up; the last <see cref="RecentCount"/> are kept, and besides them any whose journal
///   keeps anything or whose folder holds any file but its machine file. <b>Save as Machine</b> moves one into a
///   data folder. A machine is starred by its id in the roaming settings (<see cref="SharedSettings"/>).
///  </para>
///  <para>
///   The language server answers <c>retrocore/machines/list</c>, <c>create</c>, <c>update</c>, <c>keep</c>,
///   <c>used</c> and <c>star</c> with these, for the extension's Machines view.
///  </para>
/// </remarks>
internal sealed class MachineLibrary
{
    /// <summary>
    ///  The number of recent quick starts kept, besides any whose journals keep something or that have disks of their own.
    /// </summary>
    internal const int RecentCount = 10;

    private readonly RetrocorePlaces _places;
    private readonly Func<string, bool> _keeps;
    private readonly Func<string, bool> _inUse;

    /// <summary>
    ///  Initializes the machines of a user's places.
    /// </summary>
    /// <param name="places">The places.</param>
    /// <param name="keeps">
    ///  Whether a machine's recovery journal may keep anything, by its id; <see cref="RecoveryJournal.Keeps"/> unless
    ///  a test gives its own.
    /// </param>
    /// <param name="inUse">
    ///  Whether a session holds a machine's journal now, as a running machine's does, by its id;
    ///  <see cref="RecoveryJournal.InUse"/> unless a test gives its own.
    /// </param>
    internal MachineLibrary(RetrocorePlaces places, Func<string, bool>? keeps = null, Func<string, bool>? inUse = null)
    {
        _places = places;
        _keeps = keeps ?? RecoveryJournal.Keeps;
        _inUse = inUse ?? RecoveryJournal.InUse;
    }

    /// <summary>
    ///  Gets the machines of this PC's user.
    /// </summary>
    internal static MachineLibrary Current { get; } = new(RetrocorePlaces.Current);

    /// <summary>
    ///  Gets the folder of the recent quick starts, in local data.
    /// </summary>
    internal string RecentFolder => Path.Join(_places.LocalData, "Recent");

    /// <summary>
    ///  Lists the machines: each data folder's, the given files, the recent quick starts, newest first, and the ones
    ///  opened last.
    /// </summary>
    /// <param name="args">
    ///  <c>files</c>, other machine files to list, as a workspace's; any the data folders or the recent quick starts list
    ///  already is listed there only.
    /// </param>
    /// <returns>
    ///  <c>dataFolders</c>, each with its <c>path</c>, whether it is the <c>default</c>, whether it is <c>missing</c>
    ///  (not there, as a NAS offline; never the built-in one, made with its first machine) and its <c>machines</c>;
    ///  <c>files</c>; <c>recent</c>, the quick starts, which aren't saved; <c>launched</c>, those
    ///  of games started from a launcher (<see cref="LaunchedMachines"/>); <c>opened</c>, those and the
    ///  <see cref="RecentCount"/> others opened last, the last first; and <c>locationsError</c> when <c>locations.json</c> cannot be read. Each machine is
    ///  as <see cref="Entry"/> gives it.
    /// </returns>
    internal JsonObject List(JsonObject args)
    {
        JsonObject answer = [];
        Locations locations = ReadLocations(answer);
        HashSet<string> starred = SharedSettings.Starred(_places.Settings);
        HashSet<string> listed = [with(PathComparer)];

        string defaultFolder = Path.GetFullPath(_places.DefaultDataFolder(locations));
        List<(string Path, bool IsDefault)> folders = [(defaultFolder, true)];
        foreach (DataFolderLocation location in locations.DataFolders)
        {
            string full = Path.GetFullPath(location.Path);
            if (!folders.Any(folder => PathComparer.Equals(folder.Path, full))) { folders.Add((full, false)); }
        }

        // The built-in folder, or the one RETROCORE_DATA_FOLDER names in its place, is made with its first machine, so it
        // isn't missing before it, even where locations.json names it; any other that is not there, as a NAS offline, is.
        string builtIn = Path.GetFullPath(_places.DataFolder);
        JsonArray dataFolders = [];
        foreach ((string folder, bool isDefault) in folders)
        {
            // By name, as people read them, rather than by path.
            List<JsonObject> found = [];
            foreach (string file in MachineFiles(Path.Join(folder, "Machines"), depth: 1))
            {
                listed.Add(file);
                found.Add(Entry(file, starred));
            }

            JsonArray machines = [.. found
                .OrderBy(entry => (string?)entry["name"] ?? Path.GetFileName((string?)entry["path"]), StringComparer.CurrentCultureIgnoreCase)
                .Select(entry => (JsonNode)entry)];

            dataFolders.Add((JsonNode)new JsonObject
            {
                ["path"] = folder,
                ["default"] = isDefault,
                ["missing"] = !PathComparer.Equals(folder, builtIn) && !Directory.Exists(folder),
                ["machines"] = machines,
            });
        }

        JsonArray recent = [];
        foreach (string file in RecentFiles())
        {
            listed.Add(file);
            recent.Add((JsonNode)Entry(file, starred));
        }

        JsonArray files = [];
        foreach (JsonNode? node in args["files"] as JsonArray ?? [])
        {
            if (node is JsonValue value && value.TryGetValue(out string? given) && !string.IsNullOrWhiteSpace(given))
            {
                string file = Path.GetFullPath(given);
                if (listed.Add(file)) { files.Add((JsonNode)Entry(file, starred)); }
            }
        }

        answer["dataFolders"] = dataFolders;
        answer["files"] = files;
        answer["recent"] = recent;
        answer["launched"] = new JsonArray([.. FilesIn(new LaunchedMachines(_places).Folder).Select(file => (JsonNode)Entry(file, starred))]);
        answer["opened"] = Opened(dataFolders.SelectMany(folder => folder?["machines"] as JsonArray ?? []).Concat(files), recent);
        return answer;
    }

    // The machines opened last, the last first: every quick start, as nothing else lists those, and the last of the others
    // that were ever opened.
    private JsonArray Opened(IEnumerable<JsonNode?> kept, JsonArray quick)
    {
        Dictionary<string, DateTime> marks = [];
        try
        {
            if (Directory.Exists(UsedFolder))
            {
                marks = new DirectoryInfo(UsedFolder).EnumerateFiles().ToDictionary(mark => mark.Name, mark => mark.LastWriteTimeUtc);
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // The machines are still listed, in their folders.
        }

        IEnumerable<(JsonNode Entry, DateTime Used)> others = kept
            .OfType<JsonNode>()
            .Where(entry => (string?)entry["id"] is { } id && marks.ContainsKey(id))
            .Select(entry => (entry, marks[(string?)entry["id"] ?? ""]))
            .OrderByDescending(machine => machine.Item2)
            .Take(RecentCount);

        IEnumerable<(JsonNode Entry, DateTime Used)> starts = quick
            .OfType<JsonNode>()
            .Select(entry => (entry, Directory.GetLastWriteTimeUtc(Path.GetDirectoryName((string?)entry["path"]) ?? "")));

        return [.. starts.Concat(others).OrderByDescending(machine => machine.Used).Select(machine => machine.Entry.DeepClone())];
    }

    /// <summary>
    ///  Makes a machine file: a new machine in a data folder, or a quick start among the recent ones.
    /// </summary>
    /// <param name="args">
    ///  <c>name</c>; <c>machine</c>, its catalog machine; and as wanted <c>description</c>, <c>title</c>, <c>launched</c>,
    ///  <c>options</c>, <c>run</c> and <c>machineState</c>, as a machine file has them; <c>id</c>, to keep a recovery id the machine had; and
    ///  <c>recent</c>, for a quick start, or <c>folder</c>, a <c>Machines</c> folder to make it in, else the default
    ///  data folder's.
    /// </param>
    /// <returns>The machine, as <see cref="Entry"/> gives it.</returns>
    /// <exception cref="ArgumentException">The name, machine, id, run or folder is not one.</exception>
    /// <exception cref="IOException">
    ///  The file cannot be written, or, for a machine in a data folder with no <c>folder</c> given,
    ///  <c>locations.json</c>, which names the default data folder, cannot be read.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal JsonObject Create(JsonObject args)
    {
        string name = args.String("name") is { } given && !string.IsNullOrWhiteSpace(given)
            ? given.Trim()
            : throw new ArgumentException("A machine needs a name.");

        string machine = args.String("machine") ?? throw new ArgumentException("A machine needs its catalog machine.");
        MachineFile file = args.String("id") is { } id
            ? MachineFile.Create(name, machine, id)
            : MachineFile.Create(name, machine);

        if (args.String("description") is { } description && !string.IsNullOrWhiteSpace(description))
        {
            file.Description = description.Trim();
        }

        file.Title = MachineTitle.Read(args[MachineTitle.Key]);
        file.Launched = LaunchedGame.Read(args[LaunchedGame.Key]);
        Apply(file, args, withState: false);
        string path;
        if (args.Bool("recent") == true)
        {
            string folder = Path.Join(RecentFolder, file.Id);
            if (Directory.Exists(folder))
            {
                throw new ArgumentException($"There is already a quick start with the id {file.Id}.");
            }

            path = Path.Join(folder, FileName(name) + MachineFile.Extension);
        }
        else
        {
            string machines = args.FullPath("folder") ?? Path.Join(DefaultDataFolder(), "Machines");
            path = NewMachinePath(machines, name);
        }

        // Its media are referred to as the machine would refer to them, from where its file is: an image in a library by
        // the library's name, and one in its folder by its own path.
        if (args["machineState"] is JsonObject state)
        {
            List<string> problems = [];
            file.TakeState(state, _places.Folders, workspaceFolder: null, MediaReferences.For(path, _places.Folders, problems));
        }

        file.Save(path);
        if (args.Bool("recent") == true) { TrimRecent(); }
        return Entry(path, SharedSettings.Starred(_places.Settings));
    }

    /// <summary>
    ///  Changes a machine file: its name, description, setup or cards and media. A new name renames the file, and, for
    ///  a machine in a folder of its own in a <c>Machines</c> folder, named as the file was, that folder too. A
    ///  running machine is not renamed, as its host writes the file where it launched it.
    /// </summary>
    /// <param name="args">
    ///  <c>path</c>, the file; and as wanted <c>name</c>, <c>description</c> (null or empty for none), <c>machine</c>,
    ///  <c>options</c>, <c>run</c> (null for none) and <c>machineState</c>.
    /// </param>
    /// <returns>The machine, as <see cref="Entry"/> gives it, with its path as it is now.</returns>
    /// <exception cref="ArgumentException">
    ///  A value is not one, the path is not a machine file's, or the new name's file or folder is taken.
    /// </exception>
    /// <exception cref="InvalidDataException">The file cannot be read as a machine file.</exception>
    /// <exception cref="InvalidOperationException">The file is of a newer format than this version writes.</exception>
    /// <exception cref="IOException">
    ///  The file cannot be read, written or renamed, or the machine is running and a new name is given.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read, written or renamed.</exception>
    internal JsonObject Update(JsonObject args)
    {
        string path = args.FullPath("path") ?? throw new ArgumentException("Which machine file?");
        MachineFile file = MachineFile.Read(path);
        string oldName = file.Name;
        if (args.String("name") is { } name)
        {
            if (string.IsNullOrWhiteSpace(name)) { throw new ArgumentException("A machine needs a name."); }
            file.Name = name.Trim();
        }

        if (args.ContainsKey("description"))
        {
            file.Description = args.String("description") is { } description && !string.IsNullOrWhiteSpace(description)
                ? description.Trim()
                : null;
        }

        if (args.String("machine") is { } machine)
        {
            if (CatalogMachine.Find(machine) is null)
            {
                throw new ArgumentException($"There is no machine '{machine}'.");
            }

            file.Machine = machine;
        }

        Apply(file, args);
        string renamed = file.Name == oldName ? path : RenamedPath(path, file.Name);
        if (!string.Equals(renamed, path, StringComparison.Ordinal))
        {
            RefuseInUse(file);
            if (file.IsReadOnly)
            {
                throw new InvalidOperationException(
                    $"{file.Name} is of a newer format ({file.Format}) than this version of Retrocore writes, so it is not renamed.");
            }

            // Renamed before the new name is written, so a rename that fails leaves the file as it was; a write that fails
            // after it puts the file back where it was, so the same request can be made again.
            Rename(path, renamed);
            RecoveryJournal.Moved(file.Id, FolderOf(path), FolderOf(renamed));
            try
            {
                file.Save(renamed);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                try
                {
                    Rename(renamed, path);
                    RecoveryJournal.Moved(file.Id, FolderOf(renamed), FolderOf(path));
                }
                catch (Exception undo) when (undo is IOException or UnauthorizedAccessException)
                {
                    throw new IOException(
                        $"{file.Name} could not be written; its file is at {renamed} and still holds its old text: {exception.Message}",
                        exception);
                }

                throw;
            }

            return Entry(renamed, SharedSettings.Starred(_places.Settings));
        }

        file.Save(path);
        return Entry(path, SharedSettings.Starred(_places.Settings));
    }

    /// <summary>
    ///  Saves a recent quick start as a machine: moves its folder, with all it holds, into a data folder's
    ///  <c>Machines</c>, named for it. Its id, and so its journal, stays.
    /// </summary>
    /// <param name="args">
    ///  <c>path</c>, the quick start's machine file; and as wanted <c>name</c>, a name to give it, and <c>folder</c>, a
    ///  <c>Machines</c> folder to move it into, else the default data folder's.
    /// </param>
    /// <returns>
    ///  The machine, as <see cref="Entry"/> gives it, at its new path; its file keeps the quick start's file name when
    ///  it could not be renamed once moved.
    /// </returns>
    /// <exception cref="ArgumentException">The file is not a recent quick start, or the name is empty.</exception>
    /// <exception cref="InvalidDataException">The file cannot be read as a machine file.</exception>
    /// <exception cref="InvalidOperationException">
    ///  A name is given and the file is of a newer format than this version writes.
    /// </exception>
    /// <exception cref="IOException">
    ///  The machine cannot be moved or is running, or, with no <c>folder</c> given, <c>locations.json</c>, which names the
    ///  default data folder, cannot be read.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">The machine cannot be moved.</exception>
    internal JsonObject Keep(JsonObject args)
    {
        string path = args.FullPath("path") ?? throw new ArgumentException("Which quick start?");
        string from = Path.GetDirectoryName(path) ?? "";
        if (!PathComparer.Equals(Path.GetDirectoryName(from) ?? "", Path.GetFullPath(RecentFolder)))
        {
            throw new ArgumentException($"{path} is not a recent quick start.");
        }

        MachineFile file = MachineFile.Read(path);
        RefuseInUse(file);

        // Its folder's time changes as it is saved, which is not using it.
        DateTime used = Directory.GetLastWriteTimeUtc(from);
        if (args.String("name") is { } name)
        {
            if (string.IsNullOrWhiteSpace(name)) { throw new ArgumentException("A machine needs a name."); }
            file.Name = name.Trim();
            file.Save(path);
        }

        string machines = args.FullPath("folder") ?? Path.Join(DefaultDataFolder(), "Machines");
        string target = NewMachinePath(machines, file.Name);
        string folder = FolderOf(target);
        ImageWatcher.Release(from, () => MoveFolder(from, folder));
        RecoveryJournal.Moved(file.Id, from, folder);
        string moved = Path.Join(folder, Path.GetFileName(path));
        try
        {
            if (IdOf(moved) is { } id && RecoveryJournal.IsId(id)) { Mark(id, used); }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // Its place among the machines opened last is not worth not saving it for.
        }

        if (PathComparer.Equals(moved, target)) { return Entry(target, SharedSettings.Starred(_places.Settings)); }
        try
        {
            File.Move(moved, target);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // Moved, though its file keeps the quick start's name: still the machine, in its own folder.
            return Entry(moved, SharedSettings.Starred(_places.Settings));
        }

        return Entry(target, SharedSettings.Starred(_places.Settings));
    }

    /// <summary>
    ///  Moves a saved machine to another data folder: its folder, with all it holds. Its id, and so its journal, stays.
    /// </summary>
    /// <param name="args">
    ///  <c>path</c>, the machine file; and <c>folder</c>, the <c>Machines</c> folder to move it into.
    /// </param>
    /// <returns>The machine, as <see cref="Entry"/> gives it, at its new path.</returns>
    /// <exception cref="ArgumentException">
    ///  The machine has no folder of its own, or there is one of that name where it is to go.
    /// </exception>
    /// <exception cref="InvalidDataException">The file cannot be read as a machine file.</exception>
    /// <exception cref="InvalidOperationException">
    ///  The file names an image outside its folder by a relative path, and is of a newer format than this version writes.
    /// </exception>
    /// <exception cref="IOException">The machine cannot be moved or is running.</exception>
    /// <exception cref="UnauthorizedAccessException">The machine cannot be moved.</exception>
    internal JsonObject MoveTo(JsonObject args)
    {
        string path = args.FullPath("path") ?? throw new ArgumentException("Which machine file?");
        string machines = args.FullPath("folder") ?? throw new ArgumentException("Where does the machine go?");
        MachineFile file = MachineFile.Read(path);
        RefuseInUse(file);
        if (!HasOwnFolder(path))
        {
            throw new ArgumentException($"{file.Name} has no folder of its own, so it is not moved.");
        }

        string from = FolderOf(path);
        string to = Path.Join(machines, Path.GetFileName(from));
        if (Path.Exists(to))
        {
            throw new ArgumentException($"There is already a machine at {to}. Rename one of them first.");
        }

        // A path that leads out of the folder, as to a disk in its repository, leads elsewhere from the new one. The file is
        // changed first, and put back when it does not move.
        string target = Path.Join(to, Path.GetFileName(path));
        string before = File.ReadAllText(path);
        bool changed = Rebase(file, from, MediaReferences.For(target, _places.Folders, []));
        if (changed) { file.Save(path); }
        try
        {
            ImageWatcher.Release(from, () => MoveFolder(from, to));
        }
        catch when (changed && File.Exists(path))
        {
            File.WriteAllText(path, before);
            throw;
        }

        RecoveryJournal.Moved(file.Id, from, to);
        return Entry(target, SharedSettings.Starred(_places.Settings));
    }

    // Changes each path in a machine file that leads out of its folder to lead to the same place from another folder.
    private static bool Rebase(MachineFile file, string from, MediaReferences references)
    {
        bool changed = false;
        foreach ((string _, JsonNode? node) in file.State?["media"] as JsonObject ?? [])
        {
            if (node is not JsonObject entry
                || entry["library"] is not null
                || entry["path"] is not JsonValue value
                || !value.TryGetValue(out string? given)
                || Outside(given) is not { } full)
            {
                continue;
            }

            foreach ((string key, JsonNode? now) in references.Refer(full)) { entry[key] = now?.DeepClone(); }
            changed = true;
        }

        if (file.Options is { } options) { LaunchMedia.ChangePaths(options, Named); }
        if (file.Run is { } run)
        {
            file.Run = run with
            {
                Path = Named(run.Path) ?? run.Path,
                BasicDisk = Named(run.BasicDisk) ?? run.BasicDisk,
                BasicTape = Named(run.BasicTape) ?? run.BasicTape,
                BasicModule = Named(run.BasicModule) ?? run.BasicModule,
                BasicImage = Named(run.BasicImage) ?? run.BasicImage,
            };
        }

        return changed;

        // A launch looks for these elsewhere too, so one that is not there is left as it is.
        string? Named(string? given)
        {
            if (Outside(given) is not { } full || !Path.Exists(full)) { return null; }
            changed = true;
            return references.PathTo(full);
        }

        string? Outside(string? given)
        {
            if (string.IsNullOrEmpty(given) || !MediaReferences.IsRelative(given)) { return null; }
            try
            {
                string full = Path.GetFullPath(Path.Join(from, MediaReferences.Separated(given)));
                return MediaLibrary.Inside(from, full) is null ? full : null;
            }
            catch (Exception exception) when (exception is ArgumentException or NotSupportedException or PathTooLongException)
            {
                return null;
            }
        }
    }

    /// <summary>
    ///  Removes a saved machine: its folder, with all it holds, or only its file when the folder is not its alone.
    /// </summary>
    /// <param name="path">The machine file, which need not be readable.</param>
    /// <param name="remove">Removes a file or a folder.</param>
    /// <exception cref="IOException">The machine is running, or it cannot be removed.</exception>
    /// <exception cref="UnauthorizedAccessException">It cannot be removed.</exception>
    internal void Remove(string path, Action<string> remove)
    {
        string full = Path.GetFullPath(path);
        if (IdOf(full) is not null) { RefuseInUse(MachineFile.Read(full)); }
        string folder = FolderOf(full);
        if (HasOwnFolder(full)) { ImageWatcher.Release(folder, () => remove(folder)); }
        else { remove(full); }
    }

    /// <summary>
    ///  Gets whether a machine has a folder of its own in a <c>Machines</c> folder, which holds no other's file.
    /// </summary>
    /// <param name="path">The machine file.</param>
    /// <returns>Whether it has.</returns>
    internal static bool HasOwnFolder(string path)
    {
        // A location may itself be named Machines, whose own Machines folder is no machine's.
        string folder = FolderOf(path);
        return IsMachines(Path.GetDirectoryName(folder))
            && !IsMachines(folder)
            && MachineFiles(folder, depth: int.MaxValue).Take(2).Count() == 1;

        static bool IsMachines(string? folder) => string.Equals(Path.GetFileName(folder), "Machines", StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>
    ///  Marks a machine as opened or started now, which moves it first in <c>opened</c> of <see cref="List"/>. A recent
    ///  quick start is then the newest and the last to go, and a title of a library leads back to the machine used last.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A quick start's time is its folder's. Another's is that of an empty file of its id in local data, as its own
    ///   folder can be shared or synchronized.
    ///  </para>
    /// </remarks>
    /// <param name="args"><c>path</c>, its machine file, which is left alone.</param>
    /// <returns>Whether it is a recent quick start.</returns>
    /// <exception cref="IOException">The time cannot be set.</exception>
    /// <exception cref="UnauthorizedAccessException">The time cannot be set.</exception>
    internal JsonObject Used(JsonObject args)
    {
        string? path = args.FullPath("path");
        string? folder = path is null ? null : Path.GetDirectoryName(path);
        bool recent = folder is not null
            && PathComparer.Equals(Path.GetDirectoryName(folder) ?? "", Path.GetFullPath(RecentFolder))
            && Directory.Exists(folder);

        if (recent && folder is not null) { Directory.SetLastWriteTimeUtc(folder, DateTime.UtcNow); }
        else if (path is not null && IdOf(path) is { } id && RecoveryJournal.IsId(id)) { Mark(id, DateTime.UtcNow); }

        return new JsonObject { ["recent"] = recent };
    }

    /// <summary>
    ///  Gets when a machine was last used, as <see cref="Used"/> marked it.
    /// </summary>
    /// <param name="path">Its machine file.</param>
    /// <param name="id">Its id.</param>
    /// <returns>The time, in UTC. One in a data folder that was never marked has the time of its folder.</returns>
    internal DateTime LastUsed(string path, string id)
    {
        string folder = Path.GetDirectoryName(path) ?? path;
        bool recent = PathComparer.Equals(Path.GetDirectoryName(folder) ?? "", Path.GetFullPath(RecentFolder));
        FileInfo mark = new(Path.Join(UsedFolder, id));
        return !recent && RecoveryJournal.IsId(id) && mark.Exists ? mark.LastWriteTimeUtc : Directory.GetLastWriteTimeUtc(folder);
    }

    private string UsedFolder => Path.Join(_places.LocalData, "Used");

    private void Mark(string id, DateTime used)
    {
        Directory.CreateDirectory(UsedFolder);
        string mark = Path.Join(UsedFolder, id);
        File.WriteAllBytes(mark, []);
        File.SetLastWriteTimeUtc(mark, used);
    }

    /// <summary>
    ///  Stars a machine, or takes its star away, by its id.
    /// </summary>
    /// <param name="args"><c>id</c>, the machine's; and <c>starred</c>.</param>
    /// <returns>The ids starred now.</returns>
    /// <exception cref="ArgumentException">The id is not one.</exception>
    /// <exception cref="InvalidDataException">The settings file is not JSON, so it is left alone.</exception>
    /// <exception cref="IOException">The settings file cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The settings file cannot be written.</exception>
    internal JsonObject Star(JsonObject args)
    {
        string id = args.String("id") is { } given && RecoveryJournal.IsId(given)
            ? given
            : throw new ArgumentException("A machine's id is letters, digits, - and _, at most 64.");

        SharedSettings.Star(_places.Settings, id, args.Bool("starred") ?? true);
        return new JsonObject
        {
            ["starred"] = new JsonArray([.. SharedSettings.Starred(_places.Settings).Order().Select(entry => (JsonNode)entry)]),
        };
    }

    /// <summary>
    ///  Gets a machine as a list gives it: the file's own keys but its <c>format</c>, with its <c>path</c>, whether it
    ///  is <c>starred</c>, and whether it is <c>readOnly</c>, of a newer format; or, for a file that cannot be read,
    ///  its <c>path</c> and the <c>problem</c>.
    /// </summary>
    /// <param name="path">The machine file.</param>
    /// <param name="starred">The ids starred.</param>
    /// <returns>The machine.</returns>
    internal static JsonObject Entry(string path, HashSet<string> starred)
    {
        MachineFile file;
        try
        {
            file = MachineFile.Read(path);
        }
        catch (Exception exception)
            when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            return new JsonObject { ["path"] = path, ["problem"] = exception.Message };
        }

        JsonObject entry = file.ToJson();
        entry.Remove("format");
        entry["path"] = path;
        entry["starred"] = starred.Contains(file.Id);
        if (file.IsReadOnly) { entry["readOnly"] = true; }
        return entry;
    }

    // Paths compare as the system's file names do.
    private static StringComparer PathComparer { get; } =
        LaunchMedia.PathComparison == StringComparison.OrdinalIgnoreCase ? StringComparer.OrdinalIgnoreCase : StringComparer.Ordinal;

    // The setup and state a request gives, over the file's; the state as it is given, or not at all.
    private static void Apply(MachineFile file, JsonObject args, bool withState = true)
    {
        if (args.ContainsKey("options"))
        {
            file.Options = args["options"] is JsonObject options && options.Count != 0
                ? (JsonObject)options.DeepClone()
                : null;
        }

        if (args.ContainsKey("run"))
        {
            file.Run = args["run"] is JsonObject run ? MachineRun.Read(run) : null;
        }

        if (withState && args["machineState"] is JsonObject state)
        {
            // The copies the machine has stay known when a client that does not know of them gives its state.
            JsonNode? copies = file.State?[MachineHome.Key]?.DeepClone();
            file.State = (JsonObject)state.DeepClone();
            if (copies is not null && !file.State.ContainsKey(MachineHome.Key))
            {
                file.State[MachineHome.Key] = copies;
            }
        }
    }

    /// <summary>
    ///  Lists a data folder in <c>locations.json</c>, whose machines are listed from then on.
    /// </summary>
    /// <param name="folder">The folder, or the <c>Machines</c> folder in it, which is what holds the machines.</param>
    /// <returns>The data folder.</returns>
    /// <exception cref="IOException"><c>locations.json</c> cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal string AddDataFolder(string folder)
    {
        string full = Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder));
        if (Path.GetFileName(full).Equals("Machines", StringComparison.OrdinalIgnoreCase))
        {
            full = Path.GetDirectoryName(full) ?? full;
        }

        ChangeDataFolders(folders =>
        {
            if (!folders.Exists(Is(full))) { folders.Add(new DataFolderLocation(full)); }
        });

        return full;
    }

    /// <summary>
    ///  Takes a data folder off <c>locations.json</c>. The folder and its machines stay as they are.
    /// </summary>
    /// <param name="folder">The folder, which is not the default one.</param>
    /// <exception cref="IOException"><c>locations.json</c> cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void RemoveDataFolder(string folder) => ChangeDataFolders(folders => folders.RemoveAll(Is(folder)));

    /// <summary>
    ///  Makes a data folder the default one, where new machines go. The one that was stays listed, and both folders'
    ///  libraries keep their names, which saved machines find their disks by.
    /// </summary>
    /// <param name="folder">The folder.</param>
    /// <exception cref="InvalidDataException">A library's file cannot be understood, so the default stays.</exception>
    /// <exception cref="IOException">
    ///  <c>locations.json</c>, or a library's file, cannot be read or written, so the default stays.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void SetDefaultDataFolder(string folder)
    {
        MediaLibrary.KeepName(_places, DefaultDataFolder());
        MediaLibrary.KeepName(_places, folder);
        ChangeDataFolders(folders =>
        {
            for (int index = 0; index < folders.Count; index++)
            {
                folders[index] = folders[index] with { IsDefault = Is(folder)(folders[index]) };
            }
        });
    }

    private static Predicate<DataFolderLocation> Is(string folder) =>
        location => PathComparer.Equals(Path.GetFullPath(location.Path), Path.GetFullPath(folder));

    // Changes the data folders locations.json lists. The default is listed first when it isn't, so it stays when another
    // takes its place.
    private void ChangeDataFolders(Action<List<DataFolderLocation>> change)
    {
        string standard = DefaultDataFolder();
        Locations locations = Locations.Load(_places.LocationsFile);
        if (!_places.DefaultDataFolderIsSet && !locations.DataFolders.Exists(Is(standard)))
        {
            locations.DataFolders.Insert(0, new DataFolderLocation(standard, IsDefault: true));
        }

        change(locations.DataFolders);
        locations.Save(_places.LocationsFile);
    }

    // locations.json, or none when it cannot be read, which the answer says.
    private Locations ReadLocations(JsonObject? answer = null)
    {
        try
        {
            return Locations.Load(_places.LocationsFile);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            answer?["locationsError"] = exception.Message;
            return new Locations();
        }
    }

    // The default data folder, for a new machine: one locations.json cannot say is not guessed at, so a machine never
    // goes to the built-in folder when the user chose another.
    private string DefaultDataFolder()
    {
        Locations locations;
        try
        {
            locations = Locations.Load(_places.LocationsFile);
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            throw new IOException($"Retrocore cannot read locations.json, which names the default data folder: {exception.Message}", exception);
        }

        return Path.GetFullPath(_places.DefaultDataFolder(locations));
    }

    // Refuses to rename or move a machine whose host holds its journal, as it writes the file where it launched it.
    private void RefuseInUse(MachineFile file)
    {
        if (_inUse(file.Id))
        {
            throw new IOException($"{file.Name} is running; stop it first, as its host writes the file where it started it.");
        }
    }

    /// <summary>
    ///  Gets the machine files in a <c>Machines</c> folder, each in a folder of its own or not, by name.
    /// </summary>
    /// <param name="folder">The folder.</param>
    /// <returns>Their full paths; none when the folder is not there.</returns>
    internal static IEnumerable<string> FilesIn(string folder) => MachineFiles(folder, depth: 1);

    // The machine files in a folder and the folders in it, by name; none when it is not there.
    private static IEnumerable<string> MachineFiles(string folder, int depth)
    {
        if (!Directory.Exists(folder)) { return []; }
        EnumerationOptions options = new()
        {
            RecurseSubdirectories = depth > 0,
            MaxRecursionDepth = depth,
            IgnoreInaccessible = true,
            AttributesToSkip = FileAttributes.Hidden | FileAttributes.System,
        };

        return Directory.EnumerateFiles(folder, "*" + MachineFile.Extension, options)
            .Where(file => !IsLeaving(Path.GetDirectoryName(file)) && !file.EndsWith(SavedState.Extension, StringComparison.OrdinalIgnoreCase))
            .Select(Path.GetFullPath)
            .Order(StringComparer.OrdinalIgnoreCase);
    }

    // The recent quick starts' files, newest first.
    private IEnumerable<string> RecentFiles() => RecentFolders()
        .Select(folder => MachineFiles(folder, depth: 0).FirstOrDefault())
        .OfType<string>();

    // The recent quick starts' folders, newest first: each named by its id, so a folder a move left behind is not one.
    private IEnumerable<string> RecentFolders()
    {
        if (!Directory.Exists(RecentFolder)) { return []; }
        return new DirectoryInfo(RecentFolder).EnumerateDirectories()
            .Where(folder => RecoveryJournal.IsId(folder.Name))
            .OrderByDescending(folder => folder.LastWriteTimeUtc)
            .Select(folder => folder.FullName);
    }

    // Lets the oldest quick starts go past the last RecentCount; those whose journals keep anything wait, and do not
    // count, until saved or discarded, and so does one with files of its own beside its machine file, such as its copies
    // of an archive's disks, which are the only ones with what was saved on them.
    private void TrimRecent()
    {
        int kept = 0;
        foreach (string folder in RecentFolders())
        {
            string? id = MachineFiles(folder, depth: 0).FirstOrDefault() is { } file ? IdOf(file) : null;
            if (id is null || _keeps(id) || HasFiles(folder) || ++kept <= RecentCount) { continue; }
            try
            {
                Directory.Delete(folder, recursive: true);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // One in use, as a running quick start's, goes on a later start.
            }
        }
    }

    // Whether a quick start's folder holds any file but its machine file; one that cannot be read may.
    private static bool HasFiles(string folder)
    {
        try
        {
            return Directory.EnumerateFiles(folder, "*", SearchOption.AllDirectories)
                .Any(file => !file.EndsWith(MachineFile.Extension, StringComparison.OrdinalIgnoreCase));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return true;
        }
    }

    // A machine file's id, or null when it cannot be read: one that cannot be read is kept, as it may be one's only copy.
    private static string? IdOf(string file)
    {
        try
        {
            return MachineFile.Read(file).Id;
        }
        catch (Exception exception)
            when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Gets a machine's name as a file or folder name: characters some system's file names do not take become
    ///  <c>_</c>, as does the <c>{</c> of a variable, the ends Windows drops go, and a name Windows keeps for a device
    ///  gains a <c>_</c>.
    /// </summary>
    /// <param name="name">The machine's name.</param>
    /// <returns>The file name, without the extension.</returns>
    internal static string FileName(string name)
    {
        char[] invalid = [.. Path.GetInvalidFileNameChars(), '<', '>', ':', '"', '/', '\\', '|', '?', '*'];
        string safe = new([.. name.Trim().Select(character => invalid.Contains(character) || char.IsControl(character) ? '_' : character)]);

        // VS Code takes a ${ in a launch's path as a variable's.
        safe = safe.Replace("${", "$_", StringComparison.Ordinal).TrimEnd('.', ' ');
        if (safe.Length == 0) { return "Machine"; }

        // Windows keeps these names for devices whatever follows the first dot, so the _ goes before it.
        int dot = safe.IndexOf('.', StringComparison.Ordinal);
        string head = dot < 0 ? safe : safe[..dot];
        string device = head.ToUpperInvariant();
        bool reserved = device is "CON" or "PRN" or "AUX" or "NUL"
            || (device.Length == 4 && device[..3] is "COM" or "LPT" && device[3] is (>= '0' and <= '9') or '¹' or '²' or '³');

        return reserved ? head + "_" + safe[head.Length..] : safe;
    }

    // A new machine's file in a Machines folder: in a folder named for it, numbered when that is taken.
    private static string NewMachinePath(string machines, string name)
    {
        string baseName = FileName(name);
        string folderName = baseName;
        for (int count = 2; Directory.Exists(Path.Join(machines, folderName)) || File.Exists(Path.Join(machines, folderName)); count++)
        {
            folderName = $"{baseName} {count}";
        }

        return Path.Join(machines, folderName, folderName + MachineFile.Extension);
    }

    // Where a renamed machine's file goes: beside it, named for it; and in a folder renamed too for a machine in a folder
    // of its own in a Machines folder, named as the file was. A machine file elsewhere, as a workspace's beside its
    // sources, renames only itself, and a quick start's folder is named by its id.
    private static string RenamedPath(string path, string name)
    {
        string fileName = Path.GetFileName(path);
        if (!fileName.EndsWith(MachineFile.Extension, StringComparison.OrdinalIgnoreCase))
        {
            throw new ArgumentException($"{path} is not a machine file ({MachineFile.Extension}).");
        }

        string folder = FolderOf(path);
        string stem = fileName[..^MachineFile.Extension.Length];
        string newStem = FileName(name);
        // A folder that holds another machine file is not this machine's alone, so moving it would move that one too.
        bool ownFolder = PathComparer.Equals(Path.GetFileName(folder), stem) && HasOwnFolder(path);

        string newFolder = ownFolder ? Path.Join(FolderOf(folder), newStem) : folder;
        string renamed = Path.Join(newFolder, newStem + MachineFile.Extension);
        string beside = Path.Join(folder, newStem + MachineFile.Extension);

        // A new name that differs only in case is the same file and folder on Windows and macOS.
        bool taken = (File.Exists(beside) && !PathComparer.Equals(beside, path))
            || (!PathComparer.Equals(newFolder, folder) && (Directory.Exists(newFolder) || File.Exists(newFolder)));

        if (taken) { throw new ArgumentException($"There is already a machine at {renamed}; choose another name."); }
        return renamed;
    }

    // Renames a machine's file, then its folder, putting the file back when the folder cannot be renamed.
    private static void Rename(string path, string renamed)
    {
        string folder = FolderOf(path);
        string newFolder = FolderOf(renamed);
        string inFolder = Path.Join(folder, Path.GetFileName(renamed));
        Move(File.Move, path, inFolder);
        if (!string.Equals(folder, newFolder, StringComparison.Ordinal))
        {
            try
            {
                ImageWatcher.Release(folder, () => Move(Directory.Move, folder, newFolder));
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // The folder is in use or cannot be renamed: the file keeps its old name too, so the two stay alike.
                try
                {
                    Move(File.Move, inFolder, path);
                }
                catch (Exception undo) when (undo is IOException or UnauthorizedAccessException)
                {
                    throw new IOException($"{folder} could not be renamed, and its machine file stays named {inFolder}.", exception);
                }

                throw;
            }
        }
    }

    // Moves a file or folder; one renamed only in case goes by a name of its own first, as a system whose names ignore
    // case may take the two for one.
    private static void Move(Action<string, string> move, string from, string to)
    {
        if (string.Equals(from, to, StringComparison.Ordinal)) { return; }
        if (!string.Equals(from, to, StringComparison.OrdinalIgnoreCase))
        {
            move(from, to);
            return;
        }

        string between = $"{to}.{Guid.NewGuid():N}.renaming";
        move(from, between);
        move(between, to);
    }

    // The folder a full path is in.
    private static string FolderOf(string path) =>
        Path.GetDirectoryName(path) ?? throw new ArgumentException($"{path} is not in a folder.");

    // Whether a folder is one that MoveFolder renamed to copy it, and could not remove.
    private static bool IsLeaving(string? folder) => Path.GetFileName(folder) is { } name
        && name.EndsWith(Leaving, StringComparison.Ordinal)
        && Guid.TryParseExact(Path.GetExtension(name[..^Leaving.Length]).TrimStart('.'), "N", out _);

    private const string Leaving = ".leaving";

    // Moves a folder with all it holds, copying when it cannot simply be moved, as local data and a data folder may be on
    // two volumes, whatever their paths' roots say.
    private static void MoveFolder(string from, string to)
    {
        Directory.CreateDirectory(FolderOf(to));
        try
        {
            Directory.Move(from, to);
            return;
        }
        catch (IOException) when (!Directory.Exists(to))
        {
            // Another volume, most likely: copied below.
        }

        // Renamed beside itself first, which fails while any file in it is open, so a copy is never left beside a machine
        // that could not go; a copy that fails is taken away, as far as it can be, and the machine put back. MachineFiles
        // leaves the renamed folder out, so one left behind by a delete that fails is not listed again.
        string leaving = $"{from}.{Guid.NewGuid():N}{Leaving}";
        Directory.Move(from, leaving);
        try
        {
            Copy(leaving, to);
        }
        catch (Exception exception)
        {
            try
            {
                if (Directory.Exists(to)) { Directory.Delete(to, recursive: true); }
            }
            catch
            {
                // What could not be taken away stays; putting the machine back matters more.
            }

            try
            {
                Directory.Move(leaving, from);
            }
            catch (Exception undo) when (undo is IOException or UnauthorizedAccessException)
            {
                throw new IOException($"The machine could not be copied, nor put back: it is in {leaving}.", exception);
            }

            throw;
        }

        try
        {
            Directory.Delete(leaving, recursive: true);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // The machine is moved; what is left of its old folder is not listed, and can go by hand.
        }

        static void Copy(string from, string to)
        {
            Directory.CreateDirectory(to);
            foreach (string file in Directory.EnumerateFiles(from))
            {
                File.Copy(file, Path.Join(to, Path.GetFileName(file)));
            }

            foreach (string folder in Directory.EnumerateDirectories(from))
            {
                Copy(folder, Path.Join(to, Path.GetFileName(folder)));
            }
        }
    }
}
