// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Retrocore.Hosting.Roms;

namespace Retrocore.Desktop;

/// <summary>
///  The window of the ROM library: the hardware with programmed chips, its ROM sets and ROMs, and where they come from.
/// </summary>
internal sealed partial class RomLibraryWindow : Window
{
    private const string SetPrefix = "set/";
    private const string RomPrefix = "rom/";
    private const string LivePrefix = "live/";

    private readonly MachineSession _session;
    private readonly DesktopSettings _settings;
    private readonly LayoutTransformControl _zoom = new();
    private readonly LayoutTransformControl _overlayZoom = new();
    private readonly Panel _overlay = new();
    private readonly StackPanel _notifications = new()
    {
        HorizontalAlignment = HorizontalAlignment.Right, VerticalAlignment = VerticalAlignment.Bottom
    };

    private readonly ViewTree _hardwareTree = new() { Flat = true, InBox = true };
    private readonly FolderList _places;
    private readonly TextBox _find = new()
    {
        PlaceholderText = "Find in this list",
        FontSize = 13,
        MinHeight = 28,
        Height = 28,
        Padding = new Thickness(6, 1),
        CornerRadius = new CornerRadius(2),
        VerticalContentAlignment = VerticalAlignment.Center,
    };

    private readonly TextBlock _heading = Text("", 13, Palette.Text);
    private readonly RomTable _table = new();
    private readonly TextBlock _count = Text("", 12, Palette.Dim);
    private readonly StackPanel _details = new() { Margin = new Thickness(0, 10, 0, 12) };

    // The last look through the places, or null before the first is done, and the number of the last one started.
    private RomSurvey? _survey;
    private int _looks;

    // What the last look was at, so that another change of the machine isn't a reason for the next.
    private (RomCatalog Catalog, IReadOnlyList<RomPlace> Places)? _looked;

    private string _board = "";
    private string? _selected;

    /// <summary>
    ///  Creates the window.
    /// </summary>
    /// <param name="session">What keeps the places, the sets and the machines.</param>
    /// <param name="settings">The zoom.</param>
    internal RomLibraryWindow(MachineSession session, DesktopSettings settings)
    {
        _session = session;
        _settings = settings;
        Title = "Retrocore ROM Library";
        double scale = Math.Max(1, settings.Scale);
        Width = 1080 * scale;
        Height = 620 * scale;
        if (Screens.Primary is { } screen)
        {
            Width = Math.Min(Width, screen.WorkingArea.Width / screen.Scaling * 0.9);
            Height = Math.Min(Height, screen.WorkingArea.Height / screen.Scaling * 0.85);
        }

        MinWidth = 480;
        MinHeight = 320;
        this.Themed(BackgroundProperty, Palette.Editor);
        TitleIcon.Follow(this, "library-rom");
        _places = RomPlacesList.Create(session, folder => _ = OpenFolder(folder), Refresh, message => Notify(message));
        _table.Chosen = Select;
        _find.TextChanged += (_, _) => Paint();
        AutomationProperties.SetName(_find, "Find in this list");

        // The machine shown says what hardware to start with.
        _board = session.Host.Roms.Select(roms => roms.Hardware.Board).FirstOrDefault() ?? "";
        _selected = session.Host.Roms.Select(roms => SetPrefix + roms.Set.Id).FirstOrDefault();
        _zoom.Child = Layout();
        _overlayZoom.Child = new Panel { Children = { _overlay, _notifications } };
        ApplyZoom();
        Content = new Panel { Children = { _zoom, _overlayZoom } };
        AddHandler(KeyDownEvent, OnKey, RoutingStrategies.Tunnel);
        AddHandler(
            PointerWheelChangedEvent,
            (_, e) =>
            {
                if ((e.AppModifiers & KeyModifiers.Control) == 0 || e.Delta.Y == 0) { return; }
                ZoomAsked?.Invoke(this, _settings.NextZoom(larger: e.Delta.Y > 0));
                e.Handled = true;
            },
            RoutingStrategies.Tunnel);

        session.Changed += OnSessionChanged;
        Closed += (_, _) =>
        {
            session.Changed -= OnSessionChanged;
            _looks++;
        };

        // Files can have been added to a folder while another program was in front.
        Activated += (_, _) => Refresh();
        Opened += (_, _) => _table.Focus();
        Refresh();
    }

    /// <summary>
    ///  Raised to zoom every window, in percent.
    /// </summary>
    internal event EventHandler<int>? ZoomAsked;

    /// <summary>
    ///  Raised to show a machine, given its file.
    /// </summary>
    internal event EventHandler<string>? MachineAsked;

