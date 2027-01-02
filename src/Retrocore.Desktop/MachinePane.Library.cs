// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Hosting.Roms;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

// The Machine Library: New Machine and Open Machine File in its header, then the machine files the app can show, as the extension's
// Machines view lists them: Recent (those opened last, saved or not), Starred, and Saved (each data folder's), with
// their stars and Save as Machine....
internal sealed partial class MachinePane
{
    private const string UnsavedTip = "Unsaved machine. Use **Save as Machine...** to save it.";

    private readonly ViewTree _recentTree = new() { Flat = true, InBox = true };
    private readonly ViewTree _starredTree = new() { Flat = true, InBox = true };
    private readonly ViewTree _savedTree = new() { Boxed = true };
    private readonly Border _recentBox;
    private readonly Border _starredBox;
    private readonly ViewSection _recent;
    private readonly ViewSection _starredSection;
    private readonly ViewSection _saved;
    private readonly ViewTree _launchedTree = new() { Flat = true, InBox = true };
    private readonly ViewSection _launched;
    private bool _windowOpen;
    private int _listVersion;

    // The ids starred, as the list last read them, for the machine row's star, which the pane draws many times a second.
    private HashSet<string> _starred = [];

    /// <summary>
    ///  Gets the Machine Library's view, which the window shows in the side pane in place of the machine's.
    /// </summary>
    internal Control Library { get; }

    /// <summary>
    ///  Gets the buttons for the header over the Machine Library's view.
    /// </summary>
    /// <returns>New Machine, then Open Machine File.</returns>
    internal IReadOnlyList<Control> LibraryActions()
    {
        FlatButton create = FlatButton.Icon(Codicon.MachineAdd, "New Machine…");
        FlatButton open = FlatButton.Icon(Codicon.MachineOpen, $"Open Machine File… ({MachineFile.Extension})");
        create.Click += (_, _) => _ = NewMachine();
        open.Click += (_, _) => _ = OpenMachineFile();
        return [create, open];
    }

    private ScrollViewer LibraryView()
    {
        _saved.SetActions([new("refresh", "Refresh", RefreshMachines)]);
        _saved.AddButton("new-folder", "Add Location…", () => _ = AddLocation());

        return new ScrollViewer
        {
            HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
            Content = new StackPanel
            {
                Children =
                {
                    _recent,
                    _starredSection,
                    _saved,
                    _launched,
                },
            },
        };
    }

    /// <summary>
    ///  Lists the machines again: the recent quick starts, the starred ones and each data folder's, as the extension's
    ///  Machines view has them. Read when another machine is shown, the one shown starts or stops, and when the
    ///  Library opens or is refreshed, not as the pane redraws.
    /// </summary>
    internal void RefreshMachines()
    {
        if (!_windowOpen || !_session.KeepsMachines) { return; }
        int version = ++_listVersion;
        Dispatcher.UIThread.Post(() => _ = ReadMachines(version), DispatcherPriority.Background);
    }

    // The ids of the machines that other windows or VS Code had as the list was read.
    private HashSet<string> _elsewhere = [];

    private async Task ReadMachines(int version)
    {
        if (!_windowOpen || version != _listVersion) { return; }
        JsonObject list;
        HashSet<string> elsewhere;
        HashSet<string> keeping;
        IReadOnlyList<string> aside = _session.SetAsideFiles;
        try
        {
            (list, elsewhere, keeping) = await Task.Run(() =>
            {
                JsonObject read = _session.ListMachines();
                return (read, _session.ElsewhereIn(read), MachineSession.Keeping(aside));
            });
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            if (_windowOpen && version == _listVersion)
            {
                _saved.SetMessage($"Could not list machines: {exception.Message}");
            }

            return;
        }

        if (_windowOpen && version == _listVersion)
        {
            _elsewhere = elsewhere;
            ShowMachines(list, keeping);
        }
    }

