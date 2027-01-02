// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using System.Globalization;
using System.Runtime.CompilerServices;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Desktop;

// The machine's tab: its header, and the rows of its expansions and of what is built in.
internal sealed partial class MachinePane
{
    // The settings that say the same as a hardware row, which then only adds to the setting's tooltip.
    private static readonly Dictionary<string, string> s_settingRows = new()
    {
        ["ramKilobytes"] = "memory",
        ["video"] = "video",
        ["monitor"] = "monitor",
        ["tos"] = "rom",
        ["biosYear"] = "rom",
        ["romYear"] = "rom",
        ["cpu"] = "cpu",
        ["sid"] = "sound",
        ["controlStore"] = "microcode",
        ["lowercase"] = "lowercase",
        ["console"] = "serial",
        ["pia"] = "pia",
    };

    // The hardware rows the other sections, the header and the status bar show.
    private static readonly HashSet<string> s_elsewhere =
    [
        "model", "joysticks", "gamePort", "koalaPad", "mouse1351", "auxiliary", "cartridge", "cartridge2", "cassette", "cassette1",
        "cassette2", "tpdd",
    ];

    private AddExpansionPanel? _adding;
    private int _settingRevision;

    /// <summary>
    ///  Gets the name of the machine itself, whatever its file is called, without what tells its versions apart.
    /// </summary>
    internal string MachineName
    {
        get
        {
            string name = _session.CatalogMachine?.Label ?? _session.Host.Name;
            int version = name.IndexOf(" (", StringComparison.Ordinal);
            return version > 0 ? name[..version] : name;
        }
    }

    // Why something can't be done while the machine runs, or null while it is off.
    private string? OffTo(string what) => _session.Running ? $"Stop the {MachineName} to {what}" : null;

    /// <summary>
    ///  Starts the machine, as it is set up.
    /// </summary>
    internal void PowerOn()
    {
        try
        {
            _session.Start();
        }
        catch (MissingRomsException) when (_session.Host.MissingRoms is not null)
        {
            SayMissingRoms();
            return;
        }
        catch (Exception exception) when (MachineSession.IsRefusal(exception))
        {
            _window.Notify(exception.Message);
        }

        Refresh();
        if (_session.Running) { _window.Screen.Focus(); }
    }

    /// <summary>
    ///  Stops the machine, keeping its changed disks and tapes.
    /// </summary>
    /// <returns>A task that completes once it is off or the stop is canceled.</returns>
    internal Task PowerOff() => Stop();

    /// <summary>
    ///  Restarts the machine.
    /// </summary>
    /// <returns>A task that completes once it runs again or the restart is canceled.</returns>
    internal async Task Restart()
    {
        await Release("restarting", _session.Restart, keeping: true);

        // Left on the button, Space or Return typed to the machine would restart it again.
        BackToScreen();
    }

    private void ShowHeader(MachineHost host, IReadOnlyList<HardwareRow> hardware)
    {
        bool running = _session.Running;
        HardwareRow? model = hardware.FirstOrDefault(row => row.Id == "model");
        string name = _session.Name;
        bool unsaved = ShownIsUnsaved();
        string state = !running ? "off" : host.Stopped is not null ? "crashed" : host.Paused ? "paused" : "running";
        string tooltip = (model is null ? "" : $"**{Tip.Escape(model.Name)}**: {Tip.Escape(model.Value)}\n\n{Tip.Escape(model.Description)}\n\n")
            + (!running
                ? $"*{Tip.Escape(name)}* · Off"
                : host.Stopped is { } why
                    ? $"*{Tip.Escape(name)}* · Stopped ({Tip.Escape(why)}). Press {AppKeys.NameKeys("Ctrl+F12", AppKeys.IsMac)} to reset it."
                    : $"*{Tip.Escape(name)}* · Running")
            + (unsaved ? $"\n\n{UnsavedTip}" : "");

        _header.Show(
            host.KeyMapName,
            name,
            string.Join(" · ", Details(name, model, hardware).Append(state)),
            tooltip,
            running,
            lit: running && host.Stopped is null,
            unsaved);
    }

