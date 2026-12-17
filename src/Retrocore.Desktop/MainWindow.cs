// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Avalonia.VisualTree;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The window: an activity bar on the left, a side pane that collapses, the machine's screen, and a status bar
///  across the bottom, laid out as VS Code lays out its own, in its light or dark colours, and zoomed as it zooms.
/// </summary>
internal sealed class MainWindow : Window
{
    // The chrome's size at 100%: the activity bar with its border, and the status bar with its border. The pane
    // opens over the screen, so it takes none of the picture's space.
    private const double ActivityWidth = 49;
    private const double StatusHeight = 23;

    private readonly MachineSession _session;
    private readonly DesktopSettings _settings;
    private readonly ScreenView _screen;
    private readonly MachinePane _machinePane;

    // Whether the window may close: set once its changed disks are saved or let go.
    private bool _mayClose;

    // Whether a close is asking about changed disks, so another close request waits on it rather than asking again.
    private bool _closing;
    private readonly Grid _body = new();
    private readonly Border _pane = new()
    {
        BorderThickness = new Thickness(0, 0, 1, 0),
        BoxShadow = BoxShadows.Parse("4 0 12 0 #40000000"),
    };

    // The pane's background, under its contents, so its opacity leaves the text and controls solid.
    private readonly Border _paneBackdrop = new();
    private readonly LayoutTransformControl _paneZoom = new();
    private readonly LayoutTransformControl _activityZoom = new();
    private readonly LayoutTransformControl _statusZoom = new();
    private readonly LayoutTransformControl _overlayZoom = new();
    private readonly LayoutTransformControl _offZoom = new()
    {
        HorizontalAlignment = HorizontalAlignment.Center,
        VerticalAlignment = VerticalAlignment.Center,
    };

    // The quick pick and dialogs go over everything; notifications stack at the bottom right.
    private readonly Panel _overlay = new();
    private readonly StackPanel _notifications = new()
    {
        HorizontalAlignment = HorizontalAlignment.Right,
        VerticalAlignment = VerticalAlignment.Bottom,
        Margin = new Thickness(0, 0, 12, 12),
    };

    private readonly Control _libraryView;
    private readonly Control _machineView;
    private readonly Control _settingsView;
    private readonly ActivityButton _libraryButton;
    private readonly ActivityButton _machineButton;
    private readonly ActivityButton _settingsButton;
    private readonly GridSplitter _splitter = new()
    {
        Background = Brushes.Transparent,
        ResizeDirection = GridResizeDirection.Columns,
    };

    private readonly StackPanel _off = new()
    {
        Spacing = 12,
    };