    private void ShowMachines(JsonObject list, HashSet<string> setAside)
    {
        List<JsonObject> recent = [.. Entries(list["recent"])];
        List<(JsonObject Folder, List<JsonObject> Machines)> folders = [.. (list["dataFolders"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Select(folder => (folder, Entries(folder["machines"]).ToList()))];

        List<JsonObject> launched = [.. Entries(list["launched"])];
        List<JsonObject> every = [.. folders.SelectMany(folder => folder.Machines), .. recent, .. launched];
        List<JsonObject> starred = [.. every.Where(entry => entry["starred"]?.GetValue<bool>() == true)];
        _starred = [.. starred.Select(entry => Text(entry["id"])).OfType<string>()];
        HashSet<string> quick = [with(DesktopMachines.PathComparer), .. recent.Select(entry => Text(entry["path"])).OfType<string>().Select(Path.GetFullPath)];

        List<JsonObject> opened = [.. Entries(list["opened"])];
        _recentTree.Show([.. opened.Select(entry => MachineNode(entry, "recent", quick, setAside))]);
        _recent.SetMessage(opened.Count == 0 ? "No recent machines." : null);
        _recentBox.IsVisible = opened.Count != 0;

        _starredTree.Show([.. starred.Select(entry => MachineNode(entry, "starred", quick, setAside))]);
        _starredSection.SetMessage(starred.Count == 0 ? "No starred machines." : null);
        _starredBox.IsVisible = starred.Count != 0;

        _launchedTree.Show([.. launched.Select(entry => MachineNode(entry, "launched", quick, setAside))]);
        _launched.IsVisible = launched.Count != 0;

        // Each location is a box of its own, with its machines.
        _locations = [.. folders.Select(folder => new MachineLocation(
            Text(folder.Folder["path"]) ?? "",
            folder.Folder["default"]?.GetValue<bool>() == true,
            folder.Folder["missing"]?.GetValue<bool>() == true))];

        string? savedMessage = null;
        List<TreeNode> saved = [];
        foreach ((MachineLocation location, (JsonObject _, List<JsonObject> machines)) in _locations.Zip(folders))
        {
            saved.Add(LocationNode(location, [.. machines.Select(entry => MachineNode(entry, $"folder/{location.Path}", quick, setAside))]));
        }

        if (Text(list["locationsError"]) is { } error) { savedMessage = $"Could not read locations.json: {error}"; }
        _savedTree.Show(saved);
        _saved.SetMessage(savedMessage);
    }

    // The folders that saved machines are in, as they were last listed.
    private IReadOnlyList<MachineLocation> _locations = [];

    // A location's row, with its machines under it.
    private TreeNode LocationNode(MachineLocation location, IReadOnlyList<TreeNode> machines)
    {
        string? place = Path.GetDirectoryName(location.Path);
        string[] says =
        [
            .. new[]
            {
                place is null ? null : Options.Shorten(place),
                location.IsDefault && _locations.Count > 1 ? "default" : null,
                location.IsMissing ? "unavailable" : null
            }.OfType<string>()
        ];

        string id = $"folder/{location.Path}";
        TreeAction open = new(Icon: null, "Open Folder", () => _ = OpenLocation(location))
        {
            Blocked = location.IsMissing ? "The folder is unavailable" : null
        };

        List<TreeAction> list = [];
        if (!location.IsDefault)
        {
            if (_session.PicksDefaultFolder)
            {
                list.Add(new(Icon: null, "Make Default", () => ChangeLocations(library => library.SetDefaultDataFolder(location.Path))));
            }

            list.Add(new(Icon: null, "Remove from List", () => ChangeLocations(library => library.RemoveDataFolder(location.Path))));
        }

        return new TreeNode
        {
            Id = id,
            Label = location.Name,
            Description = string.Join(" · ", says),
            Icon = location.IsMissing ? "warning" : "folder",
            Dim = location.IsMissing,
            Tooltip = $"{Tip.Escape(location.Path)}{(location.IsDefault ? "\n\nNew machines are saved here." : "")}",
            State = TreeState.Expanded,
            ShowsActions = true,
            Children = machines.Count != 0 || location.IsMissing
                ? machines
                : [new TreeNode { Id = $"{id}/none", Label = "No machines here yet.", Dim = true }],
            Menu = [[open], list]
        };
    }

    // The default folder is made with its first machine, so it may not be there yet.
    private Task OpenLocation(MachineLocation location)
    {
        string saved = Path.Join(location.Path, "Machines");
        return _window.OpenFolder(location.IsDefault || Directory.Exists(saved) ? saved : location.Path, make: location.IsDefault);
    }

    /// <summary>
    ///  Asks for a folder of saved machines, and lists it.
    /// </summary>
    /// <returns>It, or null when none is added.</returns>
    internal async Task<string?> AddLocation()
    {
        if (await _window.PickFolder("Choose a Folder for Machines") is not { } folder) { return null; }
        string? added = null;
        ChangeLocations(library => added = library.AddDataFolder(folder));
        return added;
    }

    private void ChangeLocations(Action<MachineLibrary> change)
    {
        try
        {
            if (_session.Library is { } library) { change(library); }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            _window.Notify($"Could not change the locations: {exception.Message}");
        }

        RefreshMachines();
    }

    // What changes a saved machine's file: its name, its location, or its being there.
    private IReadOnlyList<IReadOnlyList<TreeAction>> SavedMenu(string path, string name, bool shown, bool readable)
    {
        string? busy = shown && _session.Running ? $"Stop {name} first" : null;
        List<TreeAction> file = [];
        if (readable)
        {
            file.Add(new(Icon: null, "Rename...", () => _ = RenameMachine(path, name)) { Blocked = busy });
            // A launched game's machine stays where the game finds it.
            if (MachineLibrary.HasOwnFolder(path) && !_session.Launched.Has(path))
            {
                file.Add(new(Icon: null, "Move to...", () => _ = MoveMachine(path, name)) { Blocked = busy });
            }
        }

        file.Add(new(Icon: null, FileManager.Open, () => _ = _window.OpenFolder(Path.GetDirectoryName(path) ?? path)));
        if (!Trash.IsSupported) { return [file]; }
        TreeAction delete = new(Icon: null, "Delete...", () => _ = DeleteMachine(path, name))
        {
            Blocked = shown ? "Open another machine first" : null
        };

        return [file, [delete]];
    }

    private async Task RenameMachine(string path, string name)
    {
        string? given = await _window.Input(
            "Rename Machine",
            "Machine name",
            name,
            text => string.IsNullOrWhiteSpace(text) ? "Enter a machine name." : null);

        if (given is null || given.Trim() == name) { return; }
        Try(() => _session.RenameMachine(path, given.Trim()));
        ListAgain();
    }

    private async Task MoveMachine(string path, string name)
    {
        string? now = Path.GetDirectoryName(Path.GetDirectoryName(Path.GetDirectoryName(path)));
        List<QuickPickItem<MachineLocation?>> items =
        [
            .. _locations.Where(location => !location.IsMissing && !DesktopMachines.PathComparer.Equals(location.Path, now))
                .Select(location => new QuickPickItem<MachineLocation?>
                {
                    Label = location.Name, Description = Options.Shorten(location.Path), Value = location
                }),
            new() { Label = "Add Location...", Value = null }
        ];

        if (await _window.Pick(items, $"Move {name}", "Where to?") is not { } picked) { return; }
        if ((picked.Value?.Path ?? await AddLocation()) is not { } folder) { return; }
        string? moved = null;
        Try(() => moved = _session.MoveMachine(path, name, folder));
        ListAgain();
        if (moved is not null)
        {
            _window.Notify($"Moved {name} to {Path.GetDirectoryName(moved)}.", "info", brief: true);
        }
    }

    private async Task DeleteMachine(string path, string name)
    {
        string what = MachineLibrary.HasOwnFolder(path) ? "Its folder, with any disks in it, goes" : "Its file goes";
        if (await _window.Ask($"Delete {name}? {what} to {Trash.Name}.", ["Delete"]) is null) { return; }
        if (_session.MachineFile is { } file && DesktopMachines.PathComparer.Equals(file, path)) { return; }
        Try(() => _session.DeleteMachine(path));
        ListAgain();
    }

    private void ListAgain()
    {
        RefreshMachines();
        _window.TitlesStarted();
    }

    // A machine file's row: what it is, whether it is shown, keeps changes or is not saved, and its star; a click shows
    // it.
    private TreeNode MachineNode(JsonObject entry, string under, HashSet<string> quick, HashSet<string> setAside)
    {
        string path = Text(entry["path"]) is { Length: > 0 } listed ? Path.GetFullPath(listed) : "";
        string name = Text(entry["name"]) ?? Path.GetFileName(path).Replace(MachineFile.Extension, "", StringComparison.OrdinalIgnoreCase);
        string? id = Text(entry["id"]);
        string? problem = Text(entry["problem"]);
        bool starred = entry["starred"]?.GetValue<bool>() == true;
        bool shown = _session.MachineFile is { } file && DesktopMachines.PathComparer.Equals(file, path);
        bool unsaved = quick.Contains(path);
        string? machine = Text(entry["machine"]) is { } catalogId ? MachineCatalog.ById(catalogId)?.Label ?? catalogId : null;
        bool? retired = LaunchedGame.Read(entry[LaunchedGame.Key])?.Retired;
        string? state = shown ? (_session.Running ? "running" : "current") : id is not null && _elsewhere.Contains(id) ? "open in another window" : setAside.Contains(path) ? "unsaved media" : under == "launched" && retired == true ? "not used now" : null;

        List<TreeAction> show = problem is null ? [new("play", "Open Machine", () => _ = ShowFromLibrary(path))] : [];
        List<TreeAction> keep = !unsaved || problem is not null ? [] : [new("save", "Save as Machine...", () => _ = SaveAsMachine(path, name))];
        List<TreeAction> star = id is null ? [] : [StarAction(id, starred)];
        List<TreeAction> game = problem is null && retired is { } unused && _session.Launched.Has(path) ? [LaunchedAction(path, unused, shown)] : [];
        return new TreeNode
        {
            Id = $"machine/{under}/{path}",
            Label = name,
            Description = string.Join(" · ", new[] { Text(entry["description"]) ?? machine, state }.OfType<string>()),
            Icon = problem is not null ? "warning" : starred ? "star-full" : "vm",
            Unsaved = unsaved,
            Tooltip = problem is not null
                ? $"**{Tip.Escape(name)}**\n\nCannot read file: {Tip.Escape(problem)}"
                : $"**{Tip.Escape(name)}**{(machine is null ? "" : $" ({Tip.Escape(machine)})")}\n\n{Tip.Escape(path)}"
                    + (entry["readOnly"]?.GetValue<bool>() == true ? "\n\nRead-only (newer file format)." : "")
                    + (unsaved ? $"\n\n{UnsavedTip}" : ""),
            Command = problem is null ? () => _ = ShowFromLibrary(path) : null,
            Inline = [.. keep, .. star],
            HasMenuButton = !unsaved,
            Menu = unsaved ? [show, star, keep] : [show, star, game, .. SavedMenu(path, name, shown, readable: problem is null)],
        };
    }

    // The star, or the star taken away, by the machine's id.
    private TreeAction StarAction(string id, bool starred) => starred
        ? new("star-full", "Unstar", () => Star(id, starred: false))
        : new("star-empty", "Star", () => Star(id, starred: true));

    // The shown machine's star, at the top of its tab.
    private TreeAction? ShownStar() => _session.Id is { } id ? StarAction(id, _starred.Contains(id)) : null;

    // Whether the machine shown is a recent quick start, which is not saved until Save as Machine... keeps it.
    private bool ShownIsUnsaved() => _session.MachineFile is { } file && _session.IsQuickStart(file);

    // The machine's menu items for machine files: Open Machine File..., and Save as Machine... for a quick start,
    // which offers to check out its disks; and Check Out Disks..., which copies them into the machine's folder.
    private IEnumerable<IReadOnlyList<TreeAction>> MachineFileMenu()
    {
        if (!_session.KeepsMachines) { yield break; }
        List<TreeAction> items = [new(Icon: null, "Open Machine File...", () => _ = OpenMachineFile())];
        if (_session.MachineFile is { } file && _session.IsQuickStart(file))
        {
            items.Add(new(Icon: null, "Save as Machine...", () => _ = SaveAsMachine(file, _session.Name)));
        }

        items.Add(new(Icon: null, "Check Out Disks...", () => _ = BringMedia(asked: true)));
        yield return items;
    }

    private void Star(string id, bool starred)
    {
        Try(() => _session.Star(id, starred));
        RefreshMachines();
    }

    // New Machine: a machine picked from the catalog, set up off as a new recent quick start and shown in the machine's
    // view.
    private async Task NewMachine()
    {
        CatalogMachine? picked = await _window.PickMachine("New Machine", _session.CatalogMachine, RecentMachines());
        if (picked is not { } chosen) { return; }
        JsonObject configuration = MachineCatalog.Configuration(chosen);
        if (!await LeavesProgram(chosen.Label)) { return; }

        // The machine shown keeps its changed disks and tapes in its journal, set aside, unless it is kept nowhere.
        MachineHost before = _session.Host;
        await Release("switching machines", () => _session.Switch(configuration), keeping: _session.KeepsMachines);
        if (!ReferenceEquals(_session.Host, before)) { _window.Reveal(PaneView.Machine); }
    }

    /// <summary>
    ///  Shows a machine file.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="start">Whether to start it too, when it is off.</param>
    /// <returns>Whether it was off and was started.</returns>
    internal async Task<bool> OpenMachine(string path, bool start)
    {
        await ShowFromLibrary(path);
        if (!start
            || _session.Crashed is not null
            || _session.MachineFile is not { } shown
            || !DesktopMachines.PathComparer.Equals(shown, Path.GetFullPath(path)))
        {
            return false;
        }

        bool wasRunning = _session.Running;
        Try(_session.Start);
        if (_session.Running) { _window.ShowScreen(); }
        return _session.Running && !wasRunning;
    }

    // A machine from the library shown, and the machine's view with it, once it is the one shown.
    private async Task ShowFromLibrary(string path)
    {
        await ShowMachine(path);
        if (_session.MachineFile is { } shown && DesktopMachines.PathComparer.Equals(shown, Path.GetFullPath(path)))
        {
            _window.Reveal(PaneView.Machine);
        }
    }

    // Shows a machine file in place of the machine shown, which keeps its changed disks and tapes in its journal, as
    // New Machine does.
    private async Task ShowMachine(string path)
    {
        if (_session.MachineFile is { } shown && DesktopMachines.PathComparer.Equals(shown, path)) { return; }

        // A copy of the machine shown has its id, and is this window's to open.
        if (MachineSession.ElsewhereId(path) is { } id && id != _session.Id)
        {
            await CallElsewhere(id, Path.GetFileName(path));
            return;
        }

        if (!await LeavesProgram(to: null)) { return; }
        MachineHost before = _session.Host;
        await Release("switching machines", () => _session.Show(path), keeping: true);
        if (ReferenceEquals(_session.Host, before)) { return; }
        if (_session.Crashed is not null) { OfferRecovery(); }
        else { CarryOn(); }
    }

    // Brings the window that has a machine forward, or says that none answers, as for one that VS Code has.
    private async Task CallElsewhere(string id, string name)
    {
        if (!await WindowCaller.Call(id))
        {
            _window.Notify($"{name} is open in VS Code or another window. Close it there first.", "info");
        }
    }

    // Whether the machine shown can go for another. One that is off can, and so can one that carries on when it is shown
    // again. Any other that runs asks, as its program ends.
    private async Task<bool> LeavesProgram(string? to)
    {
        if (!_session.Running || _session.KeepsPlace) { return true; }
        MachineHost host = _session.Host;
        if (await _window.Ask(
            $"{_session.Name} is running. Switch to {(to is null ? "another machine" : $"a new {to}")}? Its disks and tapes keep their changes, but the program running now ends.",
            ["Switch"]) is null)
        {
            return false;
        }

        if (ReferenceEquals(host, _session.Host)) { return true; }
        _window.Notify("The machine changed while you were asked, so nothing was switched.", "info");
        return false;
    }

    /// <summary>
    ///  Asks for a <c>.zip</c> of ROMs, and keeps it when the ROM library knows one of them or it was published.
    /// </summary>
    /// <param name="owner">The window that asks.</param>
    /// <param name="notify">Says what came of it, with the kind of note.</param>
    /// <returns>Whether it was kept.</returns>
    internal async Task<bool> AddRomFile(TopLevel owner, Action<string, string> notify)
    {
        IReadOnlyList<IStorageFile> files = await owner.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Choose a .zip of ROMs",
            AllowMultiple = false,
            FileTypeFilter = [new(".zip files") { Patterns = ["*.zip"] }],
        });

        return files.Count != 0 && files[0].TryGetLocalPath() is { } file && AddRomFile(file, notify);
    }