    /// <summary>
    ///  Gets or sets what asks for a folder to look for ROMs in, given what says what came of it.
    /// </summary>
    internal Func<Action<string, string>, Task<bool>>? AddFolder { get; set; }

    /// <summary>
    ///  Gets or sets what asks for a <c>.zip</c> of ROMs, such as a published one, and adds it to the places.
    /// </summary>
    internal Func<Action<string, string>, Task<bool>>? AddFile { get; set; }

    /// <summary>
    ///  Gets the list of sets and ROMs, for the tour.
    /// </summary>
    internal RomTable Table => _table;

    /// <summary>
    ///  Takes the zoom from the settings.
    /// </summary>
    internal void ApplyZoom()
    {
        ScaleTransform transform = new(_settings.Scale, _settings.Scale);
        _zoom.LayoutTransform = transform;
        _overlayZoom.LayoutTransform = transform;
    }

    /// <summary>
    ///  Shows a set's or ROM's details.
    /// </summary>
    /// <param name="id">Its line in the list.</param>
    internal void Select(string id)
    {
        _selected = id;
        Paint();
    }

    /// <summary>
    ///  Shows a piece of hardware's sets and ROMs.
    /// </summary>
    /// <param name="board">The hardware.</param>
    internal void ShowHardware(string board)
    {
        if (_board == board) { return; }
        _board = board;
        _selected = null;
        _find.Text = "";
        Paint();
    }

    private RomCatalog Catalog => RomCatalog.With(_session.RomSetsPath, _session.RomPlaces);

    private void OnSessionChanged(object? sender, EventArgs e)
    {
        bool isSame = _looked is { } looked && looked.Catalog == Catalog && looked.Places.SequenceEqual(_session.RomPlaces);
        if (!isSame) { Refresh(); }
    }

    // Shows what is known now, and looks through the places again, off the window's thread as folders can be large.
    private async void Refresh()
    {
        int look = ++_looks;
        RomCatalog catalog = Catalog;
        IReadOnlyList<RomPlace> places = _session.RomPlaces;
        _looked = (catalog, places);
        Paint();
        try
        {
            RomSurvey survey = await Task.Run(() => RomSurvey.Look(catalog, places));
            if (look != _looks) { return; }
            _survey = survey;
            Paint();
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            if (look == _looks) { Notify($"Could not look for ROMs: {exception.Message}"); }
        }
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (_settings.ZoomFor(e.Key, e.AppModifiers) is { } zoom)
        {
            ZoomAsked?.Invoke(this, zoom);
            e.Handled = true;
        }
        else if (e is { Key: Key.F, AppModifiers: KeyModifiers.Control })
        {
            _find.Focus();
            _find.SelectAll();
            e.Handled = true;
        }
    }

    private Grid Layout()
    {
        ViewSection places = new("Where ROMs Come From", _places);
        FlatButton? add = null;
        ContextMenu ways = ViewTree.Menu(
        [[
            new(Icon: null, "Add Folder...", () => _ = Ask(AddFolder)),
            new(Icon: null, "Add .zip File...", () => _ = Ask(AddFile)),
        ]]);

        add = places.AddButton("add", "Add...", () => ways.Open(add));
        StackPanel lists = new() { Spacing = 4 };
        lists.Children.AddRange([new ViewSection("Hardware", RowBox.Around(_hardwareTree)), places]);
        Border left = Side(lists, new Thickness(0, 0, 1, 0));

        Border right = Side(_details, new Thickness(1, 0, 0, 0));
        AutomationProperties.SetName(right, "Details");
        _heading.FontWeight = FontWeight.SemiBold;
        _heading.Margin = new Thickness(8, 12, 8, 6);
        _count.Margin = new Thickness(8, 6, 8, 0);
        DockPanel middle = new() { Margin = new Thickness(12, 10) };
        DockPanel.SetDock(_find, Dock.Top);
        DockPanel.SetDock(_heading, Dock.Top);
        DockPanel.SetDock(_count, Dock.Bottom);
        middle.Children.AddRange([_find, _heading, _count, _table]);

        Grid parts = new()
        {
            ColumnDefinitions =
            [
                new(new GridLength(280)) { MinWidth = 180 },
                new(GridLength.Auto),
                new(GridLength.Star) { MinWidth = 220 },
                new(GridLength.Auto),
                new(new GridLength(330)) { MinWidth = 220 },
            ]
        };

        Control[] across = [left, Splitter(), middle, Splitter(), right];
        for (int column = 0; column < across.Length; column++) { Grid.SetColumn(across[column], column); }
        parts.Children.AddRange(across);
        return parts;

        static Border Side(Control content, Thickness edge) => new Border
        {
            Child = new ScrollViewer { Padding = new Thickness(0, 6), Content = content },
            BorderThickness = edge,
        }.Themed(Border.BackgroundProperty, Palette.SideBar).Themed(Border.BorderBrushProperty, Palette.Border);

        static GridSplitter Splitter() => new()
        {
            Width = 4, ResizeDirection = GridResizeDirection.Columns, Background = Brushes.Transparent
        };
    }

