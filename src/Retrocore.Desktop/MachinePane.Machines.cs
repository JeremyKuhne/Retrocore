// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Platform.Storage;
using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

// The Machines section: the machine files the app can show, as the extension's Machines view lists them, with their
// stars, Open Machine File... and Save as Machine....
internal sealed partial class MachinePane
{
    private readonly ViewTree _machineList = new();
    private readonly ViewSection _machines;

    // The ids starred, as the list last read them, for the machine row's star, which the pane draws many times a second.
    private HashSet<string> _starred = [];

    /// <summary>
    ///  Gets the Machines section's tree, for the smoke run's checks.
    /// </summary>
    internal ViewTree MachineListTree => _machineList;

    /// <summary>
    ///  Lists the machines again: the starred ones, each data folder's, and the recent quick starts, as the extension's
    ///  Machines view groups them. Read when the machine changes and when asked, not as the pane redraws.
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
            _machines.SetMessage($"The machines cannot be listed: {exception.Message}");
            return;
        }

        List<JsonObject> recent = [.. Entries(list["recent"])];
        List<(JsonObject Folder, List<JsonObject> Machines)> folders = [.. (list["dataFolders"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .Select(folder => (folder, Entries(folder["machines"]).ToList()))];

        List<JsonObject> every = [.. folders.SelectMany(folder => folder.Machines), .. recent];
        _starred = [.. every.Where(entry => entry["starred"]?.GetValue<bool>() == true).Select(entry => Text(entry["id"])).OfType<string>()];
        HashSet<string> setAside = [with(DesktopMachines.PathComparer), .. _session.SetAside.Select(aside => Text(aside["machineFile"])).OfType<string>().Select(Path.GetFullPath)];
        HashSet<string> quick = [with(DesktopMachines.PathComparer), .. recent.Select(entry => Text(entry["path"])).OfType<string>().Select(Path.GetFullPath)];

        List<TreeNode> roots = [];
        List<JsonObject> starred = [.. every.Where(entry => entry["starred"]?.GetValue<bool>() == true)];
        if (starred.Count != 0)
        {
            roots.Add(Group("starred", "Starred", "The machines you starred, kept in your roaming settings.", "star-full", starred));
        }

        foreach ((JsonObject folder, List<JsonObject> machines) in folders)
        {
            bool missing = folder["missing"]?.GetValue<bool>() == true;
            if (machines.Count == 0 && !missing) { continue; }
            string path = Text(folder["path"]) ?? "";
            string description = string.Join(" · ", new[]
            {
                folder["default"]?.GetValue<bool>() == true ? "default" : null, missing ? "not there" : null
            }.OfType<string>());

            roots.Add(Group(
                $"folder/{path}",
                FolderName(path),
                missing ? $"{path}: not there now, as a drive or share that is not connected." : $"{path}: a data folder, which keeps machines in its Machines folder.",
                missing ? "warning" : "folder",
                machines,
                description));
        }

        if (recent.Count != 0)
        {
            roots.Add(Group("recent", "Recent", "The machines Start Machine started lately; Save as Machine... keeps one.", "history", recent));
        }

        _machineList.Show(roots);
        _machines.SetActions(
            [new("folder-opened", "Open Machine File...", () => _ = OpenMachineFile()), new("refresh", "Refresh", RefreshMachines)]);

        _machines.SetMessage(Text(list["locationsError"]) is { } error ? $"locations.json cannot be read: {error}" : null);

        TreeNode Group(string id, string label, string tooltip, string icon, List<JsonObject> entries, string? description = null) => new()
        {
            Id = id,
            Label = label,
            Description = string.IsNullOrEmpty(description) ? null : description,
            Icon = icon,
            Tooltip = tooltip,
            State = TreeState.Expanded,
            Children = [.. entries.Select(entry => MachineNode(entry, id, quick, setAside))],
        };
    }

    // A machine file's row: what it is, whether it is shown and keeps changes, and its star; a click shows it.
    private TreeNode MachineNode(JsonObject entry, string under, HashSet<string> quick, HashSet<string> setAside)
    {
        string path = Text(entry["path"]) is { Length: > 0 } listed ? Path.GetFullPath(listed) : "";
        string name = Text(entry["name"]) ?? Path.GetFileName(path).Replace(MachineFile.Extension, "", StringComparison.OrdinalIgnoreCase);
        string? id = Text(entry["id"]);
        string? problem = Text(entry["problem"]);
        bool starred = entry["starred"]?.GetValue<bool>() == true;
        bool shown = _session.MachineFile is { } file && DesktopMachines.PathComparer.Equals(file, path);
        bool kept = !quick.Contains(path);
        string? machine = Text(entry["machine"]) is { } catalogId ? MachineCatalog.ById(catalogId)?.Label ?? catalogId : null;
        string? state = shown ? (_session.Running ? "running" : "set up") : setAside.Contains(path) ? "changes kept" : null;

        List<TreeAction> show = problem is null ? [new("play", "Show This Machine", () => _ = ShowMachine(path))] : [];
        List<TreeAction> keep = kept || problem is not null ? [] : [new(Icon: null, "Save as Machine...", () => _ = SaveAsMachine(path, name))];
        List<TreeAction> star = id is null ? [] : [StarAction(id, starred)];
        return new TreeNode
        {
            Id = $"machine/{under}/{path}",
            Label = name,
            Description = string.Join(" · ", new[] { Text(entry["description"]) ?? machine, state }.OfType<string>()),
            Icon = problem is not null ? "warning" : starred ? "star-full" : "vm",
            Tooltip = problem is not null
                ? $"**{Tip.Escape(name)}** cannot be read: {Tip.Escape(problem)}"
                : $"**{Tip.Escape(name)}**{(machine is null ? "" : $": {Tip.Escape(machine)}")}\n\n{Tip.Escape(path)}"
                    + (entry["readOnly"]?.GetValue<bool>() == true ? "\n\nOf a newer format: read, not written." : ""),
            Command = problem is null ? () => _ = ShowMachine(path) : null,
            Inline = star,
            Menu = [show, star, keep],
        };
    }

    // The star, or the star taken away, by the machine's id.
    private TreeAction StarAction(string id, bool starred) => starred
        ? new("star-full", "Unstar", () => Star(id, starred: false))
        : new("star-empty", "Star", () => Star(id, starred: true));

    // The shown machine's star, on its row, as the extension's Machine view has it.
    private IEnumerable<TreeAction> ShownStar() => _session.Id is { } id ? [StarAction(id, _starred.Contains(id))] : [];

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

        await ShowMachine(local);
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