    /// <summary>
    ///  Adds a <c>.zip</c> of ROMs to the places, when the ROM library knows one of them or it was published.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="notify">Says what came of it, with the kind of note.</param>
    /// <returns>Whether it was added.</returns>
    internal bool AddRomFile(string file, Action<string, string> notify)
    {
        string name = Path.GetFileName(file);
        RomEntry[] published = [.. RomCatalog.With(path: null, [new(file)]).Roms.Where(rom => rom.From is not null)];
        int known = MachineSession.KnownRoms(file);
        if (published.Length == 0 && known == 0)
        {
            notify($"{name} doesn't have any known ROMs, or one that was published from Retrocore.", "warning");
            return false;
        }

        // The library has one ROM of each id, the first place's.
        RomCatalog now = RomCatalog.With(_session.RomSetsPath, _session.RomPlaces);
        foreach (RomEntry rom in published)
        {
            if (now.TryGetRom(rom.Id, out RomEntry? had) && had.From != file && had.Key != rom.Key)
            {
                string other = had.From is { } place ? $"and so is another one from {place}. Take that one out first" : "which the library already has";
                notify($"{name} wasn't added: its ROM is {rom.Id}, {other}.", "warning");
                return false;
            }
        }

        _session.AddRomPlace(file);
        notify(
            published.Length == 0
                ? $"Added {name}. It has {known} known {(known == 1 ? "ROM" : "ROMs")}."
                : $"Added {name}. It has {string.Join(" and ", published.Select(rom => rom.Title))}: choose it from a chip's menu in a machine's ROMs section.",
            "info");

        try
        {
            _session.LookForRoms();
        }
        catch (Exception exception) when (MachineSession.IsRefusal(exception))
        {
            notify(exception.Message, "error");
        }

        return true;
    }

