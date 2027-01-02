// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Input.Platform;
using Avalonia.Platform;
using Avalonia.Platform.Storage;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Avalonia.VisualTree;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices.Documents;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Sol;
using System.Runtime.InteropServices;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The window: an activity bar on the left, a side pane that collapses, the machine's screen, and a status bar
///  across the bottom, laid out as VS Code lays out its own, in its light or dark colours. The zoom in the
///  settings sizes all of it but the screen.
/// </summary>
internal sealed partial class MainWindow : Window
{
    // The chrome's size at 100%: the activity bar with its border, and the status bar with its border. The pane
    // opens over the screen, so it takes none of the picture's space.
    private const double ActivityWidth = 49;
    private const double StatusHeight = 23;

    private readonly MachineSession _session;
    private readonly DesktopSettings _settings;
    private readonly ScreenView _screen;
    private readonly MachinePane _machinePane;

    // Listens for another copy of the app that is asked for the machine this window has.
    private readonly WindowCaller _caller;
    private readonly DockPanel _root = new();
    private MediaWindow? _mediaLibrary;
    private MediaWindow? _explorer;
    private RomLibraryWindow? _romLibrary;
    private CompareWindow? _comparison;
    private FrontPanelWindow? _frontPanel;
    private SolKeyboardWindow? _solKeyboard;
    private PaperWindow? _paper;
    private BasicWindow? _basic;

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

