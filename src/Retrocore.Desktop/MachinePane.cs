// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Platform.Storage;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using System.Globalization;
using System.Runtime.CompilerServices;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The machine's side pane, as the extension's Retrocore views are: the Machine section with the machine, its
///  settings and its hardware slot by slot; the Drives section with each controller's drives and their media; and
///  Display and Sound with the display panel's options. Each action is the extension's, from Switch Machine and Add
///  Card to Insert Media and Save Disk As. It also builds the Machine Library (<see cref="Library"/>), which the
///  window shows beside the machine's view.
/// </summary>
internal sealed partial class MachinePane : ScrollViewer
{
    // The icons of the Machine section's rows, by hardware id, when the row is not a slot.
    private static readonly Dictionary<string, string> s_hardwareIcons = new()
    {
        ["cpu"] = "chip",
        ["rom"] = "file-binary",
        ["memory"] = "server",
        ["video"] = "device-desktop",
        ["builtIn"] = "plug",
        ["gamePort"] = "game",
        ["joysticks"] = "game",
        ["cassette"] = "cassette",
        ["auxiliary"] = "extensions",
    };

    private readonly MainWindow _window;
    private readonly MachineSession _session;
    private readonly DesktopSettings _settings;
    private readonly ViewTree _machineTree = new();
    private readonly ViewTree _driveTree = new();
    private readonly ViewSection _machine;
    private readonly ViewSection _drives;
    private (string? File, bool Running)? _machineActionsFor;
    private readonly StackPanel _display = new() { Margin = new Thickness(0, 2, 0, 8) };
    // The machine the Display and Sound section was built for, with the sound modes and screens it offered then.
    private string? _displayFor;

