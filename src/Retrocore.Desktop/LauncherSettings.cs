// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The settings of launchers, programs that list games and start each in its emulator: whether ES-DE has Retrocore
///  among its emulators, and which systems' games it starts in Retrocore unless another is picked.
/// </summary>
internal sealed class LauncherSettings : StackPanel
{
    private const double ListWidth = 336;

    private readonly MainWindow _window;
    private readonly MachineSession _session;

    private readonly TextBlock _note = Options.Note("");
    private readonly TextBlock _place = Line(12, 0.7);
    private readonly TextBlock _problem = Options.Note("");
    private readonly StackPanel _rows = new();
    private readonly Border _list;
    private readonly FlatButton _all;
    private readonly TextBlock _allLabel = Line(12);
    private readonly FlatButton _add = FlatButton.Text("Add to ES-DE", primary: true);
    private readonly FlatButton _update = FlatButton.Text("Update", primary: true, "Brings what Retrocore added to ES-DE up to date");
    private readonly FlatButton _remove = FlatButton.Text("Remove from ES-DE", primary: false);
    private readonly FlatButton _choose = FlatButton.Text("Choose Folder...", primary: false, "Pick the folder that ES-DE's program is in");

    // What the person checked before adding, which adding then uses.
    private readonly HashSet<string> _defaults = [];

    private EsDe? _found;
    private IReadOnlyList<(EsDeSystem System, int Games)> _systems = [];
    private IReadOnlyList<(string Name, int Games)> _shown = [];
    private readonly Dictionary<string, CheckBox> _checks = [];

    // The systems shown for being Retrocore's, which stay when they no longer are.
    private readonly HashSet<string> _kept = [];

    // Whether ES-DE has Retrocore, known at once after a change; the rest shows once the games are counted.
    private bool _isAdded;

    // Whether a change was made since the last look, so what was pressed for it can be gone.
    private bool _pressed;
    private bool _showsAll;
    private int _asked;

    /// <summary>
    ///  Creates the settings, which look for the launchers each time they are shown.
    /// </summary>
    /// <param name="window">The window, which says what goes wrong.</param>
    /// <param name="session">The session, which keeps the folder chosen.</param>
    internal LauncherSettings(MainWindow window, MachineSession session)
    {
        _window = window;
        _session = session;
        Margin = new Thickness(0, 2, 0, 8);

        _all = new(_allLabel, "Show every system Retrocore can start games of", rest: null, Palette.ListHover)
        {
            Height = 28,
            Padding = new Thickness(8, 0),
        };

        TextBlock heading = Line(12, 0.7);
        heading.Text = "Start in Retrocore by default";
        heading.Margin = new Thickness(8, 6, 8, 2);
        _list = new()
        {
            Width = ListWidth,
            Margin = new Thickness(20, 6, 12, 4),
            HorizontalAlignment = HorizontalAlignment.Left,
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(3),
            ClipToBounds = true,
            Child = new StackPanel { Children = { heading, _rows, _all } },
        };

        _list.Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        TextBlock name = Line(13);
        name.Text = "ES-DE";
        name.FontWeight = FontWeight.SemiBold;
        StackPanel title = new() { Margin = new Thickness(20, 4, 12, 2), Children = { name, _place } };
        WrapPanel buttons = new()
        {
            Margin = new Thickness(20, 6, 12, 4),
            ItemSpacing = 8,
            LineSpacing = 8,
            MaxWidth = ListWidth,
            HorizontalAlignment = HorizontalAlignment.Left,
            Children = { _add, _update, _remove, _choose },
        };

        Children.AddRange([title, _note, _list, _problem, buttons]);
        foreach (FlatButton button in (FlatButton[])[_add, _update, _remove, _choose]) { button.Focusable = true; }
        _all.Click += (_, _) =>
        {
            _showsAll = !_showsAll;
            _kept.Clear();
            ShowRows();
        };

        _add.Click += (_, _) => Change(esDe => esDe.Add(App, _defaults), isAdded: true);
        _update.Click += (_, _) => Change(esDe => esDe.Add(App, _defaults), isAdded: true);
        _remove.Click += (_, _) => Change(esDe => esDe.Remove(), isAdded: false);
        _choose.Click += (_, _) => _ = Choose();
        AttachedToVisualTree += (_, _) => Look();
        ShowNone();
    }

    // The program ES-DE is to start: this one.
    private static string App => AppImage.File ?? Path.Join(AppContext.BaseDirectory, OperatingSystem.IsWindows() ? "retrocore-desktop.exe" : "retrocore-desktop");

    private static TextBlock Line(double size, double opacity = 1) => new TextBlock
    {
        FontSize = size,
        Opacity = opacity,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private static string Home => Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);