    private async Task Ask(Func<Action<string, string>, Task<bool>>? way)
    {
        if (way is not { } add) { return; }
        if (await add((message, icon) => Notify(message, icon))) { Refresh(); }
    }

    private void Paint()
    {
        RomCatalog catalog = _survey?.Catalog ?? Catalog;
        PaintHardware(catalog);
        _places.Show([.. _session.RomPlaces.Select(place => RomPlacesList.Item(place, KnownIn(place)))]);

        RomHardware[] models = Models(catalog);
        if (models.Length == 0) { return; }
        _heading.Text = BoardName(catalog, models);
        RomLine[] sets = [.. SetsOf(catalog).Select(set => SetLine(catalog, set))];
        RomLine[] roms = [.. RomLines(catalog, models[0])];
        if (sets.Concat(roms).All(line => line.Id != _selected)) { _selected = sets.FirstOrDefault()?.Id; }
        RomLine[] shownSets = [.. sets.Where(Matches)];
        RomLine[] shownRoms = [.. roms.Where(Matches)];
        List<RomLine> lines = [];
        if (shownSets.Length != 0) { lines.AddRange([new("sets", "Sets", "For", "ROMs"), .. shownSets]); }
        if (shownRoms.Length != 0) { lines.AddRange([new("roms", "ROMs", "Socket", "Comes from"), .. shownRoms]); }
        _table.Show(lines, _selected);
        _count.Text = lines.Count == 0 ? "Nothing here matches" : Count(shownSets.Length, shownRoms.Length);
        ShowDetails(catalog);

        bool Matches(RomLine line) => (_find.Text ?? "")
            .Split(' ', StringSplitOptions.RemoveEmptyEntries)
            .All(word => $"{line.Name} {line.Use} {line.State} {Words(catalog, line.Id)}".Contains(word, StringComparison.OrdinalIgnoreCase));
    }

    // The models' name, or theirs in turn when they have different ones.
    private static string BoardName(RomCatalog catalog, RomHardware[] models) => models.All(each => each.Name == models[0].Name)
        ? models[0].Name
        : string.Join(", ", models.Select(each => ModelName(catalog, each)));

    private void PaintHardware(RomCatalog catalog)
    {
        List<TreeNode> hardware = [];
        foreach (IGrouping<string, RomHardware> board in catalog.Hardware.GroupBy(each => each.Board))
        {
            RomHardware first = board.First();
            int sets = catalog.SetsFor(first).Count();
            int roms = first.Sockets.Sum(socket => catalog.RomsFor(first, socket).Count() + LiveFor(first, socket).Count());
            if (_board.Length == 0) { _board = board.Key; }
            hardware.Add(new()
            {
                Id = board.Key,
                Label = BoardName(catalog, [.. board]),
                Detail = Count(sets, roms),

                // A card or drive, or a machine.
                Icon = first.Place is null ? "vm" : "circuit-board",
                Command = () => ShowHardware(board.Key),
            });
        }

        _hardwareTree.Show(hardware);
        _hardwareTree.Mark(_board);
    }

    private static string Count(int sets, int roms) => $"{sets} {(sets == 1 ? "set" : "sets")}, {RomPlacesList.Count(roms)}";

    private int? KnownIn(RomPlace place) => _survey is not { } survey || place.Path is not { } path || !place.IsOn
        ? null
        : survey.Catalog.Roms.Count(rom => survey.FoundIn(rom).Any(found => found.Source == path));

    // The models of the hardware shown, such as the original and the enhanced IIe.
    private RomHardware[] Models(RomCatalog catalog) => [.. catalog.Hardware.Where(hardware => hardware.Board == _board)];

    // The person's own come first.
    private IEnumerable<RomSet> SetsOf(RomCatalog catalog) => Models(catalog) is [RomHardware first, ..]
        ? catalog.SetsFor(first).OrderByDescending(set => set.IsOwn)
        : [];

    private IEnumerable<RomTarget> LiveFor(RomHardware hardware, RomSocket socket) =>
        _survey?.Live.Where(target => target.Fits.Contains($"{hardware.Board}/{socket.Id}")) ?? [];