    private readonly TextBlock _offText = new TextBlock
    {
        FontSize = 13,
        HorizontalAlignment = HorizontalAlignment.Center,
        TextAlignment = TextAlignment.Center,
        TextWrapping = TextWrapping.Wrap,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly TextBlock _status = new TextBlock
    {
        VerticalAlignment = VerticalAlignment.Center,
        FontSize = 12,
    }.Themed(TextBlock.ForegroundProperty, Palette.StatusText);

    private readonly StackPanel _keys = new() { Orientation = Orientation.Horizontal };
    private readonly FlatButton _zoomStatus;
    private readonly TextBlock _zoomStatusText = new();
    private readonly FlatButton _keyboardStatus;
    private readonly TextBlock _zoomSetting = new TextBlock
    {
        VerticalAlignment = VerticalAlignment.Center,
        MinWidth = 48,
        FontSize = 13,
        TextAlignment = TextAlignment.Center,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromMilliseconds(250) };

    // Auto, to fit the pane's contents, until the splitter is dragged; a double-click on it fits them again.
    private GridLength _paneWidth = GridLength.Auto;
    private PaneView _view;
    private string? _keysFor;
    private FlatButton? _ctrlKey;
    private readonly FlatButton?[] _appleKeys = new FlatButton?[2];

    /// <summary>
    ///  Creates the window for a machine.
    /// </summary>
    /// <param name="session">The machine.</param>
    /// <param name="settings">The theme and zoom.</param>
    /// <param name="first">
    ///  The view the side pane opens with; the Machine Library falls back to the machine's view when the app keeps no
    ///  machines, as a smoke run or a tour does.
    /// </param>
    internal MainWindow(MachineSession session, DesktopSettings settings, PaneView first = PaneView.Machine)
    {
        _session = session;
        _settings = settings;
        _screen = new ScreenView(session);
        Width = 1280;
        Height = 800;
        this.Themed(BackgroundProperty, Palette.Editor);

        _machinePane = new MachinePane(this, session, settings);
        _libraryView = SideView("Machine Library", _machinePane.Library);
        _machineView = SideView("Machine", _machinePane);
        _settingsView = SideView("Settings", SettingsView());
        _view = first == PaneView.Library && !session.KeepsMachines ? PaneView.Machine : first;
        _paneZoom.Child = ViewOf(_view);
        _paneBackdrop.Opacity = settings.PaneOpacity / 100.0;
        _paneBackdrop.Themed(Border.BackgroundProperty, Palette.SideBar);
        _pane.Child = new Panel { Children = { _paneBackdrop, _paneZoom } };
        _pane.Themed(Border.BorderBrushProperty, Palette.Border);

        _body.ColumnDefinitions =
        [
            new ColumnDefinition(_paneWidth) { MinWidth = 160 },
            new ColumnDefinition(GridLength.Auto),
            new ColumnDefinition(GridLength.Star),
        ];

        _splitter.DoubleTapped += (_, _) => FitPane();
        _splitter.Width = 4;

        // The screen fills the body, and the pane and its splitter open over it, so opening, closing or resizing the
        // pane never moves or resizes the picture. An off machine shows how to start it, over its dimmed picture.
        Grid.SetColumnSpan(_screen, 3);
        Grid.SetColumnSpan(_offZoom, 3);
        Grid.SetColumn(_pane, 0);
        Grid.SetColumn(_splitter, 1);
        _offZoom.Child = _off;
        _body.Children.AddRange([_screen, _offZoom, _pane, _splitter]);
        BuildOff();

        _libraryButton = new ActivityButton(Codicon.Create("library", Palette.ActivityInactive, 24), "Machine Library")
        {
            IsVisible = session.KeepsMachines
        };

        _machineButton = new ActivityButton(MachineIcon.Activity(Palette.ActivityInactive), "Machine");
        _settingsButton = new ActivityButton(Codicon.Create("settings-gear", Palette.ActivityInactive, 24), "Settings");
        _libraryButton.Click += (_, _) => ShowView(PaneView.Library);
        _machineButton.Click += (_, _) => ShowView(PaneView.Machine);
        _settingsButton.Click += (_, _) => ShowView(PaneView.Settings);
        _zoomStatus = StatusItem(_zoomStatusText, "Reset Zoom (Ctrl+0)", () => ZoomTo(0));
        _keyboardStatus = StatusItem(Codicon.Create("keyboard", Palette.StatusText, 14), "Keyboard", () => _screen.Focus());

        DockPanel root = new();
        Border status = StatusBar();
        Border activity = ActivityBar();
        DockPanel.SetDock(status, Dock.Bottom);
        DockPanel.SetDock(activity, Dock.Left);
        root.Children.AddRange([status, activity, _body]);
        _overlayZoom.Child = new Panel { Children = { _overlay, _notifications } };
        Content = new Panel { Children = { root, _overlayZoom } };

        // Zoom keys go first to the window, so no control takes them, unless the screen has the keyboard and they
        // are the machine's. Ctrl with the wheel always zooms: no machine takes the wheel.
        AddHandler(KeyDownEvent, OnZoomKey, RoutingStrategies.Tunnel);
        AddHandler(PointerWheelChangedEvent, OnZoomWheel, RoutingStrategies.Tunnel);

        // The screen's context menu pastes, as the panel's does.
        _screen.ContextMenu = ViewTree.Menu([[new TreeAction(Icon: null, "Paste", () => _ = _screen.PasteAsync())]]);
        _screen.PasteRequested += (_, _) => _ = _screen.PasteAsync();
        _screen.KeysChanged += (_, _) => PaintKeys();

        // A click in the screen collapses the side pane, so the whole picture is the machine's.
        _screen.AddHandler(
            PointerPressedEvent,
            (_, e) =>
            {
                if (!_pane.IsVisible || !e.GetCurrentPoint(_screen).Properties.IsLeftButtonPressed) { return; }
                SetPaneOpen(open: false);
                UpdateActivity();
            },
            RoutingStrategies.Tunnel,
            handledEventsToo: true);

        session.Changed += (_, _) =>
        {
            UpdateTitle();
            Refresh();
        };

        ApplyZoom();
        UpdateActivity();
        UpdateTitle();

        // Sharp sizing follows the window, never the pane or the zoom; Fit uses the screen's actual bounds.
        SizeChanged += (_, _) => UpdateScreenArea();
        _body.SizeChanged += (_, _) => _pane.MaxWidth = Math.Max(160, _body.Bounds.Width - 48);
        _refresh.Tick += (_, _) => Refresh();
        _refresh.Start();
        Opened += (_, _) =>
        {
            Refresh();
            _screen.Focus();
        };
    }

    /// <summary>
    ///  Gets the machine's screen.
    /// </summary>
    internal ScreenView Screen => _screen;

    /// <summary>
    ///  Gets the machine's off-screen controls, for the tour's layout checks.
    /// </summary>
    internal Panel OffControls => _off;

    /// <summary>
    ///  Gets the machine's side pane.
    /// </summary>
    internal MachinePane Pane => _machinePane;

    /// <summary>
    ///  Shows a view in the side pane, or collapses the pane when that view is already shown, as clicking an activity
    ///  bar icon in VS Code does.
    /// </summary>
    /// <param name="view">The view.</param>
    internal void ShowView(PaneView view)
    {
        if (_pane.IsVisible && _view == view)
        {
            SetPaneOpen(open: false);
        }
        else
        {
            if (view == PaneView.Library) { _machinePane.RefreshMachines(); }
            _view = view;
            _paneZoom.Child = ViewOf(view);
            SetPaneOpen(open: true);
        }

        UpdateActivity();
    }

    /// <summary>
    ///  Shows a view in the side pane, opening the pane if it is closed and leaving it open if the view is shown.
    /// </summary>
    /// <param name="view">The view.</param>
    internal void Reveal(PaneView view)
    {
        if (!_pane.IsVisible || _view != view) { ShowView(view); }
    }

    /// <summary>
    ///  Shows a quick pick at the top of the window and waits for a choice.
    /// </summary>
    /// <typeparam name="T">What an item gives.</typeparam>
    /// <param name="items">The items.</param>
    /// <param name="title">The title.</param>
    /// <param name="placeholder">The filter's placeholder.</param>
    /// <returns>The item picked, or null.</returns>
    internal Task<QuickPickItem<T>?> Pick<T>(IReadOnlyList<QuickPickItem<T>> items, string title, string placeholder) =>
        QuickPick.Show(_overlay, items, title, placeholder);

    /// <summary>
    ///  Asks a question in a modal dialog.
    /// </summary>
    /// <param name="message">The question.</param>
    /// <param name="buttons">The answers; Cancel follows them.</param>
    /// <returns>The answer, or null for Cancel.</returns>
    internal Task<string?> Ask(string message, IReadOnlyList<string> buttons) => Dialog.Ask(_overlay, message, buttons);

    /// <summary>
    ///  Asks for a line of text in an input box, as VS Code's <c>showInputBox</c> does.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <param name="prompt">What to type.</param>
    /// <param name="value">The text it starts with.</param>
    /// <param name="validate">Why a text will not do, or null when it will.</param>
    /// <returns>The text, or null when dismissed.</returns>
    internal Task<string?> Input(string title, string prompt, string value, Func<string, string?> validate) =>
        InputBox.Show(_overlay, title, prompt, value, validate);

    /// <summary>
    ///  Shows a notification at the bottom right, as VS Code's error, warning and information messages show.
    /// </summary>
    /// <param name="message">The message.</param>
    /// <param name="icon"><c>error</c>, <c>warning</c> or <c>info</c>.</param>
    /// <param name="actions">The notification's buttons, first the primary one; or none.</param>
    internal void Notify(string message, string icon = "error", IReadOnlyList<(string Label, Action Act)>? actions = null) =>
        Notification.Show(_notifications, message, icon, actions);

    /// <summary>
    ///  Shows the machine's view in the side pane, where its Drives section is, as Review does.
    /// </summary>
    internal void ShowDrives() => Reveal(PaneView.Machine);

    /// <summary>
    ///  Offers the disks and tapes kept by the machine's last session, which did not end cleanly, as the app starts.
    /// </summary>
    internal void OfferRecovery() => _machinePane.OfferRecovery();

    /// <summary>
    ///  Offers the disks and tapes the machines set aside for another keep, as the app starts.
    /// </summary>
    internal void OfferSetAside() => _machinePane.OfferSetAside();

    /// <summary>
    ///  Gets the messages of the notifications showing now, oldest first, as a screen reader names them.
    /// </summary>
    internal IEnumerable<string?> Notifications => _notifications.Children.Select(AutomationProperties.GetName);

    /// <summary>
    ///  Closes the quick pick and dialogs, for the tour.
    /// </summary>
    internal void CloseOverlays() => _overlay.Children.Clear();

    /// <summary>
    ///  Zooms the window's chrome by steps of 20%.
    /// </summary>
    /// <param name="steps">The steps, in or out.</param>
    internal void ZoomBy(int steps) => ZoomTo(_settings.Zoom + steps);

    /// <summary>
    ///  Zooms the window's chrome to a level.
    /// </summary>
    /// <param name="level">The level, 0 for 100%.</param>
    internal void ZoomTo(int level)
    {
        level = Math.Clamp(level, DesktopSettings.MinimumZoom, DesktopSettings.MaximumZoom);
        if (level == _settings.Zoom) { return; }
        _settings.Zoom = level;
        ApplyZoom();
        _settings.Save();
    }

    private void UpdateTitle() => Title = $"Retrocore Desktop · {_session.Host.Name}";

    private void SetPaneOpen(bool open)
    {
        if (!open) { _paneWidth = _body.ColumnDefinitions[0].Width; }
        _pane.IsVisible = open;
        _splitter.IsVisible = open;
        _body.ColumnDefinitions[0].Width = open ? _paneWidth : new GridLength(0);
        if (!open) { _screen.Focus(); }
    }

    // Back to as wide as the pane's contents need, within the window.
    private void FitPane()
    {
        _paneWidth = GridLength.Auto;
        if (_pane.IsVisible) { _body.ColumnDefinitions[0].Width = _paneWidth; }
    }

    private void UpdateActivity()
    {
        _libraryButton.Active = _pane.IsVisible && _view == PaneView.Library;
        _machineButton.Active = _pane.IsVisible && _view == PaneView.Machine;
        _settingsButton.Active = _pane.IsVisible && _view == PaneView.Settings;
    }

    private Control ViewOf(PaneView view) => view switch
    {
        PaneView.Library => _libraryView,
        PaneView.Settings => _settingsView,
        _ => _machineView,
    };

    private ActivityButton ButtonOf(PaneView view) => view switch
    {
        PaneView.Library => _libraryButton,
        PaneView.Settings => _settingsButton,
        _ => _machineButton,
    };

    // The space the sharp picture is sized for: the window less the chrome at 100%, so zooming the chrome leaves
    // its whole-pixel size unchanged. Fit mode instead uses the actual viewport after layout.
    private void UpdateScreenArea()
    {
        _screen.SizingArea = new Size(
            Math.Max(0, ClientSize.Width - ActivityWidth),
            Math.Max(0, ClientSize.Height - StatusHeight));

        _screen.InvalidateVisual();
    }

    private void UpdateSharpMinimum()
    {
        Size minimum = _screen.SharpMinimum;
        // Sharp must have room for 1x in both the fixed sizing area and the actual viewport.
        double chromeScale = Math.Max(1, _settings.Scale);
        MinWidth = minimum.Width == 0 ? 0 : Math.Ceiling(minimum.Width + ActivityWidth * chromeScale);
        MinHeight = minimum.Height == 0 ? 0 : Math.Ceiling(minimum.Height + StatusHeight * chromeScale);
        if (WindowState != WindowState.Normal) { return; }
        if (ClientSize.Width < MinWidth) { Width = MinWidth; }
        if (ClientSize.Height < MinHeight) { Height = MinHeight; }
    }

    private void ApplyZoom()
    {
        double scale = _settings.Scale;
        ScaleTransform transform = new(scale, scale);
        _paneZoom.LayoutTransform = transform;
        _activityZoom.LayoutTransform = transform;
        _statusZoom.LayoutTransform = transform;
        _overlayZoom.LayoutTransform = transform;
        _offZoom.LayoutTransform = transform;
        string percent = $"{scale * 100:0}%";
        _zoomSetting.Text = percent;
        _zoomStatusText.Text = "Zoom " + percent;
        _zoomStatus.IsVisible = _settings.Zoom != 0;
    }

    private void OnZoomKey(object? sender, KeyEventArgs e)
    {
        // Ctrl+Shift+E moves the keyboard from the screen to the pane and back, as it does between VS Code's editor
        // and its side bar, so the keyboard alone can reach the pane while the machine has it.
        if (e.Key == Key.E && e.KeyModifiers == (KeyModifiers.Control | KeyModifiers.Shift))
        {
            if (FocusManager?.GetFocusedElement() == _screen)
            {
                FocusPane();
            }
            else
            {
                _screen.Focus();
            }

            e.Handled = true;
            return;
        }

        if ((e.KeyModifiers & KeyModifiers.Control) == 0 || FocusManager?.GetFocusedElement() == _screen) { return; }
        switch (e.Key)
        {
            case Key.OemPlus or Key.Add:
                ZoomBy(1);
                break;
            case Key.OemMinus or Key.Subtract:
                ZoomBy(-1);
                break;
            case Key.D0 or Key.NumPad0:
                ZoomTo(0);
                break;
            default:
                return;
        }

        e.Handled = true;
    }

    // Opens the pane if it is closed and gives the keyboard to its first control, or to the view's icon when it has
    // none.
    private void FocusPane()
    {
        if (!_pane.IsVisible) { ShowView(_view); }
        InputElement? first = _paneZoom.GetVisualDescendants()
            .OfType<InputElement>()
            .FirstOrDefault(element => element.Focusable && element.IsEffectivelyVisible && element.IsEffectivelyEnabled);

        (first ?? ButtonOf(_view)).Focus(NavigationMethod.Tab);
    }

    private void OnZoomWheel(object? sender, PointerWheelEventArgs e)
    {
        if ((e.KeyModifiers & KeyModifiers.Control) == 0 || e.Delta.Y == 0) { return; }
        ZoomBy(Math.Sign(e.Delta.Y));
        e.Handled = true;
    }

    private Border ActivityBar()
    {
        DockPanel bar = new() { Width = 48 };
        DockPanel.SetDock(_libraryButton, Dock.Top);
        DockPanel.SetDock(_machineButton, Dock.Top);
        DockPanel.SetDock(_settingsButton, Dock.Bottom);
        bar.Children.AddRange([_libraryButton, _machineButton, _settingsButton, new Panel()]);
        _activityZoom.Child = bar;
        _activityZoom.VerticalAlignment = VerticalAlignment.Stretch;
        return new Border { Child = _activityZoom, BorderThickness = new Thickness(0, 0, 1, 0) }
            .Themed(Border.BackgroundProperty, Palette.ActivityBar)
            .Themed(Border.BorderBrushProperty, Palette.Border);
    }

    // A view of the side pane: its title in capitals, 35 pixels tall as VS Code's side bar title is, over its sections.
    private static DockPanel SideView(string title, Control content)
    {
        TextBlock caption = new TextBlock
        {
            Text = title.ToUpperInvariant(),
            FontSize = 11,
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(20, 0, 8, 0),
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        Border header = new() { Height = 35, Child = caption };
        DockPanel.SetDock(header, Dock.Top);
        return new DockPanel { Children = { header, content } };
    }

    private ScrollViewer SettingsView()
    {
        StackPanel appearance = new() { Margin = new Thickness(0, 2, 0, 8) };

        string[] themes = ["system", "light", "dark"];
        ComboBox theme = Options.Choice(["Follow System", "Light", "Dark"], Math.Max(0, Array.IndexOf(themes, _settings.ThemeName)));
        theme.SelectionChanged += (_, _) =>
        {
            _settings.ThemeName = themes[theme.SelectedIndex];
            if (Application.Current is { } application)
            {
                application.RequestedThemeVariant = Palette.Variant(_settings.ThemeName);
            }

            _settings.Save();
        };

        appearance.Children.Add(Options.Row("Theme", theme, "Light Modern, Dark Modern, or as the system is"));

        FlatButton zoomOut = FlatButton.Icon("zoom-out", "Zoom Out (Ctrl+-)");
        FlatButton zoomIn = FlatButton.Icon("zoom-in", "Zoom In (Ctrl+=)");
        FlatButton reset = FlatButton.Text("Reset", primary: false, "Reset Zoom (Ctrl+0)");
        zoomOut.Focusable = zoomIn.Focusable = true;
        zoomOut.Click += (_, _) => ZoomBy(-1);
        zoomIn.Click += (_, _) => ZoomBy(1);
        reset.Click += (_, _) => ZoomTo(0);
        reset.MinWidth = 0;
        reset.Margin = new Thickness(6, 0, 0, 0);
        StackPanel zoom = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 2,
            Children = { zoomOut, _zoomSetting, zoomIn, reset },
        };

        AutomationProperties.SetName(zoom, "Zoom");
        appearance.Children.Add(Options.Row("Zoom", zoom));

        TextBlock opacityText = new TextBlock
        {
            Text = $"{_settings.PaneOpacity}%",
            VerticalAlignment = VerticalAlignment.Center,
            FontSize = 13,
            MinWidth = 40,
            Margin = new Thickness(6, 0, 0, 0),
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        Slider opacity = new()
        {
            Minimum = DesktopSettings.MinimumPaneOpacity,
            Maximum = 100,
            Value = _settings.PaneOpacity,
            TickFrequency = 1,
            IsSnapToTickEnabled = true,
            Width = Options.Width,
            MinHeight = 0,
        };

        AutomationProperties.SetName(opacity, "Pane opacity");
        opacity.ValueChanged += (_, _) =>
        {
            int percent = (int)Math.Round(opacity.Value);
            if (percent == _settings.PaneOpacity) { return; }
            _settings.PaneOpacity = percent;
            _paneBackdrop.Opacity = percent / 100.0;
            opacityText.Text = $"{percent}%";
            _settings.Save();
        };

        appearance.Children.Add(Options.Row(
            "Pane opacity",
            new StackPanel { Orientation = Orientation.Horizontal, Children = { opacity, opacityText } },
            "How much of the machine shows through the pane"));

        appearance.Children.Add(new TextBlock
        {
            Text = "Ctrl with the mouse wheel zooms too, anywhere in the window.",
            TextWrapping = TextWrapping.Wrap,
            FontSize = 12,
            Opacity = 0.7,
            Margin = new Thickness(20, 4, 12, 4),
        }.Themed(TextBlock.ForegroundProperty, Palette.Text));

        return new ScrollViewer
        {
            Content = new StackPanel
            {
                Children =
                {
                    new ViewSection("Appearance", appearance, first: true),
                    new ViewSection("Media", MediaSettings()) { IsVisible = _session.KeepsMachines },
                }
            },
            HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
        };
    }

    // The media history's settings, which the hosts share in the roaming settings.json, as VS Code's are: whether disks
    // and tapes keep a history, and how large it may grow. A trial run's window does not show them.
    private StackPanel MediaSettings()
    {
        StackPanel media = new() { Margin = new Thickness(0, 2, 0, 8) };
        ComboBox history = Options.Choice(["On", "Off"], MediaHistory.Enabled ? 0 : 1);
        history.SelectionChanged += (_, _) => SetHistory("enabled", JsonValue.Create(history.SelectedIndex == 0));
        media.Children.Add(Options.Row("History", history, "Whether disks and tapes keep earlier versions to go back to"));

        int[] sizes = [.. new[] { 256, 512, 1024, 2048, 4096, 8192, MediaHistory.TargetMegabytes }.Distinct().Order()];
        ComboBox size = Options.Choice(
            [.. sizes.Select(megabytes => megabytes % 1024 == 0 ? $"{megabytes / 1024} GB" : $"{megabytes} MB")],
            Array.IndexOf(sizes, MediaHistory.TargetMegabytes));

        size.SelectionChanged += (_, _) => SetHistory("size", JsonValue.Create(sizes[size.SelectedIndex]));
        media.Children.Add(Options.Row("History size", size, "How large the history may grow before its oldest versions go"));
        return media;

        void SetHistory(string setting, JsonNode value)
        {
            JsonObject change = new() { [setting] = value };
            try
            {
                JsonObject shared = new() { ["history"] = change.DeepClone() };
                SharedSettings.Set(RetrocorePlaces.Current.Settings, new JsonObject { ["media"] = shared });
                MediaHistory.Configure(change);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException or ArgumentException)
            {
                Notify($"Retrocore: the media history's setting cannot be written: {exception.Message}");
            }
        }
    }

    // An off machine's screen: what it is, and how to start it or set up another, as the panel shows a session that
    // ended with Restart and Start Machine.
    private void BuildOff()
    {
        FlatButton start = FlatButton.Text("Start This Machine", primary: true, wrap: true);
        FlatButton other = FlatButton.Text("Switch Machine…", primary: false, wrap: true);
        start.Focusable = other.Focusable = true;
        start.Click += (_, _) =>
        {
            try
            {
                _session.Start();
                _screen.Focus();
            }
            catch (Exception exception) when (exception is ArgumentException or IOException or UnauthorizedAccessException)
            {
                Notify(exception.Message);
            }
        };

        other.Click += (_, _) =>
        {
            Reveal(PaneView.Machine);
            _machinePane.MachineTree.Click("switch");
        };

        _off.Children.Add(_offText);
        _off.Children.Add(new WrapPanel
        {
            HorizontalAlignment = HorizontalAlignment.Center,
            ItemsAlignment = WrapPanelItemsAlignment.Center,
            ItemSpacing = 8,
            LineSpacing = 8,
            Children = { start, other },
        });
    }

    private Border StatusBar()
    {
        StackPanel right = new() { Orientation = Orientation.Horizontal };
        right.Children.Add(_zoomStatus);
        right.Children.Add(_keys);
        right.Children.Add(_keyboardStatus);
        DockPanel.SetDock(right, Dock.Right);
        Border left = new() { Padding = new Thickness(10, 0, 5, 0), Child = _status };
        _statusZoom.Child = new DockPanel { Height = 22, Children = { right, left } };
        return new Border { Child = _statusZoom, BorderThickness = new Thickness(0, 1, 0, 0) }
            .Themed(Border.BackgroundProperty, Palette.StatusBar)
            .Themed(Border.BorderBrushProperty, Palette.Border);
    }

    // A status bar item: 22 pixels tall, its text 12 pixels, lit under the pointer, as VS Code's are.
    private FlatButton StatusItem(Control content, string tip, Action press)
    {
        if (content is TextBlock text)
        {
            text.FontSize = 12;
            text.VerticalAlignment = VerticalAlignment.Center;
            text.Themed(TextBlock.ForegroundProperty, Palette.StatusText);
        }

        FlatButton item = new(content, tip, rest: null, Palette.StatusHover)
        {
            Height = 22,
            Padding = new Thickness(5, 0),
        };

        item.Click += (_, _) =>
        {
            press();
            _screen.Focus();
        };

        return item;
    }

    private FlatButton KeyItem(string label, string tip, Action press) => StatusItem(new TextBlock
    {
        Text = label
    }, tip, press);

    // The 64's Joystick button's label: the port the numeric keypad drives, or off.
    private string JoystickLabel() => _screen.JoystickPort == 0 ? "Joystick: off" : $"Joystick: port {_screen.JoystickPort}";

    // The machine's own keys, as the display panel's key bar has them for each machine.
    private void BuildKeys(MachineHost host)
    {
        _keys.Children.Clear();
        _ctrlKey = null;
        Array.Clear(_appleKeys);
        string machine = host.KeyMapName;
        bool board = machine == "apple2" && host.Model is { } model && !model.Contains("IIe", StringComparison.Ordinal);
        void Code(string label, int code, string tip) => _keys.Children.Add(KeyItem(label, tip, () => host.Key(code)));
        void Reset(string label, string tip) => _keys.Children.Add(KeyItem(label, tip, host.Reset));
        void Clear() => _keys.Children.Add(KeyItem("Clear Screen", machine == "apple1"
            ? "CLEAR SCREEN: blanks the screen and puts the cursor at the top left"
            : "The terminal's CLEAR: blanks the screen and homes the cursor, as ^Z does", host.ClearScreen));

        switch (machine)
        {
            case "apple2" or "apple3":
                bool three = machine == "apple3";
                _ctrlKey = KeyItem("Ctrl", "Makes the next letter a control character, as holding CONTROL does (or hold Ctrl)",
                    () => _screen.StickyControl = !_screen.StickyControl);

                _keys.Children.Add(_ctrlKey);
                Code("Ctrl-C", 3, "CONTROL-C: stops a BASIC program (or Ctrl+C)");
                Reset("Ctrl-Reset", three
                    ? "CONTROL-RESET (or Ctrl+F12 or Ctrl+Break)"
                    : "CONTROL-RESET (or Ctrl+F12 or Ctrl+Break); with Open Apple down it restarts the machine");

                Code("Esc", 27, "ESC (or Esc)");
                string[] names = board ? ["Button 0", "Button 1"] : three ? ["Open Apple", "Solid Apple"] : ["Open Apple", "Closed Apple"];
                for (int button = 0; button < 2; button++)
                {
                    int which = button;
                    FlatButton key = KeyItem(names[button],
                        $"{names[button]}: stays down until clicked again (or hold the {(button == 0 ? "left" : "right")} Alt key)",
                        () => _screen.ToggleLatch(which));

                    _appleKeys[button] = key;
                    _keys.Children.Add(key);
                }

                break;
            case "trs80-model1":
                Code("Break", 1, "BREAK (or Esc)");
                Code("Clear", 31, "CLEAR (or Home)");
                Reset("Reset", "The reset button (or Ctrl+F12 or Ctrl+Break): boots a disk, or restarts BASIC with the program kept");
                break;
            case "trs80-model3":
                Code("Break", 1, "BREAK (or Esc)");
                Code("Clear", 31, "CLEAR (or Home)");
                Reset("Reset", "The reset button (or Ctrl+F12 or Ctrl+Break): the ROM starts again");
                break;
            case "trs80-model2":
                Code("Break", 3, "BREAK (or Esc)");
                Code("Hold", 0, "HOLD");
                Code("F1", 1, "F1");
                Code("F2", 2, "F2");
                Reset("Reset", "The reset switch (or Ctrl+F12 or Ctrl+Break): the boot ROM starts again");
                break;
            case "trs80-model100":
                Code("Label", 136, "LABEL: shows the function keys' labels");
                Code("Print", 137, "PRINT: prints the screen");
                Code("Paste", 138, "PASTE: types the paste buffer");
                Code("Pause", 139, "PAUSE (or Pause): the PAUSE/BREAK key, which pauses a listing or program");
                Code("Break", 140, "BREAK: PAUSE/BREAK with SHIFT, which stops a BASIC program");
                Code("Grph", 141, "GRPH: held with the next key typed, for its graphics character");
                Code("Code", 142, "CODE: held with the next key typed, for its accented or foreign character");
                Code("Num", 143, "NUM: held with the next key typed, so M, J, K, L, U, I and O type 0 to 6");
                Reset("Reset", "The RESET button (or Ctrl+F12 or Ctrl+Break): the 80C85 starts again, keeping RAM, and turns the machine on after POWER OFF");
                break;
            case "kaypro2":
                Code("Esc", 27, "ESC (or Esc)");
                Reset("Reset", "The reset button (or Ctrl+F12 or Ctrl+Break): the monitor ROM boots CP/M from drive A again");
                break;
            case "lisa":
                Reset("Reset", "The reset switch on the back (or Ctrl+F12 or Ctrl+Break): the boot ROM starts again, keeping memory");
                break;
            case "colecovision":
                Reset("Reset", "The reset switch (or Ctrl+F12 or Ctrl+Break): OS7 starts again, keeping RAM");
                break;
            case "adam":
                Code("Esc", 27, "ESCAPE/WP (or Esc)");
                Reset("Reset", "The computer reset switch (or Ctrl+F12 or Ctrl+Break): EOS boots a disk in a disk drive or a Data Pack in drive 1, or else SmartWriter starts again");
                break;
            case "apple1":
                Code("Esc", 27, "ESC (or Esc): drops the line being typed");
                Reset("Reset", "RESET (or Ctrl+F12 or Ctrl+Break): restarts the Monitor, keeping memory and the screen");
                Clear();
                break;
            case "altair":
                Code("Esc", 27, "ESC (or Esc)");
                Reset("Reset", "The front panel's RESET (or Ctrl+F12 or Ctrl+Break): the 8080 starts again at $0000, keeping memory");
                Clear();
                break;
            case "osi400":
                Code("Esc", 27, "ESC (or Esc)");
                Reset("Reset", "The board's RESET (or Ctrl+F12 or Ctrl+Break): the monitor starts again, keeping memory");
                Clear();
                break;
            case "pet":
                Code("Stop", 3, "STOP (or Esc)");
                Code("Clr", 147, "CLR, the shifted HOME: clears the screen");
                Reset("Reset", "A reset switch (or Ctrl+F12 or Ctrl+Break): the kernal starts again, keeping memory");
                break;
            case "vic20":
                Code("Run/Stop", 3, "RUN/STOP (or Esc)");
                Code("Restore", 256, "RESTORE: the NMI, which does nothing unless a program asks it to, or RUN/STOP is down");
                Code("Stop+Restore", 257, "RUN/STOP and RESTORE together: the kernal's warm start, back to READY. with the program kept");
                Code("Clr", 147, "CLR, the shifted CLR/HOME: clears the screen and homes the cursor");
                Code("C= Shift", 258, "SHIFT and the Commodore key: switches between the upper-case and graphics characters and the lower-case ones");
                Reset("Reset", "A reset switch on the expansion port (or Ctrl+F12 or Ctrl+Break): the 6502, the VIAs and the drives reset, keeping memory");
                break;
            case "c64":
                Code("Run/Stop", 3, "RUN/STOP (or Esc)");
                Code("Restore", 256, "RESTORE: the NMI, which does nothing unless a program asks it to, or RUN/STOP is down");
                Code("Stop+Restore", 257, "RUN/STOP and RESTORE together: the kernal's warm start, back to READY. with the program kept");
                Code("Clr", 147, "CLR, the shifted CLR/HOME: clears the screen and homes the cursor");
                Code("C= Shift", 258, "SHIFT and the Commodore key: switches between the upper-case and graphics characters and the lower-case ones");
                TextBlock joystick = new() { Text = JoystickLabel() };
                string tip = "The numeric keypad as a joystick: 8, 2, 4 and 6 (7, 9, 1 and 3 diagonally) push it, and "
                    + "0, 5 or the keypad's Enter fire. Off, then control port 2, which most games read, then port 1.";

                _keys.Children.Add(StatusItem(joystick, tip, () =>
                {
                    _screen.JoystickPort = _screen.JoystickPort switch { 0 => 2, 2 => 1, _ => 0 };
                    joystick.Text = JoystickLabel();
                }));

                Reset("Reset", "A reset switch on the expansion port (or Ctrl+F12 or Ctrl+Break): the 6510, the CIAs and the SID reset, keeping memory");
                break;
            case "atari800":
                Code("Start", 0xF0, "START (or F2)");
                Code("Select", 0xF1, "SELECT (or F3)");
                Code("Option", 0xF2, "OPTION (or F4)");
                Code("Break", 0xF3, "BREAK (or Pause)");
                Code("System Reset", 0xF4, "SYSTEM RESET: the OS starts warm, and BASIC keeps its program");
                Reset("Power", "Power off and on (or Ctrl+F12 or Ctrl+Break): the OS starts cold");
                break;
            case "coco":
                Code("Break", 1, "BREAK (or Esc)");
                Code("Clear", 31, "CLEAR (or Home)");
                Reset("Reset", "The RESET button (or Ctrl+F12 or Ctrl+Break): BASIC starts again with the program kept");
                break;
            case "bbc":
                Code("Escape", 27, "ESCAPE (or Esc)");
                Code("Copy", 0x87, "COPY (or End): copies the character under the copy cursor");
                Reset("Break", "BREAK (or Ctrl+F12 or Ctrl+Break): the MOS starts again, keeping the program; OLD brings it back");
                break;
        }

        // The keyboard's hint, as the panel writes it under the screen.
        string hint = board
            ? "Ctrl+letter: control character · Ctrl+F12: RESET · left/right Alt: game-port buttons 0 and 1 · letters arrive as capitals"
            : machine switch
            {
                "apple2" => "Ctrl+letter: control character · Ctrl+F12: CONTROL-RESET · left/right Alt: Open/Closed Apple",
                "trs80-model1" or "trs80-model3" or "coco" => "Esc: BREAK · Home: CLEAR · arrows: the arrow keys · Ctrl+F12: reset",
                "trs80-model2" => "Esc: BREAK · Ctrl+letter: control character · arrows: the arrow keys · Ctrl+F12: reset",
                "pet" => "Esc: STOP · Home: HOME · arrows: the cursor keys · Backspace: DEL · Insert: INST · Tab: TAB (business keyboard) · Ctrl+F12: reset",
                "kaypro2" => "Ctrl+letter: control character · Esc: ESC · arrows: the arrow keys · Ctrl+F12: reset",
                "lisa" => "Letters, digits, symbols, Return, Backspace and Tab type on its keyboard · Ctrl+F12: reset",
                "adam" => "F1-F6: smart keys I-VI · F7: WILD CARD · F8: UNDO · F9: HOME · Insert: MOVE/COPY · Home: STORE/GET · Page Up: CLEAR · Delete: INSERT · End: PRINT · Page Down: DELETE · Caps Lock: LOCK · arrows: the arrow keys · game controllers: the two controllers · Ctrl+F12: reset",
                "colecovision" => "Arrows: the joystick · Space or Z: left fire · X: right fire · 0-9, * and #: the keypad · game controllers: the two controllers · Ctrl+F12: reset",
                "trs80-model100" => "Ctrl+letter: CTRL (but Ctrl+H, I and M: DEL, TAB, ENTER) · Esc: ESC · arrows: the arrow keys · F1-F8: the function keys · Pause: PAUSE · the Grph, Code and Num buttons: held with the next key · Ctrl+F12: RESET",
                "apple3" => "Ctrl+letter: control character · arrows and Esc: the arrow and ESCAPE keys · Ctrl+F12: CONTROL-RESET · left/right Alt: Open/Solid Apple",
                "apple1" => "Backspace: the back arrow (_) · Esc: ESC · Ctrl+F12: RESET · letters arrive as capitals",
                "altair" or "osi400" => "Ctrl+letter: control character · arrows: ^H ^J ^K ^L, as the ADM-3A sends them · Ctrl+F12: RESET",
                "vic20" => "Esc: RUN/STOP · Home: HOME · arrows: the cursor keys · Backspace: DEL · Insert: INST · F1-F8: f1-f8 · Ctrl+F12: reset",
                "c64" => "Esc: RUN/STOP · Home: HOME · arrows: the cursor keys · Backspace: DEL · Insert: INST · F1-F8: f1-f8 · Joystick: the numeric keypad · Ctrl+F12: reset",
                "bbc" => "Esc: ESCAPE · End: COPY · arrows: the cursor keys · F1-F9 and F10: f1-f9 and f0 · Ctrl+F12: BREAK",
                "atari800" => "Backspace: BACK S · Home: CLEAR · arrows: the cursor keys · F2-F4: START, SELECT, OPTION · Pause: BREAK · Ctrl+F12: power",
                _ => "",
            };

        ToolTip.SetTip(_keyboardStatus, hint + " · right-click or Shift+Insert: paste · Ctrl+Shift+E: the pane");
        PaintKeys();
    }

    // The latched keys show as down, in the accent colour, as the panel's pressed buttons do.
    private void PaintKeys()
    {
        void Paint(FlatButton? key, bool down)
        {
            if (key is null) { return; }
            key.DownColour = Palette.Button;
            key.Down = down;
            if (key.Child is TextBlock text)
            {
                text.Themed(TextBlock.ForegroundProperty, down ? Palette.ButtonText : Palette.StatusText);
            }
        }

        Paint(_ctrlKey, _screen.StickyControl);
        Paint(_appleKeys[0], _screen.IsDown(0));
        Paint(_appleKeys[1], _screen.IsDown(1));
    }

    private void Refresh()
    {
        UpdateSharpMinimum();
        MachineHost host = _session.Host;
        string keysFor = $"{host.KeyMapName}|{host.Model}|{host.GetHashCode()}";
        if (keysFor != _keysFor)
        {
            _keysFor = keysFor;
            BuildKeys(host);
        }

        _machinePane.Refresh();
        bool running = host.Running;
        _offZoom.IsVisible = !running;
        _keys.IsVisible = running;
        _offText.Text = $"{host.Name} is off.\nCards and media changed now are there when it starts.";

        string state = !running ? "off" : host.Stopped is null ? "running" : "stopped: press Reset";
        List<string> parts = [host.Name, state];
        if (running)
        {
            parts.Add($"{host.MeasuredHertz / 1_000_000:0.00} MHz");
            if (host.MediaSpeedFellBack(tape: true)) { parts.Add("tape: Fast (Skip not supported)"); }
            else if (host.TapeRecentlySkipped) { parts.Add("last tape: Skip"); }
            if (host.MediaSpeedFellBack(tape: false)) { parts.Add("disk: Fast (Skip not supported)"); }
            if (host.Accelerated) { parts.Add("fast media"); }
            parts.Add($"{_screen.Stats.FramesPerSecond} fps");
            if (host.DeviceStates().FirstOrDefault(drive => drive.Activity != DeviceActivity.Idle) is { } busy)
            {
                parts.Add($"{busy.Info.Name}: {busy.Activity.ToString().ToLowerInvariant()}");
            }

            if (host.MouseSlot is > 0 and var slot)
            {
                parts.Add($"mouse card in slot {slot} · the pointer over the screen is its mouse");
            }
            else if (host.HasSteppingMouse)
            {
                parts.Add("the pointer over the screen moves the Lisa's mouse");
            }
        }

        _status.Text = string.Join(" · ", parts);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine holds still first, so it cannot change a disk as the window closes. Its recovery journal keeps
    ///   its changed disks and tapes for the next time it starts; one the journal cannot keep, or every one when the
    ///   machine keeps no journal, then asks, as closing would lose it; the window closes once each is saved or let go.
    ///   One close asks at a time, and not while Stop, Restart or another change asks: a close request then waits on
    ///   its answer.
    ///  </para>
    /// </remarks>
    protected override void OnClosing(WindowClosingEventArgs e)
    {
        base.OnClosing(e);
        if (_mayClose) { return; }
        if (_closing || _machinePane.Busy)
        {
            e.Cancel = true;
            return;
        }

        _machinePane.Hold();
        if (!_machinePane.HasUnsavedToLose) { return; }
        e.Cancel = true;
        _ = CloseAfterAsking();
    }

    private async Task CloseAfterAsking()
    {
        _closing = true;
        try
        {
            if (!await _machinePane.ReleaseMedia("closing", keeping: true)) { return; }
            _mayClose = true;
        }
        finally
        {
            _closing = false;
        }

        Close();
    }

    /// <inheritdoc/>
    protected override void OnClosed(EventArgs e)
    {
        _refresh.Stop();
        base.OnClosed(e);
    }
}