    /// <summary>
    ///  Asks for a folder of ROM files, and keeps it when it has those of a machine.
    /// </summary>
    /// <param name="owner">The window that asks.</param>
    /// <param name="notify">Says what came of it, with the kind of note.</param>
    /// <returns>Whether it was kept.</returns>
    internal async Task<bool> AddRomFolder(TopLevel owner, Action<string, string> notify)
    {
        IReadOnlyList<IStorageFolder> folders = await owner.StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
        {
            Title = "Choose a Folder of ROM Files or an SDK Folder",
            AllowMultiple = false,
        });

        if (folders.Count == 0 || folders[0].TryGetLocalPath() is not { } folder) { return false; }
        if (_session.RomPlaces.Any(place => DesktopMachines.PathComparer.Equals(place.Key, folder)))
        {
            notify($"{folder} is already one of the ROM folders.", "info");
            return false;
        }

        IReadOnlyList<CatalogMachine> found = _session.AddRomFolder(folder);
        int known = MachineSession.KnownRoms(folder);
        RomProject? sdk = RomProject.In(folder);
        if (found.Count == 0 && known == 0 && sdk?.Problem is { } problem)
        {
            notify($"{folder} can't be used as an SDK folder. {problem}", "warning");
            return false;
        }

        if (found.Count == 0 && known == 0 && sdk is null)
        {
            notify($"{folder} doesn't have any known ROMs, or a retrocore.json that builds one.", "warning");
            return false;
        }

