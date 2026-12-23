// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Platform;
using Avalonia.Platform.Storage;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Avalonia.VisualTree;
using Retrocore.Hosting;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips;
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
    private readonly DockPanel _root = new();
    private MediaWindow? _media;
    private FrontPanelWindow? _frontPanel;

    // The machine file the joystick on the keys was turned on for.
    private string? _joystickFor;

    // Whether the window may close: set once its changed disks are saved or let go.
    private bool _mayClose;

    // Whether a close is asking about changed disks, so another close request waits on it rather than asking again.
    private bool _closing;
    private readonly FinalHistoryCloseState _historyClose = new();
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

    // What a machine whose processor stopped shows over its picture: what happened, and what may help.
    private readonly LayoutTransformControl _crashZoom = new()
    {
        HorizontalAlignment = HorizontalAlignment.Center,
        VerticalAlignment = VerticalAlignment.Center,
        IsVisible = false,
    };

    private readonly TextBlock _crashTitle = new TextBlock
    {
        FontSize = 16,
        FontWeight = FontWeight.SemiBold,
        TextWrapping = TextWrapping.Wrap,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly TextBlock _crashText = new TextBlock
    {
        FontSize = 13,
        TextWrapping = TextWrapping.Wrap,
    }.Themed(TextBlock.ForegroundProperty, Palette.Text);

    private readonly TextBlock _crashVideo = new() { TextWrapping = TextWrapping.Wrap };
    private FlatButton? _crashOther;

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
    private readonly ActivityButton _mediaButton;
    private readonly ActivityButton _settingsButton;
    private readonly DriveBar _driveBar;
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
    private readonly Dictionary<byte, FlatButton> _heldKeys = [];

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
        Grid.SetColumnSpan(_crashZoom, 3);
        Grid.SetColumn(_pane, 0);
        Grid.SetColumn(_splitter, 1);
        _offZoom.Child = _off;
        _body.Children.AddRange([_screen, _offZoom, _crashZoom, _pane, _splitter]);
        BuildOff();
        BuildCrash();

        _libraryButton = new ActivityButton(Codicon.Create("library", Palette.ActivityInactive, 24), "Machine Library")
        {
            IsVisible = session.KeepsMachines
        };

        _machineButton = new ActivityButton(MachineIcon.Activity(Palette.ActivityInactive), "Machine");
        _mediaButton = new ActivityButton(Codicon.Create("files", Palette.ActivityInactive, 24), "Media Window");
        _driveBar = new DriveBar(_machinePane);
        _settingsButton = new ActivityButton(Codicon.Create("settings-gear", Palette.ActivityInactive, 24), "Settings");
        _libraryButton.Click += (_, _) => ShowView(PaneView.Library);
        _machineButton.Click += (_, _) => ShowView(PaneView.Machine);
        _mediaButton.Click += (_, _) => ShowMedia();
        Closed += (_, _) =>
        {
            _media?.Close();
            _frontPanel?.Close();
        };

        _settingsButton.Click += (_, _) => ShowView(PaneView.Settings);
        _zoomStatus = StatusItem(_zoomStatusText, "Reset Zoom (Ctrl+0)", () => ZoomTo(0));
        _keyboardStatus = StatusItem(Codicon.Create("keyboard", Palette.StatusText, 14), "Keyboard", () => _screen.Focus());

        Border status = StatusBar();
        Border activity = ActivityBar();
        DockPanel.SetDock(status, Dock.Bottom);
        DockPanel.SetDock(activity, Dock.Left);
        _root.Children.AddRange([status, activity, _body]);
        _overlayZoom.Child = new Panel { Children = { _overlay, _notifications } };
        Content = new Panel { Children = { _root, _overlayZoom } };

        // Zoom keys go first to the window, so no control takes them, unless the screen has the keyboard and they
        // are the machine's. Ctrl with the wheel always zooms: no machine takes the wheel.
        AddHandler(KeyDownEvent, OnZoomKey, RoutingStrategies.Tunnel);
        AddHandler(PointerWheelChangedEvent, OnZoomWheel, RoutingStrategies.Tunnel);

        // A disk, tape, cartridge, program or machine file dropped anywhere on the window opens. A machine running, or
        // off with the library not showing over it, may be meant to take it in a drive, so that is asked.
        DragDrop.SetAllowDrop(this, value: true);
        AddHandler(DragDrop.DragOverEvent, (_, e) => e.DragEffects = DroppedFile(e.DataTransfer) is null ? DragDropEffects.None : DragDropEffects.Copy);
        AddHandler(DragDrop.DropEvent, (_, e) =>
        {
            if (DroppedFile(e.DataTransfer) is not { } dropped) { return; }
            Activate();
            _ = _machinePane.OpenFile(dropped, ask: _session.Running || !(_pane.IsVisible && _view == PaneView.Library));
        });

        // Typing to the machine takes over from a load command being typed; its joystick's keys do not.
        _screen.AddHandler(
            KeyDownEvent,
            (_, e) =>
            {
                if (!_screen.IsStickKey(e.PhysicalKey)) { _machinePane.StopTyping(); }
            },
            RoutingStrategies.Tunnel);

        // The screen's context menu pastes, as the panel's does. A menu is zoomed as what it is placed by is, and the
        // screen isn't, so it is placed by the overlay; it opens at the pointer all the same.
        _screen.ContextMenu = ViewTree.Menu([[new TreeAction(Icon: null, "Paste", Paste)]]);
        _screen.ContextMenu.PlacementTarget = _overlay;
        _screen.PasteRequested += (_, _) => Paste();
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
            FollowFrontPanel();
        };

        ApplyZoom();
        UpdateActivity();
        UpdateTitle();
        using Stream icon = AssetLoader.Open(new Uri("avares://retrocore-desktop/Assets/app.ico"));
        Icon = new WindowIcon(icon);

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
    ///  Gets how much the window's chrome is zoomed: 1 at 100%.
    /// </summary>
    internal double ChromeScale => _settings.Scale;

    /// <summary>
    ///  Gets the machine's off-screen controls, for the tour's layout checks.
    /// </summary>
    internal Panel OffControls => _off;

    /// <summary>
    ///  Gets the explanation shown over a machine whose processor stopped, for the tour, or null while there is none.
    /// </summary>
    internal string? CrashText => _crashZoom.IsVisible ? $"{_crashTitle.Text} {_crashText.Text} {(_crashVideo.IsVisible ? _crashVideo.Text : "")}" : null;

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
    ///  Closes the side pane, so the whole picture is the machine's, and gives the machine the keyboard.
    /// </summary>
    internal void ShowScreen()
    {
        SetPaneOpen(open: false);
        UpdateActivity();
        _screen.Focus();
    }

    /// <summary>
    ///  Makes the arrow keys and the numeric keypad the joystick most of the machine's games read.
    /// </summary>
    /// <returns>The port, or 0 on a machine whose joystick is not one of these.</returns>
    internal int UseJoystick()
    {
        MachineHost host = _session.Host;
        if (!host.HasKeyJoystick) { return 0; }
        _screen.JoystickPort = FirstPort(host);
        _joystickFor = _session.Id;
        _keysFor = null;
        Refresh();
        return _screen.JoystickPort;
    }

    // The port most games read: the 64's second, which the keyboard does not share lines with, and the others' first.
    private static int FirstPort(MachineHost host) => host.KeyMapName == "c64" ? 2 : 1;

    /// <summary>
    ///  Gets the drives in the activity bar, for the tour.
    /// </summary>
    internal DriveBar Drives => _driveBar;

    /// <summary>
    ///  Gets the one local file or folder dragged.
    /// </summary>
    /// <param name="data">What is dragged.</param>
    /// <returns>Its path, or null for anything else.</returns>
    internal static string? DroppedFile(IDataTransfer data) => data.Contains(DataFormat.File)
        && data.TryGetFiles() is [{ } only]
            ? only.TryGetLocalPath()
            : null;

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
    ///  Shows the machine picker and waits for a choice.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <param name="current">The machine shown, which has a check, or null.</param>
    /// <param name="recent">The machines used lately, the latest first.</param>
    /// <returns>The machine picked, or null when dismissed.</returns>
    internal Task<CatalogMachine?> PickMachine(string title, CatalogMachine? current, IReadOnlyList<CatalogMachine> recent) =>
        MachinePicker.Show(_overlay, title, current, recent);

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
    /// <param name="dismissed">What to do when the user dismisses the notification, or it is evicted.</param>
    /// <param name="dismissLabel">The close button's accessible name, or the default notification label.</param>
    /// <param name="brief">
    ///  Whether it closes by itself after a while though it has buttons, as a note about what was just done.
    /// </param>
    internal void Notify(
        string message,
        string icon = "error",
        IReadOnlyList<(string Label, Action Act)>? actions = null,
        Action? dismissed = null,
        string? dismissLabel = null,
        bool brief = false)
    {
        Notification.Show(_notifications, message, icon, actions, dismissed, dismissLabel, brief);
    }

    /// <summary>
    ///  Shows the media window, making it the first time and after it is closed.
    /// </summary>
    /// <returns>The window.</returns>
    internal MediaWindow ShowMedia()
    {
        if (_media is { } open)
        {
            if (open.WindowState == WindowState.Minimized) { open.WindowState = WindowState.Normal; }
            open.Activate();
            return open;
        }

        MediaWindow media = _media = new MediaWindow(_session, _settings);
        media.Closed += (_, _) => _media = null;
        media.ImageWritten += (_, path) => _machinePane.ImageWritten(path, media);
        media.ZoomAsked += (_, level) => ZoomTo(level);
        media.Show();
        return media;
    }

    /// <summary>
    ///  Opens the window of the machine's front panel, or brings it to the front.
    /// </summary>
    /// <returns>The window, or null for a machine without a front panel.</returns>
    internal FrontPanelWindow? ShowFrontPanel()
    {
        if (_frontPanel is { } open)
        {
            if (open.WindowState == WindowState.Minimized) { open.WindowState = WindowState.Normal; }
            open.Activate();
            return open;
        }

        if (_session.Host.FrontPanel is not { } layout) { return null; }
        FrontPanelWindow window = _frontPanel = new(_session.Host, layout);
        window.Closed += (_, _) => _frontPanel = null;
        window.Show();
        return window;
    }

    // The front panel's window shows the session's machine, or closes when that has no front panel.
    private void FollowFrontPanel()
    {
        if (_frontPanel is not { } window || window.Host == _session.Host) { return; }
        if (_session.Host.FrontPanel is { } layout) { window.Show(_session.Host, layout); }
        else { window.Close(); }
    }

    /// <summary>
    ///  Saves an image changed in the media window.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <returns>Whether it was written.</returns>
    internal async Task<bool> SaveMedia(ImageEdit edit) => _media is { } media && await media.Save(edit);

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
    ///  Gets whether a quick pick or dialog is open, for the tour.
    /// </summary>
    internal bool Asking => _overlay.Children.Count != 0;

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
        _media?.ApplyZoom();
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
        _crashZoom.LayoutTransform = transform;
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

        if (FocusManager?.GetFocusedElement() == _screen) { return; }
        if (_settings.ZoomFor(e.Key, e.KeyModifiers) is not { } level) { return; }
        ZoomTo(level);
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
        DockPanel.SetDock(_mediaButton, Dock.Top);
        DockPanel.SetDock(_settingsButton, Dock.Bottom);
        DockPanel.SetDock(_driveBar, Dock.Top);
        // Settings is placed before the drives, so a short window cuts off the drives, not it.
        bar.Children.AddRange([_libraryButton, _machineButton, _mediaButton, _settingsButton, _driveBar, new Panel()]);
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

        appearance.Children.Add(Options.Row("Theme", theme, "Match the system theme, or use Light or Dark"));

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
            "Side pane background opacity"));

        appearance.Children.Add(new TextBlock
        {
            Text = "Ctrl+Mouse Wheel also zooms.",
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

    // The media history's settings, which the hosts share in the roaming settings.json, which owns them: whether disks
    // and tapes keep a history, and how large it may grow. A trial run's window does not show them.
    private StackPanel MediaSettings()
    {
        StackPanel media = new() { Margin = new Thickness(0, 2, 0, 8) };
        ComboBox history = Options.Choice(["On", "Off"], MediaHistory.Enabled ? 0 : 1);
        history.SelectionChanged += (_, _) => SetHistory("enabled", JsonValue.Create(history.SelectedIndex == 0));
        media.Children.Add(Options.Row("History", history, "Save previous versions of modified disks and tapes"));

        int[] sizes = [.. new[] { 256, 512, 1024, 2048, 4096, 8192, MediaHistory.TargetMegabytes }.Distinct().Order()];
        ComboBox size = Options.Choice(
            [.. sizes.Select(megabytes => megabytes % 1024 == 0 ? $"{megabytes / 1024} GB" : $"{megabytes} MB")],
            Array.IndexOf(sizes, MediaHistory.TargetMegabytes));

        size.SelectionChanged += (_, _) => SetHistory("size", JsonValue.Create(sizes[size.SelectedIndex]));
        media.Children.Add(Options.Row("History size", size, "Target disk usage. Protected versions can exceed it."));
        return media;

        void SetHistory(string setting, JsonNode value)
        {
            JsonObject change = new() { [setting] = value };
            try
            {
                JsonObject shared = new() { ["history"] = change.DeepClone() };
                SharedSettings.Set(RetrocorePlaces.Current.Settings, new JsonObject { ["media"] = shared });
                MediaHistory.Configure();
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException or ArgumentException)
            {
                Notify($"Could not save media history setting: {exception.Message}");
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

    // A stopped machine's explanation, over its last picture: a program that crashes looks frozen otherwise.
    private void BuildCrash()
    {
        FlatButton other = _crashOther = FlatButton.Text("Restart", primary: true, wrap: true);
        FlatButton reset = FlatButton.Text("Reset", primary: false, wrap: true);
        other.Focusable = reset.Focusable = true;
        other.Click += (_, _) => _ = _machinePane.RestartWithOtherVideo();
        reset.Click += (_, _) =>
        {
            _session.Host.Reset();
            _screen.Focus();
        };

        _crashVideo.FontSize = 13;
        _crashVideo.Themed(TextBlock.ForegroundProperty, Palette.Text);
        _crashZoom.Child = new Border
        {
            MaxWidth = 420,
            Margin = new Thickness(16),
            Padding = new Thickness(20, 16),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            Child = new StackPanel
            {
                Spacing = 12,
                Children =
                {
                    _crashTitle,
                    _crashText,
                    _crashVideo,
                    new WrapPanel
                    {
                        ItemSpacing = 8,
                        LineSpacing = 8,
                        Children = { other, reset },
                    },
                },
            },
        }.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);
    }

    // Shows or hides the explanation, with the video standard a game may have been made for.
    private void ShowCrash(MachineHost host)
    {
        bool crashed = host.Running && host.Stopped is not null;
        if (crashed && !_crashZoom.IsVisible)
        {
            _crashTitle.Text = $"{host.Name} has crashed";
            _crashText.Text = "The program ran an instruction that locks up the processor, so the picture is frozen. The real machine would stop here too. Reset starts it again.";
            (MachineChoice Choice, ChoiceValue Now, ChoiceValue Other)? video = _machinePane.OtherVideo();
            _crashVideo.IsVisible = video is not null;
            if (_crashOther is { } other) { other.IsVisible = video is not null; }
            if (video is { } standards)
            {
                _crashVideo.Text = $"This machine is {standards.Now.Label}. Games made for {standards.Other.Label} machines often crash on it, so if this is one, try it as {standards.Other.Label}.";
                if (_crashOther?.Child is TextBlock label) { label.Text = $"Restart as {standards.Other.Label}"; }
            }
        }

        _crashZoom.IsVisible = crashed;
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
    }, tip, () =>
    {
        _machinePane.StopTyping();
        press();
    });

    // Pasting takes over from a load command being typed, as typing does.
    private void Paste()
    {
        _machinePane.StopTyping();
        _ = _screen.PasteAsync();
    }

    // The display a machine with more than one shows, as the 128's monitor switch picks it.
    private static string ShownLabel(MachineHost host) => $"Display: {host.Displays[host.ShownDisplay]}";

    // The Joystick button's label: the port the arrow keys and numeric keypad drive, or off.
    private string JoystickLabel() => _screen.JoystickPort == 0
        ? "Joystick: off"
        : $"Joystick: port {PortName(_screen.JoystickPort)}";

    // The number a machine gives a joystick port: the Atari ST's second is its port 0, which the mouse is in.
    private int PortName(int port) => port == 2 && _session.Host.KeyMapName == "atarist" ? 0 : port;

    // The machine's own keys, as the display panel's key bar has them for each machine.
    private void BuildKeys(MachineHost host)
    {
        _keys.Children.Clear();
        _ctrlKey = null;
        Array.Clear(_appleKeys);
        _heldKeys.Clear();
        string machine = host.KeyMapName;
        bool board = machine == "apple2" && host.Model is { } model && !model.Contains("IIe", StringComparison.Ordinal);
        void Code(string label, int code, string tip) => _keys.Children.Add(KeyItem(label, tip, () => host.Key(code)));
        void Reset(string label, string tip) => _keys.Children.Add(KeyItem(label, tip, host.Reset));
        void Clear() => _keys.Children.Add(KeyItem("Clear Screen", machine == "apple1"
            ? "Clear screen"
            : "Clear screen (^Z)", host.ClearScreen));

        // The 64's, the Atari's and the TI's joystick on the keys: off, the port most games read, then the other.
        void Joystick(int first)
        {
            TextBlock joystick = new() { Text = JoystickLabel() };
            string tip = $"Cycle keyboard joystick: Off, Port {PortName(first)}, Port {PortName(3 - first)}. "
                + "The arrow keys or numpad move; Ctrl or numpad 0, 5, or Enter fires."
                + (machine == "atarist" ? "" : " Game controllers work without this.");

            _keys.Children.Add(StatusItem(joystick, tip, () =>
            {
                int port = _screen.JoystickPort;
                _screen.JoystickPort = port == 0 ? first : port == first ? 3 - first : 0;
                joystick.Text = JoystickLabel();
            }));
        }

        switch (machine)
        {
            case "apple2" or "apple3":
                bool three = machine == "apple3";
                _ctrlKey = KeyItem("Ctrl", "Latch Control for the next key (or hold Ctrl)",
                    () => _screen.StickyControl = !_screen.StickyControl);

                _keys.Children.Add(_ctrlKey);
                Code("Ctrl-C", 3, "Send Ctrl+C");
                Reset("Ctrl-Reset", three
                    ? "Control-Reset (Ctrl+F12 or Ctrl+Break)"
                    : "Control-Reset (Ctrl+F12 or Ctrl+Break; hold Open Apple to reboot)");

                Code("Esc", 27, "Escape (Esc)");
                string[] names = board ? ["Button 0", "Button 1"] : three ? ["Open Apple", "Solid Apple"] : ["Open Apple", "Closed Apple"];
                for (int button = 0; button < 2; button++)
                {
                    int which = button;
                    FlatButton key = KeyItem(names[button],
                        $"Latch {names[button]} (or hold {(button == 0 ? "Left" : "Right")} Alt)",
                        () => _screen.ToggleLatch(which));

                    _appleKeys[button] = key;
                    _keys.Children.Add(key);
                }

                break;
            case "trs80-model1":
                Code("Break", 1, "Break (Esc)");
                Code("Clear", 31, "Clear (Home)");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "trs80-model3":
                Code("Break", 1, "Break (Esc)");
                Code("Clear", 31, "Clear (Home)");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "trs80-model2":
                Code("Break", 3, "Break (Esc)");
                Code("Hold", 0, "Hold");
                Code("F1", 1, "F1");
                Code("F2", 2, "F2");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "trs80-model100":
                Code("Label", 136, "Toggle function key labels");
                Code("Print", 137, "Print screen");
                Code("Paste", 138, "Paste from Model 100 buffer");
                Code("Pause", 139, "Pause (Pause)");
                Code("Break", 140, "Send BREAK");
                Code("Grph", 141, "Latch GRPH for the next key");
                Code("Code", 142, "Latch CODE for the next key");
                Code("Num", 143, "Latch NUM keypad for the next key");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "kaypro2":
                Code("Esc", 27, "Escape (Esc)");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "apple2gs":
                Code("Esc", 27, "Escape (Esc)");
                (string Name, byte Key, string Held)[] iigsKeys =
                    [("Open Apple", AdbKeyboard.Command, "Left"), ("Option", AdbKeyboard.Option, "Right")];

                for (int i = 0; i < iigsKeys.Length; i++)
                {
                    (string name, byte adb, string side) = iigsKeys[i];
                    FlatButton key = KeyItem(name, $"Latch {name} (or hold {side} Alt)", () => _screen.ToggleHeldKey(adb));
                    _heldKeys[adb] = key;
                    _keys.Children.Add(key);
                }

                _keys.Children.Add(KeyItem(
                    "Control Panel",
                    "Open the Control Panel (Open Apple-Control-Esc)",
                    () => _screen.TapHeldKeys(AdbKeyboard.Command, AdbKeyboard.Control, AdbKeyboard.Escape)));

                Reset("Ctrl-Reset", "Control-Reset (Ctrl+F12 or Ctrl+Break; hold Open Apple to reboot)");
                break;
            case "lisa":
            case "mac128k" or "mac512k" or "macplus" or "macse":
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "colecovision":
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "adam":
                Code("Esc", 27, "Escape/WP (Esc)");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "atarist":
                _keys.Children.Add(KeyItem("Help", "Help (Page Up)", () => _screen.TapHeldKeys((byte)StKey.Help)));
                _keys.Children.Add(KeyItem("Undo", "Undo (Page Down)", () => _screen.TapHeldKeys((byte)StKey.Undo)));
                Joystick(FirstPort(host));
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "ti99-4a":
                Joystick(FirstPort(host));
                Reset("Power Cycle", "Power cycle (Ctrl+F12 or Ctrl+Break)");
                break;
            case "alto":
                Code("Esc", 27, "ESC (Esc)");
                Reset("Boot", "The boot button (Ctrl+F12 or Ctrl+Break): boots the pack in drive 0 again");
                break;
            case "apple1":
                Code("Esc", 27, "Escape (Esc)");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                Clear();
                break;
            case "altair":
            case "imsai":
                Code("Esc", 27, "Escape (Esc)");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                Clear();
                _keys.Children.Add(KeyItem("Front Panel", "Open the front panel's window", () => ShowFrontPanel()));
                break;
            case "osi400":
                Code("Esc", 27, "Escape (Esc)");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                Clear();
                break;
            case "pet":
                Code("Stop", 3, "Stop (Esc)");
                Code("Clr", 147, "Clear screen");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "vic20":
                Code("Run/Stop", 3, "Run/Stop (Esc)");
                Code("Restore", 256, "Restore (NMI)");
                Code("Stop+Restore", 257, "Run/Stop + Restore (warm reset)");
                Code("Clr", 147, "Clear screen");
                Code("C= Shift", 258, "Switch character set (Shift+Commodore)");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "c64":
                Code("Run/Stop", 3, "Run/Stop (Esc)");
                Code("Restore", 256, "Restore (NMI)");
                Code("Stop+Restore", 257, "Run/Stop + Restore (warm reset)");
                Code("Clr", 147, "Clear screen");
                Code("C= Shift", 258, "Switch character set (Shift+Commodore)");
                Joystick(FirstPort(host));
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "c128":
                Code("Run/Stop", 3, "Run/Stop (Esc)");
                Code("Restore", 256, "Restore (NMI)");
                Code("Stop+Restore", 257, "Run/Stop + Restore (warm reset)");
                Code("ESC", 268, "The 128's ESC key");
                Code("Help", 260, "Help");
                Code("Alt", 276, "The 128's ALT key");
                Code("Line Feed", 271, "Line Feed");
                Code("No Scroll", 283, "No Scroll, which pauses the screen");
                Code("Caps Lock", 284, "CAPS LOCK, a locking key");
                Code("Clr", 147, "Clear screen");
                Code("C= Shift", 258, "Switch character set (Shift+Commodore)");
                Code("40/80", 285, "40/80 DISPLAY, a locking key read at reset");
                TextBlock shown = new() { Text = ShownLabel(host) };
                _keys.Children.Add(StatusItem(shown, "Switch the monitor between the 40-column and 80-column screens", () =>
                {
                    host.ShownDisplay = (host.ShownDisplay + 1) % host.Displays.Count;
                    shown.Text = ShownLabel(host);
                }));

                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "atari800":
                Code("Start", 0xF0, "Start (F2)");
                Code("Select", 0xF1, "Select (F3)");
                Code("Option", 0xF2, "Option (F4)");
                Code("Break", 0xF3, "Break (Pause)");
                Code("System Reset", 0xF4, "System Reset (warm reset)");
                if (HasHelp(host)) { Code("Help", 0xF5, "Help (F1)"); }
                if (HasFunctionKeys(host))
                {
                    for (int key = 0; key < 4; key++) { Code($"F{key + 1}", 0xF6 + key, $"F{key + 1} (F{key + 5})"); }
                }

                Joystick(FirstPort(host));
                Reset("Power", "Cold power cycle (Ctrl+F12 or Ctrl+Break)");
                break;
            case "coco":
            case "dragon":
                Code("Break", 1, "Break (Esc)");
                Code("Clear", 31, "Clear (Home)");
                Reset("Reset", "Reset (Ctrl+F12 or Ctrl+Break)");
                break;
            case "bbc":
                Code("Escape", 27, "Escape (Esc)");
                Code("Copy", 0x87, "Copy character under cursor (End)");
                Reset("Break", "Break (Ctrl+F12 or Ctrl+Break; Shift+Ctrl+F12 boots disk)");
                break;
        }

        // The keyboard's hint, as the panel writes it under the screen.
        string hint = board
            ? "Ctrl+Letter: control char · Left/Right Alt: buttons 0/1 · Ctrl+F12: Reset · Uppercase only"
            : machine switch
            {
                "apple2" => "Ctrl+Letter: control char · Left/Right Alt: Open/Closed Apple · Ctrl+F12: Control-Reset",
                "trs80-model1" or "trs80-model3" or "coco" or "dragon" => "Esc: Break · Home: Clear · Ctrl+F12: Reset",
                "trs80-model2" => "Esc: Break · Ctrl+Letter: control char · Ctrl+F12: Reset",
                "pet" => "Esc: Stop · Home: Home · Backspace: Del · Insert: Inst · Ctrl+F12: Reset",
                "kaypro2" => "Ctrl+Letter: control char · Esc: Esc · Ctrl+F12: Reset",
                "apple2gs" => "Left/Right Alt: Open Apple/Option · Alt with Ctrl+F12: reboot · Ctrl+F12: Control-Reset",
                "lisa" => "Ctrl+F12: Reset",
                "mac128k" or "mac512k" or "macplus" => "Ctrl: Command · Alt: Option · Ctrl+F12: Reset",
                "macse" => "Left Ctrl: Command · Right Ctrl: Control · Alt: Option · Esc: ESC · Ctrl+F12: Reset",
                "atarist" => "Page Up: Help · Page Down: Undo · Home: Clr Home · Alt: Alternate · F1–F10 · Joystick on: arrows or numpad move, Ctrl fires · Ctrl+F12: Reset",
                "alto" => "Mouse: left/middle/right = red/yellow/blue · Esc: ESC · Delete: DEL · Ctrl+F12: Boot",
                "adam" => "F1–F6: Smart Keys · F7: Wild Card · F8: Undo · F9: Home · Insert: Move/Copy · Home: Store/Get · Page Up: Clear · Delete: Insert · End: Print · Page Down: Delete · Caps Lock: Lock · Ctrl+F12: Reset",
                "ti99-4a" => "F1–F9: FCTN 1–9 · Esc: CLEAR · Delete: DEL · Insert: INS · Tab: AID · Home: BEGIN · Ctrl+Letter: CTRL · Joystick on: arrows or numpad move, Ctrl fires · Ctrl+F12: Power cycle",
                "colecovision" => "Arrows: joystick · Space/Z: left fire · X: right fire · 0–9, *, #: keypad · Ctrl+F12: Reset",
                "trs80-model100" => "F1–F8: function keys · Pause: Pause · Grph/Code/Num latch for next key · Ctrl+F12: Reset",
                "apple3" => "Ctrl+Letter: control char · Left/Right Alt: Open/Solid Apple · Ctrl+F12: Control-Reset",
                "apple1" => "Backspace: _ · Esc: Esc · Ctrl+F12: Reset · Uppercase only",
                "altair" or "imsai" or "osi400" => "Ctrl+Letter: control char · Arrows: ^H/^J/^K/^L · Ctrl+F12: Reset",
                "vic20" => "Esc: Run/Stop · Home: Home · Backspace: Del · Insert: Inst · F1–F8: f1–f8 · Ctrl+F12: Reset",
                "c64" => "Esc: Run/Stop · Home: Home · Backspace: Del · Insert: Inst · F1–F8: f1–f8 · Joystick on: arrows or numpad move, Ctrl fires · Ctrl+F12: Reset",
                "c128" => "Esc: Run/Stop · Tab: Tab · Home: Home · Backspace: Del · Insert: Inst · F1–F8: f1–f8 · Ctrl+F12: Reset",
                "bbc" => "Esc: Escape · End: Copy · F1–F9, F10: f1–f9, f0 · Ctrl+F12: Break",
                "atari800" => $"Backspace: Back S · Home: Clear · {(HasHelp(host) ? "F1: Help · " : "")}F2–F4: Start/Select/Option · {(HasFunctionKeys(host) ? "F5–F8: F1–F4 · " : "")}Pause: Break · Joystick on: arrows or numpad move, Ctrl fires · Ctrl+F12: Power",
                _ => "",
            };

        string common = "Right-click or Shift+Insert: Paste · Ctrl+Shift+E: Toggle pane focus";
        ToolTip.SetTip(_keyboardStatus, hint.Length == 0 ? common : $"{hint} · {common}");
        PaintKeys();
    }

    // Whether an Atari is the 1200XL, with F1 to F4.
    private static bool HasFunctionKeys(MachineHost host) => host.Model == "Atari 1200XL";

    // Whether an Atari has the XL's and XE's HELP key.
    private static bool HasHelp(MachineHost host) => host.Model is { } model
        && (model.EndsWith("XL", StringComparison.Ordinal) || model.EndsWith("XE", StringComparison.Ordinal));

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
        foreach ((byte code, FlatButton key) in _heldKeys) { Paint(key, _screen.IsKeyHeld(code)); }
    }

    private void Refresh()
    {
        UpdateSharpMinimum();
        MachineHost host = _session.Host;
        string keysFor = $"{host.KeyMapName}|{host.Model}|{host.GetHashCode()}";
        if (keysFor != _keysFor)
        {
            _keysFor = keysFor;

            // The joystick is for the machine it was turned on for: in another the arrows are the cursor's again.
            if (_joystickFor != _session.Id)
            {
                _joystickFor = _session.Id;
                _screen.JoystickPort = 0;
            }

            BuildKeys(host);
        }

        MachineHostSnapshot snapshot = host.SnapshotRefresh(includeBasic: _machinePane.ShowsBasic);
        _machinePane.Refresh(snapshot);
        _driveBar.Refresh(host, snapshot.Devices);
        bool running = host.Running;
        _offZoom.IsVisible = !running;
        ShowCrash(host);
        _machinePane.TypeLoad();
        _keys.IsVisible = running;
        string hostName = host.Name;
        _offText.Text = $"{hostName} is off.";

        string state = !running ? "off" : host.Stopped is null ? "running" : "crashed: press Reset";
        List<string> parts = [hostName, state];
        if (running)
        {
            parts.Add($"{host.MeasuredHertz / 1_000_000:0.00} MHz");
            if (snapshot.TapeSpeedFellBack) { parts.Add("tape: Fast (Skip not supported)"); }
            else if (snapshot.TapeRecentlySkipped) { parts.Add("last tape: Skip"); }
            if (snapshot.DiskSpeedFellBack) { parts.Add("disk: Fast (Skip not supported)"); }
            if (host.Accelerated) { parts.Add("fast media"); }
            parts.Add($"{_screen.Stats.FramesPerSecond} fps");
            if (snapshot.Devices.FirstOrDefault(drive => drive.Activity != DeviceActivity.Idle) is { } busy)
            {
                parts.Add($"{busy.Info.Name}: {busy.Activity.ToString().ToLowerInvariant()}");
            }

            if (host.MouseSlot is > 0 and var slot)
            {
                parts.Add($"mouse (slot {slot})");
            }
            else if (host.HasSteppingMouse)
            {
                parts.Add("mouse");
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
        if (InvalidateCloseForHost(_session.Host))
        {
            _mayClose = false;
        }

        if (_historyClose.Pending)
        {
            e.Cancel = !CloseHistory();
            return;
        }

        if (_mayClose)
        {
            if (!CloseHistory()) { e.Cancel = true; }
            return;
        }

        if (_closing || _machinePane.Busy)
        {
            e.Cancel = true;
            return;
        }

        _machinePane.Hold();
        if (!_machinePane.HasUnsavedToLose)
        {
            if (!CloseHistory()) { e.Cancel = true; }
            return;
        }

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

    private bool CloseHistory()
    {
        if (_historyClose.Closed) { return true; }
        if (_historyClose.Warning is null)
        {
            _overlay.Children.Clear();
            Notification.Clear(_notifications);
            List<string> notes = _session.CloseJournalForExit();
            List<string> durable = notes.Where(DurableCloseWarning).ToList();
            foreach (string note in notes.Where(note => !durable.Contains(note))) { Notify(note, "warning"); }
            if (durable.Count == 0)
            {
                _historyClose.Complete();
                return true;
            }

            bool canKeepOpen = durable.All(RecoverableCloseWarning);
            _historyClose.Fail(string.Join(Environment.NewLine, durable.Distinct()), canKeepOpen, _session.Host);
            _root.IsEnabled = false;
        }

        long attempt = _historyClose.Attempt;
        void Acknowledge()
        {
            bool preflightAcknowledged = _historyClose.CanKeepOpen;
            if (!_historyClose.Acknowledge(attempt, _session.Host)) { return; }
            if (preflightAcknowledged)
            {
                List<string> notes = _session.CloseJournalForExit(preflightAcknowledged: true);
                List<string> durable = notes.Where(DurableCloseWarning).ToList();
                foreach (string note in notes.Where(note => !durable.Contains(note))) { Notify(note, "warning"); }
                if (durable.Count != 0)
                {
                    _historyClose.Fail(string.Join(Environment.NewLine, durable.Distinct()), host: _session.Host);
                    _root.IsEnabled = false;
                    _mayClose = false;
                    CloseHistory();
                    return;
                }
            }

            _mayClose = true;
            Close();
        }

        void KeepOpen()
        {
            if (!_historyClose.KeepOpen(attempt, _session.Host)) { return; }
            _mayClose = false;
            _root.IsEnabled = true;
            _session.Host.Resume();
        }

        string warning = _historyClose.Warning ?? throw new InvalidOperationException("The final history warning is gone.");
        if (_historyClose.TryShowWarning(attempt))
        {
            if (_historyClose.CanKeepOpen)
            {
                Notify(
                    warning,
                    "warning",
                    [("Keep Open", KeepOpen), ("Close Anyway", Acknowledge)],
                    dismissed: KeepOpen,
                    dismissLabel: "Keep Open");
            }
            else
            {
                Notify(
                    $"{warning}{Environment.NewLine}Try closing again to show this warning.",
                    "warning",
                    [("Close", Acknowledge)],
                    dismissed: () => _historyClose.ReleaseWarningDisplay(attempt),
                    dismissLabel: "Dismiss warning");
            }
        }

        return false;
    }

    private bool InvalidateCloseForHost(MachineHost host)
    {
        if (!_historyClose.InvalidateFor(host)) { return false; }
        _root.IsEnabled = true;
        Notification.Clear(_notifications);
        return true;
    }

    /// <summary>
    ///  Gets whether the failure can be corrected while the window remains open.
    /// </summary>
    /// <param name="note">The close note.</param>
    /// <returns>True for output and recording write failures.</returns>
    internal static bool RecoverableCloseWarning(string note)
    {
        string outputPrefix = "The machine's output could not be finalized before close:";
        string recordingPrefix = "The machine's recording file could not be written before close:";
        bool output = note.StartsWith(outputPrefix, StringComparison.Ordinal);
        bool recording = note.StartsWith(recordingPrefix, StringComparison.Ordinal);
        return output || recording;
    }

    /// <summary>
    ///  Gets whether a note is an authoritative final-close failure requiring acknowledgement.
    /// </summary>
    /// <param name="note">The close note.</param>
    /// <returns>True when it must block close.</returns>
    internal static bool DurableCloseWarning(string note)
    {
        if (note.StartsWith("The media history could not be written", StringComparison.Ordinal)) { return true; }
        if (note.StartsWith(
                "The recovery journal could not be written as the machine stopped;",
                StringComparison.Ordinal))
        {
            return true;
        }

        if (note.StartsWith(
                "The machine's output could not be finalized before close:",
                StringComparison.Ordinal))
        {
            return true;
        }

        return note.StartsWith(
            "The machine's recording file could not be written before close:",
            StringComparison.Ordinal);
    }

    /// <inheritdoc/>
    protected override void OnClosed(EventArgs e)
    {
        _refresh.Stop();
        base.OnClosed(e);
    }
}