        // Above the status bar, whose buttons they would cover.
        Margin = new Thickness(0, 0, 12, 34),
    };

    private readonly Control _libraryView;
    private readonly Control _machineView;
    private Control? _settingsView;
    private readonly ActivityButton _libraryButton;
    private readonly ActivityButton _machineButton;
    private readonly ActivityButton _mediaButton;
    private readonly ActivityButton _settingsButton;
    private readonly DriveBar _driveBar;
    private readonly DrivePane _drivePane;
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
    private readonly FlatButton _keyboardStatus;
    private readonly FlatButton _basicStatus;
    private readonly KeysPanel _keysPanel;
    private readonly AppUpdates _updates;
    private readonly TextBlock _updateText = new();
    private readonly FlatButton _updateStatus;
    private readonly StatusPanel _updatePanel;
    private readonly ComboBox _zoomChoice = Options.Choice([.. DesktopSettings.Zooms.Select(zoom => $"{zoom}%")], selected: -1);
    private readonly MachineControls _controls;

    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromMilliseconds(250) };

    // Auto, to fit the pane's contents, until the splitter is dragged; a double-click on it fits them again.
    private GridLength _paneWidth = GridLength.Auto;
    private PaneView _view;
    private WindowState _beforeFullScreen;
    private bool _diskKeyDown;

    // What the notification about full screen is about, so it goes with it.
    private const string FullScreenNote = "full screen";

    // Likewise of which disk went in the drive.
    private const string DiskNote = "next disk";
    private string? _keysFor;

    // Writes the printers' fonts, once somebody asked for them.
    private Task? _fontsWritten;

    /// <summary>
    ///  Creates the window for a machine.
    /// </summary>
    /// <param name="session">The machine.</param>
    /// <param name="settings">The theme and zoom.</param>
    /// <param name="first">
    ///  The view the side pane opens with; the Machine Library falls back to the machine's view when the app keeps no
    ///  machines, as a smoke run or a tour does.
    /// </param>
    /// <param name="updates">The newer versions of the app, or null for none.</param>
    internal MainWindow(MachineSession session, DesktopSettings settings, PaneView first = PaneView.Machine, AppUpdates? updates = null)
    {
        _session = session;
        _settings = settings;
        _updates = updates ?? new(manager: null, record: null);
        _screen = new ScreenView(session)
        {
            Scaling = settings.Scaling,
            ScanLineMachines = settings.ScanLines,
            CrystalMachines = settings.Crystals,
            CrystalContrast = settings.CrystalContrast,
            Widths = settings.Widths,
            Masks = settings.Masks,
            Persistence = settings.Persistence,
        };

        Width = 1280;
        Height = 800;
        this.Themed(BackgroundProperty, Palette.Editor);

        _machinePane = new MachinePane(this, session, settings);
        FlatButton goTo = FlatButton.Icon("search", "Go To… (Ctrl+Shift+P)");
        goTo.Click += (_, _) => _ = GoToAsync();
        StackPanel actions = new() { Orientation = Orientation.Horizontal, Spacing = 4 };
        actions.Children.AddRange([.. _machinePane.LibraryActions(), goTo]);
        _libraryView = SideView("Machine Library", _machinePane.Library, actions);
        _machineView = SideView(title: null, _machinePane);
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

        _drivePane = new DrivePane(this, _machinePane);

        // A drive's pane doesn't change its width with what is in the drive.
        ColumnDefinition paneColumn = _body.ColumnDefinitions[0];
        _drivePane.Width = DrivePane.UsualWidth;
        paneColumn.PropertyChanged += (_, e) =>
        {
            if (e.Property != ColumnDefinition.WidthProperty) { return; }
            _drivePane.Width = paneColumn.Width.IsAuto ? DrivePane.UsualWidth : double.NaN;
        };

        _splitter.DoubleTapped += (_, _) => FitPane();
        _splitter.Width = 4;

        // The screen fills the body, and the pane and its splitter open over it, so opening, closing or resizing the
        // pane never moves or resizes the picture. An off machine shows how to start it, over its dimmed picture.
        Grid.SetColumnSpan(_screen, 3);
        Grid.SetColumnSpan(_offZoom, 3);
        Grid.SetColumnSpan(_crashZoom, 3);
        Grid.SetColumn(_pane, 0);
        Grid.SetColumn(_splitter, 1);

        // On a card of the theme's own, as the last picture behind it is dark in either theme.
        Border off = new()
        {
            Margin = new Thickness(16),
            Padding = new Thickness(20, 16),
            CornerRadius = new CornerRadius(6),
            BorderThickness = new Thickness(1),
            Child = _off,
        };

        _offZoom.Child = off.Themed(Border.BackgroundProperty, Palette.Widget).Themed(Border.BorderBrushProperty, Palette.WidgetBorder);

        _body.Children.AddRange([_screen, _offZoom, _crashZoom, _pane, _splitter]);
        BuildOff();
        BuildCrash();

        _libraryButton = new ActivityButton(Codicon.Create("library-computer", Palette.ActivityInactive, 24), "Machine Library")
        {
            IsVisible = session.KeepsMachines
        };

        _machineButton = new ActivityButton(MachineIcon.Activity(Palette.ActivityInactive), "Machine");
        _mediaButton = new ActivityButton(Codicon.Create("library-disk", Palette.ActivityInactive, 24), "Media Library");
        _driveBar = new DriveBar(_machinePane);
        _settingsButton = new ActivityButton(Codicon.Create("settings-gear", Palette.ActivityInactive, 24), "Settings");
        _libraryButton.Click += (_, _) => ShowView(PaneView.Library);
        _machineButton.Click += (_, _) => ShowView(PaneView.Machine);
        _mediaButton.Click += (_, _) => ShowMediaLibrary();
        Closed += (_, _) =>
        {
            _caller?.Dispose();
            _mediaLibrary?.Close();
            _explorer?.Close();
            _romLibrary?.Close();
            _comparison?.Close();
            _frontPanel?.Close();
            _solKeyboard?.Close();
            _paper?.Close();
            _basic?.Close(asks: false);
        };

        _settingsButton.Click += (_, _) => ShowView(PaneView.Settings);
        _keyboardStatus = StatusItem(Codicon.Create("keyboard", Palette.StatusText), "Keyboard shortcuts", ShowKeys);
        _keysPanel = new(_keyboardStatus);
        _keysPanel.Closed += (_, _) => _screen.Focus();
        _basicStatus = StatusItem(Codicon.Create("basic-edit", Palette.StatusText), "BASIC program", () => ShowBasic());
        _updateStatus = StatusItem(_updateText, "A newer version of Retrocore", () => _updatePanel?.Toggle(PanelRoom));
        _updatePanel = new(_updateStatus, 300, "Update");
        BuildUpdate();
        _titleStatus = StatusItem(Codicon.Create("file-text", Palette.StatusText), "Cheat sheet", ToggleTitle);
        _titleStatus.Blocked = NoTitle;
        _controls = new(this, session, settings, _machinePane);
        BuildTitlePane();

        Border status = StatusBar();
        Border activity = ActivityBar();
        DockPanel.SetDock(status, Dock.Bottom);
        DockPanel.SetDock(activity, Dock.Left);
        DockPanel.SetDock(_titleZoom, Dock.Right);
        _root.Children.AddRange([status, activity, _titleZoom, _body]);

        // The bars go with full screen, however it is left, as the system can end it too.
        PropertyChanged += (_, e) =>
        {
            if (e.Property != WindowStateProperty) { return; }
            status.IsVisible = activity.IsVisible = !IsFullScreen;
            ShowTitle();
            UpdateScreenArea();
            if (!IsFullScreen)
            {
                _notifications.Children.RemoveAll([.. _notifications.Children.Where(note => FullScreenNote.Equals(note.Tag))]);
            }
        };

        _overlayZoom.Child = new Panel { Children = { _overlay, _notifications } };
        Content = new Panel { Children = { _root, _overlayZoom } };

        // Zoom keys go first to the window, so no control takes them, unless the screen has the keyboard and they
        // are the machine's. No machine gets a Mac's keys with Command, or the wheel with Ctrl, so those
        // always zoom.
        AddHandler(KeyDownEvent, OnZoomKey, RoutingStrategies.Tunnel);
        AddHandler(PointerWheelChangedEvent, OnZoomWheel, RoutingStrategies.Tunnel);

        // The next disk goes in once for each press. A key let go in another window is not seen here.
        AddHandler(KeyUpEvent, (_, e) => _diskKeyDown &= e.Key != Key.D, RoutingStrategies.Tunnel);
        Deactivated += (_, _) => _diskKeyDown = false;

        // A disk, tape, cartridge, program or machine file dropped anywhere on the window opens. A machine running, or
        // off with the library not showing over it, may be meant to take it in a drive, so that is asked.
        DragDrop.SetAllowDrop(this, value: true);
        AddHandler(DragDrop.DragOverEvent, (_, e) => e.DragEffects = DroppedFile(e.DataTransfer) is null ? DragDropEffects.None : DragDropEffects.Copy);
        AddHandler(DragDrop.DropEvent, (_, e) =>
        {
            if (DroppedFile(e.DataTransfer) is not { } dropped) { return; }
            OpenActivated(dropped);
        });

        // Typing to the machine takes over from a load command being typed; its joystick's keys do not.
        _screen.AddHandler(
            KeyDownEvent,
            (_, e) =>
            {
                if (!_screen.IsStickKey(e.PhysicalKey)) { _machinePane.StopTyping(); }
            },
            RoutingStrategies.Tunnel);

        // The screen's context menu pastes, as the panel's does, copies, and fills the screen. A menu is zoomed as what it is placed by is, and the
        // screen isn't, so it is placed by the overlay; it opens at the pointer all the same.
        _screen.ContextMenu = ViewTree.Menu(ScreenMenu());
        _screen.ContextMenu.Opening += (_, _) => ViewTree.Fill(_screen.ContextMenu, ScreenMenu());
        _screen.ContextMenu.PlacementTarget = _overlay;
        _screen.PasteRequested += Paste;
        _screen.CopyRequested += () => _ = CopyText();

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

        session.Switched += (_, _) =>
        {
            Notification.ClearForSwitch(_notifications, session.Id);
            _screen.ForgetPicture();
        };

        // Called by another window, this one may be the active one already, and so is not activated.
        _caller = new(() =>
        {
            ComeForward();
            RefreshLibrary();
        });

        // Another window may have opened or closed a machine meanwhile.
        Activated += (_, _) => RefreshLibrary();
        void RefreshLibrary()
        {
            if (_pane.IsVisible && _view == PaneView.Library) { _machinePane.RefreshMachines(); }
        }

        _caller.Listen(session.ListensAs);
        session.Changed += (_, _) =>
        {
            _caller.Listen(session.ListensAs);
            UpdateTitle();
            Refresh();
            FollowFrontPanel();
            FollowSolKeyboard();
            FollowPaper();
            FollowBasic();
        };

        session.Picture = _screen.FramePng;
        ApplyZoom();
        UpdateActivity();
        UpdateTitle();
        using Stream icon = AssetLoader.Open(AboutCard.AppIcon);
        Icon = new WindowIcon(icon);

        // Sharp sizing follows the window, never the pane or the zoom; Fit and Authentic use the screen's actual bounds.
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
    ///  Gets the layer that dialogs and lists open in.
    /// </summary>
    internal Panel Overlay => _overlay;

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

            // The pane can open again on a drive after its machine or the libraries changed.
            if (view == PaneView.Drive && !_drivePane.Card.Show(_session.Host)) { view = PaneView.Machine; }
            _view = view;
            _paneZoom.Child = ViewOf(view);
            SetPaneOpen(open: true);
        }

        UpdateActivity();
    }

    /// <summary>
    ///  Shows a drive in the side pane, or collapses the pane when it shows that drive already.
    /// </summary>
    /// <param name="host">The machine.</param>
    /// <param name="id">The drive's id.</param>
    internal void ShowDrive(MachineHost host, string id)
    {
        bool isAnother = _pane.IsVisible && _view == PaneView.Drive && _drivePane.Card.Id != id;
        _drivePane.Card.Choose(id);
        if (!isAnother)
        {
            ShowView(PaneView.Drive);
            return;
        }

        _drivePane.Card.Show(host);
        UpdateActivity();
    }

    /// <summary>
    ///  Gets the card of the drive in the side pane, for the tour.
    /// </summary>
    internal DriveCard DriveCard => _drivePane.Card;

    // Keeps the drive's pane as the drive is, or shows the machine in its place once the drive is gone.
    private void FollowDrive(MachineHost host, IReadOnlyList<DeviceState> devices)
    {
        if (!_pane.IsVisible || _view != PaneView.Drive || _drivePane.Card.Refresh(host, devices)) { return; }
        ShowView(PaneView.Machine);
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
    ///  Gets whether the machine's picture has the whole screen.
    /// </summary>
    internal bool IsFullScreen => WindowState == WindowState.FullScreen;

    /// <summary>
    ///  Gives the machine's picture the whole screen, or puts the window back as it was.
    /// </summary>
    internal void ToggleFullScreen()
    {
        if (IsFullScreen)
        {
            WindowState = _beforeFullScreen;
            return;
        }

        // The screen would take the keyboard from a question or a list to pick from.
        if (Asking) { return; }
        _beforeFullScreen = WindowState == WindowState.Minimized ? WindowState.Normal : WindowState;
        _controls.ClosePanels();
        _keysPanel.IsOpen = false;
        ShowScreen();
        WindowState = WindowState.FullScreen;
        Notify(AppKeys.IsMac ? "⌃⌘F leaves full screen." : "Alt+Enter leaves full screen.", "info", brief: true, about: FullScreenNote);
    }

    // What leaves a launcher's game from a controller, or null for the app's own window.
    private LeaveButtons? _leave;

    // Whether a launcher's game is being got ready to start, so the window does not say that the machine is off.
    private bool _launching;

    /// <summary>
    ///  Starts a game from a launcher once the window shows, with only the machine's picture, on black.
    /// </summary>
    /// <param name="image">The game's disk, tape, cartridge or program, or a list of its disks.</param>
    /// <param name="models">The machines it may start in, or null for the one it is most likely for.</param>
    /// <param name="answer">Told whether it started.</param>
    internal void OpenLaunched(string image, IReadOnlyList<CatalogMachine>? models, Action<bool> answer)
    {
        _launching = true;
        _screen.BlackSurround = true;

        // The controllers are read whichever window has the keyboard, and the buttons are this one's only while it has.
        _leave = new(() =>
        {
            if (IsActive) { Close(); }
        });

        ShowScreen();
        Opened += async (_, _) =>
        {
            bool started = false;
            try
            {
                started = await _machinePane.Launch(image, models);
            }
            finally
            {
                _launching = false;
                answer(started);
            }
        };
    }

    /// <summary>
    ///  Has the window open in full screen, with only the machine's picture. Called before it shows, so that it never
    ///  shows as an ordinary window first.
    /// </summary>
    internal void OpenFullScreen()
    {
        _beforeFullScreen = WindowState;
        ShowScreen();
        WindowState = WindowState.FullScreen;
    }

    /// <summary>
    ///  Copies the text on the machine's screen to the clipboard, each line without the spaces that end it.
    /// </summary>
    /// <returns>A task that completes once it is copied.</returns>
    internal async Task CopyText()
    {
        string text = string.Join(Environment.NewLine, _session.Host.ScreenText().Split('\n').Select(line => line.TrimEnd())).TrimEnd();
        if (text.Length == 0)
        {
            Notify("There is no text on the screen to copy. Copy Picture copies it as it looks.", "info");
        }
        else if (Clipboard is { } clipboard)
        {
            await Copy(() => clipboard.SetTextAsync(text));
        }
    }

    /// <summary>
    ///  Copies the machine's picture to the clipboard.
    /// </summary>
    /// <returns>A task that completes once it is copied.</returns>
    internal async Task CopyPicture()
    {
        if (_screen.Picture() is { } picture && Clipboard is { } clipboard)
        {
            await Copy(() => clipboard.SetBitmapAsync(picture));
        }
    }

    // Another program can have the clipboard open.
    private async Task Copy(Func<Task> copy)
    {
        try
        {
            await copy();
        }
        catch (Exception exception) when (exception is ExternalException or TimeoutException or InvalidOperationException)
        {
            Notify($"Could not copy: {exception.Message}");
        }
    }

    private IReadOnlyList<IReadOnlyList<TreeAction>> ScreenMenu() =>
    [
        [
            new(Icon: null, "Paste", () => Paste(fast: false), AppKeys.IsMac ? new(Key.V, KeyModifiers.Meta) : new(Key.Insert, KeyModifiers.Shift)),
            new(Icon: null, "Paste (fast)", () => Paste(fast: true), AppKeys.IsMac
                ? new(Key.V, KeyModifiers.Meta | KeyModifiers.Shift)
                : new(Key.Insert, KeyModifiers.Control | KeyModifiers.Shift)),
            new(Icon: null, "Copy Screen Text", () => _ = CopyText(), AppKeys.IsMac ? new(Key.C, KeyModifiers.Meta) : null),
            new(Icon: null, "Copy Picture", () => _ = CopyPicture()),
        ],
        _machinePane.StateMenu(),
        [new(Icon: null, IsFullScreen ? "Leave Full Screen" : "Full Screen", ToggleFullScreen, AppKeys.IsMac
            ? new(Key.F, KeyModifiers.Meta | KeyModifiers.Control)
            : new(Key.Enter, KeyModifiers.Alt))],
    ];

    /// <summary>
    ///  Gets how wide the side pane is now.
    /// </summary>
    internal double PaneWidth => _pane.Bounds.Width;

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

        // Most programs for a Color Computer, a Dragon, a BBC Micro or a computer with DOS read the arrows as keys.
        if (!host.HasKeyJoystick || host.KeyMapName is "bbc" or "coco" or "dragon" or "ibmpc" or "pcjr" or "tandy1000")
        {
            return 0;
        }

        _screen.JoystickPort = host.KeyJoystickPorts[0];
        _joystickFor = _session.Id;
        _keysFor = null;
        Refresh();
        return _screen.JoystickPort;
    }

    /// <summary>
    ///  Gets the drives in the activity bar, for the tour.
    /// </summary>
    internal DriveBar Drives => _driveBar;

    /// <summary>
    ///  Opens a file given to the window, as one dropped on it or opened from the Finder is. A machine that runs, or is
    ///  shown, may be meant to take it in a drive, so that is asked.
    /// </summary>
    /// <param name="path">The file.</param>
    internal void OpenActivated(string path)
    {
        Activate();
        _ = _machinePane.OpenFile(path, ask: _session.Running || !(_pane.IsVisible && _view == PaneView.Library));
    }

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
    /// <param name="coming">All of the items, where finding them takes a while, or null.</param>
    /// <returns>The item picked, or null.</returns>
    internal Task<QuickPickItem<T>?> Pick<T>(
        IReadOnlyList<QuickPickItem<T>> items,
        string title,
        string placeholder,
        Task<IReadOnlyList<QuickPickItem<T>>>? coming = null)
    {
        return QuickPick.Show(_overlay, items, title, placeholder, coming);
    }

    /// <summary>
    ///  Asks for a folder to list as a library.
    /// </summary>
    /// <param name="folder">The folder to add without asking for one, or null.</param>
    /// <returns>The library, or null when none was added.</returns>
    internal async Task<MediaLibrary?> AddLibraryFolder(string? folder = null)
    {
        void Said(string message, string icon) => Notify(message, icon);
        MediaLibrary? added = folder is null
            ? await AddLibrary.Ask(this, _overlay, Said)
            : await AddLibrary.Add(_overlay, folder, Said);

        if (added is not null) { LibrariesChanged?.Invoke(); }
        return added;
    }

    /// <summary>
    ///  Edits the details of a disk's title, or adds a disk of none to a library first, which keeps them.
    /// </summary>
    /// <param name="facts">What the libraries say of the disk.</param>
    internal void EditInfo(ImageFacts facts)
    {
        if (facts is { Title: not null, Library: { } library, File: { } path })
        {
            _ = EditDetails(library, path);
        }
        else if (facts.File is { } file)
        {
            MediaWindow window = ShowMediaLibrary();
            _ = facts.Library is { } own ? window.AddImages(own.Root, [file]) : window.AddToLibrary([file]);
        }
    }

    private async Task EditDetails(MediaLibrary library, string path)
    {
        if (_overlay.Children.Count != 0) { return; }
        try
        {
            // As they are now, as another program can have changed them since they were shown.
            ImageFacts facts = await Task.Run(() => ImageFacts.Of(path, _ => null));
            if (_overlay.Children.Count != 0 || facts.Title is null) { return; }
            await Put(await facts.Edit(_overlay), facts.Called, restore: false);
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception) || exception is InvalidOperationException)
        {
            Notify(exception.Message);
        }

        async Task Put((LibraryDetail Was, LibraryDetail Now)[] changes, string called, bool restore)
        {
            if (changes.Length == 0) { return; }
            IReadOnlyList<(LibraryDetail Was, LibraryDetail Now)> done =
                await Task.Run(() => new LibraryEditor(library).Replace(changes, restore));

            LibrariesChanged?.Invoke();
            _mediaLibrary?.TitlesStarted();
            _explorer?.TitlesStarted();
            if (done.Count == 0 || restore) { return; }
            string which = string.Join(", ", done.Select(change => DetailNames.Of(change.Now.Key).ToLowerInvariant()));
            Notify($"Changed the {which} of {called}.", "info", [("Undo", () => _ = Undo([.. done.Select(change => (change.Now, change.Was))], called))]);
        }

        async Task Undo((LibraryDetail Was, LibraryDetail Now)[] changes, string called)
        {
            try
            {
                await Put(changes, called, restore: true);
            }
            catch (Exception exception) when (MediaLocation.IsReadFailure(exception) || exception is InvalidOperationException)
            {
                Notify(exception.Message);
            }
        }
    }

    /// <summary>
    ///  Raised when a library was added, taken off the list or changed.
    /// </summary>
    internal event Action? LibrariesChanged;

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
    ///  Asks what to save a machine's ROMs as.
    /// </summary>
    /// <param name="name">The name to offer.</param>
    /// <param name="description">The description to offer, or null.</param>
    /// <param name="basis">The name of the set it is based on.</param>
    /// <param name="changes">The sockets it changes, and the ROM in each.</param>
    /// <param name="sets">The sets there are.</param>
    /// <returns>Its name and description, or null when it is cancelled.</returns>
    internal Task<(string Name, string? Description)?> SaveRomSet(
        string name,
        string? description,
        string basis,
        IReadOnlyList<(string Socket, string Rom)> changes,
        IReadOnlyList<RomSet> sets) => SaveRomSetForm.Show(_overlay, name, description, basis, changes, sets);

    /// <summary>
    ///  Asks what to save a machine as, and where.
    /// </summary>
    /// <param name="name">The name it has.</param>
    /// <param name="locations">The folders it can go in.</param>
    /// <param name="add">Asks for another folder and lists it.</param>
    /// <returns>Its name and folder, or null when it is cancelled.</returns>
    internal Task<(string Name, string? Folder)?> SaveMachine(string name, IReadOnlyList<MachineLocation> locations, Func<Task<string?>> add) =>
        SaveMachineForm.Show(_overlay, name, locations, add);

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
    /// <param name="about">
    ///  The id of the machine it is about, when that is not the one shown, or a name of its own for a note about none.
    /// </param>
    internal void Notify(
        string message,
        string icon = "error",
        IReadOnlyList<(string Label, Action Act)>? actions = null,
        Action? dismissed = null,
        string? dismissLabel = null,
        bool brief = false,
        string? about = null)
    {
        Notification.Show(_notifications, message, icon, actions, dismissed, dismissLabel, brief, about);
    }

    /// <summary>
    ///  Says which of a game's disks went in the drive, or why none did, in place of what was said of the one before.
    /// </summary>
    /// <param name="message">What to say.</param>
    /// <param name="icon">The icon, such as <c>info</c>.</param>
    internal void NotifyDisk(string message, string icon)
    {
        _notifications.Children.RemoveAll([.. _notifications.Children.Where(note => DiskNote.Equals(note.Tag))]);
        Notify(message, icon, brief: true, about: DiskNote);
    }

    /// <summary>
    ///  Shows Go To, which finds a machine, a title, an image or a drive's disk, and goes to the one picked.
    /// </summary>
    /// <param name="over">The media library or image explorer to show it over, or null for this one.</param>
    /// <returns>A task that completes once it is done or dismissed.</returns>
    internal async Task GoToAsync(MediaWindow? over = null)
    {
        Panel layer = over?.Overlay ?? _overlay;

        // While closing asks about history that could not be kept, the window takes nothing else.
        if (layer.Children.Count != 0 || !_root.IsEnabled) { return; }
        _keysPanel.IsOpen = false;
        _controls.ClosePanels();
        List<QuickPickItem<GoToChoice>> drives = GoTo.Drives(_session.Host.DeviceStates(), _session.Name);
        // A copy, as opening an image changes the list while this one is read.
        IReadOnlyList<string> recent = [.. _session.RecentImages];
        QuickPickAnswer answer = new();
        QuickPickItem<GoToChoice>? picked = await QuickPick.Show(
            layer,
            [],
            title: null,
            "Go to a machine, title or image",
            Task.Run(() => GoTo.Items(_session.ListMachines, drives, recent)),
            answer,
            AppKeys.Say("Enter opens it    Ctrl+Enter starts or continues it"));

        if (picked?.Value is not { } choice) { return; }
        try
        {
            await Go(choice, answer);
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            string message = $"{picked.Label} can't start. {exception.Message}";
            if (over is null) { Notify(message); }
            else { over.Notify(message); }
        }
    }

    private async Task Go(GoToChoice choice, QuickPickAnswer answer)
    {
        switch (choice)
        {
            case { Kind: GoToKind.Machine }:
                ComeForward();
                await _machinePane.OpenMachine(choice.Target, start: answer.WithControl);
                break;
            case { Entry: { Machines: [{ } last, ..] } started } when answer.WithControl:
                await ContinueTitle(started, last);
                break;
            case { Entry: { Startable: not null } entry } when answer.WithControl:
                LibraryStart start = await Task.Run(() => entry.Starting(start: null));
                ComeForward();
                await _machinePane.StartTitle(start, entry.Name);
                break;
            case { Entry: { } entry }:
                ShowMediaLibrary().OpenTitle(entry);
                break;
            case { Kind: GoToKind.Image } when answer.WithControl:
                ComeForward();
                await _machinePane.OpenFile(choice.Target, ask: false);
                break;
            case { Kind: GoToKind.Image }:
                ShowExplorer().OpenPath(choice.Target);
                break;
            case { Kind: GoToKind.Drive }:
                ShowExplorer().OpenDrive(choice.Target);
                break;
            default:
                await ShowMediaLibrary().FindTitles(answer.Text);
                break;
        }
    }

    private async Task ContinueTitle(TitleEntry title, StartedMachine machine)
    {
        ComeForward();
        await _machinePane.ContinueTitle(title, machine);
    }

    /// <summary>
    ///  Has the media library read its titles again, as the machines started from them changed.
    /// </summary>
    internal void TitlesStarted() => _mediaLibrary?.TitlesStarted();

    /// <summary>
    ///  Brings the window to the front, as another window has it do something.
    /// </summary>
    internal void ComeForward()
    {
        if (WindowState == WindowState.Minimized) { WindowState = WindowState.Normal; }
        Activate();
    }

    /// <summary>
    ///  Shows the media library, making its window the first time and after it is closed.
    /// </summary>
    /// <returns>The window.</returns>
    internal MediaWindow ShowMediaLibrary()
    {
        if (Raise(_mediaLibrary) is { } open) { return open; }
        MediaWindow media = _mediaLibrary = Make(MediaWindowKind.Library);
        media.Closed += (_, _) => _mediaLibrary = null;
        media.StartAsked += (_, asked) =>
        {
            ComeForward();
            _ = _machinePane.StartTitle(asked.Start, asked.Title);
        };

        media.ContinueAsked += (_, asked) => _ = ContinueTitle(asked.Title, asked.Machine);
        media.CheckOutAsked += (_, entry) => _ = _machinePane.CheckOut(entry, media);
        media.InsertAsked += (_, entry) => _ = _machinePane.InsertTitle(entry, media);
        media.InsertForAsked += (_, asked) => _ = _machinePane.InsertFor(asked.Fit, asked.Title, media);
        media.InsertFileAsked += (_, asked) => _ = _machinePane.InsertFor(asked.Fit, asked.File, media);
        media.ExploreAsked += (_, location) => ShowExplorer().Show(location);
        media.Drives = _machinePane.DrivesToFill;
        media.Show();
        return media;
    }

    /// <summary>
    ///  Gets the ROM library's window, for the tour, or null while it is closed.
    /// </summary>
    internal RomLibraryWindow? RomLibrary => _romLibrary;

    /// <summary>
    ///  Shows the ROM library, making its window the first time and after it is closed.
    /// </summary>
    /// <returns>The window.</returns>
    internal RomLibraryWindow ShowRomLibrary()
    {
        if (Raise(_romLibrary) is { } open) { return open; }
        RomLibraryWindow library = _romLibrary = new(_session, _settings);
        library.Closed += (_, _) => _romLibrary = null;
        library.ZoomAsked += (_, zoom) => ZoomTo(zoom);
        library.AddFolder = notify => _machinePane.AddRomFolder(library, notify);
        library.AddFile = notify => _machinePane.AddRomFile(library, notify);
        library.MachineAsked += (_, file) =>
        {
            ComeForward();
            _ = _machinePane.OpenMachine(file, start: false);
        };

        library.Show();
        return library;
    }

    /// <summary>
    ///  Shows the image explorer, making its window the first time and after it is closed. What to show in it is asked
    ///  of it then.
    /// </summary>
    /// <returns>The window.</returns>
    internal MediaWindow ShowExplorer()
    {
        if (Raise(_explorer) is { } open) { return open; }
        MediaWindow media = _explorer = Make(MediaWindowKind.Explorer);
        media.Closed += (_, _) => _explorer = null;
        media.ImageWritten += (_, path) => _machinePane.ImageWritten(path, media);
        media.EjectDrive = _machinePane.EjectDrive;
        media.AddAsked += (_, asked) =>
        {
            MediaWindow library = ShowMediaLibrary();
            _ = asked.Root is { } root ? library.AddImages(root, asked.Paths) : library.AddToLibrary(asked.Paths);
        };

        media.Show();
        return media;
    }

    /// <summary>
    ///  Gets the window that compares images, for the tour, or null.
    /// </summary>
    internal CompareWindow? Comparison => _comparison;

    /// <summary>
    ///  Compares images with the first of them, in a window of its own.
    /// </summary>
    /// <param name="images">The images, two or more.</param>
    /// <returns>When all are compared.</returns>
    internal Task Compare(IReadOnlyList<ComparedImage> images)
    {
        if (images.Count < 2) { return Task.CompletedTask; }
        CompareWindow? window = Raise(_comparison);
        if (window is null)
        {
            window = _comparison = new(_session, _settings, () => _explorer?.OpenImages ?? []);
            window.Closed += (_, _) => _comparison = null;
            window.ZoomAsked += (_, zoom) => ZoomTo(zoom);
            window.Show();
        }

        return window.View.Show(images);
    }

    private static T? Raise<T>(T? window) where T : Window
    {
        if (window is null) { return null; }
        if (window.WindowState == WindowState.Minimized) { window.WindowState = WindowState.Normal; }
        window.Activate();
        return window;
    }

    private MediaWindow Make(MediaWindowKind kind)
    {
        MediaWindow media = new(kind, _session, _settings);
        LibrariesChanged += media.FindPlaces;
        media.LibraryAdded += () => LibrariesChanged?.Invoke();
        media.TitlesEdited += () =>
        {
            _drivePane.Card.ReadAgain();
            _machinePane.ReadCardsAgain();
            if (_mediaLibrary != media) { _mediaLibrary?.TitlesStarted(); }
            if (_explorer != media) { _explorer?.TitlesStarted(); }
        };

        media.Closed += (_, _) => LibrariesChanged -= media.FindPlaces;
        media.GoToAsked += (_, _) => _ = GoToAsync(media);
        media.ZoomAsked += (_, zoom) => ZoomTo(zoom);
        media.CompareAsked += (_, images) => _ = Compare(images);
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
    ///  Opens the window of the Sol-20's or Sol-10's capacitive keyboard, or brings it to the front.
    /// </summary>
    /// <returns>The window, or null for a machine without a Sol keyboard.</returns>
    internal SolKeyboardWindow? ShowSolKeyboard()
    {
        if (_solKeyboard is { } open)
        {
            if (open.WindowState == WindowState.Minimized) { open.WindowState = WindowState.Normal; }
            open.Activate();
            return open;
        }

        if (!_session.Host.HasSolKeyboard) { return null; }
        SolKeyboardWindow window = _solKeyboard = new(_session.Host);
        window.Closed += (_, _) => _solKeyboard = null;
        window.Show();
        return window;
    }

    // The Sol keyboard window shows the session's Sol machine, or closes when switching to another machine.
    private void FollowSolKeyboard()
    {
        if (_solKeyboard is not { } window || window.Host == _session.Host) { return; }
        if (_session.Host.HasSolKeyboard) { window.Show(_session.Host); }
        else { window.Close(); }
    }

    /// <summary>
    ///  Opens the window of the paper in a printer, or brings it to the front with that printer's paper.
    /// </summary>
    /// <param name="id">The printer's device, or null for the one it shows or else the machine's first.</param>
    /// <returns>The window, or null for a machine without a printer that has pages.</returns>
    internal PaperWindow? ShowPaper(string? id = null)
    {
        if (_paper is { } open)
        {
            if (open.WindowState == WindowState.Minimized) { open.WindowState = WindowState.Normal; }
            if (id is not null && id != open.Printer.Id && Paper(id) is { } other)
            {
                open.Show(_session.Host, other.Watch, other.Printer);
            }

            open.Activate();
            return open;
        }

        if (Paper(id) is not { } paper) { return null; }
        PaperWindow window = _paper = new(_session.Host, paper.Watch, paper.Printer, _machinePane, _settings);
        window.Closed += (_, _) => _paper = null;
        window.Show();
        return window;
    }

    // Starts to look at the paper in a printer, or in the machine's first when it isn't there, if one has pages.
    private (PaperWatch Watch, OutputDevice Printer)? Paper(string? id)
    {
        IReadOnlyList<OutputDevice> printers = _session.Host.PagePrinters;
        OutputDevice? printer = printers.FirstOrDefault(candidate => candidate.Id == id) ?? printers.FirstOrDefault();
        if (printer is not { Job: PrinterJob job }) { return null; }
        PaperWatch? watch = null;
        _session.Host.WhilePaused(() => watch = job.Watch());
        return watch is null ? null : (watch, printer);
    }

    // Once its printer is gone, with its machine or with its card, the paper's window shows the one in its place, or else
    // the machine's first, or closes when that has none.
    private void FollowPaper()
    {
        if (_paper is not { } window || _session.Host.PagePrinters.Contains(window.Printer))
        {
            return;
        }

        if (Paper(window.Printer.Id) is { } paper) { window.Show(_session.Host, paper.Watch, paper.Printer); }
        else { window.Close(); }
    }

    /// <summary>
    ///  Opens the editor of the machine's BASIC program beside the window, or brings it to the front.
    /// </summary>
    /// <returns>The window, or null for a machine without a BASIC.</returns>
    internal BasicWindow? ShowBasic()
    {
        if (_basic is { } open)
        {
            if (open.WindowState == WindowState.Minimized) { open.WindowState = WindowState.Normal; }
            open.Activate();
            return open;
        }

        if (!_session.Host.HasBasic) { return null; }
        BasicWindow window = _basic = new(_session, _settings, _machinePane.StopTyping);
        window.ZoomAsked += (_, percent) => ZoomTo(percent);
        window.Closed += (_, _) => _basic = null;
        window.PlaceBeside(this);
        window.Show();
        return window;
    }

    // The editor is for the machine that is shown, whose icon is there while it can have a BASIC.
    private void FollowBasic()
    {
        _basicStatus.IsVisible = _session.Host.HasBasic;
        _basic?.Follow();
    }

    /// <summary>
    ///  Saves an image changed in the image explorer.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <returns>Whether it was written.</returns>
    internal async Task<bool> SaveMedia(ImageEdit edit) => _explorer is { } explorer && await explorer.Save(edit);

    /// <summary>
    ///  Shows the machine's view in the side pane, where its disks and tapes are, as Review does.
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
    ///  Gets the zoom of the window's chrome, 1 at 100%.
    /// </summary>
    internal double Zoom => _settings.Zoom / 100d;

    /// <summary>
    ///  Zooms the window's chrome.
    /// </summary>
    /// <param name="percent">The zoom, in percent.</param>
    internal void ZoomTo(int percent)
    {
        percent = Math.Clamp(percent, DesktopSettings.MinimumZoom, DesktopSettings.MaximumZoom);
        if (percent == _settings.Zoom) { return; }
        _settings.Zoom = percent;
        ApplyZoom();
        _mediaLibrary?.ApplyZoom();
        _explorer?.ApplyZoom();
        _romLibrary?.ApplyZoom();
        _comparison?.ApplyZoom();
        _paper?.ApplyZoom();
        _basic?.ApplyZoom();
        _settings.Save();
    }

    private void UpdateTitle() => Title = $"Retrocore Desktop · {_session.Name}";

    private void SetPaneOpen(bool open)
    {
        // A pane closed already has no width to come back to.
        if (!open && _pane.IsVisible) { _paneWidth = _body.ColumnDefinitions[0].Width; }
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
        ShowActiveDrive();
    }

    private void ShowActiveDrive()
    {
        foreach (DriveButton button in _driveBar.Buttons)
        {
            button.Active = _pane.IsVisible && _view == PaneView.Drive && button.Drive.Id == _drivePane.Card.Id;
        }
    }

    private Control ViewOf(PaneView view) => view switch
    {
        PaneView.Library => _libraryView,
        PaneView.Settings => _settingsView ??= SideView("Settings", SettingsView()),
        PaneView.Drive => _drivePane,
        _ => _machineView,
    };

    private Button ButtonOf(PaneView view) => view switch
    {
        PaneView.Drive => (Button?)_driveBar.Buttons.FirstOrDefault(button => button.Active) ?? _machineButton,
        PaneView.Library => _libraryButton,
        PaneView.Settings => _settingsButton,
        _ => _machineButton,
    };

    // The space the sharp picture is sized for: the window less the chrome at 100%, so zooming the chrome alone leaves
    // its whole-pixel size unchanged, and less a cheat sheet beside it, as wide as it shows at the zoom. Fit and Authentic
    // instead use the actual viewport after layout.
    private void UpdateScreenArea()
    {
        _screen.SizingArea = IsFullScreen
            ? ClientSize
            : new Size(Math.Max(0, ClientSize.Width - ActivityWidth - TitleWidth), Math.Max(0, ClientSize.Height - StatusHeight));

        _screen.InvalidateVisual();
    }

    private void UpdateSharpMinimum()
    {
        Size minimum = _screen.SharpMinimum;
        // Sharp must have room for 1x in both the fixed sizing area and the actual viewport.
        double chromeScale = Math.Max(1, _settings.Scale);
        MinWidth = minimum.Width == 0 ? 0 : Math.Ceiling(minimum.Width + (ActivityWidth * chromeScale) + TitleWidth);
        MinHeight = minimum.Height == 0 ? 0 : Math.Ceiling(minimum.Height + StatusHeight * chromeScale);
        if (WindowState != WindowState.Normal) { return; }
        if (ClientSize.Width < MinWidth) { Width = MinWidth; }
        if (ClientSize.Height < MinHeight) { Height = MinHeight; }
    }

    private void ApplyZoom()
    {
        double scale = _settings.Scale;
        ScaleTransform transform = new(scale, scale);

        // The room the status bar's panels opened with was for the zoom before.
        _keysPanel.IsOpen = false;
        _controls.ClosePanels();
        _paneZoom.LayoutTransform = transform;
        _activityZoom.LayoutTransform = transform;
        _statusZoom.LayoutTransform = transform;
        _titleZoom.LayoutTransform = transform;
        _overlayZoom.LayoutTransform = transform;
        _offZoom.LayoutTransform = transform;
        _crashZoom.LayoutTransform = transform;
        _zoomChoice.SelectedIndex = DesktopSettings.Zooms.IndexOf(_settings.Zoom);
        _zoomChoice.Text = $"{_settings.Zoom}%";

        // The cheat sheet beside the picture takes more or less of the window.
        UpdateScreenArea();
    }

    private void OnZoomKey(object? sender, KeyEventArgs e)
    {
        // Ctrl+Shift+E moves the keyboard from the screen to the pane and back, as it does between VS Code's editor
        // and its side bar, so the keyboard alone can reach the pane while the machine has it.
        if (e.Key == Key.E && e.AppModifiers == (KeyModifiers.Control | KeyModifiers.Shift))
        {
            if (FocusManager?.GetFocusedElement() == _screen)
            {
                FocusPane();
            }
            else
            {
                _keysPanel.IsOpen = false;
                _controls.ClosePanels();
                _screen.Focus();
            }

            e.Handled = true;
            return;
        }

        // Ctrl+P is a key of the machines', so Go To takes VS Code's other one, also while the screen has the keyboard.
        if (e.Key == Key.P && e.AppModifiers == (KeyModifiers.Control | KeyModifiers.Shift))
        {
            _ = GoToAsync();
            e.Handled = true;
            return;
        }

        if (e.Key is Key.S or Key.L && e.AppModifiers == (KeyModifiers.Control | KeyModifiers.Shift) && _session.KeepsMachines && TakesCommands)
        {
            if (e.Key == Key.S) { _machinePane.SaveState(); }
            else { _ = _machinePane.LoadState(); }
            e.Handled = true;
            return;
        }

        // The next disk of a launcher's game on several. In any other the machine has the keys.
        if (_leave is not null && e.Key == Key.D && e.AppModifiers == (KeyModifiers.Control | KeyModifiers.Shift))
        {
            // Held down, it repeats, which would go through the disks.
            if (_diskKeyDown || _machinePane.NextDisk())
            {
                _diskKeyDown = true;
                e.Handled = true;
                return;
            }
        }

        // Alt+F4 leaves a launcher's game, also on a machine that is given the PC's own keys, which would take it. In the
        // app's own window it is that machine's.
        if (_leave is not null && e.Key == Key.F4 && e.AppModifiers == KeyModifiers.Alt)
        {
            e.Handled = true;
            Close();
            return;
        }

        // A Mac's own keys for it are Control+Command+F.
        if ((e.Key == Key.Enter && e.AppModifiers == KeyModifiers.Alt)
            || (e.Key == Key.F && e.KeyModifiers == (KeyModifiers.Meta | KeyModifiers.Control) && AppKeys.IsMac))
        {
            ToggleFullScreen();
            e.Handled = true;
            return;
        }

        // The screen's keys are the machine's, but for those with a Mac's Command, which no machine gets.
        bool isCommand = AppKeys.IsMac && e.KeyModifiers.HasFlag(KeyModifiers.Meta);
        if (FocusManager?.GetFocusedElement() == _screen && !isCommand) { return; }
        if (_settings.ZoomFor(e.Key, e.AppModifiers) is not { } zoom) { return; }
        ZoomTo(zoom);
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
        if ((e.AppModifiers & KeyModifiers.Control) == 0 || e.Delta.Y == 0) { return; }
        ZoomTo(_settings.NextZoom(larger: e.Delta.Y > 0));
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
        bar.Children.AddRange([_machineButton, _libraryButton, _mediaButton, _settingsButton, _driveBar, new Panel()]);
        _activityZoom.Child = bar;
        _activityZoom.VerticalAlignment = VerticalAlignment.Stretch;
        return new Border { Child = _activityZoom, BorderThickness = new Thickness(0, 0, 1, 0) }
            .Themed(Border.BackgroundProperty, Palette.ActivityBar)
            .Themed(Border.BorderBrushProperty, Palette.Border);
    }

    // A view of the side pane: its title in capitals, 35 pixels tall as VS Code's side bar title is, over its sections.
    // The machine's has none, as the machine's name is at its top. A button can be at the title's right.
    private static Control SideView(string? title, Control content, Control? action = null)
    {
        if (title is null) { return content; }
        TextBlock caption = new TextBlock
        {
            Text = title.ToUpperInvariant(),
            FontSize = 11,
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(20, 0, 8, 0),
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        DockPanel row = new() { Margin = new Thickness(0, 0, 12, 0) };
        if (action is not null)
        {
            DockPanel.SetDock(action, Dock.Right);
            row.Children.Add(action);
        }

        row.Children.Add(caption);
        Border header = new() { Height = 35, Child = row };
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

        // Any whole percentage can be typed, and takes effect with Enter or on leaving the box; what isn't one goes back.
        _zoomChoice.IsEditable = true;
        _zoomChoice.TemplateApplied += (_, e) =>
        {
            // The theme's box puts its text at the top.
            if (e.NameScope.Find<TextBox>("PART_EditableTextBox") is not { } box) { return; }
            box.MinHeight = 0;
            box.VerticalAlignment = VerticalAlignment.Stretch;
            box.VerticalContentAlignment = VerticalAlignment.Center;
        };

        void Take(bool typed)
        {
            if (typed && DesktopSettings.ReadZoom(_zoomChoice.Text) is { } zoom) { ZoomTo(zoom); }
            _zoomChoice.Text = $"{_settings.Zoom}%";
        }

        // One picked is taken as the list closes, not as it is selected: typing selects one too, as 175% with its 1
        // deleted is 75%.
        _zoomChoice.DropDownClosed += (_, _) => Take(typed: true);
        _zoomChoice.LostFocus += (_, _) => Take(typed: true);
        _zoomChoice.AddHandler(
            KeyDownEvent,
            (_, e) =>
            {
                if (_zoomChoice.IsDropDownOpen || e.Key is not (Key.Enter or Key.Escape)) { return; }
                Take(typed: e.Key == Key.Enter);
                e.Handled = true;
            },
            RoutingStrategies.Tunnel);

        appearance.Children.Add(Options.Row("Zoom", _zoomChoice, $"Pick a size, or type one from {DesktopSettings.MinimumZoom}% to {DesktopSettings.MaximumZoom}%"));
        appearance.Children.Add(Options.Hint(AppKeys.Say("Ctrl+Mouse Wheel also zooms.")));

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

        if (OperatingSystem.IsWindows())
        {
            ComboBox latency = Options.Choice(["On", "Off"], _settings.LowLatency ? 0 : 1);
            latency.SelectionChanged += (_, _) =>
            {
                _settings.LowLatency = latency.SelectedIndex == 0;
                _settings.Save();
            };

            appearance.Children.Add(Options.Row(
                "Low-latency drawing",
                latency,
                "Sends pictures to the display more directly. Can make a G-Sync or other variable refresh display flicker. Takes effect the next time Retrocore starts."));
        }

        return new ScrollViewer
        {
            Content = new StackPanel
            {
                Children =
                {
                    new ViewSection("Appearance", appearance),
                    new ViewSection("Sound and Controllers", InputSettings()),
                    new ViewSection("Speed", _controls.SpeedSettings()),
                    new ViewSection("Media", MediaSettings()) { IsVisible = _session.KeepsMachines },
                    new ViewSection("Libraries", LibrarySettings()) { IsVisible = _session.KeepsMachines },
                    new ViewSection("ROMs", RomSettings()) { IsVisible = _session.KeepsMachines },
                    new ViewSection("Launchers", new LauncherSettings(this, _session))
                    {
                        IsVisible = _session.KeepsMachines
                    },
                    new ViewSection("About Retrocore", AboutSettings()),
                }
            },
            HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
        };
    }

    // What the app is and where to read more, a newer version of it, and how often to look for one.
    private AboutCard AboutSettings()
    {
        ComboBox checks = Options.Choice(["Never", "Daily", "Weekly"], (int)_settings.UpdateChecks);
        checks.Width = 110;
        AutomationProperties.SetName(checks, "Automatically check");
        ToolTip.SetTip(checks, "How often to look for a newer version");
        checks.SelectionChanged += (_, _) =>
        {
            _settings.UpdateChecks = (UpdateChecks)checks.SelectedIndex;
            _settings.Save();
        };

        return new AboutCard(
            new UpdateView(_updates, isPanel: false, KeepsFromRestart, RestartToUpdate),
            _updates.State == UpdateState.NotInstalled ? null : checks);
    }

    // The status bar's note of a newer version, and its panel.
    private void BuildUpdate()
    {
        UpdateView view = new(_updates, isPanel: true, KeepsFromRestart, RestartToUpdate)
        {
            Margin = new Thickness(12, 10)
        };

        view.Done += (_, _) => _updatePanel.IsOpen = false;
        _updatePanel.SetContent(view);
        _updatePanel.Opened += (_, _) => _updateStatus.Down = true;
        _updatePanel.Closed += (_, _) =>
        {
            _updateStatus.Down = false;
            _screen.Focus();
        };

        _updates.Changed += (_, _) => ShowNote();
        ShowNote();

        void ShowNote()
        {
            _updateStatus.IsVisible = _updates.IsNoted;
            if (!_updates.IsNoted) { _updatePanel.IsOpen = false; }
            _updateText.Text = _updates.State switch
            {
                UpdateState.Downloading => "Downloading update",
                UpdateState.Ready => "Update ready",
                _ => "Update available"
            };
        }
    }

    // Installing closes other copies of the app without asking, and a machine that runs would lose what it is doing. A
    // window that would ask something as it closes could stay open, and the app with it.
    private string? KeepsFromRestart()
    {
        if (_session.Running) { return "Stop the machine first."; }
        if (_closing || _machinePane.Busy) { return "Finish what the machine asks first."; }
        if (_basic is { IsUnsaved: true }) { return "Close the BASIC window first."; }
        if (_mediaLibrary is { AsksToClose: true }) { return "Close the Media Library first."; }
        if (_explorer is { AsksToClose: true }) { return "Close the image explorer first."; }
        return AppUpdates.IsOpenElsewhere() ? "Close the other window first." : null;
    }

    private void RestartToUpdate()
    {
        Close();

        // It may ask something first, and closes once that is answered.
        _updates.InstallsOnExit = !IsVisible || _closing || _historyClose.Pending;
    }

    // How loud every machine is, which the status bar's volume is too, and whether they read game controllers.
    private StackPanel InputSettings()
    {
        StackPanel input = new() { Margin = new Thickness(0, 2, 0, 8) };
        TextBlock percent = new TextBlock
        {
            VerticalAlignment = VerticalAlignment.Center,
            FontSize = 13,
            MinWidth = 40,
            Margin = new Thickness(6, 0, 0, 0),
        }.Themed(TextBlock.ForegroundProperty, Palette.Text);

        Slider volume = new()
        {
            Maximum = 100,
            Value = _settings.Volume,
            TickFrequency = 1,
            IsSnapToTickEnabled = true,
            Width = Options.Width,
            MinHeight = 0,
        };

        AutomationProperties.SetName(volume, "Volume");
        percent.Text = $"{_settings.Volume}%";
        volume.ValueChanged += (_, _) =>
        {
            percent.Text = $"{(int)volume.Value}%";
            if ((int)volume.Value != _settings.Volume) { _controls.SetVolume((int)volume.Value); }
        };

        // The status bar's changes it too.
        _settings.VolumeChanged += (_, _) => volume.Value = _settings.Volume;
        input.Children.Add(Options.Row(
            "Volume",
            new StackPanel { Orientation = Orientation.Horizontal, Children = { volume, percent } },
            "How loud every machine is"));

        ComboBox controllers = Options.Choice(["On", "Off"], _settings.Controllers ? 0 : 1);
        controllers.SelectionChanged += (_, _) =>
        {
            _settings.Controllers = controllers.SelectedIndex == 0;
            _settings.Save();
        };

        input.Children.Add(Options.Row(
            "Controllers",
            controllers,
            "Game controllers are the machine's joysticks. A change applies the next time a machine starts."));

        ComboBox place = Options.Choice(["On", "Off"], _settings.KeepPlace ? 0 : 1);
        place.SelectionChanged += (_, _) =>
        {
            _settings.KeepPlace = place.SelectedIndex == 0;
            _settings.Save();
        };

        input.Children.Add(Options.Row(
            "Carry on",
            place,
            "A machine that is running when you close it carries on from there when you open it again. Off, it waits for Start."));

        return input;
    }

    // The libraries of disks and tapes that Insert lists, and whether machines save in them or to copies of their own.
    private StackPanel LibrarySettings()
    {
        TextBlock note = Options.Note("");
        FolderList list = new("Libraries", "Add a folder of disks and tapes, or a .zip file of one, where it is.")
        {
            AddLabel = "Add Library..."
        };

        Dictionary<string, MediaLibrary> changeable = [];
        int asked = 0;

        list.Add = () => _ = AddLibraryFolder();
        list.Open = folder => _ = OpenFolder(LibraryPack.IsPack(folder.Path) ? Path.GetDirectoryName(folder.Path) ?? "" : folder.Path);
        list.Remove = folder => Change(() => LibraryFolders.Remove(RetrocorePlaces.Current, folder.Path));
        list.Choice = folder => changeable.TryGetValue(folder.Path, out MediaLibrary? library)
            ? library.Archive
                ? new(Icon: null, "Make Shared", () => Change(() => LibraryFolders.SetArchive(library, archive: false)))
                : new(Icon: null, "Make Archive", () => Change(() => LibraryFolders.SetArchive(library, archive: true)))
            : null;

        StackPanel libraries = new() { Margin = new Thickness(0, 2, 0, 8), Children = { note, list } };
        libraries.AttachedToVisualTree += (_, _) => Show();
        LibrariesChanged += Show;
        return libraries;

        async void Show()
        {
            // Only what was asked for last shows, as an earlier look can take longer.
            int mine = ++asked;
            (List<FolderItem> items, Dictionary<string, MediaLibrary> found, List<string> problems) = await Task.Run(Find);
            if (mine != asked) { return; }
            changeable = found;
            note.Text = problems.Count != 0
                ? string.Join(" ", problems)
                : "Insert on a drive lists the disks and tapes in these. An archive's disks never change: a "
                    + "machine saves its own copy. A shared library's disks are saved in place.";

            list.Show(items);
        }

        // The rows, and the libraries that can become an archive or shared. It looks at each folder, so it runs off the
        // window's thread.
        static (List<FolderItem> Items, Dictionary<string, MediaLibrary> Changeable, List<string> Problems) Find()
        {
            List<string> problems = [];
            List<MediaLibrary> unused = [];
            RetrocorePlaces places = RetrocorePlaces.Current;
            List<MediaLibrary> found = MediaLibrary.Find(places, problems, unused);
            Locations locations;
            try
            {
                locations = Locations.Load(places.LocationsFile);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                locations = new();
            }

            Dictionary<string, MediaLibrary> changeable = [];
            List<FolderItem> items = [];
            foreach (MediaLibrary library in found)
            {
                bool fixedKind = LibraryFolders.IsReadOnly(library.Root);
                if (!fixedKind) { changeable[library.Root] = library; }
                string kind = library.Zip is not null ? "pack" : library.Archive ? "archive" : fixedKind ? "read-only" : "shared";
                items.Add(Item(library, kind));
            }

            // One whose name another has, or that is not there now, as on a drive that is offline, can still be taken off.
            items.AddRange(unused.Select(library => Item(library, "not used")));
            items.AddRange(locations.Libraries
                .Where(library => !found.Concat(unused).Any(other => LibraryFolders.IsAt(library.Path, other.Place)))
                .Select(library => new FolderItem(library.Path, Missing: true, Note: File.Exists(library.Path) ? "can't be used" : "unavailable")));

            return (items, changeable, problems);

            FolderItem Item(MediaLibrary library, string kind)
            {
                FolderItem item = new(library.Place, IsDefault: !LibraryFolders.IsListed(locations, library.Place));
                return item with { Note = library.Name == item.Name ? kind : $"{library.Name}, {kind}" };
            }
        }

        void Change(Action change)
        {
            try
            {
                change();
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException or InvalidOperationException)
            {
                Notify($"Could not change the library: {exception.Message}");
            }

            LibrariesChanged?.Invoke();
        }
    }

    // The way to the ROM library, whose window has the places ROMs come from.
    private StackPanel RomSettings()
    {
        FlatButton open = FlatButton.Text("Open ROM Library...", primary: false, "Show ROM sets, the ROMs in them, and where ROMs come from");
        open.HorizontalAlignment = HorizontalAlignment.Left;
        open.Margin = new Thickness(20, 4, 12, 4);
        open.Click += (_, _) => ShowRomLibrary();
        return new() { Margin = new Thickness(0, 2, 0, 8), Children = { open } };
    }

    /// <summary>
    ///  Asks for a folder.
    /// </summary>
    /// <param name="title">What it is for.</param>
    /// <returns>Its path, or null for none.</returns>
    internal async Task<string?> PickFolder(string title)
    {
        IReadOnlyList<IStorageFolder> folders = await StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
        {
            Title = title,
            AllowMultiple = false,
        });

        return folders.Count == 0 ? null : folders[0].TryGetLocalPath();
    }

    /// <summary>
    ///  Opens the page that shows the printers' fonts, in the browser. The fonts are beside it, in local data.
    /// </summary>
    /// <returns>A task that completes once the browser has it.</returns>
    internal async Task OpenPrinterFonts()
    {
        string page = Path.Join(PrinterFontsFolder, PrinterFontPage.FileName);
        try
        {
            // Another version of the app may have written them, so once in each run. A second click waits for the first.
            if (_fontsWritten is null or { IsFaulted: true })
            {
                _fontsWritten = Task.Run(() => PrinterFontPage.WriteAll(PrinterFontsFolder));
            }

            await _fontsWritten;
            if (!await Launcher.LaunchFileInfoAsync(new(page)))
            {
                Notify($"Nothing here opens web pages. The printers' fonts are in {PrinterFontsFolder}.");
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Notify($"Could not write the printers' fonts in {PrinterFontsFolder}: {exception.Message}");
        }
    }

    private static string PrinterFontsFolder => Path.Join(RetrocorePlaces.Current.LocalData, "Printer Fonts");

    /// <summary>
    ///  Opens a folder in the system's file manager.
    /// </summary>
    /// <param name="folder">The folder.</param>
    /// <param name="make">Whether to make it first.</param>
    /// <returns>When it is open, or has been said not to.</returns>
    internal async Task OpenFolder(string folder, bool make = false)
    {
        try
        {
            if (make) { Directory.CreateDirectory(folder); }
            DirectoryInfo info = new(folder);
            if (!info.Exists)
            {
                Notify($"{folder} is not there.");
                return;
            }

            if (!await Launcher.LaunchDirectoryInfoAsync(info)) { Notify($"Could not open {folder}."); }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Notify($"Could not open {folder}: {exception.Message}");
        }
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

    // An off machine's screen: what it is, and how to start it or find another, as the panel shows a session that
    // ended with Restart and Start Machine.
    private void BuildOff()
    {
        FlatButton start = FlatButton.Text("Start This Machine", primary: true, wrap: true);
        FlatButton other = FlatButton.Text("Machine Library", primary: false, "Pick another machine, or make a new one", wrap: true);
        other.IsVisible = _session.KeepsMachines;
        start.Focusable = other.Focusable = true;
        start.Click += (_, _) =>
        {
            try
            {
                _session.Start();
                _screen.Focus();
            }
            catch (Exception exception) when (MachineSession.IsRefusal(exception))
            {
                Notify(exception.Message);
            }
        };

        other.Click += (_, _) => Reveal(PaneView.Library);

        _offText.MaxWidth = 380;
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
            _crashTitle.Text = $"{_session.Name} has crashed";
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

        // A Mac's window has a much rounder corner than Windows', which the last icon would otherwise sit in.
        if (AppKeys.IsMac) { right.Margin = new Thickness(0, 0, 8, 0); }

        right.Children.Add(_keys);
        right.Children.Add(_updateStatus);
        right.Children.Add(_updatePanel);
        right.Children.Add(_controls);
        right.Children.Add(_basicStatus);
        right.Children.Add(_titleStatus);
        right.Children.Add(_keyboardStatus);
        right.Children.Add(_keysPanel);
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
            if (!_keysPanel.IsOpen && !_updatePanel.IsOpen) { _screen.Focus(); }
        };

        return item;
    }

    /// <summary>
    ///  Gets the panel of the machine's keys.
    /// </summary>
    internal KeysPanel Keys => _keysPanel;

    /// <summary>
    ///  Opens the machine's keys over the status bar, or closes them.
    /// </summary>
    internal void ShowKeys() => _keysPanel.Toggle(PanelRoom);

    /// <summary>
    ///  Gets the height a panel over the status bar has, before the window's zoom.
    /// </summary>
    internal double PanelRoom => (_body.Bounds.Height / _settings.Scale) - 8;

    /// <summary>
    ///  Gets the status bar's controls of the machine.
    /// </summary>
    internal MachineControls Controls => _controls;

    private FlatButton KeyItem(string label, string tip, Action press) => StatusItem(new TextBlock
    {
        Text = label
    }, tip, () =>
    {
        _machinePane.StopTyping();
        press();
    });

    // Pasting takes over from a load command being typed, as typing does.
    private void Paste(bool fast)
    {
        _machinePane.StopTyping();
        _ = _screen.PasteAsync(fast);
    }

    /// <summary>
    ///  Pastes in the box being typed in, or else in the machine, as the menu bar's Paste does.
    /// </summary>
    /// <param name="fast">Whether the machine takes the text as fast as it can.</param>
    internal void PasteFocused(bool fast)
    {
        if (FocusManager?.GetFocusedElement() is TextBox box) { box.Paste(); }
        else if (TakesCommands) { Paste(fast); }
    }

    /// <summary>
    ///  Copies what is selected in the box or the text that has the keyboard, or else the text on the machine's screen.
    /// </summary>
    internal void CopyFocused()
    {
        switch (FocusManager?.GetFocusedElement())
        {
            case TextBox box:
                box.Copy();
                break;
            case SelectableTextBlock { SelectedText.Length: > 0 } text:
                text.Copy();
                break;
            default:
                _ = CopyText();
                break;
        }
    }

    /// <summary>
    ///  Gets whether the menu bar's commands can act: not while a dialog waits for an answer, or closing waits on the
    ///  machine's history, when the window's own buttons can't be reached either.
    /// </summary>
    internal bool TakesCommands => !Asking && _root.IsEnabled;

    /// <summary>
    ///  Shows the settings, which have what the app is at their end.
    /// </summary>
    internal void ShowSettings() => Reveal(PaneView.Settings);

    /// <summary>
    ///  Starts the machine, or stops it when it runs.
    /// </summary>
    internal void StartOrStop()
    {
        if (_session.Running) { _ = _machinePane.PowerOff(); }
        else { _machinePane.PowerOn(); }
    }

    /// <summary>
    ///  Resets the machine, as Ctrl+F12 does.
    /// </summary>
    internal void ResetMachine()
    {
        if (_session.Running) { _session.Host.Reset(); }
    }

    /// <summary>
    ///  Zooms the app as a key pressed with Ctrl does.
    /// </summary>
    /// <param name="key">The key, such as <see cref="Key.OemPlus"/>.</param>
    internal void ZoomBy(Key key)
    {
        if (_settings.ZoomFor(key, KeyModifiers.Control) is { } zoom) { ZoomTo(zoom); }
    }

    /// <summary>
    ///  Gets what the menu bar's Machine menu can do now.
    /// </summary>
    internal (bool Running, bool Paused, bool Prints, bool HasBasic) MenuState =>
        (_session.Running, _session.Host.Paused, _session.Host.PagePrinters.Count != 0, _session.Host.HasBasic);

    // The display a machine with more than one shows, as the 128's monitor switch picks it.
    private static string ShownLabel(MachineHost host) => $"Display: {host.Displays[host.ShownDisplay]}";

    // The Joystick button's label: the port the arrow keys and numeric keypad drive, or off.
    private string JoystickLabel() => _screen.JoystickPort == 0
        ? "Joystick: off"
        : $"Joystick: {PortName(_screen.JoystickPort)}";

    // What a machine calls a joystick port: the Atari ST's second is its port 0, which the mouse is in, and a Color
    // Computer's and a Dragon's are the right and the left.
    private string PortName(int port) => _session.Host.KeyMapName switch
    {
        "coco" or "dragon" => port == 1 ? "right" : "left",
        "atarist" when port == 2 => "port 0",
        "vic20" => "on",
        _ => $"port {port}"
    };

    // The machine's keys: those a PC's keyboard lacks are the keys panel's buttons, and the status bar has only what
    // shows a setting, or opens a window.
    private void BuildKeys(MachineHost host)
    {
        _keys.Children.Clear();
        List<PanelKey> keys = [];
        string machine = host.KeyMapName;
        void Press(string label, string tip, Action press) => keys.Add(new(label, tip, () =>
        {
            _machinePane.StopTyping();
            press();
        }));

        void Code(string label, int code, string tip) => Press(label, tip, () => host.Key(code));
        void Lock(string label, int code, string tip) => _keys.Children.Add(KeyItem(label, tip, () => host.Key(code)));

        switch (machine)
        {
            case "trs80-model2":
                Code("Hold", 0, "Hold");
                Code("F1", 1, "F1");
                Code("F2", 2, "F2");
                break;
            case "trs80-model100":
                Code("Label", 136, "Toggle function key labels");
                Code("Print", 137, "Print screen");
                Code("Paste", 138, "Paste from Model 100 buffer");
                Code("Break", 140, "Send BREAK");
                Code("Grph", 141, "Hold GRPH for the next key");
                Code("Code", 142, "Hold CODE for the next key");
                Code("Num", 143, "Hold NUM keypad for the next key");
                break;
            case "apple2gs":
                Press("Control Panel", "Open the Control Panel (Open Apple-Control-Esc)",
                    () => _screen.TapHeldKeys(AdbKeyboard.Command, AdbKeyboard.Control, AdbKeyboard.Escape));

                break;
            case "apple1":
                Press("Clear Screen", "Clear screen", host.ClearScreen);
                break;
            case "altair":
            case "imsai":
                if (host.CanClearScreen) { Press("Clear Screen", "Clear screen (^Z)", host.ClearScreen); }
                _keys.Children.Add(KeyItem("Front Panel", "Open the front panel's window", () => ShowFrontPanel()));
                break;
            case "sol":
                Code("Mode", 0x80, "MODE SELECT ($80)");
                Code("Clear", 0x8B, "CLEAR ($8B)");
                Code("Home", 0x8E, "HOME ($8E)");
                Code("Load", 0x8C, "LOAD ($8C)");
                Code("LF", 0x0A, "LINE FEED ($0A)");
                Code("Break", (int)SolKey.Break, "BREAK (spacing pulse on serial line)");
                Lock("Local", (int)SolKey.Local, "Toggle LOCAL loopback");
                Lock("Upper Case", (int)SolKey.UpperCase, "Toggle UPPER CASE");
                Lock("Shift Lock", (int)SolKey.ShiftLock, "Engage SHIFT LOCK");
                _keys.Children.Add(KeyItem("Keyboard", "Open the Sol capacitive keyboard window", () => ShowSolKeyboard()));
                break;
            case "osi400":
                Press("Clear Screen", "Clear screen (^Z)", host.ClearScreen);
                break;
            case "pet":
                Code("Clr", 147, "Clear screen");
                break;
            case "vic20":
            case "c64":
                Code("Restore", 256, "Restore (NMI)");
                Code("Stop+Restore", 257, "Run/Stop + Restore (warm reset)");
                Code("Clr", 147, "Clear screen");
                Code("C= Shift", 258, "Switch character set (Shift+Commodore)");
                break;
            case "c128":
                Code("Restore", 256, "Restore (NMI)");
                Code("Stop+Restore", 257, "Run/Stop + Restore (warm reset)");
                Code("ESC", 268, "The 128's ESC key");
                Code("Help", 260, "Help");
                Code("Alt", 276, "The 128's ALT key");
                Code("Line Feed", 271, "Line Feed");
                Code("No Scroll", 283, "No Scroll, which pauses the screen");
                Code("Clr", 147, "Clear screen");
                Code("C= Shift", 258, "Switch character set (Shift+Commodore)");
                Lock("Caps Lock", 284, "CAPS LOCK, a locking key");
                Lock("40/80", 285, "40/80 DISPLAY, a locking key read at reset");
                TextBlock shown = new() { Text = ShownLabel(host) };
                _keys.Children.Add(StatusItem(shown, "Switch the monitor between the 40-column and 80-column screens", () =>
                {
                    host.ShownDisplay = (host.ShownDisplay + 1) % host.Displays.Count;
                    shown.Text = ShownLabel(host);
                }));

                break;
            case "atari800":
                Code("System Reset", 0xF4, "System Reset (warm reset)");
                break;
            case "msx":
                Code("Stop", 0x8B, "STOP, which pauses a BASIC program");
                Code("Select", 24, "SELECT");
                Code("Cls", 12, "CLS, which clears the screen");
                break;
            case "spectrum":
                Code("Break", 3, "BREAK, which stops a BASIC program");
                Code("Edit", 27, "EDIT, which brings a line down to change");
                Code("Extend Mode", 0x8B, "EXTEND MODE, for the words above and below the keys");
                Code("Graphics", 0x88, "GRAPHICS, for the shapes on the digits, on and off");
                Code("Caps Lock", 0x81, "CAPS LOCK, on and off");
                break;
            case "zx81":
                Code("Break", 3, "BREAK, the SPACE key, which stops a BASIC program");
                Code("Edit", 27, "EDIT, which brings a line down to change");
                if (host.Model == "Sinclair ZX80")
                {
                    Code("Home", 0x80, "HOME, which moves the line cursor to the start");
                    break;
                }

                Code("Function", 0x81, "FUNCTION, for the words below the keys");
                Code("Graphics", 0x80, "GRAPHICS, for the shapes on the keys, on and off");
                break;
            case "jupiterace":
                Code("Break", 3, "BREAK, which stops a word");
                Code("Delete Line", 0x80, "DELETE LINE, which clears the line being typed");
                Code("Inverse Video", 0x82, "INVERSE VIDEO, on and off");
                Code("Graphics", 0x83, "GRAPHICS, for the shapes on the digits, on and off");
                Code("Caps Lock", 0x81, "CAPS LOCK, on and off");
                break;
            case "cpc":
                Code("Esc", 27, "ESC, which pauses a BASIC program, and breaks it when pressed again");
                Code("Copy", 0x8A, "COPY, which copies the character at the copy cursor");
                Code("Enter", 0x8B, "The small ENTER key");
                Code("Caps Lock", 0x8C, "CAPS LOCK, on and off");
                break;
        }

        if (host.HasKeyJoystick) { _keys.Children.Add(JoystickItem(host.KeyJoystickPorts)); }

        Press(
            machine switch
            {
                "apple2" or "apple2gs" or "apple3" => "Ctrl-Reset",
                "alto" => "Boot",
                "bbc" => "Break",
                "atari800" => "Power",
                "ti99-4a" => "Power Cycle",
                _ => "Reset",
            },
            AppKeys.NameKeys(machine is "ibmpc" or "pcjr" or "tandy1000" ? "Ctrl+F12" : "Ctrl+F12 or Ctrl+Break", AppKeys.IsMac),
            host.Reset);

        _keysPanel.Show(host.Name, KeyShortcuts.For(machine, host.Model, host.HoldsKeys), keys);
    }

    // The joystick on the keys: off, the port most games read, then the other.
    private FlatButton JoystickItem(IReadOnlyList<int> ports)
    {
        TextBlock joystick = new() { Text = JoystickLabel() };
        string tip = $"Cycle keyboard joystick: off, {string.Join(", ", ports.Select(PortName))}. "
            + "The arrow keys or numpad move; Ctrl or numpad 0, 5, or Enter fires. "
            + "Game controllers work without this.";

        return StatusItem(joystick, tip, () =>
        {
            // Off is port 0, at -1 in the list, so the first follows it, and off follows the last.
            int next = ports.ToList().IndexOf(_screen.JoystickPort) + 1;
            _screen.JoystickPort = next < ports.Count ? ports[next] : 0;
            joystick.Text = JoystickLabel();
        });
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
        FollowDrive(host, snapshot.Devices);
        ShowActiveDrive();
        _controls.Refresh();
        bool running = host.Running;
        FollowTitle(snapshot, running);
        _offZoom.IsVisible = !running && !_launching && !_session.AwaitsGame;
        ShowCrash(host);
        _machinePane.TypeLoad();
        _keys.IsVisible = running;
        _keysPanel.CanPress = running;
        string hostName = _session.Name;
        _offText.Text = $"{hostName} is off.";

        string state = !running ? "off" : host.Stopped is not null ? $"crashed: press {AppKeys.NameKeys("Ctrl+F12", AppKeys.IsMac)}" : host.Paused ? "paused" : "running";
        List<string> parts = [hostName, state];
        if (running && !host.Paused)
        {
            parts.Add($"{host.MeasuredHertz / 1_000_000:0.00} MHz");
            if (snapshot.TapeSpeedFellBack) { parts.Add("tape: Fast (Skip not supported)"); }
            else if (snapshot.TapeRecentlySkipped) { parts.Add("last tape: Skip"); }
            if (snapshot.DiskSpeedFellBack) { parts.Add("disk: Fast (Skip not supported)"); }
            else if (snapshot.DiskRecentlySkipped) { parts.Add("last disk: Skip"); }
            if (host.Accelerated) { parts.Add("fast pacing"); }
            parts.Add($"{_screen.Stats.FramesPerSecond} fps");
            if (snapshot.Devices.FirstOrDefault(drive => drive.Activity != DeviceActivity.Idle) is { } busy)
            {
                parts.Add($"{busy.Info.Name}: {busy.Activity.ToString().ToLowerInvariant()}");
            }

            if (host.HasKoalaPad)
            {
                parts.Add("KoalaPad");
            }
            else if (host.MouseSlot is > 0 and var slot)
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

        if (_basic is { IsUnsaved: true } basic)
        {
            // The editor asks, and then this window closes if it did.
            e.Cancel = true;
            basic.CloseThen(Close);
            return;
        }

        _machinePane.Hold();
        _session.SaveLaunched();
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
            if (!await _machinePane.ReleaseMedia("closing", keeping: true))
            {
                _updates.InstallsOnExit = false;
                return;
            }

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
            _updates.InstallsOnExit = false;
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
        _updates.InstallsOnExit = false;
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
        _leave?.Dispose();
        base.OnClosed(e);
    }
}