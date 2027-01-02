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
using Retrocore.Machines.Devices;
using Retrocore.Media.Volumes;
using System.Globalization;
using System.Runtime.CompilerServices;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The machine's side pane: the machine and its buttons at the top; then Disks, Tapes and Cartridges, with a row for
///  each drive, recorder and cartridge port; Expansions, with what is added to the machine and a + that adds more; and
///  Built In, with the machine's own parts. What can't be changed while the machine runs has its button dimmed, with a
///  tooltip that says so. It also builds the Machine Library (<see cref="Library"/>), which the window shows beside the
///  machine's view.
/// </summary>
internal sealed partial class MachinePane : ScrollViewer
{
    private readonly MainWindow _window;
    private readonly MachineSession _session;
    private readonly DesktopSettings _settings;
    private readonly MachineHeader _header;
    private readonly TextBlock _problems = new TextBlock
    {
        FontSize = 13,
        Margin = new Thickness(16, 0, 12, 8),
        TextWrapping = Avalonia.Media.TextWrapping.Wrap,
        IsVisible = false,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly ViewTree _mediaTree = new() { Flat = true, Boxed = true };
    private readonly ViewTree _expansionTree = new() { Flat = true, InBox = true };
    private readonly ViewTree _builtInTree = new() { Flat = true, InBox = true };
    private readonly ViewSection _mediaSection;
    private readonly ViewSection _expansions;
    private readonly Border _expansionBox;
    private readonly ViewSection _builtIn;
    private readonly FlatButton _add;
    private readonly StackPanel _addHolder = new();

    // Adds the drives most of a machine's software came on, while it has no drive at all.
    private readonly FlatButton _addDrives;
    private string? _machineActionsFor = "";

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
        _header = new(new PowerButtons(this, compact: false));
        _addDrives = FlatButton.Text("Add Disk Drives", primary: false);
        _addDrives.HorizontalAlignment = Avalonia.Layout.HorizontalAlignment.Left;
        _addDrives.Margin = new Thickness(20, 4, 12, 4);
        _addDrives.Focusable = true;
        _addDrives.IsVisible = false;
        _addDrives.Click += (_, _) => AddDrives();
        StackPanel drives = new() { Children = { _mediaTree, _addDrives } };
        _mediaSection = new ViewSection("Disks, Tapes and Cartridges", drives);
        _expansionBox = RowBox.Around(_expansionTree);
        StackPanel expansions = new() { Children = { _expansionBox, _addHolder } };
        _expansions = new ViewSection("Expansions", expansions, open: false);
        _add = _expansions.AddButton("add", "Add an Expansion", () => ShowAddExpansion());
        _builtIn = new ViewSection("Built In", RowBox.Around(_builtInTree), open: false);
        _builtIn.OpenChanged += (_, _) =>
        {
            if (_builtIn.Open) { Refresh(); }
        };

        _recentBox = RowBox.Around(_recentTree);
        _recent = new ViewSection("Recent", new Panel { Children = { _recentBox } });
        _starredBox = RowBox.Around(_starredTree);
        _starredSection = new ViewSection("Starred", new Panel { Children = { _starredBox } });
        _saved = new ViewSection("Saved", _savedTree);
        _launched = new ViewSection("Started from a Launcher", RowBox.Around(_launchedTree), open: false)
        {
            IsVisible = false,
        };

        Library = LibraryView();
        HorizontalScrollBarVisibility = ScrollBarVisibility.Auto;
        Content = new StackPanel
        {
            Children =
            {
                new PaneFit(this, _header, widens: true),
                new PaneFit(this, _problems, widens: false),
                _mediaSection,
                _expansions,
                RomSection,
                _builtIn,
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
                // A machine shown or started is its title's last used, once the session has marked it so.
                if (listed.File != now.File || now.Running) { Dispatcher.UIThread.Post(window.TitlesStarted); }
                listed = now;
                RefreshMachines();
            }

            Refresh();
        };

        window.Opened += (_, _) =>
        {
            _windowOpen = true;
            RefreshMachines();
        };

        window.Closed += (_, _) => _windowOpen = false;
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
    ///  Gets the rows of the drives, recorders and cartridge ports, for the smoke run's checks.
    /// </summary>
    internal ViewTree MediaTree => _mediaTree;

    /// <summary>
    ///  Gets the Expansions section's rows, for the smoke run's checks.
    /// </summary>
    internal ViewTree ExpansionTree => _expansionTree;

    /// <summary>
    ///  Gets the Expansions section, for the tour.
    /// </summary>
    internal ViewSection Expansions => _expansions;

    /// <summary>
    ///  Gets the Built In section, for the tour.
    /// </summary>
    internal ViewSection BuiltIn => _builtIn;

    /// <summary>
    ///  Gets the Built In section's rows, for the smoke run's checks.
    /// </summary>
    internal ViewTree BuiltInTree => _builtInTree;

    /// <summary>
    ///  Gets whether the Built In section is open and needs the BASIC line count on refresh.
    /// </summary>
    internal bool ShowsBasic => _builtIn.Open;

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
        _session.RememberMedia(snapshot.Devices);
        IReadOnlyList<HardwareRow> hardware = snapshot.Hardware;
        IReadOnlyList<DeviceState> devices = snapshot.Devices;
        List<(HardwareRow Row, List<DeviceState> Devices)> rows = Group(hardware, devices, out List<DeviceState> loose);

        // Replacing the header buttons on a periodic refresh dismisses an open menu.
        if (_machineActionsFor != _session.MachineFile)
        {
            _machineActionsFor = _session.MachineFile;
            _header.SetMenu(
                [StateMenu(), [new(Icon: null, "Start Machine...", () => _ = StartMachine()), new(Icon: null, "Reset Saved Machine...", () => _ = ResetSaved())], .. MachineFileMenu()]);
        }

        ShowHeader(host, hardware);
        _header.ShowStar(ShownStar(), _session.Id is { } id && _starred.Contains(id));

        // A missing disk is said by its file's name, with Locate on its drive; other problems in their own words.
        _missing = _session.Missing(devices);
        List<string> problems =
        [
            .. _missing.Select(medium => $"{Path.GetFileName(medium.Path)} is missing, so {medium.Name} is empty. Locate it below."),
            .. _session.Problems.Where(problem => !_missing.Any(medium => problem.Contains(medium.Path, LaunchMedia.PathComparison))),
        ];

        _problems.Text = string.Join(" ", problems);
        _problems.IsVisible = problems.Count != 0;
        _mediaTree.Show(MediaRows(hardware, rows, loose, snapshot));
        foreach (DriveCard card in _cards.Values)
        {
            if (card.IsShown) { card.Refresh(host, devices); }
            else if (devices.FirstOrDefault(device => device.Id == card.Id) is { } drive) { card.ShowStatus(drive); }
        }

        ShowAdd(hardware);
        bool none = !_mediaTree.Shown.Any();
        Expansion? drives = none ? UsualDrives(hardware) : null;
        _addDrives.IsVisible = drives is not null;
        _addDrives.Blocked = drives is { OffOnly: true } ? OffTo("add its drives") : null;
        _mediaSection.SetMessage(!none
            ? null
            : drives is not null || !_add.IsVisible ? "No drives." : "No drives. An expansion can add one.");

        _expansionTree.Show(ExpansionRows(hardware, rows, devices));
        _expansionBox.IsVisible = _expansionTree.Shown.Any();
        _expansions.SetMessage(_expansionBox.IsVisible ? null : "Nothing added.");
        int added = _expansionTree.Shown.Count(row => row.Depth == 0);
        _expansions.SetHint(added == 0 ? "none" : $"{added} added");
        ShowRoms(host);
        List<TreeNode> own = BuiltInRows(hardware, devices, snapshot.Basic);
        _builtInTree.Show(own);
        _builtIn.SetHint(string.Join(", ", own.Take(3).Select(row => row.Label.ToLowerInvariant())));
        if (!ReferenceEquals(_missingSaid, host))
        {
            _missingSaid = host;
            if (_missing.Count != 0) { SayMissing(host); }
        }

        // Bytes held for no file are only said, and soon close by themselves; a file not written is a
        // warning, which stays longer.
        SayCarriedOn();
        foreach (string note in _session.TakeOutputNotes(snapshot.OutputNotices))
        {
            _window.Notify(note, note.EndsWith(MediaActions.WentToNoFile, StringComparison.Ordinal) ? "info" : "warning");
        }

        // The badge counts the disks and tapes changed in the machine and not yet saved to their images, in drives or
        // ejected.
        int ejected = snapshot.UnsavedEjected.Count;
        int changed = ejected + devices.Count(device => device.Media?.Changed == true && device.Can(MediaOperations.Save));
        _mediaSection.SetBadge(changed, $"{changed} {(changed == 1 ? "disk or tape" : "disks or tapes")} with unsaved changes");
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

    // The Disks, Tapes and Cartridges section: a row for each drive, recorder and cartridge port, with the changed disks
    // the machine ejected from it under it. Disks come first, then tapes, then cartridges.
    private List<TreeNode> MediaRows(
        IReadOnlyList<HardwareRow> hardware,
        List<(HardwareRow Row, List<DeviceState> Devices)> rows,
        List<DeviceState> loose,
        MachineHostSnapshot snapshot)
    {
        bool configured = HasConfiguredCartridge(hardware, snapshot.Devices);
        IEnumerable<DeviceState> drives = rows.SelectMany(entry => entry.Devices).Concat(loose)
            .Where(device => !IsOutput(device) && !(configured && device.Kind == DeviceKind.Cartridge))
            .OrderBy(device => device.Kind switch
            {
                DeviceKind.TapeDrive => 1,
                DeviceKind.Cartridge => 2,
                _ => 0,
            });

        List<TreeNode> nodes = [];
        foreach (DeviceState drive in drives)
        {
            nodes.Add(DriveRow(drive, snapshot));
            nodes.AddRange(snapshot.UnsavedEjected.Where(disk => disk.Drive.Id == drive.Id).Select(disk => EjectedRow(drive, disk.Ejected, disk.Label)));
        }

        if (configured) { nodes.Add(ConfiguredCartridgeRow(hardware)); }
        return nodes;
    }

    /// <summary>
    ///  Gets where a drive is, as its row says it, such as <c>Drive 1 · slot 6</c> or <c>1541 · device 8</c>.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <param name="row">The hardware row it is on, or null.</param>
    /// <returns>The words.</returns>
    internal static string WhereIs(DeviceState device, HardwareRow? row)
    {
        string name = device.Info.Name;
        if (device.Kind == DeviceKind.Cartridge && name == "Cartridge") { return "Cartridge port"; }
        if (row is null) { return name; }
        if (name == "Cassette" && row.Value.Contains("Datasette", StringComparison.Ordinal)) { return "Datasette"; }
        if (!ExpansionCatalog.IsPlace(row.Id)) { return name; }
        if (row.Id.StartsWith("slot", StringComparison.Ordinal))
        {
            return name.Contains("slot", StringComparison.OrdinalIgnoreCase) ? name : $"{name} · {row.Name.ToLowerInvariant()}";
        }

        // A drive on a bus is known by its model and number, and a dual one's drives by theirs too.
        string model = row.Value.Split(' ')[0];
        int unit = name.IndexOf(" of unit", StringComparison.Ordinal);
        return $"{(unit > 0 ? $"{name[..unit]} · " : "")}{model} · {row.Name.ToLowerInvariant()}";
    }

    // Where the drive is, then what is worth knowing of what is in it. Its track is the row's status, and the rest is in its tooltip.
    private static string DriveDetail(DeviceState device, HardwareRow? row)
    {
        List<string> parts = [WhereIs(device, row)];
        if (device.Media is { } media)
        {
            if (media.WriteProtected && device.Kind != DeviceKind.Cartridge) { parts.Add("read-only"); }
            if (media.Changed && device.Kept) { parts.Add("kept from the last run"); }
            if (media.Changed && device.Recovery is { Behind: true }) { parts.Add("⚠ recovery behind"); }
        }

        if (device.Transport is { Mode: not TapeMode.Stopped } transport)
        {
            parts.Add(transport.Mode.ToString().ToLowerInvariant());
        }

        if (device.ResetRequired) { parts.Add("reset to start"); }
        return string.Join(" · ", parts);
    }

    private static string DeviceTooltip(DeviceState device) =>
        $"**{Tip.Escape(device.Info.Name)}**: {Tip.Escape(device.Info.Description)}\n\n"
            + string.Join("\n", device.Details.Select(row => $"- {row.Detail}: {Tip.Escape(row.Value)}"));

    private TreeNode DriveRow(DeviceState device, MachineHostSnapshot snapshot)
    {
        MachineHost host = _session.Host;
        bool running = _session.Running;
        HardwareRow? row = snapshot.Hardware.FirstOrDefault(entry => entry.Devices?.Contains(device.Id) == true);
        bool filled = device.Media is not null;
        bool cartridge = device.Kind == DeviceKind.Cartridge;
        string tooltip = DeviceTooltip(device);

        string? blocked = WhyNotNow(device);

        // A tape blank made by starting RECORD is only possible while the machine runs; inserted blanks can be made
        // while it is off too. The only changed media to save while off are those the recovery journal kept.
        List<TreeAction> inline = [];

        // The menu's groups: what goes in and out of the drive, the tape's keys, the image's versions, and the rest.
        List<TreeAction> media = [];
        List<TreeAction> keys = [];
        List<TreeAction> image = [];
        List<TreeAction> other = [];
        MissingMedium? missing = _missing.FirstOrDefault(medium => medium.Device == device.Id);
        if (missing is not null)
        {
            TreeAction locate = new("search", "Locate Missing Image...", () => _ = Locate(host, missing));
            inline.Add(locate);
            media.Add(locate);
            tooltip = $"**{Tip.Escape(Path.GetFileName(missing.Path))}** is missing. It was at {Tip.Escape(missing.Path)}.\n\n{tooltip}";
        }

        bool blanks = device.Info.Blanks.Count > 0
            ? running || device.Info.Blanks.Any(blank => blank.Creation != BlankCreation.Record)
            : BlanksFor(device).Count != 0;

        if (running && cartridge && device.ResetRequired)
        {
            TreeAction reset = new("debug-restart", "Reset to Start", () => Try(() =>
            {
                if (!ResetCartridge(host, _session.Host, device))
                {
                    _window.Notify($"Retrocore: {device.Info.Name} changed since Reset to Start was offered, so nothing was reset.", "warning");
                }

                Refresh();
            }));

            inline.Add(reset);
            media.Add(reset);
        }

        // A tape drive with keys, as the PET's Datasettes have, presses them on the tape in it. Others record to a
        // file named first. Either way a recording is a changed tape, saved as a disk is.
        if (running && device.Kind == DeviceKind.TapeDrive && device.Can(MediaOperations.Keys))
        {
            keys.Add(new("record", "Record", () => Act(device, "record")));
            if (filled)
            {
                TreeAction play = new("play", "Play", () => Act(device, "play"));
                TreeAction stop = new("debug-stop", "Stop", () => Act(device, "stop"));
                inline.Add(device.Transport is { Mode: not TapeMode.Stopped } ? stop : play);
                keys.AddRange([play, stop, new("rewind", "Rewind", () => Act(device, "rewind"))]);
            }
        }
        else if (running && device.Can(MediaOperations.Record))
        {
            keys.Add(new("record", "Record to...", () => _ = Record(device)));
        }

        if (device.Media?.Changed == true && device.Can(MediaOperations.Save))
        {
            TreeAction save = new("save", "Save Image", () => _ = Save(device));
            inline.Add(save);
            image.Add(save);
        }

        if (filled && device.Can(MediaOperations.Eject))
        {
            TreeAction eject = new("eject", "Eject", () => Act(device, "eject")) { Blocked = blocked };
            inline.Add(eject);
            media.Add(eject);
        }

        if (device.Can(MediaOperations.Insert))
        {
            string medium = cartridge ? "Cartridge" : device.Kind == DeviceKind.TapeDrive ? "Tape" : "Disk";
            string title = $"Insert {(filled ? "Another" : "a")} {medium}...";

            // Asked once a menu it is picked from has closed, so the list gives the keyboard back to what had it before
            // the menu.
            TreeAction insert = new("add", title, () => Dispatcher.Post(() => _ = Insert(device)))
            {
                Blocked = blocked,
            };

            media.Add(insert);

            // What an empty drive held last, as after an Eject that wasn't meant.
            if (!filled && missing is null && _session.LastIn(device.Id) is { } last)
            {
                media.Add(new("redo", AgainTitle(last), () => _ = InsertFile(host, device, last))
                {
                    Blocked = blocked,
                });
            }
        }

        if (blanks)
        {
            string blank = $"{NewBlankTitle(device)}...";

            // Asked once a menu it is picked from has closed, so the dialogs give the keyboard back to what had it
            // before the menu.
            media.Add(new("new-file", blank, () => Dispatcher.Post(() => _ = NewBlank(device))) { Blocked = blocked });
        }

        if (device.Can(MediaOperations.Folder))
        {
            media.Add(new("folder", "Insert Folder...", () => _ = InsertFolder(device)));
        }

        if ((running || device.Media?.Changed == true) && filled && device.Can(MediaOperations.Save))
        {
            string saveAs = device.Kind == DeviceKind.TapeDrive ? "Save Tape As..." : "Save Disk As...";
            image.Add(new(Icon: null, saveAs, () => _ = SaveAs(device)));
        }

        // Revert reads the image again in place of the disk, through the drive's insert, with Undo.
        if ((running || device.Media?.Changed == true) && device.Kind != DeviceKind.Cartridge && snapshot.FromImageIds.Contains(device.Id))
        {
            image.Add(new("discard", "Revert to Image", () => _ = RevertDrive(device, host)));
        }

        if (filled && device.Can(MediaOperations.Save))
        {
            image.Add(new("history", "Show History...", () => _ = ShowHistory(device)));
        }

        if (device.CanBrowse)
        {
            other.Add(new("files", "Explore Files", () => _window.ShowExplorer().OpenDrive(device.Id)));
        }

        if (device.Media is { } mounted && device.Can(MediaOperations.WriteProtect))
        {
            string protect = mounted.WriteProtected ? "Allow Writes" : "Write Protect";
            other.Add(new(mounted.WriteProtected ? "lock" : "unlock", protect, () => Act(device, "writeProtect", new JsonObject
            {
                ["writeProtected"] = !mounted.WriteProtected,
            })));
        }

        string label = cartridge ? "No cartridge" : device.Kind == DeviceKind.TapeDrive ? "No tape" : "Empty";
        if (device.Media is { } held) { label = DeviceState.FileName(held); }
        if (missing is not null) { label = $"Missing: {Path.GetFileName(missing.Path)}"; }
        return new TreeNode
        {
            Id = device.Id,
            Label = label,
            Detail = DriveDetail(device, row),
            Dim = !filled && missing is null,
            RefreshKey = device.Generation?.ToString(CultureInfo.InvariantCulture),
            Icon = missing is not null ? "warning" : DriveBar.IconOf(device) ?? device.Kind switch
            {
                DeviceKind.BlockStorage => "database",
                DeviceKind.Cartridge => "cartridge",
                _ => "save"
            },
            IconColour = Palette.OfDrive(device, Palette.Icon, Palette.Disabled),
            Tooltip = tooltip,
            Revision = $"{RuntimeHelpers.GetHashCode(host)}:{device.Generation}",
            ShowsActions = true,
            Inline = inline,
            Menu = [media, keys, image, other],
            Unsaved = device.Media?.Changed == true,

            // A click opens the drive's card, which has the buttons.
            State = TreeState.Collapsed,
            Body = () => OpenCard(device.Id),
            Status = () => CardOf(device.Id).Status,
        };
    }

    // The cards under the drives' rows, by the drives' ids. Each stays, so that what is typed in one does.
    private readonly Dictionary<string, DriveCard> _cards = [];

    // As the drive is now, rather than as it was when its row was last open.
    private DriveCard OpenCard(string drive)
    {
        DriveCard card = CardOf(drive);
        if (_snapshot is { } snapshot) { card.Refresh(_session.Host, snapshot.Devices); }
        return card;
    }

    private DriveCard CardOf(string drive)
    {
        if (_cards.TryGetValue(drive, out DriveCard? card)) { return card; }
        card = new DriveCard(_window, this, isUnderRow: true);
        card.Choose(drive);
        _cards[drive] = card;
        return card;
    }

    // Why a drive's medium can't be changed now, or null when it can. A cartridge or a hard disk goes in and comes out
    // with the power off, as the real ones did, though some of the machines here would take the change while they run.
    private string? WhyNotNow(DeviceState device) => device.Kind switch
    {
        DeviceKind.Cartridge => OffTo("change its cartridge"),
        DeviceKind.BlockStorage => OffTo("change its hard disk"),
        _ => null,
    };

    private static string AgainTitle(string path) => $"Insert {Path.GetFileName(Path.TrimEndingDirectorySeparator(path))} Again";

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

        TreeAction saveAs = new(Icon: null, "Save Disk As...", () => _ = SaveAs(device, ejected: ejected, still: Still));

        if (device.Can(MediaOperations.Insert))
        {
            inline.Add(new("redo", "Insert Again", () => _ = InsertAgain(device, ejected, file, Still)));
        }

        inline.Add(new("discard", "Discard", () => _ = DiscardEjected(device, file, Which(), Still)));

        return new TreeNode
        {
            Id = $"{device.Id}/ejected/{ejected}",
            Label = file,
            Detail = $"{device.Info.Name} · ejected by the machine, not saved",
            Tooltip = $"**{Tip.Escape(file)}**: ejected from {Tip.Escape(device.Info.Name)} with unsaved changes.",
            Icon = "warning",
            IconColour = Palette.Seeking,
            ShowsActions = true,
            Inline = inline,
            Menu = [[inline[0], saveAs, .. inline.Skip(1)]],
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
        catch (Exception exception) when (MachineSession.IsRefusal(exception))
        {
            _window.Notify(exception.Message);
        }

        Refresh();
    }

    // The drive's disk's versions, newest first, and what to do with the one picked: restore it to the drive, with
    // Undo, pin or unpin it, or delete it.
    private async Task ShowHistory(DeviceState device)
    {
        MachineHost origin = _session.Host;
        JsonObject request = new() { ["id"] = device.Id, ["generation"] = device.Generation };
        JsonObject list;
        try
        {
            list = await Task.Run(() => origin.History(request));
        }
        catch (Exception exception) when (exception is ArgumentException
            or InvalidOperationException
            or IOException
            or UnauthorizedAccessException
            or NotSupportedException
            or InvalidDataException)
        {
            if (ReferenceEquals(origin, _session.Host)) { _window.Notify(exception.Message); }
            return;
        }

        if (!ReferenceEquals(origin, _session.Host)) { return; }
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

        if (!ReferenceEquals(origin, _session.Host)) { return; }
        switch (action?.Value)
        {
            case "restore":
                // Through media's answers: a changed disk the history does not keep is asked about first.
                JsonObject? restored = null;
                JsonObject restore = new() { ["version"] = id, ["generation"] = device.Generation };
                bool done = await Send(args => restored = _session.Device(device.Id, "restoreVersion", args), restore, Still);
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
                if (await _window.Ask($"Delete {(damaged ? "damaged " : "")}version {picked.Label}?", ["Delete"]) == "Delete"
                    && Still())
                {
                    Act(device, "deleteVersion", new JsonObject
                    {
                        ["version"] = id, ["generation"] = device.Generation
                    });
                }

                break;
        }

        bool Still() => ReferenceEquals(origin, _session.Host);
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
                entry["inState"]?.GetValue<bool>() == true ? "needed by a saved state" : null,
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
    ///  Ejects the disk in a drive, asking first in the main window about changes that are not saved.
    /// </summary>
    /// <param name="id">The drive's id.</param>
    /// <returns>Whether it was ejected.</returns>
    internal async Task<bool> EjectDrive(string id)
    {
        DeviceState? drive = _session.Host.DeviceStates().FirstOrDefault(device => device.Id == id);
        if (drive?.Media is not { } media) { return false; }
        if (media.Changed == true) { _window.ComeForward(); }
        JsonObject args = [];
        if (drive.Kind == DeviceKind.Cartridge && drive.Generation is { } generation)
        {
            args["generation"] = generation;
        }

        return await Send(answer => _session.Device(id, "eject", answer), args);
    }

    /// <summary>
    ///  Gets the devices with disks whose changes are not saved to their images.
    /// </summary>
    internal IReadOnlyList<DeviceState> Unsaved => _session.Host.Unsaved;

    /// <summary>
    ///  Gets whether any disk has changes not saved to its image, in a drive or ejected from one by the machine.
    /// </summary>
    internal bool HasUnsaved => _session.Host.HasUnsaved;

    /// <summary>
    ///  Gets whether stopping or closing would lose a disk's or tape's changes: one the recovery journal cannot keep,
    ///  as one no image gave, or one the machine ejected that came from no image, or any when the machine keeps no
    ///  journal.
    /// </summary>
    internal bool HasUnsavedToLose => _session.Host.HasUnsavedToLose;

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

    /// <summary>
    ///  Pauses the machine, or lets it run on.
    /// </summary>
    internal void TogglePause()
    {
        if (!_session.Running) { return; }
        _session.Host.TogglePause();
        _window.Screen.Focus();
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
        string media = $"{kept.Count} unsaved {MediaNoun(kept.Count, tapes)}";
        MachineHost off = _session.Host;
        string after = _session.KeptAll
            ? "Changes are kept for next start."
            : "Latest changes could not be journaled; save them now.";

        _window.Notify(
            $"{machine} stopped with {media}: {string.Join(", ", kept)}. {after}",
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
                    ("Show It", () => _ = ShowSetAside(id, machine)),
                    ("Discard", () => _ = DiscardSetAside(id, machine, files, revision)),
                ],
                about: id);
        }
    }

