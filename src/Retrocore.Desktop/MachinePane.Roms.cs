// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.CompilerServices;
using System.Text.Json.Nodes;
using Avalonia.Platform.Storage;
using Retrocore.Hosting.Roms;

namespace Retrocore.Desktop;

// The ROMs section: the set each piece of the machine's hardware has, and the ROM in each socket.
internal sealed partial class MachinePane
{
    private readonly ViewTree _romTree = new();
    private ViewSection? _roms;

    // Changes with every change asked for, so the lists of a row whose change was refused are drawn again.
    private int _romRevision;

    /// <summary>
    ///  Gets the ROMs section, for the tour.
    /// </summary>
    internal ViewSection RomSection => _roms ??= MakeRomSection();

    /// <summary>
    ///  Gets the ROMs section's rows, for the tour.
    /// </summary>
    internal ViewTree RomTree => _romTree;

    private ViewSection MakeRomSection()
    {
        ViewSection section = new("ROMs", RowBox.Around(_romTree), open: false);
        section.AddButton("library-rom", "Open ROM Library", () => _window.ShowRomLibrary());
        return section;
    }

    private void ShowRoms(MachineHost host)
    {
        IReadOnlyList<RomSelection> selections = host.Roms;
        RomSection.IsVisible = selections.Count != 0;
        _romTree.Show([.. selections.Select(selection => RomSetRow(host, selection))]);
        RomSection.SetHint(string.Join(", ", selections.Select(selection => selection.Set.Name)));
        int missing = selections.Sum(selection => selection.Chips.Count(chip => chip.IsMissing));
        RomSection.SetBadge(missing, $"{missing} missing {(missing == 1 ? "ROM" : "ROMs")}");
    }

    private TreeNode RomSetRow(MachineHost host, RomSelection selection)
    {
        bool changed = selection.Chips.Any(chip => chip.IsOverride);
        string live = selection.Set.IsLive ? " · live" : "";
        string name = changed ? $"{selection.Set.Name}, changed" : selection.Set.Name;
        string tooltip = $"**{Tip.Escape(selection.Name)}**: {Tip.Escape(selection.Set.Name)}";
        if (selection.Set.Description is { } description) { tooltip += $"\n\n{Tip.Escape(description)}"; }
        if (selection.IsForOther)
        {
            tooltip += $"\n\nThis set is made for other hardware than the {Tip.Escape(selection.Hardware.Name)} here.";
        }

        if (OffTo("change its ROMs") is { } reason) { tooltip += $"\n\n{Tip.Escape(reason)}."; }

        // Logic chips come after the others, as they are changed only for a card's repair.
        List<TreeNode> chips = [.. selection.Chips.OrderBy(chip => chip.Socket.IsLogic).Select(chip => RomChipRow(host, selection, chip))];
        IReadOnlyList<IReadOnlyList<TreeAction>> menu = SetMenu(host, selection);
        return new TreeNode
        {
            Id = $"roms/{selection.Key}",
            Label = name,
            Description = $"{selection.Name}{(selection.IsDefault ? " · default" : "")}{live}{(selection.IsSetGone ? " · missing" : "")}",
            Icon = selection.Hardware.Place is null ? "vm" : "circuit-board",
            Tooltip = tooltip,
            Revision = $"{selection.Set.Id}|{selection.Set.Name}|{live}|{SetNames(host, selection)}|{selection.IsDefault}|{changed}|{_session.Running}|{_romRevision}|{RuntimeHelpers.GetHashCode(host)}",
            State = TreeState.Collapsed,
            Children = chips,
            Menu = menu,
            Editor = () => MenuButton("ellipsis", $"Choose the {selection.Name}'s ROM Set", menu),
        };
    }

