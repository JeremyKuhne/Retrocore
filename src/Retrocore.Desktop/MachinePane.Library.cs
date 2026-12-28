// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

// The Machine Library: Open a Disk or Game, New Machine and Open Machine File, then the machine files the app can show, as the extension's
// Machines view lists them: Recent (those opened last, saved or not), Starred, and Saved (each data folder's), with
// their stars and Save as Machine....
internal sealed partial class MachinePane
{
    private const string UnsavedTip = "Unsaved machine. Use **Save as Machine...** to save it.";

    private readonly ViewTree _recentTree = new();
    private readonly ViewTree _starredTree = new();
    private readonly ViewTree _savedTree = new();
    private readonly ViewSection _recent;
    private readonly ViewSection _starredSection;
    private readonly ViewSection _saved;
    private bool _windowOpen;
    private int _listVersion;

    // The ids starred, as the list last read them, for the machine row's star, which the pane draws many times a second.
    private HashSet<string> _starred = [];

    /// <summary>
    ///  Gets the Machine Library's view, which the window shows in the side pane in place of the machine's.
    /// </summary>
    internal Control Library { get; }

    // Open a Disk or Game, New Machine and Open Machine File at the top, as VS Code's empty Explorer has its buttons,
    // over the sections.
    private ScrollViewer LibraryView()
    {
        FlatButton game = FlatButton.Text(
            "Open a Disk or Game",
            primary: true,
            "Start a disk, tape, cartridge or program in the machine it is for, or insert it in the one running. You can also drop the file on the window.");

        FlatButton create = FlatButton.Text("New Machine", primary: false, "Create a new machine");
        FlatButton open = FlatButton.Text("Open Machine File", primary: false, $"Open a machine file ({MachineFile.Extension})");
        game.Click += (_, _) => _ = OpenDiskOrGame();
        create.Click += (_, _) => _ = NewMachine();
        open.Click += (_, _) => _ = OpenMachineFile();
        _saved.SetActions([new("refresh", "Refresh", RefreshMachines)]);

        return new ScrollViewer
        {
            HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
            Content = new StackPanel
            {
                Children =
                {
                    new StackPanel
                    {
                        Spacing = 8,
                        Margin = new Thickness(20, 4, 12, 12),
                        Children = { game, create, open },
                    },
                    _recent,
                    _starredSection,
                    _saved,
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

    private async Task ReadMachines(int version)
    {
        if (!_windowOpen || version != _listVersion) { return; }
        JsonObject list;
        try
        {
            list = await Task.Run(_session.ListMachines);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            if (_windowOpen && version == _listVersion)
            {
                _saved.SetMessage($"Could not list machines: {exception.Message}");
            }

            return;
        }

        if (_windowOpen && version == _listVersion) { ShowMachines(list); }
    }

    private void ShowMachines(JsonObject list)
    {
        List<JsonObject> recent = [.. Entries(list["recent"])];
        List<(JsonObject Folder, List<JsonObject> Machines)> folders = [.. (list["dataFolders"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Select(folder => (folder, Entries(folder["machines"]).ToList()))];

        List<JsonObject> every = [.. folders.SelectMany(folder => folder.Machines), .. recent];
        List<JsonObject> starred = [.. every.Where(entry => entry["starred"]?.GetValue<bool>() == true)];
        _starred = [.. starred.Select(entry => Text(entry["id"])).OfType<string>()];
        HashSet<string> setAside = [with(DesktopMachines.PathComparer), .. _session.SetAsideFiles];
        HashSet<string> quick = [with(DesktopMachines.PathComparer), .. recent.Select(entry => Text(entry["path"])).OfType<string>().Select(Path.GetFullPath)];

        List<JsonObject> opened = [.. Entries(list["opened"])];
        _recentTree.Show([.. opened.Select(entry => MachineNode(entry, "recent", quick, setAside))]);
        _recent.SetMessage(opened.Count == 0 ? "No recent machines." : null);

        _starredTree.Show([.. starred.Select(entry => MachineNode(entry, "starred", quick, setAside))]);
        _starredSection.SetMessage(starred.Count == 0 ? "No starred machines." : null);

        // One data folder's machines are listed as they are; with more, each folder is a row of its own.
        string? savedMessage = null;
        List<TreeNode> saved = [];
        if (folders.Count <= 1)
        {
            if (folders.Count == 1)
            {
                (JsonObject folder, List<JsonObject> machines) = folders[0];
                saved.AddRange(machines.Select(entry => MachineNode(entry, "saved", quick, setAside)));
                savedMessage = folder["missing"]?.GetValue<bool>() == true
                    ? $"Folder unavailable: {Text(folder["path"])}"
                    : null;
            }

            if (saved.Count == 0) { savedMessage ??= "No saved machines."; }
        }
        else
        {
            foreach ((JsonObject folder, List<JsonObject> machines) in folders)
            {
                bool missing = folder["missing"]?.GetValue<bool>() == true;
                if (machines.Count == 0 && !missing) { continue; }
                string path = Text(folder["path"]) ?? "";
                string id = $"folder/{path}";
                saved.Add(new TreeNode
                {
                    Id = id,
                    Label = FolderName(path),
                    Description = string.Join(" · ", new[]
                    {
                        folder["default"]?.GetValue<bool>() == true ? "default" : null, missing ? "unavailable" : null
                    }.OfType<string>()) is { Length: > 0 } description ? description : null,
                    Icon = missing ? "warning" : "folder",
                    Tooltip = missing ? $"{Tip.Escape(path)} (unavailable)" : Tip.Escape(path),
                    State = TreeState.Expanded,
                    Children = [.. machines.Select(entry => MachineNode(entry, id, quick, setAside))],
                });
            }

            if (saved.Count == 0) { savedMessage = "No saved machines."; }
        }

        if (Text(list["locationsError"]) is { } error) { savedMessage = $"Could not read locations.json: {error}"; }
        _savedTree.Show(saved);
        _saved.SetMessage(savedMessage);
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
        string? state = shown ? (_session.Running ? "running" : "current") : setAside.Contains(path) ? "unsaved media" : null;

        List<TreeAction> show = problem is null ? [new("play", "Open Machine", () => _ = ShowFromLibrary(path))] : [];
        List<TreeAction> keep = !unsaved || problem is not null ? [] : [new("save", "Save as Machine...", () => _ = SaveAsMachine(path, name))];
        List<TreeAction> star = id is null ? [] : [StarAction(id, starred)];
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
            Menu = [show, star, keep],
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
        if (!await LeavesProgram(to: null)) { return; }
        MachineHost before = _session.Host;
        await Release("switching machines", () => _session.Show(path), keeping: true);
        if (!ReferenceEquals(_session.Host, before) && _session.Crashed is not null) { OfferRecovery(); }
    }

    // Whether the machine shown can go for another: one that is off can, and one that runs asks, as its program ends.
    private async Task<bool> LeavesProgram(string? to)
    {
        if (!_session.Running) { return true; }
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
    ///  Asks for a folder of ROM files, and keeps it when it has those of a machine.
    /// </summary>
    /// <returns>Whether it was kept.</returns>
    internal async Task<bool> AddRomFolder()
    {
        IReadOnlyList<IStorageFolder> folders = await _window.StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
        {
            Title = "Choose a Folder with ROM Files",
            AllowMultiple = false,
        });

        if (folders.Count == 0 || folders[0].TryGetLocalPath() is not { } folder) { return false; }
        if (_session.RomFolders.Contains(folder, DesktopMachines.PathComparer))
        {
            _window.Notify($"{folder} is already one of the ROM folders.", "info");
            return false;
        }

        IReadOnlyList<CatalogMachine> found = _session.AddRomFolder(folder);
        if (found.Count == 0)
        {
            _window.Notify($"{folder} doesn't have all the ROM files of any machine.", "warning");
            return false;
        }

        _window.Notify($"Added {folder}. It has the ROM files of {Named(found)}.", "info");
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

    // Save as Machine...: a recent quick start moved into the default data folder, under a name. The one shown moves
    // only while it is off, so when it runs that is asked first, and it stops once there is a name.
    private async Task SaveAsMachine(string path, string name)
    {
        bool stops = Runs();
        if (stops && await _window.Ask(
            $"{name} must be stopped before it can be saved. Its disks and tapes keep their changes, but the program running now ends.",
            ["Stop and Save"]) is null)
        {
            return;
        }

        string? given = await _window.Input(
            "Save as Machine",
            "Machine name",
            name,
            text => string.IsNullOrWhiteSpace(text) ? "Enter a machine name." : null);

        if (given is null) { return; }
        if (stops && Runs())
        {
            await Release("stopping", _session.Stop, keeping: true);
            if (Runs()) { return; }
        }

        string? moved = null;
        Try(() => moved = _session.SaveAsMachine(path, given.Trim()));
        if (moved is not null)
        {
            // Another machine than the one shown keeps its images where they are until it is shown.
            bool shown = _session.MachineFile is { } file && DesktopMachines.PathComparer.Equals(file, Path.GetFullPath(moved));
            bool brought = shown && await BringMedia(asked: false);
            _window.Notify(
                $"Saved {given.Trim()} to {Path.GetDirectoryName(moved)}.{(brought ? " Its disks are in that folder too, so you can copy or move it whole." : "")}",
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

    // A data folder as people read it: its own name, or the whole path for a drive's root.
    private static string FolderName(string path)
    {
        string name = Path.GetFileName(path.TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar));
        return name.Length > 0 ? name : path;
    }

    // The machines of a list's array.
    private static IEnumerable<JsonObject> Entries(JsonNode? node) => (node as JsonArray ?? []).OfType<JsonObject>();

    private static string? Text(JsonNode? node) => node is JsonValue value && value.TryGetValue(out string? text) ? text : null;
}