    // What a set is for: the models that it is made for, by the names ModelName gives.
    private static string For(RomCatalog catalog, RomSet set)
    {
        IEnumerable<RomHardware> made = catalog.Hardware.Where(hardware => set.Hardware.Contains(hardware.Id));
        return string.Join(", ", made.Select(hardware => ModelName(catalog, hardware)));
    }

    // The same in a sentence, where "6 MHz" needs the machine's name too.
    private static string Named(RomCatalog catalog, RomSet set)
    {
        RomHardware[] made = [.. catalog.Hardware.Where(hardware => set.Hardware.Contains(hardware.Id))];
        string models = For(catalog, set);
        return made.Length == 1 && made[0].Model is { } model && model != made[0].Name ? $"{made[0].Name} ({models})" : models;
    }

    private static string ModelName(RomCatalog catalog, RomHardware hardware) => hardware.Model is { } model
        ? model
        : catalog.Hardware.Count(other => other.Board == hardware.Board) > 1 && catalog.TryGetSet(hardware.DefaultSet, out RomSet? set)
            ? set.Name
            : hardware.Name;

    private static bool IsDefault(RomCatalog catalog, RomSet set) =>
        catalog.Hardware.Any(hardware => set.Hardware.Contains(hardware.Id) && catalog.DefaultOf(hardware) == set.Id);

    private RomLine SetLine(RomCatalog catalog, RomSet set)
    {
        string state = "";
        int missing = 0;
        if (_survey is { } survey)
        {
            RomChoice?[] choices = [.. Models(catalog)[0].Sockets.Select(socket => Choice(catalog, set, socket))];
            missing = choices.Count(choice => !survey.Has(choice));
            bool isLive = choices.OfType<RomChoice>().Any(choice => choice.IsLive);
            state = missing != 0 ? $"{missing} missing" : isLive ? "live" : "all found";
        }

        if (IsDefault(catalog, set)) { state = state.Length == 0 ? "default" : $"{state} · default"; }
        return new(SetPrefix + set.Id, set.Name, For(catalog, set), state, "library", missing != 0);
    }

    // The ROM a set has for a socket, or null for none, as for a set whose basis is gone.
    private static RomChoice? Choice(RomCatalog catalog, RomSet set, RomSocket socket)
    {
        try
        {
            return catalog.RomOf(set, socket.Id);
        }
        catch (InvalidDataException)
        {
            return null;
        }
    }

    private IEnumerable<RomLine> RomLines(RomCatalog catalog, RomHardware hardware)
    {
        IEnumerable<RomSocket> sockets = hardware.Sockets.OrderBy(socket => socket.IsLogic);
        foreach (RomEntry rom in catalog.Roms)
        {
            RomSocket? socket = sockets.FirstOrDefault(each => rom.Fits.Contains($"{hardware.Board}/{each.Id}"));
            if (socket is null) { continue; }
            bool isMissing = _survey is { } survey && survey.FoundIn(rom).Count == 0;
            string from = isMissing ? "missing" : Source(catalog, rom.Id);
            yield return new(RomPrefix + rom.Id, rom.Id, socket.Name, from, "rom", isMissing);
        }

        foreach (RomSocket socket in sockets)
        {
            foreach (RomTarget target in LiveFor(hardware, socket))
            {
                yield return new(LivePrefix + target.Id, target.DisplayName, socket.Name, "live", "rom");
            }
        }
    }

    // What can be typed to find a line, beside what it shows.
    private static string Words(RomCatalog catalog, string line)
    {
        if (line.StartsWith(RomPrefix, StringComparison.Ordinal) && catalog.TryGetRom(line[RomPrefix.Length..], out RomEntry? rom))
        {
            return $"{rom.Title} {string.Join(' ', rom.Names)} {rom.Key.Sha256}";
        }

        return line.StartsWith(SetPrefix, StringComparison.Ordinal) && catalog.TryGetSet(line[SetPrefix.Length..], out RomSet? set)
            ? set.Description ?? ""
            : "";
    }

    private void Notify(string message, string icon = "error") => Notification.Show(_notifications, message, icon);

    private async Task OpenFolder(string folder)
    {
        try
        {
            if (!await Launcher.LaunchDirectoryInfoAsync(new(folder))) { Notify($"Could not open {folder}."); }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Notify($"Could not open {folder}: {exception.Message}");
        }
    }

    private static TextBlock Text(string text, double size, string colour) => new TextBlock
    {
        Text = text,
        FontSize = size,
        TextWrapping = TextWrapping.Wrap,
    }.Themed(TextBlock.ForegroundProperty, colour);
}