    private TreeNode RomChipRow(MachineHost host, RomSelection selection, RomChip chip)
    {
        string from = chip.Live is not null ? "live" : chip.IsMissing ? "missing" : chip.Found?.Source ?? "empty";
        RomTarget[] builds = [.. LiveRoms(selection.Hardware, chip.Socket)];
        string tooltip = $"**{Tip.Escape(chip.Socket.Name)}**: {Tip.Escape(chip.Rom?.Title ?? chip.Name ?? "empty")}";
        if (chip.Socket.Description is { } use) { tooltip += $"\n\n{Tip.Escape(use)}"; }
        if (chip.Rom?.Description is { } description) { tooltip += $"\n\n{Tip.Escape(description)}"; }
        if (chip.Found?.Location is { } location) { tooltip += $"\n\nFrom {Tip.Escape(location)}."; }
        if (chip.Live is { } live)
        {
            tooltip += $"\n\n{Tip.Escape(live.Title)}, built from {Tip.Escape(live.Folder)} each time the machine starts.";
            if (chip.Found is { } built)
            {
                tooltip += $"\n\n{live.Size:N0} bytes, SHA-256 {RomKey.Of(built.Read()).Sha256} now";
            }
        }

        if (chip.Problem is { } problem) { tooltip += $"\n\n{Tip.Escape(problem)}"; }
        if (chip.Rom is { } rom) { tooltip += $"\n\n{rom.Key.Size:N0} bytes, SHA-256 {rom.Key.Sha256}"; }

        IReadOnlyList<IReadOnlyList<TreeAction>> menu = ChipMenu(host, selection, chip, builds);
        string key = ChipKey(selection, chip.Socket);
        TreeAction undo = new("discard", $"Use the Set's {chip.Socket.Name} ROM", () => ChangeRoms(host, "chips", key, value: null))
        {
            Blocked = OffTo("change its ROMs"),
        };

        return new TreeNode
        {
            Id = $"roms/{key}",
            Label = chip.Socket.Name,

            // A chosen file is its own place.
            Description = chip switch
            {
                { Problem: not null } => $"{chip.Name} · can't be {(chip.Live is null ? "used" : "built")}",
                { File: not null } => $"{chip.Name}{(chip.IsMissing ? " · missing" : "")}",
                { Name: { } name } => $"{name} · {from}",
                _ => from,
            },
            Icon = chip.IsMissing ? "error" : "rom",
            IconColour = chip.IsMissing ? Palette.Error : Palette.Icon,
            Tooltip = tooltip,
            Revision = string.Join(
                '|',
                chip.Name,
                from,
                chip.IsOverride,
                chip.Problem,
                string.Join(",", builds.Select(build => build.Id)),
                _session.Running,
                _romRevision,
                RuntimeHelpers.GetHashCode(host)),
            Reveal = chip.IsMissing,
            Inline = chip.IsOverride ? [undo] : [],
            HasMenuButton = true,
            ShowsActions = chip.IsMissing || chip.IsOverride,
            Menu = menu,
        };
    }

    private IReadOnlyList<IReadOnlyList<TreeAction>> SetMenu(MachineHost host, RomSelection selection)
    {
        if (host.RomCatalog is not { } catalog) { return []; }
        string? blocked = OffTo("change its ROMs");
        string usual = catalog.TryGetSet(selection.Usual, out RomSet? set) ? set.Name : selection.Usual;

        List<TreeAction> sets = [];
        foreach (RomSet each in catalog.SetsFor(selection.Hardware))
        {
            bool other = !each.Hardware.Contains(selection.Hardware.Id);
            string named = each.IsLive ? $"{each.Name} (live)" : each.Name;
            string title = other ? $"{named} (for other hardware)" : named;
            sets.Add(new(Icon: null, title, () => ChangeRoms(host, "sets", selection.Key, each.Id))
            {
                Blocked = blocked,
                Hint = each.Description,
            });
        }

        TreeAction standard = new(Icon: null, $"Default ({usual})", () => ChangeRoms(host, "sets", selection.Key, value: null))
        {
            Blocked = blocked,
        };

        List<TreeAction> own = [];
        if (_session.RomSetsPath is not null && !selection.IsSetGone && selection.Chips.Any(chip => chip.IsOverride))
        {
            own.Add(Way("Save as Set...", SaveRomSet));
        }

        if (selection.Set.IsOwn)
        {
            own.Add(Way("Rename...", RenameRomSet));
            own.Add(Way("Delete...", DeleteRomSet));
        }

        return own.Count == 0 ? [[standard], sets] : [[standard], sets, own];

        TreeAction Way(string title, Func<MachineHost, RomSelection, Task> act) => new(Icon: null, title, () => _ = act(host, selection))
        {
            Blocked = blocked,
        };
    }