    // What the machine is, after its name: the machine when the name is the person's own, then its
    // model, or its processor when the machine's name says the model.
    private IEnumerable<string> Details(string name, HardwareRow? model, IReadOnlyList<HardwareRow> hardware)
    {
        string label = _session.CatalogMachine?.Label ?? model?.Name ?? name;
        if (!name.Contains(label, StringComparison.OrdinalIgnoreCase)) { yield return label; }
        if (model is not null && !label.Contains(model.Value, StringComparison.OrdinalIgnoreCase))
        {
            yield return model.Value;
        }
        else if (hardware.FirstOrDefault(row => row.Id == "cpu") is { } processor)
        {
            yield return processor.Value;
        }
    }

    // The Expansions section: what is in the slots and on the buses, what the settings add, then the printers and serial
    // ports that are not on a card, whose output goes to files.
    private List<TreeNode> ExpansionRows(
        IReadOnlyList<HardwareRow> hardware,
        List<(HardwareRow Row, List<DeviceState> Devices)> rows,
        IReadOnlyList<DeviceState> devices)
    {
        List<TreeNode> nodes = [];
        DeviceState[] printers = [.. devices.Where(device => device.Kind == DeviceKind.Printer)];
        HashSet<string> onCards = [];
        TreeAction? removePrinter = null;
        string? printerTip = null;
        foreach ((HardwareRow row, List<DeviceState> on) in rows)
        {
            if (row.Id == "auxiliary" || (ExpansionCatalog.IsPlace(row.Id) && !IsEmpty(row)))
            {
                onCards.UnionWith(on.Where(IsOutput).Select(device => device.Id));
                nodes.Add(CardRow(row, on));
            }
        }

        if (_session.CatalogMachine is { } catalog)
        {
            foreach ((ExpansionOption option, MachineChoice choice) in ExpansionCatalog.Options(_session.Host.KeyMapName, catalog.Choices))
            {
                object value = MachineCatalog.Value(choice, _session.Configuration);
                if (ExpansionCatalog.IsNone(value)) { continue; }
                List<DeviceState> on = [.. rows.Where(entry => option.Rows.Contains(entry.Row.Id)).SelectMany(entry => entry.Devices)];
                if (option.Option == "printer" && printers.Count(printer => !onCards.Contains(printer.Id)) == 1)
                {
                    // The printer's own row, below, has what it does as well.
                    TreeNode setting = OptionRow(option, choice, value, hardware, on);
                    removePrinter = setting.Inline[0];
                    printerTip = setting.Tooltip;
                    continue;
                }

                nodes.Add(OptionRow(option, choice, value, hardware, on));
            }
        }

        foreach (HardwareRow row in hardware.Where(row => row.Id is "joysticks" or "gamePort" or "koalaPad" or "mouse1351"))
        {
            nodes.Add(new TreeNode
            {
                Id = $"hardware/{row.Id}",
                Label = row.Value switch
                {
                    _ when row.Id is "koalaPad" or "mouse1351" => row.Value,
                    _ when row.Value.StartsWith(KoalaPad.Name, StringComparison.Ordinal) => KoalaPad.Name,
                    _ when row.Value.StartsWith(Mouse1351.Name, StringComparison.Ordinal) => Mouse1351.Name,
                    _ when row.Value.Contains("pen", StringComparison.OrdinalIgnoreCase) => "Light pen",
                    _ => "Game controllers"
                },
                Description = row.Id switch
                {
                    "gamePort" => "game port",
                    "koalaPad" or "mouse1351" => row.Name.ToLowerInvariant(),
                    _ => "joystick ports"
                },
                Icon = "game",
                Tooltip = HardwareTooltip(row),
            });
        }

        foreach (DeviceState device in devices.Where(device => IsOutput(device) && !onCards.Contains(device.Id)))
        {
            nodes.Add(device.Kind == DeviceKind.Printer ? OutputRow(device, removePrinter, printerTip) : OutputRow(device));
        }

        return nodes;
    }

