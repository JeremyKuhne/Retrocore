// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Platform.Storage;
using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

// The Machine Library: New Machine and Open Machine File, then the machine files the app can show, as the extension's
// Machines view lists them: Recent (the quick starts, not yet saved), Starred, and Saved (each data folder's), with
// their stars and Save as Machine....
internal sealed partial class MachinePane
{
    private const string UnsavedTip = "Not saved: a recent quick start, kept in local data until **Save as Machine...** keeps it in a data folder.";

    private readonly ViewTree _recentTree = new();
    private readonly ViewTree _starredTree = new();
    private readonly ViewTree _savedTree = new();
    private readonly ViewSection _recent;
    private readonly ViewSection _starredSection;
    private readonly ViewSection _saved;

    // The ids starred, as the list last read them, for the machine row's star, which the pane draws many times a second.
    private HashSet<string> _starred = [];

    /// <summary>
    ///  Gets the Machine Library's view, which the window shows in the side pane in place of the machine's.
    /// </summary>
    internal Control Library { get; }

    // New Machine and Open Machine File at the top, as VS Code's empty Explorer has its buttons, over the sections.
    private ScrollViewer LibraryView()
    {
        FlatButton create = FlatButton.Text("New Machine", primary: true, "Set up a new machine, off, as a recent quick start");
        FlatButton open = FlatButton.Text("Open Machine File", primary: false, $"Show a machine file ({MachineFile.Extension}) from anywhere");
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
                    new StackPanel { Spacing = 8, Margin = new Thickness(20, 4, 12, 12), Children = { create, open } },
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
        if (!_session.KeepsMachines) { return; }
        JsonObject list;
        try
        {
            list = _session.ListMachines();
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            _saved.SetMessage($"The machines cannot be listed: {exception.Message}");
            return;
        }

        List<JsonObject> recent = [.. Entries(list["recent"])];
        List<(JsonObject Folder, List<JsonObject> Machines)> folders = [.. (list["dataFolders"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Select(folder => (folder, Entries(folder["machines"]).ToList()))];

        List<JsonObject> every = [.. folders.SelectMany(folder => folder.Machines), .. recent];
        List<JsonObject> starred = [.. every.Where(entry => entry["starred"]?.GetValue<bool>() == true)];
        _starred = [.. starred.Select(entry => Text(entry["id"])).OfType<string>()];
        HashSet<string> setAside = [with(DesktopMachines.PathComparer), .. _session.SetAsideFiles];
        HashSet<string> quick = [with(DesktopMachines.PathComparer), .. recent.Select(entry => Text(entry["path"])).OfType<string>().Select(Path.GetFullPath)];

        _recentTree.Show([.. recent.Select(entry => MachineNode(entry, "recent", quick, setAside))]);
        _recent.SetMessage(recent.Count == 0 ? "None yet. New Machine sets one up here, unsaved, until Save as Machine... keeps it." : null);

        _starredTree.Show([.. starred.Select(entry => MachineNode(entry, "starred", quick, setAside))]);
        _starredSection.SetMessage(starred.Count == 0 ? "None yet. A machine's star keeps it here." : null);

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
                    ? $"{Text(folder["path"])} is not there now, as a drive or share that is not connected."
                    : null;
            }

            if (saved.Count == 0) { savedMessage ??= "None yet. Save as Machine... keeps a recent machine here."; }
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
                        folder["default"]?.GetValue<bool>() == true ? "default" : null, missing ? "not there" : null
                    }.OfType<string>()) is { Length: > 0 } description ? description : null,
                    Icon = missing ? "warning" : "folder",
                    Tooltip = missing
                        ? $"{path}: not there now, as a drive or share that is not connected."
                        : $"{path}: a data folder, which keeps machines in its Machines folder.",
                    State = TreeState.Expanded,
                    Children = [.. machines.Select(entry => MachineNode(entry, id, quick, setAside))],
                });
            }

            if (saved.Count == 0) { savedMessage = "None yet. Save as Machine... keeps a recent machine here."; }
        }

        if (Text(list["locationsError"]) is { } error) { savedMessage = $"locations.json cannot be read: {error}"; }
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
        string? state = shown ? (_session.Running ? "running" : "set up") : setAside.Contains(path) ? "changes kept" : null;

        List<TreeAction> show = problem is null ? [new("play", "Show This Machine", () => _ = ShowFromLibrary(path))] : [];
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
                ? $"**{Tip.Escape(name)}** cannot be read: {Tip.Escape(problem)}"
                : $"**{Tip.Escape(name)}**{(machine is null ? "" : $": {Tip.Escape(machine)}")}\n\n{Tip.Escape(path)}"
                    + (entry["readOnly"]?.GetValue<bool>() == true ? "\n\nOf a newer format: read, not written." : "")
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

    // The shown machine's star, on its row, as the extension's Machine view has it.
    private IEnumerable<TreeAction> ShownStar() => _session.Id is { } id ? [StarAction(id, _starred.Contains(id))] : [];

    // Whether the machine shown is a recent quick start, which is not saved until Save as Machine... keeps it.
    private bool ShownIsUnsaved() => _session.MachineFile is { } file && _session.IsQuickStart(file);

    // Save as Machine... on the shown machine's row, while it is a quick start; the row shows it only while off, as the
    // file moves.
    private IEnumerable<TreeAction> ShownSave() => ShownIsUnsaved() && _session.MachineFile is { } file
        ? [new("save", "Save as Machine...", () => _ = SaveAsMachine(file, _session.Name))]
        : [];

    // The machine section's menu items for machine files: Open Machine File..., and Save as Machine... for a quick start.
    private IEnumerable<IReadOnlyList<TreeAction>> MachineFileMenu()
    {
        if (!_session.KeepsMachines) { yield break; }
        List<TreeAction> items = [new(Icon: null, "Open Machine File...", () => _ = OpenMachineFile())];
        if (_session.MachineFile is { } file && _session.IsQuickStart(file))
        {
            items.Add(new(Icon: null, "Save as Machine...", () => _ = SaveAsMachine(file, _session.Name)));
        }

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
        MachineHost before = _session.Host;
        await SwitchMachine("New Machine");
        if (!ReferenceEquals(_session.Host, before)) { _window.Reveal(PaneView.Machine); }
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
    // Switch Machine does.
    private async Task ShowMachine(string path)
    {
        if (_session.MachineFile is { } shown && DesktopMachines.PathComparer.Equals(shown, path)) { return; }
        MachineHost before = _session.Host;
        await Release("switching machines", () => _session.Show(path), keeping: true);
        if (!ReferenceEquals(_session.Host, before) && _session.Crashed is not null) { OfferRecovery(); }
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
            _window.Notify($"Retrocore: {files[0].Name} is not a file on this computer, so it cannot be opened.");
            return;
        }

        if (!local.EndsWith(MachineFile.Extension, StringComparison.OrdinalIgnoreCase))
        {
            _window.Notify($"Retrocore: {Path.GetFileName(local)} is not a machine file ({MachineFile.Extension}).");
            return;
        }

        await ShowFromLibrary(local);
    }

    // Save as Machine...: a recent quick start moved into the default data folder, under a name.
    private async Task SaveAsMachine(string path, string name)
    {
        string? given = await _window.Input(
            "Save as Machine",
            "Its name, which names its folder in the default data folder",
            name,
            text => string.IsNullOrWhiteSpace(text) ? "A machine needs a name." : null);

        if (given is null) { return; }
        string? moved = null;
        Try(() => moved = _session.SaveAsMachine(path, given.Trim()));
        if (moved is not null)
        {
            _window.Notify($"Retrocore: saved {given.Trim()} in {Path.GetDirectoryName(moved)}.", "info");
        }

        RefreshMachines();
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