    // The names in a set's menu, which change as the person's own sets do.
    private static string SetNames(MachineHost host, RomSelection selection) =>
        string.Join(",", host.RomCatalog?.SetsFor(selection.Hardware).Select(set => $"{set.Name} {set.IsLive}") ?? []);

    /// <summary>
    ///  Asks what to save the machine's changed ROMs as, and saves them.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="selection">The hardware's ROMs.</param>
    /// <returns>A task that ends when it is answered.</returns>
    internal async Task SaveRomSet(MachineHost host, RomSelection selection)
    {
        if (host.RomCatalog is not { } catalog) { return; }
        string? shared = selection.Set.IsOwn ? selection.Set.BasedOn : null;
        string basis = shared is not null && catalog.TryGetSet(shared, out RomSet? set) ? set.Name : selection.Set.Name;
        List<(string Socket, string Rom)> changes =
        [
            .. selection.Chips
                .Where(chip => chip.IsOverride || (selection.Set.IsOwn && selection.Set.Roms.ContainsKey(chip.Socket.Id)))
                .Select(chip => (chip.Socket.Name, $"{chip.Name}{(chip.Live is not null ? " (live)" : "")}")),
        ];

        IReadOnlyList<RomSet> sets = [.. catalog.SetsFor(selection.Hardware)];
        string suggested = selection.Set.IsOwn ? selection.Set.Name : $"My {selection.Set.Name}";
        string? description = selection.Set.IsOwn ? selection.Set.Description : null;
        if (await _window.SaveRomSet(suggested, description, basis, changes, sets) is not { } saved) { return; }
        Try(() =>
        {
            if (ReferenceEquals(host, _session.Host)) { _session.SaveRomSet(selection, saved.Name, saved.Description); }
        });
    }

    private async Task RenameRomSet(MachineHost host, RomSelection selection)
    {
        if (host.RomCatalog is { } catalog && await RomSetDialogs.Rename(selection.Set, catalog, _window.Input) is { } name)
        {
            Try(() => _session.RenameRomSet(selection.Set, name));
        }
    }

    private async Task DeleteRomSet(MachineHost host, RomSelection selection)
    {
        if (!await RomSetDialogs.Delete(selection.Set, _session, _window.Ask)) { return; }
        Try(() =>
        {
            if (ReferenceEquals(host, _session.Host)) { _session.DeleteRomSet(selection.Set); }
        });
    }

    private IReadOnlyList<IReadOnlyList<TreeAction>> ChipMenu(
        MachineHost host,
        RomSelection selection,
        RomChip chip,
        RomTarget[] builds)
    {
        string? blocked = OffTo("change its ROMs");
        string key = ChipKey(selection, chip.Socket);
        IEnumerable<RomEntry> known = host.RomCatalog?.RomsFor(selection.Hardware, chip.Socket) ?? [];
        TreeAction another = new(Icon: null, "Use Another File...", () => _ = ChooseRomFile(host, selection, chip))
        {
            Blocked = blocked,
        };

        return
        [
            [
                .. known.Where(rom => rom != chip.Rom).Select(rom => new TreeAction(
                    Icon: null,
                    $"Use {rom.Id}, {rom.Title}",
                    () => ChangeRoms(host, "chips", key, rom.Id))
                {
                    Blocked = blocked,
                }),
            ],
            [
                .. builds.Where(build => build.Id != chip.Live?.Id).Select(build => new TreeAction(
                    Icon: null,
                    $"Use {build.DisplayName} (live)",
                    () => ChangeRoms(host, "chips", key, new JsonObject { ["sdk"] = build.Id }))
                {
                    Blocked = blocked,
                    Hint = build.Title,
                }),
            ],
            [another],
        ];
    }