    private static bool IsOutput(DeviceState device) => device.Kind is DeviceKind.Printer or DeviceKind.SerialPort;

    // A card in a slot or a drive on a bus, with the printer or port it has and its switches under it. The printer has a
    // row of its own, so the card's is named for the card alone.
    private TreeNode CardRow(HardwareRow row, List<DeviceState> devices)
    {
        List<TreeAction> inline = [];
        if (row.Actions?.Contains("removeCard") == true)
        {
            inline.Add(new("trash", "Remove", () => _ = RemoveCard(row, devices))
            {
                Blocked = ExpansionCatalog.CardsNeedPowerOff(_session.Host.KeyMapName) ? OffTo($"remove its {row.Value}") : null,
            });
        }

        Card? withPrinter = Card.WithPrinter(row);
        List<TreeNode> children = [];
        foreach (DeviceState device in devices.Where(IsOutput))
        {
            TreeAction? remove = withPrinter is null ? null : new("trash", "Remove", () => _ = RemoveCard(row, devices, withPrinter))
            {
                Blocked = OffTo($"remove its {device.Info.Name}"),
            };

            children.Add(OutputRow(device, remove));
        }

        children.AddRange((row.Settings ?? []).Select(setting => SwitchRow(row, setting)));
        return new TreeNode
        {
            Id = $"hardware/{row.Id}",
            Label = withPrinter is null ? row.Value : withPrinter.Alone + row.Value[withPrinter.Label.Length..],
            Description = ExpansionCatalog.PlaceOf(row),
            Tooltip = HardwareTooltip(row),
            Icon = "circuit-board",
            State = children.Count > 0 ? TreeState.Expanded : TreeState.None,
            Inline = inline,
            Children = children,
        };
    }