    private async void Look()
    {
        // Only what was asked for last shows, as an earlier look can take longer.
        int mine = ++_asked;
        string? chosen = _session.EsDeFolder;
        string app = App;
        (EsDe? found, IReadOnlyList<(EsDeSystem, int)> systems, bool current, string? problem) = await Task.Run(() => Find(chosen, app));
        if (mine != _asked) { return; }
        _found = found;
        _systems = systems;
        if (found is null)
        {
            _pressed = false;
            ShowNone();
            return;
        }

        _place.Text = Options.Shorten(found.Folder);
        Tip.Set(_place, Tip.Escape(found.Folder));
        _place.IsVisible = true;
        bool added = _isAdded = _systems.Any(row => row.System.Added);
        if (added)
        {
            _defaults.Clear();
            _defaults.UnionWith(_systems.Where(row => row.System.IsDefault).Select(row => row.System.Name));
        }

        _kept.UnionWith(_defaults);
        _note.IsVisible = problem is null;
        _note.Text = added
            ? "Retrocore is one of ES-DE's emulators. Changes made here show when it next starts."
            : "Retrocore can be one of ES-DE's emulators, beside those it has. Check the systems whose games "
                + "start in Retrocore unless you pick another emulator.";

        _problem.Text = problem ?? "What Retrocore added to ES-DE is out of date.";
        _problem.IsVisible = problem is not null || (added && !current);
        _list.IsVisible = _systems.Count > 0;
        _add.IsVisible = !added && _systems.Count > 0;
        _update.IsVisible = added && !current;
        _remove.IsVisible = added;
        _choose.IsVisible = !added;
        ShowRows();

        // The button pressed can be gone. The focus does not go to Remove, which pressing the key again would press.
        Control? focused = TopLevel.GetTopLevel(this)?.FocusManager?.GetFocusedElement() as Control;
        if (_pressed && focused?.IsEffectivelyVisible != true)
        {
            Control next = _rows.Children.OfType<DockPanel>().SelectMany(row => row.Children).OfType<CheckBox>().FirstOrDefault() as Control ?? _choose;
            next.Focus(NavigationMethod.Tab);
        }

        _pressed = false;
    }

    private static (EsDe? Found, IReadOnlyList<(EsDeSystem, int)> Systems, bool Current, string? Problem) Find(string? chosen, string app)
    {
        EsDe? found = chosen is null ? null : EsDe.At(chosen, Home);
        found ??= EsDe.Find();
        if (found is null) { return (null, [], true, null); }
        try
        {
            return (found, [.. found.Systems().Select(system => (system, EsDe.Games(system)))], found.IsCurrent(app), null);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            return (found, [], true, exception.Message);
        }
    }

    private void ShowNone()
    {
        _note.Text = "ES-DE shows your games with their artwork and starts each in its emulator. It isn't where its installer "
            + "puts it on this PC. If you have it in another folder, such as a portable copy, choose that folder.";

        _note.IsVisible = true;
        _place.IsVisible = _list.IsVisible = _problem.IsVisible = false;
        _add.IsVisible = _update.IsVisible = _remove.IsVisible = false;
        _choose.IsVisible = true;
    }

    // Those with games, or all when there are none or all are asked for.
    private void ShowRows()
    {
        int with = _systems.Count(HasGames);
        bool all = _showsAll || with == 0;
        List<(string Name, int Games)> shown =
        [
            .. _systems.Where(row => all || HasGames(row)).Select(row => (row.System.Name, row.Games))
        ];

        // The same rows stay, as one of them can have the focus.
        if (shown.SequenceEqual(_shown))
        {
            foreach ((string name, CheckBox check) in _checks) { check.IsChecked = _defaults.Contains(name); }
        }
        else
        {
            _shown = shown;
            _rows.Children.Clear();
            _checks.Clear();
            foreach ((EsDeSystem system, int games) in _systems)
            {
                if (shown.Contains((system.Name, games))) { _rows.Children.Add(Row(system, games)); }
            }
        }

        _all.IsVisible = with > 0 && with < _systems.Count;
        _allLabel.Text = _showsAll ? "Show Only Systems with Games" : $"Show All {_systems.Count} Systems";
        AutomationProperties.SetName(_all, _allLabel.Text);
    }

    private bool HasGames((EsDeSystem System, int Games) row) => row.Games > 0 || _kept.Contains(row.System.Name);

    private DockPanel Row(EsDeSystem system, int games)
    {
        CheckBox check = new()
        {
            Content = system.FullName,
            IsChecked = _defaults.Contains(system.Name),
            FontSize = 13,
            MinHeight = 0,
            Padding = new Thickness(8, 0, 4, 0),
            VerticalAlignment = VerticalAlignment.Center,
            VerticalContentAlignment = VerticalAlignment.Center,
        };

        check.Click += (_, _) =>
        {
            if (check.IsChecked == true) { _defaults.Add(system.Name); } else { _defaults.Remove(system.Name); }
            if (_isAdded) { Change(esDe => esDe.Add(App, _defaults), isAdded: true); }
        };

        _checks[system.Name] = check;
        TextBlock count = Line(12, 0.7);
        count.Text = games switch
        {
            0 => "",
            1 => "1 game",
            _ => $"{games} games",
        };

        DockPanel.SetDock(count, Dock.Right);
        return new() { Height = 32, Margin = new Thickness(8, 0), Children = { count, check } };
    }

    private void Change(Action<EsDe> change, bool isAdded)
    {
        if (_found is not { } esDe) { return; }
        try
        {
            change(esDe);
            _isAdded = isAdded;
            _pressed = true;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            _window.Notify($"Could not change ES-DE's emulators: {exception.Message}");
        }

        Look();
    }

    private async Task Choose()
    {
        if (await _window.PickFolder("Choose the Folder ES-DE Is In") is not { } folder) { return; }
        if (EsDe.At(folder, Home) is null)
        {
            _window.Notify($"ES-DE isn't in {folder}. Choose the folder with its program and its resources folder.");
            return;
        }

        _session.EsDeFolder = folder;
        Look();
    }
}