    // The ROMs for a socket that the SDK folders among the places build.
    private IEnumerable<RomTarget> LiveRoms(RomHardware hardware, RomSocket socket) => _session.RomPlaces
        .Where(place => place.IsOn)
        .Select(place => place.Path)
        .OfType<string>()
        .SelectMany(path => RomProject.In(path)?.Targets ?? [])
        .DistinctBy(target => target.Id)
        .Where(target => target.Fits.Contains($"{hardware.Board}/{socket.Id}"));

    // Says which ROMs the machine is missing, with the ways to go on, and shows them in the ROMs section.
    private void SayMissingRoms()
    {
        RomSection.Open = true;
        Refresh();
        MachineHost host = _session.Host;
        List<(string Label, Action Act)> ways = [];
        if (_session.RomPlaces.Any(place => place is { Path: null, IsOn: false }))
        {
            ways.Add(("Switch On the SDK", () =>
            {
                _session.SwitchRomPlace(RomPlace.SdkKey, on: true);
                Try(_session.LookForRoms);
            }));
        }

        RomEntry? wanted = host.Roms.SelectMany(roms => roms.Chips).Where(chip => chip.IsMissing).Select(chip => chip.Rom).FirstOrDefault(rom => rom is not null);
        if (wanted is not null) { ways.Add(("Locate File...", () => _ = LocateRom(wanted))); }
        // Their sizes and hashes are in the rows' tooltips.
        IEnumerable<string?> missing = host.Roms.Select(roms => roms.Missing(brief: true));
        _window.Notify(string.Join("\n", missing.OfType<string>()), "error", ways);
    }

    // Asks for a ROM's file, and adds the one that has it to the places looked in. For a patch, it is the original's.
    private async Task LocateRom(RomEntry rom)
    {
        RomEntry asked = rom.Patch is { } patch ? RomPatchSource.Original(RomCatalog.BuiltIn, rom, patch) : rom;
        IReadOnlyList<IStorageFile> files = await _window.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = $"Locate {asked.Id}, {asked.Title}",
            AllowMultiple = false,
        });

        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path) { return; }
        RomFolderSource source = new(path, RomScanner.BuiltIn);
        if (source.Find(asked) is null && source.Find(rom) is null)
        {
            _window.Notify($"{Path.GetFileName(path)} isn't {asked.Id}: its size or SHA-256 differs.");
            return;
        }

        _session.AddRomPlace(path);
        Try(_session.LookForRoms);
    }

    // Asks for a file to put in a socket, whatever ROM it is, as long as it is the socket's size.
    private async Task ChooseRomFile(MachineHost host, RomSelection selection, RomChip chip)
    {
        IReadOnlyList<IStorageFile> files = await _window.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = $"Choose the {selection.Name}'s {chip.Socket.Name} ROM",
            AllowMultiple = false,
        });

        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path) { return; }
        long size = new FileInfo(path).Length;
        if (size != chip.Socket.Size)
        {
            _window.Notify($"{Path.GetFileName(path)} is {size:N0} bytes, and the {chip.Socket.Name} socket takes {chip.Socket.Size:N0}.");
            return;
        }

        ChangeRoms(host, "chips", ChipKey(selection, chip.Socket), new JsonObject { ["file"] = path });
    }

    private void ChangeRoms(MachineHost host, string kind, string key, JsonNode? value)
    {
        _romRevision++;
        Try(() =>
        {
            if (ReferenceEquals(host, _session.Host)) { _session.SetRoms(kind, key, value); }
        });
    }

    private static string ChipKey(RomSelection selection, RomSocket socket) => $"{selection.Key}/{socket.Id}";

    private static FlatButton MenuButton(string icon, string name, IReadOnlyList<IReadOnlyList<TreeAction>> menu)
    {
        FlatButton button = FlatButton.Icon(icon, name);
        button.Focusable = true;
        button.Click += (_, _) => ViewTree.Menu(menu).Open(button);
        return button;
    }
}