    /// <summary>
    ///  Creates the pane.
    /// </summary>
    /// <param name="window">The window, for its dialogs and file pickers.</param>
    /// <param name="session">The machine.</param>
    /// <param name="settings">The settings Fast disk is kept in.</param>
    internal MachinePane(MainWindow window, MachineSession session, DesktopSettings settings)
    {
        _window = window;
        _session = session;
        _settings = settings;
        _machine = new ViewSection("Machine", _machineTree, first: true);
        _machine.OpenChanged += (_, _) =>
        {
            if (_machine.Open) { Refresh(); }
        };

        _drives = new ViewSection("Drives", _driveTree);
        _recent = new ViewSection("Recent", _recentTree, first: true);
        _starredSection = new ViewSection("Starred", _starredTree);
        _saved = new ViewSection("Saved", _savedTree);
        Library = LibraryView();
        HorizontalScrollBarVisibility = ScrollBarVisibility.Auto;
        Content = new StackPanel
        {
            Children =
            {
                _machine, _drives, new ViewSection("Display and Sound", _display)
            }
        };

        // The list is read again when another machine is shown, the one shown starts or stops, or one set aside is
        // discarded, not as its media change, as reading it looks through every data folder.
        (string? File, bool Running, int Aside) listed = (session.MachineFile, session.Running, session.SetAsideFiles.Count);
        session.Changed += (_, _) =>
        {
            (string? File, bool Running, int Aside) now = (session.MachineFile, session.Running, session.SetAsideFiles.Count);
            if (listed != now)
            {
                listed = now;
                RefreshMachines();
            }

            Refresh();
        };

        RefreshMachines();
        Refresh();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The theme's scroll viewer template, which a type of its own would not otherwise get: without it the pane
    ///   has no scroll bar and clips what does not fit.
    ///  </para>
    /// </remarks>
    protected override Type StyleKeyOverride => typeof(ScrollViewer);

    /// <summary>
    ///  Gets the Machine section's tree, for the smoke run's checks.
    /// </summary>
    internal ViewTree MachineTree => _machineTree;

    /// <summary>
    ///  Gets the Drives section's tree, for the smoke run's checks.
    /// </summary>
    internal ViewTree DriveTree => _driveTree;

    /// <summary>
    ///  Gets whether the Machine section is open and needs the BASIC line count on refresh.
    /// </summary>
    internal bool ShowsBasic => _machine.Open;

    /// <summary>
    ///  Draws the sections from the machine as it is now. Unchanged rows are left as they are.
    /// </summary>
    internal void Refresh() => Refresh(_session.Host.SnapshotRefresh(includeBasic: ShowsBasic));

    /// <summary>
    ///  Draws the sections from a host snapshot already taken under the machine gate.
    /// </summary>
    /// <param name="snapshot">The gate-consistent refresh snapshot.</param>
    internal void Refresh(MachineHostSnapshot snapshot)
    {
        MachineHost host = _session.Host;
        _snapshot = snapshot;
        IReadOnlyList<HardwareRow> hardware = snapshot.Hardware;
        IReadOnlyList<DeviceState> devices = snapshot.Devices;
        List<(HardwareRow Row, List<DeviceState> Devices)> rows = Group(hardware, devices, out List<DeviceState> loose);

        _machineTree.Show(MachineRows(host, hardware, rows, snapshot.Basic));
        _driveTree.Show(DriveRows(rows, loose, snapshot));
        // Replacing the header buttons on a periodic refresh dismisses an open menu.
        (string? File, bool Running) actionsFor = (_session.MachineFile, _session.Running);
        if (_machineActionsFor != actionsFor)
        {
            _machineActionsFor = actionsFor;
            _machine.SetActions(
                actionsFor.Running ? [] : [new("arrow-swap", "Switch Machine...", () => _ = SwitchMachine())],
                [[new(Icon: null, "Start Machine...", () => _ = StartMachine()), new(Icon: null, "Reset Saved Machine...", () => _ = ResetSaved())], .. MachineFileMenu()]);
        }

        // A missing disk is said by its file's name, with Locate on its drive; other problems in their own words.
        _missing = _session.Missing(devices);
        List<string> problems =
        [
            .. _missing.Select(medium => $"{Path.GetFileName(medium.Path)} is missing, so {medium.Name} is empty. Locate it in Drives."),
            .. _session.Problems.Where(problem => !_missing.Any(medium => problem.Contains(medium.Path, LaunchMedia.PathComparison))),
        ];

        _machine.SetMessage(problems.Count == 0 ? null : string.Join(" ", problems));
        if (!ReferenceEquals(_missingSaid, host))
        {
            _missingSaid = host;
            if (_missing.Count != 0) { SayMissing(host); }
        }

        foreach (string note in _session.TakeOutputNotes(snapshot.OutputNotices)) { _window.Notify(note, "warning"); }

        // The badge counts the disks and tapes changed in the machine and not yet saved to their images, in drives or
        // ejected.
        int ejected = snapshot.UnsavedEjected.Count;
        int changed = ejected + devices.Count(device => device.Media?.Changed == true && device.Can(MediaOperations.Save));
        _drives.SetBadge(changed, $"{changed} {(changed == 1 ? "disk or tape" : "disks or tapes")} with unsaved changes");

        // Built again for another machine, or when a card changes what this one offers, as adding a Mockingboard does.
        string displayFor = $"{RuntimeHelpers.GetHashCode(host)}|{string.Join(',', host.SoundModes)}|{string.Join(',', host.Screens)}";
        if (_displayFor != displayFor)
        {
            _displayFor = displayFor;
            BuildDisplay(host);
        }
    }

    // The images the machine's file has in drives that are not there, as last drawn, and the machine they were last said
    // of in a notification.
    private IReadOnlyList<MissingMedium> _missing = [];
    private MachineHost? _missingSaid;

    private void SayMissing(MachineHost host)
    {
        MissingMedium first = _missing[0];
        string rest = _missing.Count == 1 ? "" : $", and {_missing.Count - 1} more {(_missing.Count == 2 ? "is" : "are")} missing";
        _window.Notify(
            $"{host.Name} cannot find {Path.GetFileName(first.Path)}, which was in {Path.GetDirectoryName(first.Path)}{rest}. {first.Name} is empty until you locate it.",
            "warning",
            [("Locate...", () => _ = Locate(host, first))]);
    }

    // Asks where a missing image is now, and puts it back in its drive, with any others that are beside it.
    private async Task Locate(MachineHost host, MissingMedium medium)
    {
        string format = Path.GetExtension(medium.Path).TrimStart('.');
        string file = Path.GetFileName(medium.Path);
        IReadOnlyList<IStorageFile> files = await _window.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = $"Locate {file}",
            AllowMultiple = false,
            SuggestedFileName = file,
            FileTypeFilter = [.. format.Length == 0 ? [] : Filters($".{format} images", [format]), FilePickerFileTypes.All],
        });

        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path || !await SavedForMachine(path)) { return; }
        if (!ReferenceEquals(host, _session.Host))
        {
            _window.Notify("The machine changed while the file was chosen, so nothing was inserted.", "warning");
            return;
        }

        IReadOnlyList<MissingMedium> found = [];
        Try(() => found = _session.Locate(medium, path));
        if (found.Count == 0) { return; }
        _window.Notify(
            $"{string.Join(", ", found.Select(each => $"{Path.GetFileName(each.Path)} is in {each.Name}"))} again. {_session.Name} will find {(found.Count == 1 ? "it" : "them")} there from now on.",
            "info");
    }

    // The hardware rows, each with the devices on it, and the devices no row claims.
    private static List<(HardwareRow Row, List<DeviceState> Devices)> Group(
        IReadOnlyList<HardwareRow> hardware,
        IReadOnlyList<DeviceState> devices,
        out List<DeviceState> loose)
    {
        Dictionary<string, DeviceState> byId = devices.ToDictionary(device => device.Id);
        HashSet<string> claimed = [];
        List<(HardwareRow, List<DeviceState>)> rows = [];
        foreach (HardwareRow row in hardware)
        {
            List<DeviceState> on = [];
            foreach (string id in row.Devices ?? [])
            {
                if (byId.TryGetValue(id, out DeviceState? device) && claimed.Add(id)) { on.Add(device); }
            }

            rows.Add((row, on));
        }

        loose = [.. devices.Where(device => !claimed.Contains(device.Id))];
        return rows;
    }

    private static bool IsEmpty(HardwareRow row) => row.Value is "empty" or "none";

    private static string HardwareTooltip(HardwareRow row) => $"**{Tip.Escape(row.Name)}**: {Tip.Escape(row.Value)}\n\n{Tip.Escape(row.Description)}";

    // The Machine section: the machine, with its settings and hardware under it, then its BASIC program, and while it
    // is off a row to switch to another.
    private List<TreeNode> MachineRows(
        MachineHost host,
        IReadOnlyList<HardwareRow> hardware,
        List<(HardwareRow Row, List<DeviceState> Devices)> rows,
        (string DisplayName, int Lines)? basicInfo)
    {
        bool running = _session.Running;
        HardwareRow? model = hardware.FirstOrDefault(row => row.Id == "model");
        string status = !running ? "off" : host.Stopped is not null ? "stopped" : "running";
        string machine = host.KeyMapName;

        List<TreeNode> children = [];
        if (_session.CatalogMachine is { Choices.Count: > 0 } catalog)
        {
            children.Add(new TreeNode
            {
                Id = "settings",
                Label = "Settings",
                Icon = "settings-gear",
                Description = running ? "read-only while running" : null,
                Tooltip = running
                    ? "Hardware settings. Stop the machine to change them."
                    : "Hardware settings. Compatible added cards and media are preserved.",
                State = running ? TreeState.Collapsed : TreeState.Expanded,
                Children = [.. catalog.Choices.Select(choice => SettingRow(choice, running))],
            });
        }

        foreach ((HardwareRow row, List<DeviceState> devices) in rows.Where(entry => entry.Row.Id != "model"))
        {
            children.Add(HardwareRowNode(row, devices));
        }

        string name = _session.Name;
        bool unsaved = ShownIsUnsaved();
        string tooltip = (model is null ? "" : $"**{Tip.Escape(model.Name)}**: {Tip.Escape(model.Value)}\n\n{Tip.Escape(model.Description)}\n\n")
            + (!running
                ? $"*{Tip.Escape(name)}* · Off"
                : host.Stopped is { } why
                    ? $"*{Tip.Escape(name)}* · Stopped ({Tip.Escape(why)}). Press Ctrl+F12 to reset it."
                    : $"*{Tip.Escape(name)}* · Running")
            + (unsaved ? $"\n\n{UnsavedTip}" : "");

        List<TreeNode> roots =
        [
            new TreeNode
            {
                Id = "machine",
                Label = model?.Name ?? name,
                Description = string.Join(" · ", new[] { model?.Value, status }.Where(part => part is not null)),
                IconControl = () => MachineIcon.Create(machine, lit: running && host.Stopped is null),
                Tooltip = tooltip,
                Unsaved = unsaved,
                State = TreeState.Expanded,
                Children = children,
                Inline = [.. ShownStar(), .. running
                    ? [new("debug-restart", "Restart", () => _ = Release("restarting", _session.Restart, keeping: true)), new("debug-stop", "Stop", () => _ = Stop())]
                    : (TreeAction[])[.. ShownSave(), new("arrow-swap", "Switch Machine...", () => _ = SwitchMachine()), new("play", "Start This Machine", () => Try(_session.Start))]],
            },
        ];

        if (running && basicInfo is { } basic)
        {
            roots.Add(new TreeNode
            {
                Id = "basic",
                Label = "BASIC program",
                Description = $"{basic.DisplayName} · {(basic.Lines == 0 ? "no program" : basic.Lines == 1 ? "1 line" : $"{basic.Lines} lines")}",
                Icon = "file-code",
                Tooltip = $"**BASIC program**: {Tip.Escape(basic.DisplayName)} program in memory.",
            });
        }

        if (!running)
        {
            roots.Add(new TreeNode
            {
                Id = "switch",
                Label = "Switch to Another Machine…",
                Icon = "arrow-swap",
                Tooltip = "Choose a different machine",
                Command = () => _ = SwitchMachine(),
            });
        }

        return roots;
    }

    // One setting: its value, and while off a click to pick another.
    private TreeNode SettingRow(MachineChoice choice, bool running)
    {
        object value = MachineCatalog.Value(choice, _session.Configuration);
        ChoiceValue? chosen = choice.Values.FirstOrDefault(candidate => Equals(candidate.Value, value));
        object implied = MachineCatalog.Implied(choice, _session.Configuration);
        string standard = choice.Values.FirstOrDefault(candidate => Equals(candidate.Value, implied))?.Label ?? implied.ToString() ?? "";
        string tooltip = $"**{Tip.Escape(choice.Label)}**: {Tip.Escape(chosen?.Label ?? value.ToString() ?? "")}";
        if (chosen?.Detail is { } detail) { tooltip += $"\n\n{Tip.Escape(detail)}"; }
        tooltip += $"\n\nDefault: {Tip.Escape(standard)}.";
        if (running) { tooltip += " Stop the machine to change this setting."; }

        return new TreeNode
        {
            Id = $"setting/{choice.Option}",
            Label = choice.Label,
            Description = chosen?.Label ?? value.ToString(),
            Tooltip = tooltip,
            Command = running ? null : () => _ = ChangeSetting(choice),
        };
    }

    // A piece of the installed hardware, with its switches under it.
    private TreeNode HardwareRowNode(HardwareRow row, List<DeviceState> devices)
    {
        bool empty = IsEmpty(row);
        int drives = devices.Count;
        List<TreeAction> inline = [];
        if (row.Actions?.Contains("addCard") == true) { inline.Add(new("add", "Add Card...", () => _ = AddCard(row))); }
        if (row.Actions?.Contains("removeCard") == true)
        {
            inline.Add(new("trash", "Remove Card", () => _ = RemoveCard(row, devices)));
        }

        return new TreeNode
        {
            Id = $"hardware/{row.Id}",
            Label = row.Name,
            Description = drives == 0 || empty ? row.Value : $"{row.Value} · {drives} drive{(drives == 1 ? "" : "s")}",
            Tooltip = HardwareTooltip(row),
            Icon = empty ? "circle-outline" : s_hardwareIcons.GetValueOrDefault(row.Id, "circuit-board"),
            IconColour = empty ? Palette.Disabled : Palette.Icon,
            State = (row.Settings?.Length ?? 0) > 0 ? TreeState.Collapsed : TreeState.None,
            Inline = inline,
            Children = [.. (row.Settings ?? []).Select(setting => new TreeNode
            {
                Id = $"hardware/{row.Id}/{setting.Id}",
                Label = setting.Label,
                Description = setting.Value ? "on" : "off",
                Tooltip = $"**{Tip.Escape(setting.Label)}**: {Tip.Escape(setting.Description)}",
                Checked = setting.Value,
                Check = ticked => Try(() => _session.Hardware(row.Id, new JsonObject
                {
                    ["action"] = "setSetting",
                    ["setting"] = setting.Id,
                    ["value"] = ticked,
                })),
            })],
        };
    }

    // The Drives section: each controller with drives on it, its drives under it, and each drive's details under that.
    private List<TreeNode> DriveRows(
        List<(HardwareRow Row, List<DeviceState> Devices)> rows,
        List<DeviceState> loose,
        MachineHostSnapshot snapshot)
    {
        List<TreeNode> roots = [];
        foreach ((HardwareRow row, List<DeviceState> devices) in rows.Where(entry => entry.Devices.Count > 0))
        {
            roots.Add(new TreeNode
            {
                Id = $"controller/{row.Id}",
                Label = row.Name,
                Description = row.Value,
                Tooltip = HardwareTooltip(row),
                Icon = s_hardwareIcons.GetValueOrDefault(row.Id, "circuit-board"),
                State = TreeState.Expanded,
                Children = [.. devices.Select(device => DriveRow(device, snapshot))],
            });
        }

        roots.AddRange(loose.Select(device => DriveRow(device, snapshot)));
        return roots;
    }

    private TreeNode DriveRow(DeviceState device, MachineHostSnapshot snapshot)
    {
        MachineHost host = _session.Host;
        bool running = _session.Running;
        // An output device's warning is long, so it goes in the tip, as the extension has it, not a row that would
        // widen the pane over the screen.
        string warning = device.Output is not null && device.Media?.Warning is { } text ? $"\n\n⚠ {Tip.Escape(text)}" : "";
        string details = string.Join("\n", device.Details.Select(row => $"- {row.Detail}: {Tip.Escape(row.Value)}"));
        string tooltip = $"**{Tip.Escape(device.Info.Name)}**: {Tip.Escape(device.Info.Description)}\n\n{details}{warning}";

        // A tape blank made by starting RECORD is only possible while the machine runs; inserted blanks can be made
        // while it is off too. The only changed media to save while off are those the recovery journal kept.
        List<TreeAction> inline = [];
        MissingMedium? missing = _missing.FirstOrDefault(medium => medium.Device == device.Id);
        if (missing is not null)
        {
            inline.Add(new("search", "Locate Missing Image...", () => _ = Locate(host, missing)));
            tooltip = $"**{Tip.Escape(Path.GetFileName(missing.Path))}** is missing. It was at {Tip.Escape(missing.Path)}.\n\n{tooltip}";
        }

        bool blanks = device.Info.Blanks.Count > 0
            && (running || device.Info.Blanks.Any(blank => blank.Creation != BlankCreation.Record));

        if (blanks)
        {
            inline.Add(new("new-file", "New Blank Image...", () => _ = NewBlank(device)));
        }

        if (device.Can(MediaOperations.Insert))
        {
            string insert = device.Kind == DeviceKind.Cartridge ? "Insert Cartridge..." : "Insert Media...";
            inline.Add(new("add", insert, () => _ = Insert(device)));
        }

        if (device.Can(MediaOperations.Folder))
        {
            inline.Add(new("folder", "Insert Folder...", () => _ = InsertFolder(device)));
        }

        // A tape drive with keys, as the PET's Datasettes have, presses them on the tape in it. Others record to a
        // file named first. Either way a recording is a changed tape, saved as a disk is.
        bool deck = device.Kind == DeviceKind.TapeDrive && device.Can(MediaOperations.Keys);
        if (running && deck)
        {
            if (device.Media is not null) { inline.Add(new("play", "Play", () => Act(device, "play"))); }
            inline.Add(new("record", "Record", () => Act(device, "record")));
            if (device.Media is not null)
            {
                inline.Add(new("debug-stop", "Stop", () => Act(device, "stop")));
                inline.Add(new("history", "Rewind", () => Act(device, "rewind")));
            }
        }
        else if (running && device.Can(MediaOperations.Record))
        {
            string record = device.Kind is DeviceKind.Printer or DeviceKind.SerialPort ? "Send to File..." : "Record to...";
            inline.Add(new("record", record, () => _ = Record(device)));
        }

        if (device.Media is not null && device.Can(MediaOperations.Eject))
        {
            inline.Add(new("eject", "Eject", () => Act(device, "eject")));
        }

        if (running && device.Kind == DeviceKind.Cartridge && device.ResetRequired)
        {
            inline.Add(new("debug-restart", "Reset to Start", () => Try(() =>
            {
                if (!ResetCartridge(host, _session.Host, device))
                {
                    _window.Notify($"Retrocore: {device.Info.Name} changed since Reset to Start was offered, so nothing was reset.", "warning");
                }

                Refresh();
            })));
        }

        if (device.Media is { } media && device.Can(MediaOperations.WriteProtect))
        {
            inline.Add(media.WriteProtected
                ? new("unlock", "Allow Writes", () => Act(device, "writeProtect", new JsonObject
                {
                    ["writeProtected"] = false
                }))
                : new("lock", "Write Protect", () => Act(device, "writeProtect", new JsonObject
                {
                    ["writeProtected"] = true
                })));
        }

        if (device.Media?.Changed == true && device.Can(MediaOperations.Save))
        {
            inline.Add(new("save", "Save Image", () => _ = Save(device)));
        }

        List<IReadOnlyList<TreeAction>> menu = [];
        if (blanks)
        {
            menu.Add([new("new-file", "New Blank Image...", () => _ = NewBlank(device))]);
        }

        if ((running || device.Media?.Changed == true) && device.Media is not null && device.Can(MediaOperations.Save))
        {
            string saveAs = device.Kind == DeviceKind.TapeDrive ? "Save Tape As..." : "Save Disk As...";
            menu.Add([new(Icon: null, saveAs, () => _ = SaveAs(device))]);
        }

        if (device.CanBrowse)
        {
            menu.Add([new("files", "Browse Files", () => _window.ShowMedia().OpenDrive(device.Id))]);
        }

        if (device.Media is not null && device.Can(MediaOperations.Save))
        {
            menu.Add([new("history", "Show History...", () => _ = ShowHistory(device))]);
        }

        // Revert reads the image again in place of the disk, through the drive's insert, with Undo.
        if ((running || device.Media?.Changed == true) && device.Kind != DeviceKind.Cartridge && snapshot.FromImageIds.Contains(device.Id))
        {
            menu.Add([new("discard", "Revert to Image", () => _ = RevertDrive(device, host))]);
        }

        return new TreeNode
        {
            Id = device.Id,
            Label = device.Info.Name,
            RefreshKey = device.Generation?.ToString(CultureInfo.InvariantCulture),
            Description = missing is null ? device.Summary : $"missing: {Path.GetFileName(missing.Path)}",
            Icon = missing is not null ? "warning" : DriveBar.IconOf(device) ?? device.Kind switch
            {
                DeviceKind.BlockStorage => "database",
                DeviceKind.Printer => "output",
                DeviceKind.SerialPort => "plug",
                DeviceKind.Cartridge => "package",
                _ => "save"
            },
            IconColour = Palette.OfDrive(device, Palette.Icon, Palette.Disabled),
            Tooltip = tooltip,
            Revision = device.Kind == DeviceKind.Cartridge ? $"{RuntimeHelpers.GetHashCode(host)}:{device.Generation}" : null,
            State = TreeState.Collapsed,
            Inline = inline,
            Menu = menu,
            // The changed disks the machine ejected come first under their drive, then its details.
            Children =
            [
                .. snapshot.UnsavedEjected.Where(disk => disk.Drive.Id == device.Id).Select(disk => EjectedRow(device, disk.Ejected, disk.Label)),
                .. device.Details.Select(row => new TreeNode
                {
                    Id = $"{device.Id}/{row.Detail}",
                    Label = row.Detail,
                    Description = row.Value,
                    Tooltip = Tip.Escape(row.Value),
                }),
            ],
        };
    }

    // A changed disk the machine ejected, under its drive, as the extension shows it: saved, saved as another image,
    // put back in its drive, or let go, which Undo can put back. Each acts in the machine that showed it.
    private TreeNode EjectedRow(DeviceState device, string ejected, string label)
    {
        MachineHost host = _session.Host;
        bool Still() => ReferenceEquals(host, _session.Host);
        string file = Path.GetFileName(label) is { Length: > 0 } name ? name : label;
        JsonObject Which() => new() { ["ejected"] = ejected };
        List<TreeAction> inline =
        [
            new("save", "Save", () => _ = Send(args => _session.Device(device.Id, "save", args), Which(), Still)),
        ];

        if (device.Can(MediaOperations.Insert))
        {
            inline.Add(new("debug-step-back", "Insert Again", () => _ = InsertAgain(device, ejected, file, Still)));
        }

        inline.Add(new("discard", "Discard", () => _ = DiscardEjected(device, file, Which(), Still)));

        return new TreeNode
        {
            Id = $"{device.Id}/ejected/{ejected}",
            Label = "Ejected",
            Description = $"{file} · ejected by the machine",
            Tooltip = $"**{Tip.Escape(file)}**: ejected from {Tip.Escape(device.Info.Name)} with unsaved changes.",
            Icon = "debug-step-out",
            Reveal = true,
            Inline = inline,
            Menu = [[new(Icon: null, "Save Disk As...", () => _ = SaveAs(device, ejected: ejected, still: Still))]],
        };
    }

    // Lets go of a changed disk the machine ejected, asking first while the machine is off (LetGo).
    private async Task DiscardEjected(DeviceState device, string file, JsonObject args, Func<bool> still)
    {
        if (!await LetGo($"Discard {file} ejected from {device.Info.Name}?", "Discard")) { return; }
        await Send(request => _session.Device(device.Id, "discard", request), args, still, subject: file);
    }

    // Revert to Image from the drive's menu, asking first while the machine is off (LetGo).
    private async Task RevertDrive(DeviceState device, MachineHost host)
    {
        string file = device.Media is { } media ? Path.GetFileName(media.Label) : "its image";
        if (device.Media?.Changed == true && !await LetGo($"Revert the {Medium(device)} in {device.Info.Name} to {file}?", "Revert"))
        {
            return;
        }

        Revert(device.Id, device.Generation, () => ReferenceEquals(host, _session.Host));
    }

    // While the machine is off nothing keeps a history version of a disk let go, so its changes live only in the Undo
    // this window holds, gone once it shows another machine or closes: the person is asked first, as the extension
    // asks before an off machine lets one go. Running, it goes without asking.
    private async Task<bool> LetGo(string question, string button) =>
        _session.Running
            || await _window.Ask($"{question} The machine is off, so its changes can be put back with Undo only until another machine is shown or the app closes.", [button]) == button;

    // Puts a disk the machine ejected back in its drive; a changed disk there that is let go can be put back with Undo.
    private async Task InsertAgain(DeviceState device, string ejected, string file, Func<bool> still)
    {
        string? outgoing = _session.Host.DeviceStates().FirstOrDefault(state => state.Id == device.Id)?.Media is { } media
            ? Path.GetFileName(media.Label)
            : null;

        JsonObject? answer = null;
        JsonObject which = new() { ["ejected"] = ejected };
        bool done = await Send(args => answer = _session.Device(device.Id, "insertAgain", args), which, still);

        if (done && answer?["outcome"]?.GetValue<string>() == "inserted" && answer["undo"]?.GetValue<string>() is { } undo)
        {
            OfferUndo(device.Id, undo,
                $"Put {file} back in {device.Info.Name}. The changes to {outgoing ?? "the disk it held"} were discarded; Undo puts them back.",
                $"Restored {outgoing ?? "the disk it held"} to {device.Info.Name}.");
        }
    }

    /// <summary>
    ///  Resets the machine that offered a cartridge's Reset to Start action.
    /// </summary>
    /// <param name="origin">The host that drew the action.</param>
    /// <param name="current">The host now shown.</param>
    /// <param name="device">The cartridge as the action saw it.</param>
    /// <returns>Whether the reset went through.</returns>
    internal static bool ResetCartridge(MachineHost origin, MachineHost current, DeviceState device)
    {
        if (!ReferenceEquals(origin, current) || device.Kind != DeviceKind.Cartridge || device.Generation is not { } generation)
        {
            return false;
        }

        return origin.ResetCartridge(device.Id, generation);
    }

    // An action that may fail, as a file the machine cannot read: the error shows as a notification.
    private void Try(Action action)
    {
        try
        {
            action();
        }
        catch (Exception exception) when (exception is ArgumentException
            or InvalidOperationException
            or IOException
            or UnauthorizedAccessException
            or NotSupportedException
            or InvalidDataException)
        {
            _window.Notify(exception.Message);
        }

        Refresh();
    }

    // The drive's disk's versions, newest first, and what to do with the one picked: restore it to the drive, with
    // Undo, pin or unpin it, or delete it.
    private async Task ShowHistory(DeviceState device)
    {
        JsonObject? list = null;
        Try(() => list = _session.Host.History(new JsonObject { ["id"] = device.Id }));
        if (list is null) { return; }
        List<QuickPickItem<JsonObject>> items = HistoryItems(list);
        if (items.Count == 0)
        {
            _window.Notify($"No saved versions for {device.Info.Name}.", "info");
            return;
        }

        QuickPickItem<JsonObject>? picked = await _window.Pick(items, $"History — {Path.GetFileName(device.Media?.Label ?? device.Info.Name)}", "Select a version");
        if (picked?.Value is not { } chosen || chosen["id"]?.GetValue<string>() is not { } id) { return; }
        bool damaged = IsDamaged(chosen);
        bool pinned = chosen["pinned"]?.GetValue<bool>() == true;
        QuickPickItem<string>? action = await _window.Pick(
            VersionActions(chosen),
            picked.Label,
            damaged ? "Damaged version (can only be deleted)" : "Select an action");

        switch (action?.Value)
        {
            case "restore":
                // Through media's answers: a changed disk the history does not keep is asked about first.
                JsonObject? restored = null;
                JsonObject restore = new() { ["version"] = id, ["generation"] = device.Generation };
                bool done = await Send(args => restored = _session.Device(device.Id, "restoreVersion", args), restore);
                if (done && restored?["undo"]?.GetValue<string>() is { } undo)
                {
                    _window.Notify($"Restored {device.Info.Name} to {picked.Label}.", "info",
                        [("Undo", () => Act(device, "undo", new JsonObject { ["medium"] = undo }))]);
                }

                break;
            case "pin":
                Act(device, "pinVersion", new JsonObject
                {
                    ["version"] = id, ["pinned"] = !pinned, ["generation"] = device.Generation
                });

                break;
            case "delete":
                if (await _window.Ask($"Delete {(damaged ? "damaged " : "")}version {picked.Label}?", ["Delete"]) == "Delete")
                {
                    Act(device, "deleteVersion", new JsonObject
                    {
                        ["version"] = id, ["generation"] = device.Generation
                    });
                }

                break;
        }
    }

    /// <summary>
    ///  Gets the History picker's rows for a drive's disk, newest first: each version with what took it, its label, what
    ///  changed and whether it is pinned; and each damaged version, one whose manifest cannot be read, among them by
    ///  time, saying why.
    /// </summary>
    /// <param name="list">The listing, as <c>retro/mediaHistory</c> gives it.</param>
    /// <returns>The rows, each with its listing entry as its value.</returns>
    internal static List<QuickPickItem<JsonObject>> HistoryItems(JsonObject list)
    {
        IEnumerable<JsonObject> versions = (list["versions"] as JsonArray ?? []).OfType<JsonObject>();
        IEnumerable<JsonObject> damaged = (list["damaged"] as JsonArray ?? []).OfType<JsonObject>();
        return [.. versions.Concat(damaged)
            .OrderByDescending(entry => entry["id"]?.GetValue<string>() ?? "", StringComparer.Ordinal)
            .Select(HistoryItem)];
    }

    // A History picker row: a damaged version's says why; any other's what took it, its label, what changed and whether
    // it is pinned.
    private static QuickPickItem<JsonObject> HistoryItem(JsonObject entry)
    {
        if (IsDamaged(entry))
        {
            return new()
            {
                Label = VersionTime(entry),
                Description = $"damaged · {entry["reason"]?.GetValue<string>()}",
                Icon = "error",
                Value = entry,
            };
        }

        return new()
        {
            Label = VersionTime(entry),
            Description = string.Join(" · ", new[]
            {
                entry["why"]?.GetValue<string>(),
                entry["label"]?.GetValue<string>(),
                entry["differences"]?["summary"]?.GetValue<string>(),
                entry["pinned"]?.GetValue<bool>() == true ? "pinned" : null,
            }.Where(part => !string.IsNullOrEmpty(part))),
            Icon = "history",
            Value = entry,
        };
    }

    /// <summary>
    ///  Gets what can be done with a version picked from the History: restore it, pin or unpin it, or delete it; a
    ///  damaged one can only be deleted.
    /// </summary>
    /// <param name="version">The version's listing entry.</param>
    /// <returns>The actions.</returns>
    internal static List<QuickPickItem<string>> VersionActions(JsonObject version) => IsDamaged(version)
        ? [new() { Label = "Delete", Icon = "trash", Value = "delete" }]
        :
        [
            new() { Label = "Restore to Drive", Icon = "history", Value = "restore" },
            new() { Label = version["pinned"]?.GetValue<bool>() == true ? "Unpin" : "Pin", Value = "pin" },
            new() { Label = "Delete", Icon = "trash", Value = "delete" },
        ];

    // Whether a listing entry is a damaged version's: it says why its manifest cannot be read.
    private static bool IsDamaged(JsonObject entry) => entry["reason"] is not null;

    // A version's time as its row shows it: the clock today, with its date before.
    private static string VersionTime(JsonObject version)
    {
        if (!DateTime.TryParse(version["when"]?.GetValue<string>(), System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.RoundtripKind, out DateTime when))
        {
            return version["id"]?.GetValue<string>() ?? "";
        }

        DateTime local = when.ToLocalTime();
        return local.Date == DateTime.Today ? local.ToString("T", System.Globalization.CultureInfo.CurrentCulture) : local.ToString("g", System.Globalization.CultureInfo.CurrentCulture);
    }

    private void Act(DeviceState device, string action, JsonObject? args = null)
    {
        args ??= [];
        if (device.Kind == DeviceKind.Cartridge && device.Generation is { } generation)
        {
            args["generation"] ??= generation;
        }

        _ = Send(answer => _session.Device(device.Id, action, answer), args, recording: action == "record");
    }

    /// <summary>
    ///  Gets the devices with disks whose changes are not saved to their images.
    /// </summary>
    internal IReadOnlyList<DeviceState> Unsaved => [.. _session.Host.DeviceStates().Where(device => device.Media?.Changed == true && device.Can(MediaOperations.Save))];

    /// <summary>
    ///  Gets whether any disk has changes not saved to its image, in a drive or ejected from one by the machine.
    /// </summary>
    internal bool HasUnsaved => Unsaved.Count != 0 || _session.Host.UnsavedEjected().Count != 0;

    /// <summary>
    ///  Gets whether stopping or closing would lose a disk's or tape's changes: one the recovery journal cannot keep,
    ///  as one no image gave, or one the machine ejected that came from no image, or any when the machine keeps no
    ///  journal.
    /// </summary>
    internal bool HasUnsavedToLose => _session.KeepsChanges
        ? Unsaved.Any(device => !_session.Host.Keeps(device.Id)) || _session.Host.UnsavedEjected(unkept: true).Count != 0
        : HasUnsaved;

    /// <summary>
    ///  Asks about each disk whose changes are not saved before something that sets the machine up again would lose
    ///  them: save it, or let the changes go.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The machine holds still from the first question, so it cannot change a disk after its question or one it was
    ///   not asked about; it stays held for what follows, which builds it again, and runs on if the person cancels.
    ///   Each disk is asked about until it is saved or let go: one whose save could not keep all of it, as a lossy
    ///   format's, is asked about again, and goes only if it is let go.
    ///  </para>
    /// </remarks>
    /// <param name="what">What would lose them, such as <c>Stop</c>, for the question.</param>
    /// <param name="keeping">
    ///  Whether what follows keeps the machine's changed media in its recovery journal, as Stop, Restart and closing
    ///  do: then only those the journal cannot keep are asked about, or every one when the machine keeps no journal.
    /// </param>
    /// <returns>
    ///  True when every disk was saved, let go or kept, with the machine held; false when the person cancelled or a
    ///  save failed, with the machine running on.
    /// </returns>
    internal async Task<bool> ReleaseMedia(string what, bool keeping = false)
    {
        // One at a time: Stop, Restart, switching, starting, resetting and closing each hold the machine for their
        // questions, so one asking while another is would let go of the other's hold.
        if (Busy)
        {
            _window.Notify(BusyMessage, "info");
            return false;
        }

        Busy = true;
        MachineHost held = _session.Host;
        bool released = false;
        try
        {
            held.Pause();

            // Kept now, as the machine holds still: a journal that cannot be written asks about every changed disk
            // rather than lose what changed since its last checkpoint.
            if (keeping) { held.CheckpointNow(); }

            released = await AskAboutUnsaved(what, keeping && _session.KeepsChanges);
            return released;
        }
        finally
        {
            Busy = false;
            if (!released) { held.Resume(); }
        }
    }

    private const string BusyMessage = "Finish the open media prompt first.";

    /// <summary>
    ///  Gets whether something that sets the machine up again is asking about its changed disks, holding it still.
    /// </summary>
    internal bool Busy { get; private set; }

    /// <summary>
    ///  Holds the machine still, as before something that sets it up again: the window closing holds it, and asks
    ///  only when a disk has changes that would be lost. Its recovery journal keeps them first, so one that cannot be
    ///  written then asks about them rather than lose them as the app closes.
    /// </summary>
    internal void Hold()
    {
        _session.Host.Pause();
        _session.Host.CheckpointNow();
    }

    // Asks about each changed disk until it is saved or let go; says whether all were, or false when one was not.
    // Kept, the disks the recovery journal keeps are left to it.
    private async Task<bool> AskAboutUnsaved(string what, bool kept)
    {
        HashSet<(string Id, int? Generation)> discarded = [];
        HashSet<(string Id, int? Generation)> saved = [];
        while (Unsaved.FirstOrDefault(device => !discarded.Contains((device.Id, device.Generation))
            && !(kept && _session.Host.Keeps(device.Id))) is { } device)
        {
            (string Id, int? Generation) mount = (device.Id, device.Generation);
            string file = Path.GetFileName(device.Media?.Label) ?? "its image";
            string? answer = saved.Contains(mount)
                ? await _window.Ask(
                    $"{file} cannot store all changes from {device.Info.Name}. Discard remaining changes before {what}?",
                    ["Discard"])
                : await _window.Ask($"Save changes to {file} in {device.Info.Name} before {what}?", ["Save", "Discard"]);

            if (answer == "Discard")
            {
                discarded.Add(mount);
                continue;
            }

            saved.Add(mount);
            JsonObject save = new() { ["generation"] = device.Generation };
            if (answer is null || !await Send(args => _session.Device(device.Id, "save", args), save)) { return false; }
        }

        // The changed disks the machine ejected, which the host holds only while the machine does: asked about the same
        // way, by their ejected ids, unless the journal keeps them.
        HashSet<string> discardedEjected = [];
        HashSet<string> savedEjected = [];
        while (_session.Host.UnsavedEjected(unkept: kept).FirstOrDefault(disk => !discardedEjected.Contains(disk.Ejected)) is var (drive, ejected, label)
            && ejected is not null)
        {
            string file = Path.GetFileName(label) is { Length: > 0 } name ? name : "its image";
            string? answer = savedEjected.Contains(ejected)
                ? await _window.Ask(
                    $"{file} (ejected from {drive.Info.Name}) has changes its format cannot store. Discard them before {what}?",
                    ["Discard"])
                : await _window.Ask(
                    $"Save changes to {file} (ejected from {drive.Info.Name}) before {what}?",
                    ["Save", "Discard"]);

            if (answer == "Discard")
            {
                discardedEjected.Add(ejected);
                continue;
            }

            savedEjected.Add(ejected);
            JsonObject save = new() { ["ejected"] = ejected };
            if (answer is null || !await Send(args => _session.Device(drive.Id, "save", args), save)) { return false; }
        }

        return true;
    }

    // Lets changed disks go, then acts, as Stop, Restart, switching, starting another machine and resetting do. The
    // machine held for the questions runs on if the action left it in place, as when Stop could not write the Model
    // 100's RAM image or the new machine could not be built.
    private async Task Release(string what, Action action, bool keeping = false)
    {
        MachineHost held = _session.Host;
        if (!await ReleaseMedia(what, keeping)) { return; }
        Try(action);
        if (ReferenceEquals(_session.Host, held)) { held.Resume(); }
    }

    // Stops the machine, keeping its changed disks and tapes in its recovery journal, and says which it kept, with Save
    // All, Review and Discard, as the extension's stop notice does.
    private async Task Stop()
    {
        MachineHost running = _session.Host;
        await Release("stopping", _session.Stop, keeping: true);
        if (ReferenceEquals(_session.Host, running) || _session.Running) { return; }
        List<string> kept = KeptMedia(out int tapes);
        if (kept.Count == 0) { return; }
        string machine = _session.Name;
        string media = $"{kept.Count} {MediaNoun(kept.Count, tapes)}";
        MachineHost off = _session.Host;
        string after = _session.KeptAll
            ? "Changes are kept for next start."
            : "Latest changes could not be journaled; save them now.";

        _window.Notify(
            $"{machine} stopped with unsaved {media}: {string.Join(", ", kept)}. {after}",
            "info",
            [
                ("Save All", () => _ = WhileOff(off, SaveAll)),
                ("Review", Review),
                ("Discard", () => _ = WhileOff(off, () => DiscardKept(off, machine))),
            ]);
    }

    /// <summary>
    ///  Offers the disks and tapes the machine's last session kept, when it did not end cleanly, with Recover, Review
    ///  and Discard, as the extension does as it starts. The machine waits, off, meanwhile.
    /// </summary>
    internal void OfferRecovery()
    {
        if (_session.Crashed is not { } crashed) { return; }

        // The answer is for this journal alone: a machine set aside, put back meanwhile, has its own.
        string? id = crashed["id"]?.GetValue<string>();
        string machine = crashed["name"]?.GetValue<string>() is { Length: > 0 } name ? name : _session.Name;
        List<string> files = [.. (crashed["disks"] as JsonArray ?? []).Select(FileOf)];

        int tapes = crashed["tapes"]?.GetValue<int>() ?? 0;
        string last = "";
        if (DateTime.TryParse(crashed["kept"]?.GetValue<string>(), CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out DateTime when))
        {
            DateTime local = when.ToLocalTime();
            string time = local.Date == DateTime.Now.Date ? local.ToShortTimeString() : local.ToString("g", CultureInfo.CurrentCulture);
            last = $" (last recovery checkpoint: {time})";
        }

        string what = MediaNoun(files.Count, tapes);
        _window.Notify(
            $"{machine} did not stop cleanly. Unsaved {what}: {string.Join(", ", files)}{last}.",
            "warning",
            [
                ("Recover", () =>
                {
                    if (Resolve(recover: true, id))
                    {
                        _window.Notify($"Recovered unsaved {what} for {machine}.", "info");
                    }
                }),
                ("Review", () =>
                {
                    if (Resolve(recover: true, id)) { Review(); }
                }),
                ("Discard", () => _ = DiscardCrashed(machine, files, id)),
            ]);
    }

    /// <summary>
    ///  Offers, one notice each, the disks and tapes kept by the machines set aside for another: Show It
    ///  puts that machine back in place of this one, off, with them in its drives, setting this one aside in turn, and
    ///  Discard lets them go, asked once. A notice closed leaves them for the next start.
    /// </summary>
    internal void OfferSetAside()
    {
        foreach (JsonObject aside in _session.SetAside)
        {
            if (aside["id"]?.GetValue<string>() is not { } id)
            {
                continue;
            }

            string machine = aside["name"]?.GetValue<string>() is { Length: > 0 } name ? name : "A machine";
            List<string> files = [.. (aside["disks"] as JsonArray ?? []).Select(FileOf)];
            int tapes = aside["tapes"]?.GetValue<int>() ?? 0;
            string? revision = aside["revision"]?.GetValue<string>();
            _window.Notify(
                $"{machine} has unsaved {MediaNoun(files.Count, tapes)}: {string.Join(", ", files)}.",
                "warning",
                [
                    ("Show It", () => _ = ShowSetAside(id)),
                    ("Discard", () => _ = DiscardSetAside(id, machine, files, revision)),
                ]);
        }
    }

    // Puts a machine set aside back, asking first only about what this one's journal cannot keep, as Stop does.
    private async Task ShowSetAside(string id)
    {
        if (Busy)
        {
            _window.Notify(BusyMessage, "info");
            return;
        }

        // A machine put back whose last run did not end cleanly is offered; one left in place was offered already.
        MachineHost before = _session.Host;
        await Release("switching machines", () => _session.ShowSetAside(id), keeping: true);
        if (!ReferenceEquals(_session.Host, before))
        {
            _window.Reveal(PaneView.Machine);
            if (_session.Crashed is not null) { OfferRecovery(); }
        }
    }

    // Discard asks once, as nothing can put them back, and lets go only of what the person was asked about.
    private async Task DiscardSetAside(string id, string machine, List<string> files, string? revision)
    {
        string? answer = await _window.Ask(
            $"Discard unsaved changes for {machine} ({string.Join(", ", files)})? This cannot be undone.",
            ["Discard"]);

        if (answer != "Discard") { return; }
        Try(() =>
        {
            if (!_session.DiscardSetAside(id, revision))
            {
                throw new InvalidOperationException($"Saved state for {machine} changed; nothing was discarded.");
            }
        });
    }

    // A kept medium's file name, as the crash notice names it.
    private static string FileOf(JsonNode? label) =>
        Path.GetFileName(label?.GetValue<string>()) is { Length: > 0 } file ? file : "a disk";

    // Decides for the last session that did not end cleanly, saying why when it cannot.
    private bool Resolve(bool recover, string? id)
    {
        if (Busy)
        {
            _window.Notify(BusyMessage, "info");
            return false;
        }

        bool done = false;
        Try(() =>
        {
            if (!_session.ResolveCrash(recover, id))
            {
                throw new InvalidOperationException("Saved media changed; nothing was discarded.");
            }

            done = true;
        });

        return done;
    }

    // Discard asks once, as nothing can put them back.
    private async Task DiscardCrashed(string machine, List<string> files, string? id)
    {
        string? answer = await _window.Ask(
            $"Discard unsaved changes for {machine} ({string.Join(", ", files)})? This cannot be undone.",
            ["Discard"]);

        if (answer == "Discard") { Resolve(recover: false, id); }
    }

    // Lets go of what the stopped machine kept, asked once: only while that machine, off, is still the one shown once
    // the person answers.
    private async Task DiscardKept(MachineHost off, string machine)
    {
        List<string> kept = KeptMedia(out _);
        if (kept.Count == 0) { return; }
        if (off.JournalRevision is not { } revision)
        {
            _window.Notify($"Could not read recovery journal for {machine}.");
            return;
        }

        string? answer = await _window.Ask(
            $"Discard unsaved changes for {machine} ({string.Join(", ", kept)})? This cannot be undone.",
            ["Discard"]);

        if (answer != "Discard") { return; }
        if (Busy || !ReferenceEquals(_session.Host, off) || _session.Running)
        {
            _window.Notify($"{_session.Name} changed while confirming; nothing was discarded.", "info");
            return;
        }

        Try(() => _session.DiscardKept(revision));
    }

    // Saves each kept disk and tape in turn, asking only as Save does.
    private async Task SaveAll()
    {
        foreach (DeviceState device in Unsaved)
        {
            JsonObject save = new() { ["generation"] = device.Generation };
            if (!await Send(args => _session.Device(device.Id, "save", args), save)) { return; }
        }

        foreach ((DeviceState drive, string ejected, _) in _session.Host.UnsavedEjected())
        {
            JsonObject save = new() { ["ejected"] = ejected };
            if (!await Send(args => _session.Device(drive.Id, "save", args), save)) { return; }
        }
    }

    // Acts on the stopped machine's kept media only while that machine is still the one shown, off.
    private async Task WhileOff(MachineHost off, Func<Task> act)
    {
        if (Busy)
        {
            _window.Notify(BusyMessage, "info");
            return;
        }

        if (!ReferenceEquals(_session.Host, off) || _session.Running)
        {
            _window.Notify($"{_session.Name} is no longer stopped.", "info");
            return;
        }

        await act();
    }

    // Shows the Drives section, where the kept media are.
    private void Review() => _window.ShowDrives();

    // The changed disks and tapes in the machine, in drives and ejected, by file name, and how many are tapes.
    private List<string> KeptMedia(out int tapes)
    {
        List<string> kept = [];
        tapes = 0;
        foreach (DeviceState device in Unsaved)
        {
            string file = Path.GetFileName(device.Media?.Label) ?? "";
            kept.Add(file.Length != 0 ? file : device.Media?.Format ?? "a disk");
            if (device.Kind == DeviceKind.TapeDrive) { tapes++; }
        }

        foreach ((DeviceState drive, _, string label) in _session.Host.UnsavedEjected())
        {
            kept.Add(Path.GetFileName(label) is { Length: > 0 } file ? file : "a disk");
            if (drive.Kind == DeviceKind.TapeDrive) { tapes++; }
        }

        return kept;
    }

    // What count media, tapes of them tapes, are called: disk, tapes, or disks and tapes, as the extension says it.
    private static string MediaNoun(int count, int tapes)
    {
        string many = count == 1 ? "" : "s";
        return tapes == 0 ? $"disk{many}" : tapes == count ? $"tape{many}" : "disks and tapes";
    }

    // Sends a media action and answers what comes back, as the extension does: a changed disk that would leave its
    // drive is saved, saved as a new image or let go; a changed image is saved as a new one (the default), replaced,
    // or read again in its place; a lossy save is saved in the format that holds it all, saved anyway or saved as a
    // new image; and a read-only image is saved as a new one, or a read-only file made writable and saved. Says
    // whether the action went through.
    // Each answer goes back for the disk it was about (its mount's generation, or the mount in discards), so a disk
    // that went in while a question was open is never saved or let go by it.
    // A changed disk let go of can be put back with Undo, which the notice that says so offers; subject names the disk
    // the action is about, when the question that lets it go does not.
    private async Task<bool> Send(
        Func<JsonObject, JsonObject?> send, JsonObject args, Func<bool>? still = null, bool recording = false, string? subject = null)
    {
        string? outgoing = subject;
        MachineHost shown = _session.Host;
        while (true)
        {
            if (still is not null && !still()) { return false; }
            JsonObject? answer = null;
            bool failed = false;
            Try(() =>
            {
                failed = true;
                answer = send((JsonObject)args.DeepClone());
                failed = false;
            });

            if (failed) { return false; }
            string device = answer?["device"]?.GetValue<string>() ?? "";
            JsonNode? generation = answer?["generation"]?.DeepClone();
            DeviceState? state = _session.Host.DeviceStates().FirstOrDefault(candidate => candidate.Id == device);
            string name = state?.Info.Name ?? device;
            string medium = state is null ? "disk" : Medium(state);
            string file = Path.GetFileName(answer?["label"]?.GetValue<string>() ?? "");
            string label = file.Length != 0 ? file : "its image";
            switch (answer?["outcome"]?.GetValue<string>())
            {
                case null:
                    return true;
                case "saved":
                    Said(answer, name, medium);
                    return true;
                case "changed":
                    string? choice = await _window.Ask(
                        $"Save unsaved changes to {label} in {name}?", ["Save", "Save As...", "Discard"]);

                    if (choice is null) { return false; }
                    // A disk the machine ejected, which a card's removal would take, is named by its ejected id.
                    JsonNode? ejected = answer["ejected"]?.DeepClone();
                    if (choice == "Save As...")
                    {
                        JsonObject saveAs = [];
                        if (ejected is not null) { saveAs["ejected"] = ejected; }
                        if (!await SaveAsNew(device, generation, saveAs, still)) { return false; }
                    }
                    else if (choice == "Discard")
                    {
                        outgoing = file.Length != 0 ? file : outgoing;
                        JsonArray discards = args["discards"] as JsonArray ?? [];
                        JsonObject discard = new() { ["device"] = device, ["generation"] = generation };
                        if (ejected is not null) { discard["ejected"] = ejected; }
                        discards.Add((JsonNode)discard);
                        args["discards"] = discards;
                    }
                    else
                    {
                        JsonObject save = SaveOf(generation);
                        if (ejected is not null) { save["ejected"] = ejected; }
                        if (!await Send(saveArgs => _session.Device(device, "save", saveArgs), save, still))
                        {
                            return false;
                        }
                    }

                    continue;
                case "conflict":
                    string image = Path.GetFileName(answer["path"]?.GetValue<string>()) ?? "The image";
                    bool missing = answer["current"] is null;
                    string acceptReplacement = recording && missing ? "Record Here" : missing ? "Save There Again" : "Replace";
                    // An image changed outside Retrocore is saved as a new one by default, and the disk's own image
                    // can be read again in its place.
                    bool own = !recording
                        && !missing
                        && answer["baseline"] is not null
                        && args["path"] is null
                        && args["ejected"] is null
                        && state?.Can(MediaOperations.Insert) == true;

                    string? replace = recording
                        ? await _window.Ask(
                            missing
                                ? $"{image} no longer exists. Start a new recording there?"
                                : $"{image} already exists. Replace it with a new recording? The old file is kept as a backup.",
                            [acceptReplacement])
                        : await _window.Ask(
                            missing
                                ? $"{image} was deleted after {name} loaded it. Save to {image} anyway?"
                                : (answer["baseline"] is null
                                    ? $"{image} was modified on disk."
                                    : $"{image} was modified on disk since {name} loaded it.")
                                    + " Replace it, or save as a new image? Its changes are kept as a backup.",
                            missing
                                ? [acceptReplacement, "Save As..."]
                                : own ? ["Save As...", acceptReplacement, "Revert to Image"] : ["Save As...", acceptReplacement]);

                    if (replace == "Revert to Image")
                    {
                        // The questions wait, so the revert goes to the machine the action was sent to, or none.
                        string to = answer["path"] is null ? "its image" : image;
                        return await LetGo($"Revert the {medium} in {name} to {to}?", "Revert")
                            && Revert(device, (int?)generation, still ?? (() => ReferenceEquals(shown, _session.Host)));
                    }

                    if (replace == acceptReplacement)
                    {
                        args["overwrite"] = new JsonObject { ["sha256"] = answer["current"]?["sha256"]?.DeepClone() };
                        args["generation"] = generation;
                        continue;
                    }

                    return !recording && replace == "Save As..." && await SaveAsNew(device, generation, args, still);
                case "losses":
                    string losses = string.Join(" ", (answer["losses"]?.AsArray() ?? []).Select(loss => loss?.GetValue<string>()));
                    string? format = answer["format"]?.GetValue<string>();
                    // The format that holds it all, first, unless that is the one that cannot.
                    string? keeps = Lossless(state);
                    string? offered = keeps is null || string.Equals(keeps, format, StringComparison.OrdinalIgnoreCase) ? null : keeps;
                    string saveAsKept = offered is null ? "Save As..." : $"Save as {offered.ToUpperInvariant()}...";
                    string? accept = await _window.Ask(
                        $"{format} format cannot store all data from {name}: {losses}",
                        [saveAsKept, "Save Anyway"]);

                    if (accept == "Save Anyway")
                    {
                        args["acceptLosses"] = true;
                        args["generation"] = generation;
                        continue;
                    }

                    return accept == saveAsKept && await SaveAsNew(device, generation, args, still, offered);
                case "readOnly":
                    string why = answer["reason"]?.GetValue<string>() switch
                    {
                        "noImage" => $"The {medium} in {name} has no image file.",
                        "format" => $"The {medium} format in {name} is read-only.",
                        "file" => $"The image file for {name} is read-only.",
                        "cache" => $"The image in {name} is a built-in read-only boot image.",
                        "library" => $"The image in {name} is in a read-only library.",
                        _ => $"The image for {name} is read-only.",
                    };

                    // A read-only file can be made writable as it is saved, for this mount and over the revision the save
                    // may replace.
                    bool writable = answer["reason"]?.GetValue<string>() == "file";
                    string? readOnly = await _window.Ask(
                        $"{why} Save as a new image?",
                        writable ? ["Save As...", "Make Writable and Save"] : ["Save As..."]);

                    if (readOnly == "Make Writable and Save")
                    {
                        args["makeWritable"] = true;
                        args["generation"] = generation;
                        continue;
                    }

                    return readOnly == "Save As..." && await SaveAsNew(device, generation, args, still);

                case "cartridgeOverlay":
                    string? overlayChoice = await _window.Ask(
                        $"Discard the loaded program in {name}?", ["Discard"]);

                    if (overlayChoice != "Discard") { return false; }
                    args["discard"] = true;
                    args["generation"] = generation;
                    continue;
                case "discarded":
                    string discarded = outgoing ?? "the disk";
                    string from = answer["ejected"] is null ? $"from {name}" : $"ejected from {name}";
                    string message = $"Discarded the changes to {discarded} {from}.";
                    if (answer["undo"]?.GetValue<string>() is { } undo)
                    {
                        string back = answer["ejected"] is null ? $"to {name}" : $"to the disks ejected from {name}";
                        OfferUndo(device, undo, message, $"Restored {discarded} {back}.");
                    }
                    else
                    {
                        _window.Notify(message, "info");
                    }

                    return true;
                case "inserted":
                case "ejected":
                    if (state?.Kind == DeviceKind.Cartridge && answer.Bool("resetRequired") == true)
                    {
                        _window.Notify($"Retrocore: reset to start the cartridge in {name}. The cartridge image is not saved back.", "info");
                    }

                    return true;
                default:
                    return true;
            }
        }
    }

    // What a save says beside saving: a WOZ1 image now WOZ2, a sector that read from a second copy, what was lost.
    private void Said(JsonObject answer, string name, string medium)
    {
        IEnumerable<string?> said = (answer["notes"]?.AsArray() ?? []).Concat(answer["losses"]?.AsArray() ?? [])
            .Select(node => node?.GetValue<string>());

        string text = string.Join(" ", said.Where(line => line is not null));
        if (text.Length != 0) { _window.Notify($"Saved {name}. {text}", "info"); }
    }

    // What a drive holds, as a question names it: a tape or a disk.
    private static string Medium(DeviceState device) => device.Kind switch
    {
        DeviceKind.TapeDrive => "tape",
        DeviceKind.Cartridge => "cartridge",
        _ => "disk"
    };

    // A save's arguments for the mount an answer was about.
    private static JsonObject SaveOf(JsonNode? generation) => new() { ["generation"] = generation?.DeepClone() };

    // Save As for a device by its id, as the answers offer it.
    // It carries the mount the answer was about, so a disk that went in since is not the one saved, or the disk the
    // machine ejected that the save was for.
    private async Task<bool> SaveAsNew(string id, JsonNode? generation, JsonObject args, Func<bool>? still, string? format = null) =>
        (still is null || still())
            && _session.Host.DeviceStates().FirstOrDefault(state => state.Id == id) is { } device
            && await SaveAs(device, generation?.GetValue<int>(), args["ejected"]?.GetValue<string>(), still, format);

    // The formats that hold all of a disk, in the order the extension offers them.
    private static readonly string[] s_lossless = ["woz", "dmk", "2mg"];

    // The format among a drive's that holds all of a disk, as the extension's lossless picks it, or null: for one read
    // from an STX that, as a DMK leaves out what protects it.
    private static string? Lossless(DeviceState? device) =>
        ((string[])[.. device?.Media?.Format == "STX" ? ["stx"] : (string[])[], .. s_lossless])
            .FirstOrDefault(format => device?.Info.SaveFormats.Contains(format) == true);

    // Reads the disk's image again in its place, as the extension's Revert to Image does, offering Undo.
    private bool Revert(string id, int? generation, Func<bool>? still)
    {
        if (still is not null && !still()) { return false; }
        string? before = _session.Host.DeviceStates().FirstOrDefault(state => state.Id == id)?.Media?.Label;
        JsonObject args = [];
        if (generation is not null) { args["generation"] = generation; }
        JsonObject? answer = null;
        bool done = false;
        Try(() =>
        {
            answer = _session.Device(id, "revert", args);
            done = true;
        });

        if (!done) { return false; }
        if (_session.Host.DeviceStates().FirstOrDefault(state => state.Id == id) is not { } device) { return true; }
        string file = device.Media?.Label is { } label ? Path.GetFileName(label) : "the image";
        string message = $"Read {file} again in {device.Info.Name}.";
        if (answer?["undo"]?.GetValue<string>() is { } undo)
        {
            string changed = before is null ? "the changed disk" : Path.GetFileName(before);
            OfferUndo(id, undo, message, $"Restored {changed} to {device.Info.Name}.");
        }
        else
        {
            _window.Notify(message, "info");
        }

        return true;
    }

    // A notice with Undo, which puts back the disk the host kept under the undo id, in the machine that kept it: a
    // machine shown since keeps its own disks. Undo goes through the same questions as any action, and says done once
    // it has put the disk back, offering Undo again for a changed disk it let go of in its place.
    private void OfferUndo(string id, string undo, string message, string undone)
    {
        MachineHost origin = _session.Host;
        _window.Notify(message, "info",
            [("Undo", () => _ = UndoIn(origin, id, undo, undone))]);
    }

    private async Task UndoIn(MachineHost origin, string id, string undo, string undone)
    {
        bool Still() => ReferenceEquals(origin, _session.Host);
        DeviceState? drive = origin.DeviceStates().FirstOrDefault(state => state.Id == id);
        string? outgoing = drive?.Media?.Label;
        JsonObject? answer = null;
        JsonObject medium = new() { ["medium"] = undo };
        bool done = await Send(args => answer = _session.Device(id, "undo", args), medium, Still);
        if (!done || answer?["outcome"]?.GetValue<string>() != "undone") { return; }
        if (answer["undo"]?.GetValue<string>() is { } next)
        {
            string name = outgoing is null ? "the disk it held" : Path.GetFileName(outgoing);
            OfferUndo(id, next, $"{undone} The changes to {name} were discarded; Undo puts them back.",
                $"Restored {name} to {drive?.Info.Name ?? id}.");
        }
        else
        {
            _window.Notify(undone, "info");
        }
    }

    // The catalog's machines used lately, the one shown first and then the recent quick starts', newest first. One that
    // cannot be read, or is of a machine the catalog lacks, is left out, as the picker lists every machine anyway.
    private List<CatalogMachine> RecentMachines()
    {
        List<CatalogMachine> recent = _session.CatalogMachine is { } current ? [current] : [];
        try
        {
            recent.AddRange(Entries(_session.ListMachines()["recent"])
                .Select(entry => Text(entry["machine"]) is { } id ? MachineCatalog.ById(id) : null)
                .OfType<CatalogMachine>());
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            _window.Notify($"Could not list recent machines: {exception.Message}");
        }

        return recent;
    }

    private async Task SwitchMachine(string title = "Switch Machine")
    {
        CatalogMachine? picked = await _window.PickMachine(title, _session.CatalogMachine, RecentMachines());
        if (picked is not { } chosen) { return; }

        // The machine shown keeps its changed disks and tapes in its journal, set aside, unless it is kept nowhere.
        await Release("switching machines", () => _session.Switch(MachineCatalog.Configuration(chosen)), keeping: _session.KeepsMachines);
    }

    private async Task StartMachine()
    {
        CatalogMachine? picked = await _window.PickMachine("Start Machine", _session.CatalogMachine, RecentMachines());
        if (picked is not { } chosen) { return; }

        // What it starts with: itself, or a file of the kind it takes, as the extension's second quick pick asks.
        IReadOnlyList<StartChoice> choices = MachineCatalog.StartChoices(chosen);
        StartChoice? with = choices[0];
        if (choices.Count > 1)
        {
            QuickPickItem<StartChoice>? kind = await _window.Pick(
                [.. choices.Select(choice => new QuickPickItem<StartChoice>
                {
                    Label = choice.Label,
                    Description = choice.Formats.Count == 0 ? null : string.Join(" ", choice.Formats.Select(format => "." + format)),
                    Detail = choice.Detail,
                    Value = choice,
                })],
                $"Start {chosen.Label}",
                "Select startup media");

            with = kind?.Value;
        }

        if (with is null) { return; }
        string? path = null;
        if (with.Kind != StartKind.Machine)
        {
            IReadOnlyList<IStorageFile> files = await _window.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
            {
                Title = $"Start {chosen.Label} — {with.Label}",
                AllowMultiple = false,
                FileTypeFilter = Filters(with.Kind switch
                {
                    StartKind.Disk => "Disk images",
                    StartKind.Tape => "Tape images",
                    StartKind.Cartridge => "Cartridge images",
                    _ => "Executables",
                }, with.Formats),
            });

            if (files.Count == 0) { return; }
            if (files[0].TryGetLocalPath() is not { } local)
            {
                _window.Notify($"Cannot start {chosen.Label}: {files[0].Name} is not a local file.");
                return;
            }

            path = local;
        }

        if (path is not null && !await SavedForMachine(path)) { return; }
        JsonObject? configuration = null;
        Try(() => configuration = MachineCatalog.Configuration(chosen, with.Kind, path));
        if (configuration is null) { return; }
        await Release("starting another machine", () =>
        {
            _session.Switch(configuration);
            _session.Start();
        }, keeping: _session.KeepsMachines);
    }

    private async Task ResetSaved()
    {
        string? answer = await _window.Ask($"Reset {_session.Name} to its default hardware and media?", ["Reset"]);
        if (answer == "Reset") { await Release("resetting the machine", _session.ResetSaved); }
    }

    private async Task ChangeSetting(MachineChoice choice)
    {
        if (_session.Running)
        {
            _window.Notify("Stop the machine before changing hardware settings.", "info");
            return;
        }

        object current = MachineCatalog.Value(choice, _session.Configuration);
        object implied = MachineCatalog.Implied(choice, _session.Configuration);
        QuickPickItem<ChoiceValue>? picked = await _window.Pick(
            [.. choice.Values.Select(candidate => new QuickPickItem<ChoiceValue>
            {
                Label = candidate.Label,
                Detail = candidate.Detail,
                Description = Equals(candidate.Value, implied) ? "default" : null,
                Picked = Equals(candidate.Value, current),
                Value = candidate,
            })],
            $"{_session.Name}: {choice.Label}",
            "Select a value");

        if (picked?.Value is not { } value || Equals(value.Value, current)) { return; }

        // Sound the machine can already make changes as Display's Sound does, leaving its cards; asking to hear a
        // Mockingboard it lacks sets the machine up with one.
        if (choice.Option == "sound" && value.Value is string mode && _session.Host.SoundModes.Contains(mode))
        {
            Try(() => _session.SetSound(mode));
            _displayFor = null;
            return;
        }

        Try(() => _session.SetSetting(choice, value.Value));
    }

    private async Task AddCard(HardwareRow row)
    {
        QuickPickItem<Card>? picked = await _window.Pick(
            [.. Card.For(row.Id, _session.Host.KeyMapName).Select(card => new QuickPickItem<Card>
            {
                Label = card.Label, Detail = card.Detail, Value = card
            })],
            $"Add Card — {row.Name}",
            "Select a card");

        if (picked?.Value is { } card) { _ = Send(args => _session.Hardware(row.Id, args), card.Args()); }
    }

    // Taking out a card with disks in it ejects them, so it asks first.
    private async Task RemoveCard(HardwareRow row, List<DeviceState> devices)
    {
        if (devices.Any(device => device.Media is not null))
        {
            string? answer = await _window.Ask($"Remove {row.Value} from {row.Name}? Mounted media will be ejected.", ["Remove Card"]);
            if (answer != "Remove Card") { return; }
        }

        _ = Send(args => _session.Hardware(row.Id, args), new JsonObject { ["action"] = "removeCard" });
    }

    // The files Insert offers: the drive's formats, and for a Datasette, a .prg too, which goes in as the tape SAVE
    // writes.
    private static IReadOnlyList<string> InsertFormats(DeviceState device)
    {
        // A Datasette is a tape deck with keys, and takes TAP images.
        bool deck = device.Kind == DeviceKind.TapeDrive && device.Can(MediaOperations.Keys);
        bool datasette = deck && device.Info.Formats.Contains("tap") && !device.Info.Formats.Contains("prg");
        return datasette ? [.. device.Info.Formats, "prg"] : device.Info.Formats;
    }

    // A machine reads an image's file, without the changes the media window has not saved to it, so they are asked about
    // before it goes in. False stops what asked.
    private async Task<bool> SavedForMachine(string path)
    {
        if (ImageEdits.Find(path) is not { IsChanged: true } edit) { return true; }
        string? answer = await _window.Ask(
            $"{edit.Name} has changes in the media window that are not saved. Without saving them first, the machine gets the image without them.",
            ["Save First", "Use Without Them"]);

        return answer switch
        {
            "Save First" => await _window.SaveMedia(edit),
            "Use Without Them" => true,
            _ => false,
        };
    }

    /// <summary>
    ///  Says which of the machine's drives still hold an image as it was before the media window wrote its file, and
    ///  offers to read it again.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <param name="media">The media window, which says it.</param>
    internal void ImageWritten(string path, MediaWindow media)
    {
        MachineHost host = _session.Host;
        foreach (DeviceState drive in DrivesWith(host, path))
        {
            string own = drive.Media?.Changed == true ? ", with changes the machine made that are not saved" : "";
            media.Notify(
                $"{drive.Info.Name} in {host.Name} still has {Path.GetFileName(path)} as it was before this save{own}.",
                "warning",
                [("Read It Again", () =>
                {
                    // The machine may have another disk in the drive by now, or be another machine.
                    if (ReferenceEquals(host, _session.Host)
                        && DrivesWith(host, path).FirstOrDefault(state => state.Id == drive.Id && state.Generation == drive.Generation) is { } still)
                    {
                        _window.Activate();
                        _ = RevertDrive(still, host);
                    }
                    else
                    {
                        media.Notify($"{drive.Info.Name} changed since, so nothing was read again.", "info");
                    }
                })]);
        }
    }

    /// <summary>
    ///  Gets a machine's drives that hold an image it can read again in its place.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="path">The image's path.</param>
    /// <returns>The drives.</returns>
    internal static IEnumerable<DeviceState> DrivesWith(MachineHost host, string path) => host.DeviceStates().Where(drive =>
        drive.Kind != DeviceKind.Cartridge
            && drive.Can(MediaOperations.Insert)
            && drive.Media is { } medium
            && Path.IsPathFullyQualified(medium.Label)
            && ImageEdits.IsSame(medium.Label, path));

    // Inserts a file chosen in the picker into the machine the picker began on. A cartridge's generation is sent, so
    // the host refuses one whose mount changed meanwhile.
    private async Task Insert(DeviceState device)
    {
        MachineHost host = _session.Host;
        IReadOnlyList<IStorageFile> files = await _window.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = $"Insert in {device.Info.Name}",
            AllowMultiple = false,
            FileTypeFilter = Filters($"{device.Info.Name} images", InsertFormats(device)),
        });

        if (files.Count != 0 && files[0].TryGetLocalPath() is { } path) { await InsertFile(host, device, path); }
    }

    // Inserts a file into a drive of the machine it was chosen for.
    private async Task InsertFile(MachineHost host, DeviceState device, string path)
    {
        // Asked again after each question, as another file dropped meanwhile can start another machine.
        bool Still()
        {
            if (ReferenceEquals(host, _session.Host)) { return true; }
            _window.Notify("Retrocore: the machine changed while the file was chosen, so nothing was inserted.", "warning");
            return false;
        }

        if (!await SavedForMachine(path) || !Still()) { return; }
        JsonObject args = new() { ["path"] = path };
        if (device.Kind == DeviceKind.Cartridge)
        {
            try
            {
                args["sha256"] = MediaActions.CartridgeImage(path).Hash;
            }
            catch (Exception exception) when (exception is ArgumentException or IOException or UnauthorizedAccessException)
            {
                _window.Notify($"Retrocore: {exception.Message}", "error");
                return;
            }

            if (device.Generation is { } generation) { args["generation"] = generation; }
        }

        await Send(answer => _session.Device(device.Id, "insert", answer), args, Still);
    }

    // A blank medium of a kind the drive makes, written to a new image and inserted. The machine is checked as it acts
    // (before each request Send makes), not after each dialog; the host checks the drive's mount by its generation.
    private async Task NewBlank(DeviceState device)
    {
        MachineHost host = _session.Host;
        bool running = _session.Running;
        string name = device.Info.Name;
        bool Still()
        {
            if (ReferenceEquals(host, _session.Host) && _session.Running == running) { return true; }
            _window.Notify($"Machine state changed; canceled creating {name} image.", "info");
            return false;
        }

        QuickPickItem<BlankMedium>[] kinds =
        [
            .. device.Info.Blanks.Where(blank => running || blank.Creation != BlankCreation.Record).Select(blank => new QuickPickItem<BlankMedium>
            {
                Label = blank.Label,
                Description = blank.FileSystem,
                Detail = blank.Description.Length > 0 ? blank.Description : null,
                Value = blank
            })
        ];

        BlankMedium? kind = kinds.Length == 1
            ? kinds[0].Value
            : (await _window.Pick(kinds, $"New Blank {name} Image", "Select image type"))?.Value;

        if (kind is null) { return; }
        int? size = null;
        if (kind.Size is { } range)
        {
            string? entered = await _window.Input(
                $"{name} Size",
                $"Size in {range.Unit} ({range.Minimum}–{range.Maximum})",
                range.Default.ToString(CultureInfo.InvariantCulture),
                value => int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out int units) && range.Holds(units)
                    ? null
                    : $"Enter a whole number from {range.Minimum} to {range.Maximum}.");

            if (entered is null) { return; }
            size = int.Parse(entered, NumberStyles.None, CultureInfo.InvariantCulture);
        }

        IReadOnlyList<string> formats = kind.Formats.Count > 0 ? kind.Formats : device.Info.SaveFormats;
        string suggested = size is { } units && kind.Size is { } chosen ? $"{units}{chosen.Unit}" : kind.Id;
        IStorageFile? file = await InMediaFolder(
            BlankFolder(device),
            async start =>
            {
                return await _window.StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
                {
                    Title = $"New Blank {name} Image",
                    SuggestedFileName = $"{name} {suggested}.{formats[0]}",
                    SuggestedStartLocation = start,
                    FileTypeChoices = Filters($"{name} images", formats),
                });
            });

        if (file is null) { return; }
        if (file.TryGetLocalPath() is not { } path)
        {
            _window.Notify($"Choose a local file path for the {name} image.");
            return;
        }

        JsonObject args = new()
        {
            ["path"] = path,
            ["blank"] = kind.Id,
            ["size"] = size,
            ["generation"] = device.Generation,
            ["mountGeneration"] = device.Generation,
        };

        JsonObject? answer = null;
        bool created = await Send(request => answer = _session.Device(device.Id, "createBlank", request), args, Still);
        // A changed disk the blank replaced was let go, and that notice already offers its Undo.
        if (created && answer?["outcome"]?.GetValue<string>() == "discarded")
        {
            _window.Notify($"Created blank {name} image.", "info");
        }
        else if (created && answer?["undo"]?.GetValue<string>() is { } undo)
        {
            _window.Notify($"Created blank {name} image.", "info",
                [("Undo", () =>
                {
                    if (Still()) { Act(device, "undo", new JsonObject { ["medium"] = undo }); }
                })]);
        }
    }

    // A drive that serves a folder on the host as its disk, such as the Model 100's Portable Disk Drive.
    private async Task InsertFolder(DeviceState device)
    {
        IReadOnlyList<IStorageFolder> folders = await _window.StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
        {
            Title = $"Insert Folder — {device.Info.Name}",
            AllowMultiple = false,
        });

        if (folders.Count != 0 && folders[0].TryGetLocalPath() is { } path)
        {
            Act(device, "insert", new JsonObject { ["path"] = path });
        }
    }

    // The files Record offers: those the deck records to, where it names fewer than it saves (the Model 100's records to
    // WAV and saves its files too), else those it saves its tapes as, or the ones it takes for a deck that saves none.
    // An Atari's .xex goes in but is not written.
    private static IReadOnlyList<string> RecordFormats(DeviceState device) =>
        device.Info.RecordFormats.Count > 0 ? device.Info.RecordFormats
            : device.Info.SaveFormats.Count > 0 ? device.Info.SaveFormats : device.Info.Formats;

    private async Task Record(DeviceState device)
    {
        int? generation = device.Generation;
        bool output = device.Kind is DeviceKind.Printer or DeviceKind.SerialPort;

        // A recording starts in the machine's Tapes folder.
        string? own = output || device.Kind != DeviceKind.TapeDrive ? null : OwnFolder(device);
        IStorageFile? file = await InMediaFolder(own, async start => await _window.StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
        {
            Title = output ? $"Save {device.Info.Name} Output" : $"Record {device.Info.Name} To",
            SuggestedStartLocation = start,
            FileTypeChoices = Filters(output ? $"{device.Info.Name} output" : $"{device.Info.Name} images", RecordFormats(device)),
        }));

        if (file?.TryGetLocalPath() is { } path) { Act(device, "record", RecordRequest(device, path, generation)); }
    }

    /// <summary>
    ///  Makes a recording request for the mount the row showed before its picker opened.
    /// </summary>
    /// <param name="device">The drive as shown.</param>
    /// <param name="path">The selected recording path.</param>
    /// <param name="generation">The mount generation captured before the picker, or the displayed one.</param>
    /// <returns>The request.</returns>
    internal static JsonObject RecordRequest(DeviceState device, string path, int? generation = null) => new()
    {
        ["path"] = path,
        ["generation"] = generation ?? device.Generation
    };

    // Saving over the disk's own image replaces the file it was loaded from, so it asks first.
    private async Task Save(DeviceState device)
    {
        if (device.Media is not { } media) { return; }
        string? answer = await _window.Ask($"Overwrite {media.Label} with changes from {device.Info.Name}?", ["Save"]);
        if (answer == "Save") { Act(device, "save"); }
    }

    // The image's name, with the drive's first save format when its extension is not one the drive saves, such as
    // .td0, so the suggestion names a format the drive writes. (Saving over the image itself uses that image's own
    // format, so a Teledisk image named .dsk is refused rather than overwritten.)
    private static string SuggestedName(string label, IReadOnlyList<string> saveFormats)
    {
        string name = Path.GetFileName(label);
        string extension = Path.GetExtension(name).TrimStart('.');
        return saveFormats.Count == 0 || saveFormats.Contains(extension, StringComparer.OrdinalIgnoreCase)
            ? name
            : Path.ChangeExtension(name, saveFormats[0]);
    }

    // The folder a machine's own media of a drive's kind go in by default: its Disks or Tapes, for a machine file that is
    // not a recent quick start, whose folder is in local data, out of the person's sight; as the extension's are.
    private string? OwnFolder(DeviceState device) =>
        _session.MachineFile is { } machineFile && !_session.IsQuickStart(machineFile)
            ? Path.Join(Path.GetDirectoryName(machineFile), device.Kind == DeviceKind.TapeDrive ? "Tapes" : "Disks")
            : null;

    private string? BlankFolder(DeviceState device)
    {
        if (OwnFolder(device) is { } own) { return own; }

        if (_session.ListMachines()["dataFolders"] is not JsonArray folders) { return null; }
        foreach (JsonNode? node in folders)
        {
            if (node is JsonObject folder
                && folder["default"]?.GetValue<bool>() == true
                && folder["path"]?.GetValue<string>() is { } path)
            {
                return Path.Join(path, device.Kind == DeviceKind.TapeDrive ? "Tapes" : "Disks");
            }
        }

        return null;
    }

    // Asks for a file with a folder to start in: a machine's media folder is made first, as a picker does not open in one
    // that is not there, and removed after when it is still empty and the file chosen is not in it. One that cannot be
    // made gives way to the folder otherwise given, made or not.
    private async Task<IStorageFile?> InMediaFolder(
        string? folder,
        Func<IStorageFolder?, Task<IStorageFile?>> ask,
        bool made = true,
        string? otherwise = null)
    {
        bool madeHere = false;
        if (folder is not null && made && !Directory.Exists(folder))
        {
            try
            {
                Directory.CreateDirectory(folder);
                madeHere = true;
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // The folder that cannot be made is not started in; the one to fall back on is, if any.
                folder = otherwise;
            }
        }

        IStorageFile? file = null;
        try
        {
            IStorageFolder? start = folder is null ? null : await _window.StorageProvider.TryGetFolderFromPathAsync(folder);
            file = await ask(start);
            return file;
        }
        finally
        {
            if (madeHere && folder is not null && !Chosen(file, folder)) { RemoveIfEmpty(folder); }
        }
    }

    // Whether a file chosen is in a folder.
    private static bool Chosen(IStorageFile? file, string folder) =>
        file?.TryGetLocalPath() is { } chosen
            && DesktopMachines.PathComparer.Equals(Path.GetFullPath(Path.GetDirectoryName(chosen) ?? ""), Path.GetFullPath(folder));

    // Removes a folder made for a picker that is still empty; one that cannot be is left, as it harms nothing.
    private static void RemoveIfEmpty(string folder)
    {
        try
        {
            if (!Directory.EnumerateFileSystemEntries(folder).Any()) { Directory.Delete(folder); }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // Left.
        }
    }

    // Saves a disk to an image the person picks; says whether it was saved.
    private async Task<bool> SaveAs(
        DeviceState device, int? generation = null, string? ejected = null, Func<bool>? still = null, string? format = null)
    {
        IReadOnlyList<string> formats = format is null ? device.Info.SaveFormats : [format];
        // A disk the machine ejected is named by its id among the drive's ejected disks, and by its own label.
        string? label = ejected is null ? device.Media?.Label : _session.Host.EjectedLabel(device.Id, ejected);
        if (label is null) { return false; }
        // A machine file's Save As starts in its Disks or Tapes folder, else beside the image.
        string? own = OwnFolder(device);
        string? beside = Path.GetDirectoryName(label) is { Length: > 0 } directory ? directory : null;
        IStorageFile? file = await InMediaFolder(own ?? beside, async start => await _window.StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
        {
            Title = ejected is null
                ? $"Save {device.Info.Name} Image As ({BackupNote})"
                : $"Save {Path.GetFileName(label)} ejected from {device.Info.Name} as ({BackupNote})",
            SuggestedFileName = SuggestedName(label, formats),
            SuggestedStartLocation = start,
            FileTypeChoices = Filters(device.Kind == DeviceKind.TapeDrive ? "Tape images" : "Disk images", formats),
        }), made: own is not null, otherwise: beside);

        if (file?.TryGetLocalPath() is not { } path) { return false; }

        // The person chose the file as it is now, so the save may replace that and nothing that comes after it.
        JsonObject args = new() { ["path"] = path };
        if (ejected is null)
        {
            args["generation"] = generation ?? device.Generation;
        }
        else
        {
            args["ejected"] = ejected;
        }

        FileRevision? chosen = null;
        Try(() => chosen = FileRevision.Read(path));
        if (chosen is not null) { args["overwrite"] = new JsonObject { ["sha256"] = chosen.Sha256 }; }
        return await Send(saveArgs => _session.Device(device.Id, "save", saveArgs), args, still);
    }

    // What a Save As dialog's title says of a file it replaces.
    private const string BackupNote = "a file it replaces is kept as a backup";

    private static List<FilePickerFileType> Filters(string name, IReadOnlyList<string> formats) =>
        formats.Count == 0 ? [] : [new FilePickerFileType(name)
        {
            Patterns = [.. formats.Select(format => "*." + format)]
        }];

    // Display and Sound: the display panel's options.
    private void BuildDisplay(MachineHost host)
    {
        _display.Children.Clear();
        ComboBox speed = Options.Choice(["1×", "2×", "4×", "8×", "Max"], host.Speed switch
        {
            2 => 1,
            4 => 2,
            8 => 3,
            0 => 4,
            _ => 0,
        });

        speed.SelectionChanged += (_, _) => _session.Host.Speed = speed.SelectedIndex switch
        {
            1 => 2,
            2 => 4,
            3 => 8,
            4 => 0,
            _ => 1,
        };

        _display.Children.Add(Options.Row("Speed", speed, "Emulation speed. Audio plays only at 1×."));

        const string MediaHelp = "Accelerate or skip supported drive operations.";
        foreach (bool tape in new[] { true, false })
        {
            if (!host.HasMedia(tape)) { continue; }
            ComboBox media = Options.Choice(["Normal", "Fast", "Skip"], (int)host.GetMediaSpeed(tape));
            media.SelectionChanged += (_, _) =>
            {
                if (media.SelectedIndex < 0) { return; }
                MediaSpeed mode = (MediaSpeed)media.SelectedIndex;
                if (tape) { _settings.TapeSpeed = mode; }
                else { _settings.DiskSpeed = mode; }
                string option = tape ? "tapeSpeed" : "diskSpeed";
                _session.Host.SetMediaSpeed(tape, mode);
                if (MediaSpeedPolicy.LaunchMode(_session.Configuration, tape) is not null)
                {
                    try
                    {
                        _session.KeepOption(option, MediaSpeedPolicy.Name(mode));
                    }
                    catch (InvalidOperationException exception)
                    {
                        _window.Notify($"Retrocore: {exception.Message}");
                    }
                }

                _settings.Save();
            };

            _display.Children.Add(Options.Row(tape ? "Tape speed" : "Disk speed", media, MediaHelp));
        }

        if (host.HasMedia(tape: true) || host.HasMedia(tape: false))
        {
            _display.Children.Add(new HyperlinkButton
            {
                Content = "Media speed support",
                NavigateUri = new("https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Devices.md#media-speed")
            });
        }

        // The machine's own modes, starting from the one it launched with.
        IReadOnlyList<string> modes = host.SoundModes;
        ComboBox sound = Options.Choice(
            [.. modes.Select(mode => mode switch
            {
                "off" => "Off", "mockingboard" => "Speaker + Mockingboard", _ => "Speaker"
            })],
            Math.Max(0, modes.ToList().IndexOf(host.SoundMode)));

        sound.SelectionChanged += (_, _) => Try(() => _session.SetSound(modes[Math.Max(0, sound.SelectedIndex)]));
        _display.Children.Add(Options.Row("Sound", sound, host.KeyMapName switch
        {
            "apple2" => "Audio output (speaker, plus Mockingboard when in slot 4)",
            "apple3" => "Audio output (speaker and DAC)",
            "vic20" => "Audio output (VIC sound)",
            "c64" or "c128" => "Audio output (SID sound)",
            "apple2gs" => "Audio output (speaker and Ensoniq 5503)",
            "kaypro2" => "Audio output (keyboard speaker)",
            "lisa" or "mac128k" or "mac512k" or "macplus" or "macse" => "Audio output (speaker)",
            "colecovision" or "adam" => "Audio output (SN76489A sound)",
            "ti99-4a" => "Audio output (SN76489 sound)",
            "atarist" => "Audio output (YM2149 and STE sampled sound)",
            "alto" when host.HasSoundOption => "Audio output (digital-to-analog converter)",
            _ => "Audio output",
        }));

        Slider volume = new()
        {
            Minimum = 0,
            Maximum = 100,
            Value = host.Volume * 100,
            Width = Options.Width,
            MinHeight = 0
        };

        volume.ValueChanged += (_, _) => _session.Host.Volume = (float)(volume.Value / 100);
        _display.Children.Add(Options.Row("Volume", volume, "Audio volume"));

        ComboBox scale = Options.Choice(["Sharp", "Fit"], _window.Screen.Sharp ? 0 : 1);
        scale.SelectionChanged += (_, _) =>
        {
            _window.Screen.Sharp = scale.SelectedIndex == 0;
            _window.Screen.InvalidateVisual();
        };

        _display.Children.Add(Options.Row("Scale", scale, "Sharp uses integer pixel scaling. Fit scales to the window."));

        IReadOnlyList<string> screens = host.Screens;
        if (screens.Count > 1)
        {
            ComboBox screen = Options.Choice([.. screens.Select(ScreenName)], Math.Max(0, screens.ToList().IndexOf(host.Screen)));
            screen.SelectionChanged += (_, _) => _session.Host.Screen = screens[Math.Max(0, screen.SelectedIndex)];
            _display.Children.Add(Options.Row("Screen", screen, "Monitor display mode"));
        }
    }

    private static string ScreenName(string screen) => screen switch
    {
        "color" => "Color",
        "rgb" => "Color RGB",
        "white" => "Black and white",
        "green" => "Green",
        "amber" => "Amber",
        _ => screen,
    };
}