    // Puts a machine set aside back, asking first only about what this one's journal cannot keep, as Stop does.
    private async Task ShowSetAside(string id, string machine)
    {
        if (Busy)
        {
            _window.Notify(BusyMessage, "info");
            return;
        }

        if (id != _session.Id && RecoveryJournal.InUse(id))
        {
            await CallElsewhere(id, machine);
            return;
        }

        // A machine put back whose last run did not end cleanly is offered; one left in place was offered already.
        if (!await LeavesProgram(to: null)) { return; }
        MachineHost before = _session.Host;
        await Release("switching machines", () => _session.ShowSetAside(id), keeping: true);
        if (!ReferenceEquals(_session.Host, before))
        {
            _window.Reveal(PaneView.Machine);
            if (_session.Crashed is not null) { OfferRecovery(); }
            else { CarryOn(); }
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

    // Shows the machine's view, where the kept media are.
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
                    SayCopy(args);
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
                        "library" => $"The image in {name} is in a read-only library.",
                        "archive" => $"The image in {name} is in an archive, which machines don't change.",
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
                    SayCopy(args);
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

    // Says when a drive took the machine's own copy of an archive's disk in place of the disk asked for, and offers that.
    private void SayCopy(JsonObject args)
    {
        if (args["path"]?.GetValue<string>() is not { } asked
            || args.Bool("original") == true
            || _session.Host.OwnCopyOf(asked) is not { } copy
            || _session.Host.DeviceStates().FirstOrDefault(device => device.Media?.Label is { } label
                && DesktopMachines.PathComparer.Equals(label, copy)) is not { } drive)
        {
            return;
        }

        MachineHost host = _session.Host;
        int? generation = drive.Generation;
        _window.Notify(
            $"{drive.Info.Name} has this machine's own copy of {Path.GetFileName(asked)}, with what you saved on it.",
            "info",
            [("Use Original", UseOriginal)],
            brief: true);

        void UseOriginal()
        {
            if (!ReferenceEquals(host, _session.Host)) { return; }
            JsonObject original = new() { ["path"] = asked, ["original"] = true };
            if (generation is not null) { original["mountGeneration"] = generation; }
            Act(drive, "insert", original);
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

    private static string NewBlankTitle(DeviceState device) => device.Kind == DeviceKind.TapeDrive ? "New Blank Tape" : "New Blank Disk";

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
    private static readonly string[] s_lossless = ["woz", "moof", "dmk", "2mg"];

    // The format among a drive's that holds all of a disk, as the extension's lossless picks it, or null:
    // for one read from an STX, IPF or EDSK, the drive's own format for protected disks, as a DMK leaves out the protection.
    private static string? Lossless(DeviceState? device) =>
        ((string[])[.. device?.Media?.Format is "STX" or "IPF" or "EDSK" ? ["stx", "dsk"] : (string[])[], .. s_lossless])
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

    // The catalog's machines used lately, the one shown first and then those opened last, newest first. One that
    // cannot be read, or is of a machine the catalog lacks, is left out, as the picker lists every machine anyway.
    private List<CatalogMachine> RecentMachines()
    {
        List<CatalogMachine> recent = _session.CatalogMachine is { } current ? [current] : [];
        try
        {
            recent.AddRange(Entries(_session.ListMachines()["opened"])
                .Select(entry => Text(entry["machine"]) is { } id ? MachineCatalog.ById(id) : null)
                .OfType<CatalogMachine>());
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            _window.Notify($"Could not list recent machines: {exception.Message}");
        }

        return recent;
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
                    StartKind.Disk when MachineCatalog.Media(chosen).DiskOption == "microdrives" => "Microdrive cartridges",
                    StartKind.Disk => "Disk images",
                    StartKind.HardDisk => "Hard disk images",
                    StartKind.Tape => "Tape images",
                    StartKind.Cartridge => "Cartridge images",
                    _ => chosen.Configuration["machine"] switch
                    {
                        "spectrum" or "jupiterace" => "Snapshots",
                        "zx81" => "Programs",
                        _ => "Executables",
                    },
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
        if (configuration is null || !await LeavesProgram(chosen.Label)) { return; }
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

    // Taking out a card with disks in it ejects them, so it asks first.
    private async Task RemoveCard(HardwareRow row, List<DeviceState> devices, Card? instead = null)
    {
        MachineHost host = _session.Host;
        if (HoldAnything(host, devices))
        {
            string question = instead is null
                ? $"Remove {row.Value} from {row.Name}? Mounted media will be ejected."
                : $"Remove the printer from the {instead.Label} in {row.Name.ToLowerInvariant()}? Its file is closed.";

            string? answer = await _window.Ask(question, ["Remove"]);
            if (answer != "Remove") { return; }
        }

        if (!ReferenceEquals(host, _session.Host)
            || (_session.Running && ExpansionCatalog.CardsNeedPowerOff(host.KeyMapName)))
        {
            _window.Notify("The machine changed while confirming, so nothing was removed.", "info");
            return;
        }

        JsonObject remove = new() { ["action"] = "removeCard" };
        bool removed = await Send(args => _session.Hardware(row.Id, args), remove);
        if (!removed || instead is null) { return; }
        if (!ReferenceEquals(host, _session.Host) || _session.Running) { return; }
        _ = Send(args => _session.Hardware(row.Id, args), instead.Args());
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

    // A machine reads an image's file, without the changes the image explorer has not saved to it, so they are asked about
    // before it goes in. False stops what asked.
    private async Task<bool> SavedForMachine(string path)
    {
        if (ImageEdits.Find(path) is not { IsChanged: true } edit) { return true; }
        string? answer = await _window.Ask(
            $"{edit.Name} has changes in the image explorer that are not saved. Without saving them first, the machine gets the image without them.",
            ["Save First", "Use Without Them"]);

        return answer switch
        {
            "Save First" => await _window.SaveMedia(edit),
            "Use Without Them" => true,
            _ => false,
        };
    }

    /// <summary>
    ///  Says which of the machine's drives still hold an image as it was before the image explorer wrote its file, and
    ///  offers to read it again.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <param name="media">The image explorer, which says it.</param>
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

    /// <summary>
    ///  Asks for an image, from the libraries or a file, and inserts it into the machine the question began on.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <returns>A task for the question and what follows it.</returns>
    internal async Task Insert(DeviceState device)
    {
        MachineHost host = _session.Host;
        string title = $"Insert in {device.Info.Name}";
        for (InsertChoice? choice = null; choice?.File is null;)
        {
            // The libraries are read again after one is added, whose images the list then has.
            IReadOnlyList<string> formats = InsertFormats(device);
            string? machine = _session.CatalogMachine?.Id;
            Task<IReadOnlyList<QuickPickItem<InsertChoice>>> coming = Task.Run(() => InsertChoice.All(formats, machine));
            choice = (await _window.Pick([InsertChoice.OpenFile], title, "Search by title, folder or tag", coming))?.Value;
            if (choice is null) { return; }
            if (choice.File is { } image)
            {
                await InsertFile(host, device, image);
                return;
            }

            if (!choice.AddsLibrary) { break; }
            await _window.AddLibraryFolder();
        }

        await InsertOpened(host, device);
    }

    // Asks for a file, and inserts it into a drive of the machine shown when it was asked for.
    private async Task InsertOpened(MachineHost host, DeviceState device)
    {
        IReadOnlyList<IStorageFile> files = await _window.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = $"Insert in {device.Info.Name}",
            AllowMultiple = false,
            FileTypeFilter = [.. Filters($"{device.Info.Name} images", [.. InsertFormats(device), .. ArchivedImages.Extensions]), FilePickerFileTypes.All],
        });

        if (files.Count != 0 && files[0].TryGetLocalPath() is { } path) { await InsertFile(host, device, path); }
    }

    // Inserts a file into a drive of the machine it was chosen for.
    private async Task InsertFile(MachineHost host, DeviceState device, string path)
    {
        // Asked again after each question, as another file dropped meanwhile can start another machine.
        bool Still()
        {
            string? problem = ReferenceEquals(host, _session.Host)
                ? WhyNotNow(device)
                : "the machine changed while the file was chosen, so nothing was inserted";

            if (problem is null) { return true; }
            _window.Notify($"Retrocore: {problem}.", "warning");
            return false;
        }

        if (!Still()) { return; }

        // The host unpacks the machine's own copy of one in a library.
        if (ArchivedImages.IsArchive(path) && host.OwnCopyOf(path) is null)
        {
            if (await TakenOut(path) is not (string copy, _)) { return; }
            if (!Takes(device, copy))
            {
                RefuseFile(device, copy);
                return;
            }

            path = copy;
        }

        if (!Still() || !await SavedForMachine(path) || !Still()) { return; }
        JsonObject args = new() { ["path"] = path };

        // A cartridge's generation is sent, so the host refuses one whose mount changed meanwhile.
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
        if (device.Info.Blanks.Count == 0)
        {
            await NewDisk(device);
            return;
        }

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
            : (await _window.Pick(kinds, $"{NewBlankTitle(device)} in {name}", "Select image type"))?.Value;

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
                    Title = NewBlankTitle(device),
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

    private IReadOnlyList<BlankDisk> BlanksFor(DeviceState device) => BlankDisk.For(
        _session.Host.KeyMapName,
        MachineCatalog.Model(_session.Configuration),
        _session.Host.Hardware().FirstOrDefault(row => row.Devices?.Contains(device.Id) == true)?.Value,
        device);

    // A formatted disk of a system the drive's machine runs, made as a new image and inserted.
    private async Task NewDisk(DeviceState device)
    {
        MachineHost host = _session.Host;
        string medium = Medium(device);
        string title = NewBlankTitle(device);
        QuickPickItem<BlankDisk>[] kinds =
        [
            .. BlanksFor(device).Select(blank => new QuickPickItem<BlankDisk>
            {
                Label = blank.Kind.System,
                Description = string.Join(" ", blank.Formats.Select(format => $".{format}")),
                Value = blank,
            })
        ];

        BlankDisk? disk = kinds.Length == 1
            ? kinds[0].Value
            : (await _window.Pick(kinds, $"{title} in {device.Info.Name}", $"Select the system the {medium} is for"))?.Value;

        if (disk is null) { return; }
        int? kilobytes = disk.Kilobytes;
        if (disk.AsksSize && disk.Kind.Kilobytes is { } sizes)
        {
            string? entered = await _window.Input(
                title,
                $"What the {medium} holds, in K ({sizes.Least} to {sizes.Most})",
                sizes.Most.ToString(CultureInfo.InvariantCulture),
                value => int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out int size) && size >= sizes.Least && size <= sizes.Most
                    ? null
                    : $"Enter a whole number from {sizes.Least} to {sizes.Most}.");

            if (entered is null) { return; }
            kilobytes = int.Parse(entered, NumberStyles.None, CultureInfo.InvariantCulture);
        }

        IStorageFile? file = await InMediaFolder(
            BlankFolder(device),
            async start => await _window.StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
            {
                Title = title,
                SuggestedFileName = $"{title["New ".Length..]}.{disk.Formats[0]}",
                SuggestedStartLocation = start,
                FileTypeChoices = Filters($"{disk.Kind.System} images", disk.Formats),
                ShowOverwritePrompt = false,
            }));

        if (file is null) { return; }
        if (file.TryGetLocalPath() is not { } path)
        {
            _window.Notify($"Choose a local file path for the {medium}'s image.");
            return;
        }

        await MakeDisk(host, device, disk, path, kilobytes);
    }

    /// <summary>
    ///  Makes a formatted disk's image, which must be a new file, and puts it in a drive.
    /// </summary>
    /// <param name="host">The machine the drive was shown for.</param>
    /// <param name="device">The drive.</param>
    /// <param name="disk">The disk.</param>
    /// <param name="path">The image's path.</param>
    /// <param name="kilobytes">What it holds, in K, or null for the usual.</param>
    /// <returns>A task that completes once it is in or refused.</returns>
    internal async Task MakeDisk(MachineHost host, DeviceState device, BlankDisk disk, string path, int? kilobytes)
    {
        if (!ReferenceEquals(host, _session.Host) || WhyNotNow(device) is not null)
        {
            _window.Notify($"The machine changed while the file was chosen, so no {Medium(device)} was made.", "warning");
            return;
        }

        try
        {
            MediaLibraries.RefuseNew(path, "make it somewhere else");
            NewImageFile.Write(path, disk.Kind, disk.VolumeName(path), kilobytes, system: null, overwrite: false);
            host.ForgetCopy(path);
        }
        catch (Exception exception) when (exception is ArgumentException or IOException or UnauthorizedAccessException)
        {
            _window.Notify($"Retrocore: {exception.Message}", "error");
            return;
        }

        await InsertFile(host, device, path);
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
            Title = HasPages(RecordFormats(device)) ? $"Save {device.Info.Name} Pages"
                : output ? $"Save {device.Info.Name} Output" : $"Record {device.Info.Name} To",
            SuggestedFileName = output ? OutputName(_session.Name, RecordFormats(device)) : null,
            SuggestedStartLocation = start,
            FileTypeChoices = output ? OutputFilters(RecordFormats(device)) : Filters($"{device.Info.Name} images", RecordFormats(device)),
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

    /// <summary>
    ///  Saves a drive's disk. Saving over the disk's own image replaces the file it was loaded from, so it asks first.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <returns>A task for the question; the save itself follows it.</returns>
    internal async Task Save(DeviceState device)
    {
        if (device.Media is not { } media) { return; }

        // A disk from an archive replaces nothing: it is saved as the machine's own copy.
        if (device.Archive is not null)
        {
            Act(device, "save");
            return;
        }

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
    // not a recent quick start, whose folder is in local data, out of the person's sight; as the extension's are. A disk
    // from an archive goes there from a quick start too, as its image's own folder takes nothing from a machine.
    private string? OwnFolder(DeviceState device) =>
        _session.MachineFile is { } machineFile && (device.Archive is not null || !_session.IsQuickStart(machineFile))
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

    /// <summary>
    ///  Gets whether what a device records is pages, which are saved as a PDF among others, and not the bytes that a
    ///  machine sends to a port with no printer on it.
    /// </summary>
    /// <param name="formats">The extensions it can be saved with.</param>
    /// <returns>Whether it is pages.</returns>
    internal static bool HasPages(IReadOnlyList<string> formats) => formats.Contains("pdf");

    /// <summary>
    ///  Gets the name suggested for a printer's or serial port's file: the machine's, as the usual kind of file.
    /// </summary>
    /// <param name="machine">The machine's name.</param>
    /// <param name="formats">The extensions it can be saved with, the usual one first.</param>
    /// <returns>The file's name.</returns>
    internal static string OutputName(string machine, IReadOnlyList<string> formats) =>
        formats.Count == 0 ? HostFile.SafeName(machine) : $"{HostFile.SafeName(machine)}.{formats[0]}";

    /// <summary>
    ///  Gets the kinds of file a printer's or serial port's output can be saved as, each by its own name, so the dialog
    ///  says what there is.
    /// </summary>
    /// <param name="formats">The extensions, the usual one first.</param>
    /// <returns>The kinds, in the same order.</returns>
    internal static List<FilePickerFileType> OutputFilters(IReadOnlyList<string> formats) =>
        [.. formats.Select(format => new FilePickerFileType(format switch
        {
            "pdf" => "PDF",
            "docx" => "Word document",
            "txt" => "Text",
            "prn" => "Raw printer data",
            "bin" => "Raw data",
            _ => format.ToUpperInvariant()
        })
        {
            Patterns = [$"*.{format}"]
        })];

    private static List<FilePickerFileType> Filters(string name, IReadOnlyList<string> formats) =>
        formats.Count == 0 ? [] : [new FilePickerFileType(name)
        {
            Patterns = [.. formats.Select(format => "*." + format)]
        }];
}