    private TreeNode SwitchRow(HardwareRow row, HardwareSetting setting) => new()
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
    };

    // What a setting adds, such as the Speech Synthesizer.
    private TreeNode OptionRow(
        ExpansionOption option,
        MachineChoice choice,
        object value,
        IReadOnlyList<HardwareRow> hardware,
        List<DeviceState> devices)
    {
        ChoiceValue? fitted = choice.Values.FirstOrDefault(candidate => Equals(candidate.Value, value));
        string kind = fitted?.Label ?? value.ToString() ?? "";
        bool kinds = choice.Values.Count(candidate => !ExpansionCatalog.IsNone(candidate.Value)) > 1;
        string name = option.Name ?? kind;
        string place = option.Connector == "S-100 bus" ? option.Connector : option.Connector.ToLowerInvariant();
        string tooltip = $"**{Tip.Escape(name)}**: {Tip.Escape(fitted?.Detail ?? kind)}";
        if (hardware.FirstOrDefault(row => option.Rows.Contains(row.Id) && row.Value != "none") is { } row)
        {
            tooltip += $"\n\n{HardwareTooltip(row)}";
        }

        return new TreeNode
        {
            Id = $"setting/{choice.Option}",
            Label = name,
            Description = option.Name is not null && kinds ? $"{kind} · {place}" : place,
            Tooltip = tooltip,
            Icon = "circuit-board",
            Inline =
            [
                new("trash", "Remove", () => _ = RemoveOption(choice, name, devices))
                {
                    Blocked = OffTo($"remove its {name}"),
                },
            ],
        };
    }

    // A printer or serial port, whose output goes to a file. If a setting added it, its row also takes it out, and has
    // the setting's tooltip.
    private TreeNode OutputRow(DeviceState device, TreeAction? remove = null, string? settingTip = null)
    {
        string warning = device.Media?.Warning is { } text ? $"\n\n⚠ {Tip.Escape(text)}" : "";
        List<TreeAction> inline = [];
        if (_session.Running && _session.Host.PagePrinters.Any(printer => printer.Id == device.Id))
        {
            inline.Add(new("printer-paper", "Show the Paper", () => _window.ShowPaper(device.Id)));
        }

        if (_session.Running && device.Can(MediaOperations.NextPage))
        {
            inline.Add(new("new-file", "Form Feed", () => Act(device, "nextPage")));
        }

        if (_session.Running && device.Can(MediaOperations.Record))
        {
            // A port with no printer on it has only the bytes the machine sends, and no pages.
            inline.Add(HasPages(RecordFormats(device))
                ? new("save", "Save Pages As...", () => _ = Record(device))
                : new("record", "Send to File...", () => _ = Record(device)));
        }

        if (device.Media is not null && device.Can(MediaOperations.Eject))
        {
            inline.Add(new("eject", "Close the File", () => Act(device, "eject"))
            {
                Hint = HasPages(RecordFormats(device)) ? PaperWindow.CloseTip : null,
            });
        }

        if (remove is not null) { inline.Add(remove); }
        return new TreeNode
        {
            Id = device.Id,
            Label = device.Info.Name,
            Description = device.Summary,
            RefreshKey = device.Generation?.ToString(System.Globalization.CultureInfo.InvariantCulture),
            Icon = device.Can(MediaOperations.NextPage) ? "printer" : device.Kind == DeviceKind.Printer ? "output" : "plug",
            IconColour = Palette.OfDrive(device, Palette.Icon, Palette.Icon),
            Tooltip = $"{DeviceTooltip(device)}{warning}{(settingTip is null ? "" : $"\n\n{settingTip}")}",
            Inline = inline,
            Menu = device.Can(MediaOperations.NextPage) ? [[new(Icon: null, "Printer Fonts", () => _ = _window.OpenPrinterFonts())]] : [],
        };
    }

    // The Built In section: the settings of the machine's own parts, as drop-down lists while it is off, then the parts
    // no setting changes, and the BASIC program in memory.
    private List<TreeNode> BuiltInRows(
        IReadOnlyList<HardwareRow> hardware,
        IReadOnlyList<DeviceState> devices,
        (string DisplayName, int Lines)? basicInfo)
    {
        IReadOnlyList<MachineChoice> choices = _session.CatalogMachine?.Choices ?? [];
        string machine = _session.Host.KeyMapName;
        (ExpansionOption Option, MachineChoice Choice)[] added = [.. ExpansionCatalog.Options(machine, choices)];
        HashSet<string> elsewhere = [.. s_elsewhere, .. added.SelectMany(entry => entry.Option.Rows)];

        // A 128's ROMs are chosen in the ROMs section, by set.
        bool hasLibrary = _session.Host.Roms.Count != 0;

        // Sound is in the status bar, slot 0's card in Expansions, and a cartridge with the disks and tapes.
        MachineChoice[] own =
        [
            .. choices.Where(choice => choice.Option is not ("sound" or "slot0")
                && !(hasLibrary && choice.Option == "romYear")
                && !IsCartridgeChoice(choice)
                && MachineCatalog.IsShown(choice, _session.Configuration)
                && !added.Any(entry => entry.Choice == choice))
        ];

        List<TreeNode> nodes = [];
        foreach (MachineChoice choice in own)
        {
            HardwareRow? row = s_settingRows.GetValueOrDefault(choice.Option) is { } id ? hardware.FirstOrDefault(entry => entry.Id == id) : null;
            if (row is not null) { elsewhere.Add(row.Id); }

            // A CoCo's lowercase is its video chip's.
            if (choice.Label == "Video chip") { elsewhere.Add("video"); }
            nodes.Add(SettingRow(choice, row));
        }

        // A row whose drives or printers have rows of their own says only what they are on, which their tooltips say.
        HashSet<string> shown = [.. devices.Select(device => device.Id)];
        foreach (HardwareRow row in hardware)
        {
            if (elsewhere.Contains(row.Id)
                || ExpansionCatalog.IsPlace(row.Id)
                || row.Value is "none" or "None" or "empty" or "unplugged"
                || row.Devices?.Any(shown.Contains) == true)
            {
                continue;
            }

            nodes.Add(new TreeNode
            {
                Id = $"hardware/{row.Id}",
                Label = row.Id == "builtIn" ? "On the board" : row.Name,
                Description = row.Value,
                Tooltip = HardwareTooltip(row),

                // Such as an Apple III Plus's Interlace.
                State = (row.Settings?.Length ?? 0) > 0 ? TreeState.Expanded : TreeState.None,
                Children = [.. (row.Settings ?? []).Select(setting => SwitchRow(row, setting))],
            });
        }

        if (_session.Running && basicInfo is { } basic)
        {
            nodes.Add(new TreeNode
            {
                Id = "basic",
                Label = "BASIC program",
                Description = $"{basic.DisplayName} · {(basic.Lines == 0 ? "no program" : basic.Lines == 1 ? "1 line" : $"{basic.Lines} lines")}",
                Tooltip = $"**BASIC program**: {Tip.Escape(basic.DisplayName)} program in memory.",
            });
        }

        return nodes;
    }

    // One setting: its value while the machine runs, and a list to pick another from while it is off.
    private TreeNode SettingRow(MachineChoice choice, HardwareRow? row)
    {
        bool running = _session.Running;
        object value = MachineCatalog.Value(choice, _session.Configuration);
        ChoiceValue? chosen = choice.Values.FirstOrDefault(candidate => Equals(candidate.Value, value));
        object implied = MachineCatalog.Implied(choice, _session.Configuration);
        string standard = choice.Values.FirstOrDefault(candidate => Equals(candidate.Value, implied))?.Label ?? implied.ToString() ?? "";
        string label = chosen?.Label ?? value.ToString() ?? "";
        string tooltip = $"**{Tip.Escape(choice.Label)}**: {Tip.Escape(label)}";
        if (chosen?.Detail is { } detail) { tooltip += $"\n\n{Tip.Escape(detail)}"; }
        if (row is not null) { tooltip += $"\n\n{HardwareTooltip(row)}"; }
        tooltip += $"\n\nDefault: {Tip.Escape(standard)}.";
        if (OffTo("change this") is { } reason) { tooltip += $"\n\n{Tip.Escape(reason)}."; }

        // One with nothing else to pick is only shown.
        bool pick = !running && choice.Values.Count > 1;
        return new TreeNode
        {
            Id = $"setting/{choice.Option}",
            Label = choice.Label,
            Description = pick ? null : label,
            Tooltip = tooltip,
            Revision = pick ? $"{RuntimeHelpers.GetHashCode(_session.Host)}|{label}|{_settingRevision}" : null,
            Editor = pick ? () => SettingList(choice, chosen ?? new(label, value)) : null,
        };
    }

    private ComboBox SettingList(MachineChoice choice, ChoiceValue chosen)
    {
        // A launch can give a value that isn't among the choice's, such as 13.2 for a density, which goes first in the list.
        // The catalog's order has the usual one first, but an amount of memory is easier to find among them by size.
        List<ChoiceValue> values = choice.Option == "ramKilobytes"
            ? [.. choice.Values.OrderBy(value => Convert.ToDouble(value.Value, CultureInfo.InvariantCulture))]
            : [.. choice.Values];

        if (!values.Contains(chosen)) { values.Insert(0, chosen); }
        ComboBox list = Options.Choice([.. values.Select(value => value.Label)], values.IndexOf(chosen));
        list.Margin = new(8, 0, 8, 0);
        Avalonia.Automation.AutomationProperties.SetName(list, choice.Label);
        MachineHost host = _session.Host;
        list.SelectionChanged += (_, _) =>
        {
            if (list.SelectedIndex < 0) { return; }
            ChoiceValue picked = values[list.SelectedIndex];

            // The change sets the machine up again and draws its rows again, this list's among them, so the list
            // finishes first. One refused is drawn again as it was.
            Dispatcher.UIThread.Post(() =>
            {
                _settingRevision++;
                Try(() =>
                {
                    if (ReferenceEquals(host, _session.Host)) { _session.SetSetting(choice, picked.Value); }
                });
            });
        };

        return list;
    }

    // Atari's BASIC cartridge is a setting, in the slot a cartridge would take.
    private static bool IsCartridgeChoice(MachineChoice choice) =>
        choice is { Option: "basicCartridge", Label: "Cartridge" };

    // Whether the machine's cartridge is one its configuration gives, as a 64's is, rather than a device's.
    // A Dragon's disk controller takes the only slot.
    private bool HasConfiguredCartridge(IReadOnlyList<HardwareRow> hardware, IReadOnlyList<DeviceState> devices) =>
        _session.CatalogMachine is { } catalog
            && MachineCatalog.Media(catalog).Cartridges.Count != 0
            && _session.Configuration["multiPak"] is null
            && !(_session.Host.KeyMapName == "dragon" && hardware.Any(row => row.Id == "disk" && row.Value != "none"))
            && devices.Where(device => device.Kind == DeviceKind.Cartridge).All(device => device.LaunchOnly);

    // The cartridge the configuration gives, or none, with the buttons that change it while the machine is off.
    private TreeNode ConfiguredCartridgeRow(IReadOnlyList<HardwareRow> hardware)
    {
        // One made of several files is listed with all of them.
        JsonNode? given = _session.Configuration["cartridge"];
        string[] files = [.. (given is JsonArray list ? list.Select(Text) : [Text(given)]).OfType<string>()];
        string? path = files.Length == 0 ? null : string.Join(", ", files);
        MachineChoice? basic = _session.CatalogMachine?.Choices.FirstOrDefault(IsCartridgeChoice);
        ChoiceValue? inSlot = basic?.Values.FirstOrDefault(value => Equals(value.Value, MachineCatalog.Value(basic, _session.Configuration)));
        string? blocked = OffTo("change its cartridge");
        string? name = path is not null ? string.Join(", ", files.Select(Path.GetFileName)) : inSlot is not null && !ExpansionCatalog.IsNone(inSlot.Value) ? inSlot.Label : null;
        TreeAction insert = new("add", name is null ? "Insert a Cartridge..." : "Insert Another Cartridge...", () => _ = InsertConfiguredCartridge())
        {
            Blocked = blocked,
        };

        TreeAction eject = new("eject", "Eject", () =>
        {
            if (path is not null) { Try(() => _session.SetCartridge(path: null)); }
            else if (basic is not null) { Try(() => _session.SetSetting(basic, "none")); }
        })
        {
            Blocked = blocked,
        };

        List<TreeAction> basics = [];
        if (path is null && basic is not null)
        {
            foreach (ChoiceValue value in basic.Values)
            {
                if (ExpansionCatalog.IsNone(value.Value) || value == inSlot) { continue; }
                Action put = () => Try(() => _session.SetSetting(basic, value.Value));
                basics.Add(new(Icon: null, $"Insert {value.Label}", put)
                {
                    Blocked = blocked,
                });
            }
        }

        MachineHost host = _session.Host;
        List<TreeAction> again = [];
        if (name is null && _session.LastIn("cartridge") is { } last)
        {
            again.Add(new("redo", AgainTitle(last), () => _ = PutInCartridge(host, last)) { Blocked = blocked });
        }

        HardwareRow? row = hardware.FirstOrDefault(entry => entry.Id == "cartridge");
        return new TreeNode
        {
            Id = "cartridge",
            Label = name ?? "No cartridge",
            Detail = _session.Host.KeyMapName is "vic20" or "c64" or "c128" ? "Expansion port" : "Cartridge port",
            Dim = name is null,
            Icon = "cartridge",
            IconColour = name is null ? Palette.Disabled : Palette.Icon,
            Tooltip = path is not null ? $"**{Tip.Escape(name ?? "")}**\n\n{Tip.Escape(path)}" : row is null ? null : HardwareTooltip(row),
            Revision = $"{RuntimeHelpers.GetHashCode(host)}",
            ShowsActions = true,
            Inline = [name is null ? insert : eject],
            Menu = name is null ? [[insert, .. again, .. basics]] : [[eject, insert, .. basics]],
        };
    }

    private async Task InsertConfiguredCartridge()
    {
        if (_session.CatalogMachine is not { } catalog) { return; }
        MachineHost host = _session.Host;
        IReadOnlyList<IStorageFile> files = await _window.StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Insert a Cartridge",
            AllowMultiple = false,
            FileTypeFilter = [.. Filters("Cartridges", MachineCatalog.Media(catalog).Cartridges), FilePickerFileTypes.All],
        });

        if (files.Count != 0 && files[0].TryGetLocalPath() is { } path) { await PutInCartridge(host, path); }
    }

    // Puts a file in the cartridge slot of the machine it was chosen for.
    private async Task PutInCartridge(MachineHost host, string path)
    {
        if (!await SavedForMachine(path)) { return; }

        // The host starts without a cartridge that is not there, so it is said here.
        if (!File.Exists(path))
        {
            _window.Notify($"Retrocore: {path} is not there any more.", "error");
            return;
        }

        if (!ReferenceEquals(host, _session.Host) || _session.Running)
        {
            _window.Notify("Retrocore: the machine changed while the file was chosen, so nothing was inserted.", "warning");
            return;
        }

        Try(() => _session.SetCartridge(path));
    }

    // Sets up the Expansions section's +, which is dimmed while nothing can be added and gone when nothing ever can.
    private void ShowAdd(IReadOnlyList<HardwareRow> hardware)
    {
        IReadOnlyList<Expansion> expansions = Addable(hardware);
        _add.IsVisible = expansions.Count != 0;
        _add.Blocked = expansions.All(expansion => expansion.OffOnly) ? OffTo("add an expansion") : null;
    }

    private IReadOnlyList<Expansion> Addable(IReadOnlyList<HardwareRow> hardware) =>
        ExpansionCatalog.For(_session.Host.KeyMapName, _session.CatalogMachine?.Choices ?? [], _session.Configuration, hardware);

    // An Apple II's Disk II, the drives nearly all its software came on, or null when it can't have one.
    private Expansion? UsualDrives(IReadOnlyList<HardwareRow> hardware) =>
        Addable(hardware).FirstOrDefault(expansion => expansion.Card?.Action == "addDiskII");

    /// <summary>
    ///  Adds the drives a machine with none usually has, in the slot they usually go in.
    /// </summary>
    internal void AddDrives()
    {
        if (_session.Running || UsualDrives(_session.Host.Hardware()) is not { Card: { } card } drives) { return; }
        string? row = drives.Places.FirstOrDefault(place => place.Suggested)?.Row;
        if (row is not null) { _ = Send(args => _session.Hardware(row, args), card.Args()); }
    }

    /// <summary>
    ///  Opens the list of what can be added.
    /// </summary>
    /// <returns>The list, for the tour.</returns>
    internal AddExpansionPanel ShowAddExpansion()
    {
        MachineHost host = _session.Host;
        _expansions.Open = true;
        if (_adding is not null) { _addHolder.Children.Remove(_adding); }
        _adding = new(_add, (expansion, place) =>
        {
            if (!ReferenceEquals(host, _session.Host) || (expansion.OffOnly && _session.Running))
            {
                _window.Notify("The machine changed while the list was open, so nothing was added.", "info");
                return;
            }

            if ((place.Card ?? expansion.Card) is { } card && place.Row is { } row)
            {
                JsonObject added = place.HasCard && card.PrinterId is { } printer ? Card.PrinterArgs(printer) : card.Args();
                _ = Send(args => _session.Hardware(row, args), added);
            }
            else if ((place.Choice ?? expansion.Choice) is { } choice && place.Value is { } value)
            {
                Try(() => _session.SetSetting(choice, value.Value));
            }
        });

        // In the tree beside its button, so it is zoomed with the window.
        _addHolder.Children.Add(_adding);
        _adding.Open(Addable(host.Hardware()), _session.Running, _window.PanelRoom);
        return _adding;
    }

    // Taking out something with disks in it ejects them, so it asks first. Each is ejected as its row's Eject does, which
    // asks about its changes, before its drive goes.
    private async Task RemoveOption(MachineChoice choice, string name, List<DeviceState> devices)
    {
        MachineHost host = _session.Host;
        if (choice.Values.FirstOrDefault(value => ExpansionCatalog.IsNone(value.Value)) is not { } none) { return; }
        bool Still()
        {
            if (ReferenceEquals(host, _session.Host) && !_session.Running) { return true; }
            _window.Notify("The machine changed while confirming, so nothing was removed.", "info");
            return false;
        }

        IReadOnlyList<DeviceState>? lost = null;
        Try(() => lost = _session.DrivesLost(choice, none.Value));
        if (lost is null) { return; }

        // A changed disk the machine ejected has a row of its own, where it is saved or discarded.
        DeviceState? holder = host.UnsavedEjected().Select(disk => disk.Drive).FirstOrDefault(from => lost.Any(drive => drive.Id == from.Id));
        if (holder is not null)
        {
            _window.Notify(
                $"Retrocore: {holder.Info.Name} has an ejected disk with unsaved changes. Save or discard it before removing the {name}.",
                "warning");

            return;
        }

        if ((lost.Count != 0 || HoldAnything(host, devices))
            && await _window.Ask($"Remove the {name}? What is in its drives is ejected.", ["Remove"]) != "Remove")
        {
            return;
        }

        // The answer is for what was in the drives as it was asked.
        foreach (DeviceState drive in lost.Where(drive => drive.Can(MediaOperations.Eject) && drive.Media is not null))
        {
            JsonObject args = [];
            if (drive.Generation is { } generation) { args["generation"] = generation; }
            if (!await Send(answer => _session.Device(drive.Id, "eject", answer), args, Still)) { return; }
        }

        if (!Still()) { return; }
        Try(() =>
        {
            // An Undo or a drop during the questions can have put something in again.
            if (_session.DrivesLost(choice, none.Value).Any(drive => drive.Can(MediaOperations.Eject)))
            {
                _window.Notify($"Retrocore: the {name}'s drives changed while confirming, so it was not removed.", "warning");
                return;
            }

            _session.SetSetting(choice, none.Value);
        });
    }

    // Whether there is anything in the drives now, which may be since their row was drawn.
    private static bool HoldAnything(MachineHost host, List<DeviceState> devices) =>
        host.DeviceStates().Any(now => now.Media is not null && devices.Any(device => device.Id == now.Id));

    // A hardware row's description, without what it says of the extension's commands.
    private static string HardwareTooltip(HardwareRow row) =>
        $"**{Tip.Escape(row.Name)}**: {Tip.Escape(row.Value)}\n\n{Tip.Escape(RemoveCardNote().Replace(row.Description, "."))}";

    [GeneratedRegex(@"(;|\.) Remove Card takes it out( and ejects its disks)?\.")]
    private static partial Regex RemoveCardNote();
}