        string has = found.Count != 0 ? $"the ROM files of {Named(found)}" : $"{known} known {(known == 1 ? "ROM" : "ROMs")}";
        if (sdk is { Targets.Count: > 0 and int builds })
        {
            string built = $"{sdk.Name} builds {builds} {(builds == 1 ? "ROM" : "ROMs")}";
            notify($"Added {folder}. {built}: choose one from a chip's menu in a machine's ROMs section.", "info");
        }
        else
        {
            notify($"Added {folder}. It has {has}.", "info");
        }

        try
        {
            _session.LookForRoms();
        }
        catch (Exception exception) when (MachineSession.IsRefusal(exception))
        {
            notify(exception.Message, "error");
        }

        return true;

        // All by name up to four, else three, as a folder of every machine's would fill the window.
        static string Named(IReadOnlyList<CatalogMachine> machines) => machines.Count > 4
            ? $"{string.Join(", ", machines.Take(3).Select(machine => machine.Label))} and {machines.Count - 3} other machines"
            : string.Join(", ", machines.Select(machine => machine.Label));
    }

    // Open Machine File...: a machine file chosen from the system's file picker, shown.
    private async Task OpenMachineFile()
    {
        IReadOnlyList<IStorageFile> files = await _window.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open Machine File",
            AllowMultiple = false,
            FileTypeFilter = [new FilePickerFileType("Retrocore machines")
            {
                Patterns = ["*" + MachineFile.Extension]
            }],
        });

        if (files.Count == 0) { return; }
        if (files[0].TryGetLocalPath() is not { } local)
        {
            _window.Notify($"Cannot open {files[0].Name}: only local files are supported.");
            return;
        }

        if (!local.EndsWith(MachineFile.Extension, StringComparison.OrdinalIgnoreCase))
        {
            _window.Notify($"Cannot open {Path.GetFileName(local)}: expected a {MachineFile.Extension} file.");
            return;
        }

        await ShowFromLibrary(local);
    }

    // Save as Machine...: a recent quick start moved into a location, under a name. The one shown moves
    // only while it is off, so when it runs that is asked first, and it stops once there is a name.
    private async Task SaveAsMachine(string path, string name)
    {
        // Said before the machine is stopped for it.
        bool movable = false;
        Try(() =>
        {
            MachineSession.RefuseUnsaved(path);
            movable = true;
        });

        if (!movable) { return; }
        bool stops = Runs();
        if (stops && await _window.Ask(
            $"{name} must be stopped before it can be saved. Its disks and tapes keep their changes, but the program running now ends.",
            ["Stop and Save"]) is null)
        {
            return;
        }

        if (await _window.SaveMachine(name, _locations, AddLocation) is not { } save) { return; }
        string given = save.Name;
        if (stops && Runs())
        {
            await Release("stopping", _session.Stop, keeping: true);
            if (Runs()) { return; }
        }

        string? moved = null;
        Try(() => moved = _session.SaveAsMachine(path, given, save.Folder));
        if (moved is not null)
        {
            // Another machine than the one shown keeps its images where they are until it is shown.
            bool shown = _session.MachineFile is { } file && DesktopMachines.PathComparer.Equals(file, Path.GetFullPath(moved));
            bool brought = shown && await BringMedia(asked: false);
            _window.Notify(
                $"Saved {given} to {Path.GetDirectoryName(moved)}.{(brought ? " Its disks are in that folder too, so you can copy or move it whole." : "")}",
                "info");
        }

        RefreshMachines();
        _window.TitlesStarted();

        bool Runs() => _session.Running && _session.MachineFile is { } shown && DesktopMachines.PathComparer.Equals(shown, Path.GetFullPath(path));
    }

    // Offers to copy the images the machine shown uses from elsewhere into its own folder, so the folder is all of it.
    // Whether they are all there now. Asked for by the person, it says when there is nothing to copy or no way to.
    private async Task<bool> BringMedia(bool asked)
    {
        if (asked && _session.Running)
        {
            _window.Notify($"Stop {_session.Name} before checking out its disks.", "info");
            return false;
        }

        MachineHost host = _session.Host;
        IReadOnlyList<string> outside = _session.OutsideMedia();
        if (outside.Count == 0)
        {
            if (asked) { _window.Notify($"{_session.Name} uses no disks outside its folder.", "info"); }
            return false;
        }

        string files = string.Join(", ", outside.Select(Path.GetFileName));
        bool one = outside.Count == 1;
        string? answer = await _window.Ask(
            $"{_session.Name} uses {files} from {(one ? "another folder" : "other folders")}. Check out {(one ? "a copy" : "copies")} into the machine's folder, so you can move or share it whole? The {(one ? "original stays as it is" : "originals stay as they are")}, and the machine uses {(one ? "the copy" : "the copies")}.",
            ["Check Out", "Leave Where They Are"]);

        if (answer != "Check Out") { return false; }
        if (!ReferenceEquals(host, _session.Host) || _session.Running)
        {
            _window.Notify("The machine changed while you were asked, so nothing was copied.", "warning");
            return false;
        }

        IReadOnlyList<string>? left = null;
        Try(() => left = _session.BringMedia());
        if (left is null) { return false; }
        if (left.Count != 0)
        {
            _window.Notify(
                $"{string.Join(", ", left.Select(Path.GetFileName))} could not be copied with {(left.Count == 1 ? "its" : "their")} unsaved changes whole, so the machine still uses {(left.Count == 1 ? "it" : "them")} where {(left.Count == 1 ? "it is" : "they are")}. Save As from its drive picks a format that keeps them.",
                "warning");

            return false;
        }

        if (asked) { _window.Notify($"Checked out {files} to {Path.GetDirectoryName(_session.MachineFile)}.", "info"); }
        return true;
    }

    // The machines of a list's array.
    private static IEnumerable<JsonObject> Entries(JsonNode? node) => (node as JsonArray ?? []).OfType<JsonObject>();

    private static string? Text(JsonNode? node) => node is JsonValue value && value.TryGetValue(out string? text) ? text : null;
}
