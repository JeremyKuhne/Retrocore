// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.CompilerServices;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  The media window: the files of disk images, of whatever computer, beside those of local folders. It has the places
///  to open on the left, two panes of tabs, a preview of the selected file under them, and copies files out of images.
/// </summary>
/// <remarks>
///  <para>
///   Images are read whole as they open and never written. A machine's disk is shown as it was when it was read, the
///   machine's writes to it included; Read Again shows it as it is now.
///  </para>
/// </remarks>
internal sealed class MediaWindow : Window
{
    // As much of a preview as is shown: laying out more takes longer than anyone waits for a glance.
    private const int LongestPreview = 256 * 1024;

    private static readonly FontFamily s_fixed = new("Cascadia Mono, Consolas, Menlo, DejaVu Sans Mono, monospace");

    // Cancelled as the window closes.
    private readonly CancellationTokenSource _closed = new();
    private readonly MachineSession _session;
    private readonly DesktopSettings _settings;
    private readonly MediaPane _left = new("Left pane");
    private readonly MediaPane _right = new("Right pane");
    private readonly ViewTree _places = new();
    private readonly LayoutTransformControl _zoom = new();
    private readonly Grid _panes = new();
    private readonly GridSplitter _between = new()
    {
        ResizeDirection = GridResizeDirection.Columns, Background = Brushes.Transparent
    };

    private readonly Grid _body = new();
    private readonly GridSplitter _split = new()
    {
        ResizeDirection = GridResizeDirection.Rows, Background = Brushes.Transparent
    };

    private readonly Panel _overlay = new();
    private readonly StackPanel _notifications = new()
    {
        HorizontalAlignment = HorizontalAlignment.Right,
        VerticalAlignment = VerticalAlignment.Bottom,
        Margin = new Thickness(0, 0, 12, 12),
    };

    private readonly TextBox _search = new()
    {
        PlaceholderText = "Search images (Ctrl+Shift+F)",
        Width = 260,
        FontSize = 13,
        MinHeight = 26,
        Height = 26,
        Padding = new Thickness(6, 3),
        CornerRadius = new CornerRadius(2),
        VerticalContentAlignment = VerticalAlignment.Center,
    };

    private readonly CheckBox _contents = new()
    {
        Content = "Contents", FontSize = 12, MinHeight = 0, Margin = new Thickness(8, 0)
    };
    private readonly TextBlock _previewTitle = new() { FontSize = 12, VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBox _preview = new()
    {
        IsReadOnly = true,
        AcceptsReturn = true,
        FontFamily = s_fixed,
        FontSize = 13,
        BorderThickness = new Thickness(0),
        Background = Brushes.Transparent,
        Padding = new Thickness(12, 4),
        TextWrapping = TextWrapping.NoWrap,
    };

    private readonly (FilePreviewKind? Kind, FlatButton Button)[] _forms;
    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromSeconds(1) };
    private MediaPane _active;
    private FilePreviewKind? _form;
    private int _previews;
    private bool _finding;
    private List<(string Label, string Path, string Icon)> _local = [];
    private List<(string Label, string Path, string Icon)> _libraries = [];
    private bool _copying;

    /// <summary>
    ///  Creates the window, at the home folder in both panes.
    /// </summary>
    /// <param name="session">The machine whose drives it shows, and the images opened last.</param>
    /// <param name="settings">The zoom.</param>
    internal MediaWindow(MachineSession session, DesktopSettings settings)
    {
        _session = session;
        _settings = settings;
        _active = _left;
        _left.Active = true;
        Title = "Retrocore Media";
        Width = 1180;
        Height = 780;
        MinWidth = 480;
        MinHeight = 320;
        this.Themed(BackgroundProperty, Palette.Editor);

        foreach (MediaPane pane in new[] { _left, _right })
        {
            pane.Focused += (_, _) => Activate(pane);
            pane.SelectionChanged += (_, _) =>
            {
                if (pane == _active) { ShowPreview(); }
            };

            pane.Failed += (_, message) => Notify(message);
            pane.ImageOpened += (_, path) => OpenedImage(path);
            pane.Viewed += (_, _) =>
            {
                if (_panes.IsVisible) { TogglePreview(); }
            };

            pane.Menu = RowMenu;
            DragDrop.SetAllowDrop(pane, value: true);
            pane.AddHandler(DragDrop.DragOverEvent, (_, e) => e.DragEffects = CanDrop(pane, e.DataTransfer) ? DragDropEffects.Copy : DragDropEffects.None);
            pane.AddHandler(DragDrop.DropEvent, (_, e) => Drop(pane, e.DataTransfer));
        }

        _forms =
        [
            (null, Form("Auto", "Show the file as its type says", kind: null)),
            (FilePreviewKind.Text, Form("Text", "Show the file as text", FilePreviewKind.Text)),
            (FilePreviewKind.Bytes, Form("Hex", "Show the file's bytes", FilePreviewKind.Bytes))
        ];

        _zoom.Child = Layout();
        ApplyZoom();
        Content = new Panel { Children = { _zoom, _overlay, _notifications } };
        AddHandler(KeyDownEvent, OnKey, RoutingStrategies.Tunnel);

        string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        LocalLocation start = new(home.Length == 0 ? Path.GetFullPath(".") : home);
        _left.OpenTab(start);
        _right.OpenTab(start);
        PaintForms();
        ShowPlaces();
        _refresh.Tick += (_, _) => ShowPlaces();
        Opened += (_, _) =>
        {
            _refresh.Start();
            _active.FocusList();
        };

        // The folders and libraries, as they are each time the window comes to the front.
        Activated += (_, _) => FindPlaces();
        Closed += (_, _) =>
        {
            _refresh.Stop();
            _left.Stop();
            _right.Stop();
            _closed.Cancel();
        };
    }

    /// <summary>
    ///  Gets the left pane, for the tour.
    /// </summary>
    internal MediaPane Left => _left;

    /// <summary>
    ///  Gets the right pane, for the tour.
    /// </summary>
    internal MediaPane Right => _right;

    /// <summary>
    ///  Gets the places' tree, for the tour.
    /// </summary>
    internal ViewTree Places => _places;

    /// <summary>
    ///  Gets the preview's text, for the tour.
    /// </summary>
    internal string PreviewText => _preview.Text ?? "";

    /// <summary>
    ///  Gets the messages of the notifications showing now, for the tour.
    /// </summary>
    internal IEnumerable<string?> Notifications => _notifications.Children.Select(AutomationProperties.GetName);

    /// <summary>
    ///  Gets whether a drive's medium can be opened: a disk, as tapes' files are not read yet.
    /// </summary>
    /// <param name="device">The drive.</param>
    /// <returns>Whether it can.</returns>
    internal static bool CanBrowse(DeviceState device) =>
        device.Media is not null && device.Generation is not null && device.Kind is not (DeviceKind.Cartridge or DeviceKind.TapeDrive);

    /// <summary>
    ///  Takes the zoom from the settings.
    /// </summary>
    internal void ApplyZoom() => _zoom.LayoutTransform = new ScaleTransform(_settings.Scale, _settings.Scale);

    private bool TwoPanes => _left.IsVisible && _right.IsVisible;

    private MediaPane Other => _active == _left ? _right : _left;

    /// <summary>
    ///  Opens a local folder or an image in the active pane.
    /// </summary>
    /// <param name="path">Its path.</param>
    internal void OpenPath(string path) => _ = OpenAsync(() => MediaLocation.Of(path), path);

    /// <summary>
    ///  Opens the disk in one of the machine's drives in the active pane.
    /// </summary>
    /// <param name="id">The drive's id.</param>
    internal void OpenDrive(string id)
    {
        string machine = _session.Host.Name;
        _ = OpenAsync(() => ImageLocation.Of(Read()), path: null);

        // The machine is another object each time it stops, so reading again asks the session's.
        MediaImage Read()
        {
            MachineHost host = _session.Host;
            return host.Name == machine
                ? host.DiskImage(id, Read)
                : throw new InvalidDataException($"The machine is not {machine} now.");
        }
    }

    /// <summary>
    ///  Searches the image or folder the active pane shows, and shows what it finds in a tab.
    /// </summary>
    /// <param name="text">The text sought.</param>
    /// <param name="contents">Whether to search what files hold too.</param>
    internal void Search(string text, bool contents)
    {
        if (text.Length == 0) { return; }
        if (_active.Location?.SearchPath is not { } place)
        {
            Notify("A machine's disk cannot be searched. Save it as an image, and search that.", "info");
            return;
        }

        ShowPanes();
        _active.OpenTab(new SearchLocation(text, place, contents));
        _active.FocusList();
    }

    /// <summary>
    ///  Copies the active pane's selected files to the folder the other pane shows, or to one asked for.
    /// </summary>
    /// <param name="ask">Whether to ask for the folder.</param>
    /// <returns>When they are copied.</returns>
    internal async Task CopyOut(bool ask = false)
    {
        MediaPane from = _active;
        MediaPane to = Other;
        IReadOnlyList<MediaItem> items = from.Selected;
        if (_copying || items.Count == 0) { return; }
        if (items.Any(item => item.Volume is null || item.File is null))
        {
            Notify("Only files on an image are copied. Open an image, and select files on it.", "info");
            return;
        }

        bool other = !ask && TwoPanes;
        string? folder = other ? (to.Location as LocalLocation)?.Folder : null;
        if (other && folder is null)
        {
            Notify("Files cannot be copied to an image yet. Show a local folder in the other pane, or use Copy To….", "info");
            return;
        }

        if (folder is null)
        {
            IReadOnlyList<IStorageFolder> picked = await StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
            {
                Title = "Copy To"
            });

            if (picked.Count == 0 || picked[0].TryGetLocalPath() is not { } path) { return; }
            folder = path;
        }

        await CopyTo(items, folder);
        await _left.FolderChanged(folder);
        await _right.FolderChanged(folder);
    }

    /// <summary>
    ///  Shows only the active pane, with the folders of its place in the tree, or both.
    /// </summary>
    internal void ToggleSinglePane()
    {
        ShowPanes();
        bool single = TwoPanes;
        Other.IsVisible = !single;
        _between.IsVisible = !single;
        int hidden = Other == _left ? 0 : 2;
        _panes.ColumnDefinitions[hidden].Width = single ? new GridLength(0) : new GridLength(1, GridUnitType.Star);
        ShowPlaces();
        _active.FocusList();
    }

    /// <summary>
    ///  Gives the preview the panes' room, or gives it back.
    /// </summary>
    internal void TogglePreview()
    {
        bool grow = _panes.IsVisible;
        _panes.IsVisible = !grow;
        _split.IsVisible = !grow;
        _body.RowDefinitions[0].Height = grow ? new GridLength(0) : new GridLength(3, GridUnitType.Star);
        if (grow) { _preview.Focus(); } else { _active.FocusList(); }
    }

    /// <summary>
    ///  Shows the preview in a form.
    /// </summary>
    /// <param name="kind">Text or bytes, or null for what the file's type says.</param>
    internal void ShowAs(FilePreviewKind? kind)
    {
        _form = kind;
        PaintForms();
        ShowPreview();
    }

    private DockPanel Layout()
    {
        FlatButton open = FlatButton.Icon("folder-opened", "Open Image… (Ctrl+O)");
        FlatButton copy = FlatButton.Icon("files", "Copy to the Other Pane (F5)");
        FlatButton panes = FlatButton.Icon("split-horizontal", "One Pane or Two (F9)");
        FlatButton view = FlatButton.Icon("screen-full", "Large Preview (F3)");
        open.Click += (_, _) => _ = PickImage();
        copy.Click += (_, _) => _ = CopyOut();
        panes.Click += (_, _) => ToggleSinglePane();
        view.Click += (_, _) => TogglePreview();
        AutomationProperties.SetName(_search, "Search images");
        ToolTip.SetTip(_contents, "Search what files hold too, as text and BASIC listings");
        _search.KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) { _active.FocusList(); }
            if (e.Key == Key.Enter) { Search(_search.Text?.Trim() ?? "", _contents.IsChecked == true); }
            e.Handled = e.Key is Key.Escape or Key.Enter;
        };

        StackPanel left = new()
        {
            Orientation = Orientation.Horizontal, Spacing = 4, Children = { open, copy, panes, view }
        };

        StackPanel right = new() { Orientation = Orientation.Horizontal, Children = { _contents, _search } };
        DockPanel tools = new() { Height = 38, Margin = new Thickness(10, 0) };
        DockPanel.SetDock(left, Dock.Left);
        DockPanel.SetDock(right, Dock.Right);
        tools.Children.AddRange([left, right, new Panel()]);

        _panes.ColumnDefinitions = ColumnDefinitions.Parse("*,Auto,*");
        _between.Width = 5;
        Grid.SetColumn(_between, 1);
        Grid.SetColumn(_right, 2);
        _panes.Children.AddRange([_left, _between, _right]);

        _previewTitle.Themed(TextBlock.ForegroundProperty, Palette.Text);
        StackPanel forms = new() { Orientation = Orientation.Horizontal, Spacing = 4 };
        forms.Children.AddRange(_forms.Select(form => form.Button));
        DockPanel heading = new() { Height = 30, Margin = new Thickness(12, 0) };
        DockPanel.SetDock(forms, Dock.Right);
        heading.Children.AddRange([forms, _previewTitle]);
        AutomationProperties.SetName(_preview, "Preview");
        ScrollViewer.SetHorizontalScrollBarVisibility(_preview, ScrollBarVisibility.Auto);
        Palette.Alias(
            _preview,
            ("TextControlBackground", Palette.Editor),
            ("TextControlBackgroundPointerOver", Palette.Editor),
            ("TextControlBackgroundFocused", Palette.Editor));

        DockPanel preview = new();
        DockPanel.SetDock(heading, Dock.Top);
        preview.Children.AddRange([heading, _preview]);
        Border previewed = new Border { Child = preview, BorderThickness = new Thickness(0, 1, 0, 0) }
            .Themed(Border.BorderBrushProperty, Palette.Border);

        _body.RowDefinitions = RowDefinitions.Parse("3*,Auto,2*");
        _split.Height = 5;
        Grid.SetRow(_split, 1);
        Grid.SetRow(previewed, 2);
        _body.Children.AddRange([_panes, _split, previewed]);

        Border places = new Border
        {
            Child = new ScrollViewer { Content = _places, Padding = new Thickness(0, 6) },
            BorderThickness = new Thickness(0, 0, 1, 0)
        }.Themed(Border.BackgroundProperty, Palette.SideBar).Themed(Border.BorderBrushProperty, Palette.Border);

        GridSplitter side = new()
        {
            Width = 4, ResizeDirection = GridResizeDirection.Columns, Background = Brushes.Transparent
        };

        Grid middle = new()
        {
            ColumnDefinitions = [new(new GridLength(210))
            {
                MinWidth = 120
            }, new(GridLength.Auto), new(GridLength.Star)]
        };

        Grid.SetColumn(side, 1);
        Grid.SetColumn(_body, 2);
        middle.Children.AddRange([places, side, _body]);

        TextBlock keys = new TextBlock
        {
            Text = "Enter Open   Backspace Up   Tab Other pane   F3 View   F5 Copy   F9 One pane   Ctrl+F Filter   Ctrl+T New tab",
            FontSize = 12,
            Margin = new Thickness(12, 0),
            VerticalAlignment = VerticalAlignment.Center,
            TextTrimming = TextTrimming.CharacterEllipsis,
        }.Themed(TextBlock.ForegroundProperty, Palette.StatusText);

        Border status = new Border { Height = 24, Child = keys, BorderThickness = new Thickness(0, 1, 0, 0) }
            .Themed(Border.BackgroundProperty, Palette.StatusBar)
            .Themed(Border.BorderBrushProperty, Palette.Border);

        DockPanel.SetDock(tools, Dock.Top);
        DockPanel.SetDock(status, Dock.Bottom);
        return new DockPanel { Children = { tools, status, middle } };
    }

    private FlatButton Form(string title, string tip, FilePreviewKind? kind)
    {
        FlatButton button = FlatButton.Text(title, primary: false, tip);
        button.MinWidth = 0;
        button.Height = 22;
        button.Padding = new Thickness(8, 0);
        button.Click += (_, _) => ShowAs(kind);
        return button;
    }

    private void PaintForms()
    {
        foreach ((FilePreviewKind? kind, FlatButton button) in _forms) { button.Down = kind == _form; }
    }

    private void Activate(MediaPane pane)
    {
        if (_active == pane) { return; }
        _active = pane;
        _left.Active = pane == _left;
        _right.Active = pane == _right;
        ShowPlaces();
        ShowPreview();
    }

    private void Notify(string message, string icon = "error") => Notification.Show(_notifications, message, icon);

    // Opens a place in the pane given, or the one active as it is asked for, though another may be by the time it is
    // read. Of several asked for in turn, the last shows, and the others are tabs behind it.
    private async Task OpenAsync(Func<MediaLocation> open, string? path, MediaPane? into = null)
    {
        MediaPane pane = into ?? _active;
        int asked = pane.Ask();
        try
        {
            MediaLocation location = await Task.Run(open);
            if (path is not null && location is ImageLocation) { OpenedImage(Path.GetFullPath(path)); }
            bool last = pane.IsLast(asked);

            // Its pane may have been hidden since. It is then a tab in the other, behind what that one shows.
            if (!pane.IsVisible)
            {
                pane = _active;
                last = false;
            }

            pane.OpenTab(location, last);
            if (!last || pane != _active) { return; }
            ShowPanes();
            pane.FocusList();
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Notify(exception.Message);
        }
    }

    // Gives the panes their room back from the preview.
    private void ShowPanes()
    {
        if (!_panes.IsVisible) { TogglePreview(); }
    }

    private void OpenedImage(string path)
    {
        _session.AddRecentImage(path);
        ShowPlaces();
    }

    private async Task PickImage()
    {
        MediaPane pane = _active;
        IReadOnlyList<IStorageFile> files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open Image",
            AllowMultiple = true,
        });

        foreach (IStorageFile file in files)
        {
            if (file.TryGetLocalPath() is { } path) { await OpenAsync(() => MediaLocation.Of(path), path, pane); }
        }
    }

    // The places on the left. Drawing the same ones again draws nothing, so this runs each second for the drives.
    private void ShowPlaces()
    {
        List<TreeNode> roots = [];
        if (!TwoPanes && _active.Location is not SearchLocation) { roots.Add(Folders()); }
        roots.Add(Section("local", "Local", Nodes("local", _local)));
        if (_libraries.Count != 0) { roots.Add(Section("libraries", "Libraries", Nodes("library", _libraries))); }
        MachineHost host = _session.Host;
        List<TreeNode> drives =
        [
            .. host.DeviceStates()
                .Where(device => CanBrowse(device))
                .Select(device => new TreeNode
                {
                    Id = $"drive/{device.Id}",
                    Label = device.Info.Name,
                    Description = device.Media is { } media ? Path.GetFileName(media.Label) : null,
                    Icon = "device-desktop",
                    RefreshKey = $"{RuntimeHelpers.GetHashCode(host)}",
                    Command = () => OpenDrive(device.Id)
                })
        ];

        if (drives.Count != 0) { roots.Add(Section("machine", host.Name, drives)); }
        List<TreeNode> recent = [.. _session.RecentImages.Select(path => PathNode("recent", Path.GetFileName(path), path, "save"))];
        if (recent.Count != 0) { roots.Add(Section("recent", "Recent", recent)); }
        _places.Show(roots);
    }

    private List<TreeNode> Nodes(string kind, IReadOnlyList<(string Label, string Path, string Icon)> places) =>
        [.. places.Select(place => PathNode(kind, place.Label, place.Path, place.Icon))];

    // Looks for the folders, drives and libraries off the window's thread: a network drive that is gone can take
    // seconds to say so.
    private async void FindPlaces()
    {
        if (_finding) { return; }
        _finding = true;
        (_local, _libraries) = await Task.Run(() => (Local(), Libraries()));
        _finding = false;
        ShowPlaces();
    }

    private static List<(string Label, string Path, string Icon)> Libraries()
    {
        try
        {
            return [.. MediaLibrary.Find(RetrocorePlaces.Current, []).Select(library => (library.Name, library.Root, "library"))];
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            return [];
        }
    }

    private static List<(string Label, string Path, string Icon)> Local()
    {
        List<(string Label, string Path, string Icon)> places = [];
        string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        void Add(string label, string path, string icon = "folder")
        {
            if (path.Length != 0 && places.All(place => place.Path != path) && Directory.Exists(path))
            {
                places.Add((label, path, icon));
            }

        }

        Add("Home", home);
        Add("Desktop", Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory));
        Add("Documents", Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments));
        if (home.Length != 0) { Add("Downloads", Path.Join(home, "Downloads")); }
        foreach (string drive in Environment.GetLogicalDrives())
        {
            // Elsewhere than Windows these are every file system mounted, all under the root.
            if (OperatingSystem.IsWindows() || drive == "/") { Add(drive, drive, "database"); }
        }

        return places;
    }

    // The folders over the active pane's place, down to it, and the folders in it.
    private TreeNode Folders()
    {
        List<MediaItem> inside = [.. (_active.Tab?.Listing?.Items ?? []).Where(item => item.Kind is MediaItemKind.Folder or MediaItemKind.Volume)];
        IReadOnlyList<TreeNode> children =
        [
            .. inside.Select(item => new TreeNode
            {
                Id = $"folder/{_active.Location?.Path}/{item.Name}",
                Label = item.Name,
                Icon = item.Kind == MediaItemKind.Volume ? "database" : "folder",
                RefreshKey = RuntimeHelpers.GetHashCode(item).ToString(System.Globalization.CultureInfo.InvariantCulture),
                Command = () =>
                {
                    ShowPanes();
                    _active.Open(item);
                }
            })
        ];

        for (MediaLocation? at = _active.Location; at is not null; at = at.Parent?.Location)
        {
            MediaLocation here = at;
            string label = here.Parent is { } parent ? parent.Name : here.Title;
            children =
            [
                new TreeNode
                {
                    Id = $"folder/{here.Path}",
                    Label = label,
                    Icon = here == _active.Location ? "folder-opened" : here.Icon,
                    State = children.Count == 0 ? TreeState.None : TreeState.Expanded,
                    Children = children,
                    RefreshKey = RuntimeHelpers.GetHashCode(_active.Location).ToString(System.Globalization.CultureInfo.InvariantCulture),
                    Command = () =>
                    {
                        ShowPanes();
                        if (here != _active.Location) { _active.Go(here); }
                    }
                }

            ];
        }

        return Section("folders", "Folders", children);
    }

    private static TreeNode Section(string id, string label, IReadOnlyList<TreeNode> children) =>
        new() { Id = id, Label = label, State = TreeState.Expanded, Children = children };

    private TreeNode PathNode(string kind, string label, string path, string icon) => new()
    {
        Id = $"{kind}/{path}",
        Label = label,
        Icon = icon,
        Tooltip = Tip.Escape(path),
        Command = () => OpenPath(path)
    };

    // Shows the active pane's first selected file, read off the window's thread. Of several asked for in turn, only the
    // last shows.
    private async void ShowPreview()
    {
        int asked = ++_previews;
        if (!TwoPanes) { ShowPlaces(); }
        IReadOnlyList<MediaItem> selected = _active.Selected;
        if (selected.Count == 0)
        {
            Show("", "");
            return;
        }

        MediaItem item = selected[0];
        string title = selected.Count > 1 ? $"{item.Name}, first of {selected.Count:N0} selected" : item.Name;
        FilePreviewKind? form = _form;
        try
        {
            FilePreview? preview = await Task.Run(() => item.Preview(form));
            if (asked != _previews) { return; }
            string text = preview?.Text ?? "";
            string dialect = preview?.Dialect is { } basic ? $"  ·  {basic}" : "";
            string size = item.Size is { } length ? $"  ·  {length:N0} bytes" : "";
            string cut = text.Length > LongestPreview ? "  ·  the start only" : "";
            Show($"{title}{dialect}{size}{cut}", cut.Length == 0 ? text : text[..LongestPreview]);
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            if (asked == _previews) { Show(title, exception.Message); }
        }

        void Show(string title, string text)
        {
            _previewTitle.Text = title;
            _preview.Text = text;
            _preview.CaretIndex = 0;
        }
    }

    private List<IReadOnlyList<TreeAction>> RowMenu()
    {
        IReadOnlyList<MediaItem> selected = _active.Selected;
        List<IReadOnlyList<TreeAction>> menu = [];
        if (selected is [{ Open: not null } item]) { menu.Add([new(Icon: null, "Open", () => _active.Open(item))]); }
        if (selected.Count != 0 && selected.All(each => each.File is not null))
        {
            menu.Add(
            [
                new(Icon: null, "Copy to the Other Pane", () => _ = CopyOut()),
                new(Icon: null, "Copy To…", () => _ = CopyOut(ask: true))
            ]);
        }

        menu.Add(
        [
            new(Icon: null, "New Tab", _active.Duplicate),
            new(Icon: null, "Read Again", () => _ = _active.ReadAgain()),
            new(Icon: null, "Select All", _active.SelectAll)
        ]);

        return menu;
    }

    // A local folder takes files dragged from an image in the other pane; either pane opens images and folders dropped
    // from the system.
    private static bool CanDrop(MediaPane pane, IDataTransfer data) => data.TryGetValue(MediaPane.Dragged) is { } from
        ? from != pane && pane.Location is LocalLocation && from.Selected.All(item => item.File is not null)
        : data.Contains(DataFormat.File);

    private void Drop(MediaPane pane, IDataTransfer data)
    {
        if (!CanDrop(pane, data)) { return; }
        if (data.TryGetValue(MediaPane.Dragged) is { } from)
        {
            Activate(from);
            _ = CopyOut();
            return;
        }

        Activate(pane);
        foreach (IStorageItem item in data.TryGetFiles() ?? [])
        {
            if (item.TryGetLocalPath() is { } path) { OpenPath(path); }
        }
    }

    // Copies files, of one volume or of several as a search finds them, off the window's thread, asking there once what
    // to do about names that are taken.
    private async Task CopyTo(IReadOnlyList<MediaItem> items, string folder)
    {
        _copying = true;
        NameTaken? answer = null;
        List<VolumeCopy> copies = [];
        bool stopped = false;
        try
        {
            await Task.Run(() =>
            {
                foreach (IGrouping<IMediaVolume?, MediaItem> volume in items.GroupBy(item => item.Volume))
                {
                    if (volume.Key is not { } from) { continue; }
                    VolumeCopy copy = new(from, Taken, copies.LastOrDefault());
                    copies.Add(copy);
                    copy.Files(volume.Select(item => item.File).OfType<MediaFile>(), folder);
                }
            });
        }
        catch (OperationCanceledException)
        {
            stopped = true;
        }
        finally
        {
            _copying = false;
        }

        int copied = copies.Sum(copy => copy.Copies.Count);
        VolumeCopyProblem[] problems = [.. copies.SelectMany(copy => copy.Problems)];
        string files = $"{copied:N0} {(copied == 1 ? "file" : "files")}";
        string said = stopped ? $"Stopped after copying {files} to {folder}." : $"Copied {files} to {folder}.";
        if (problems.Length != 0)
        {
            IEnumerable<string> first = problems.Take(5).Select(problem => $"{problem.Path}{(problem.Copied ? " (copied)" : "")}: {problem.Problem}");
            string rest = problems.Length > 5 ? $"\n…and {problems.Length - 5:N0} more." : "";
            said += $"\n{string.Join("\n", first)}{rest}";
        }

        Notify(said, problems.Length == 0 ? "info" : "warning");

        NameTaken Taken(string path) => answer ??= Dispatcher.UIThread.InvokeAsync(() => AskTaken(path)).GetAwaiter().GetResult();
    }

    // Once the window has closed no one can answer, which stops the copy as Cancel does.
    private async Task<NameTaken> AskTaken(string path) => await Dialog.Ask(
        _overlay,
        $"{Path.GetFileName(path)} is already there. What should happen to files whose names are taken?",
        ["Keep Both", "Replace", "Skip"]).WaitAsync(_closed.Token) switch
    {
        "Keep Both" => NameTaken.KeepBoth,
        "Replace" => NameTaken.Replace,
        "Skip" => NameTaken.Skip,
        _ => throw new OperationCanceledException()
    };

    private void OnKey(object? sender, KeyEventArgs e)
    {
        // A dialog has its own keys, and so does a box being typed in, but for the window's own.
        if (_overlay.Children.Count != 0) { return; }

        // What acts on the panes brings them back from under the large preview first.
        if (e is { KeyModifiers: KeyModifiers.Control, Key: Key.F or Key.R or Key.T or Key.W }
            or { KeyModifiers: KeyModifiers.Control or (KeyModifiers.Control | KeyModifiers.Shift), Key: Key.Tab }
            or { KeyModifiers: KeyModifiers.Alt, Key: Key.Left or Key.Right or Key.Up })
        {
            ShowPanes();
        }

        bool typing = FocusManager?.GetFocusedElement() is TextBox { IsReadOnly: false };
        bool list = _active.IsKeyboardFocusWithin && !typing;
        switch (e.Key, e.KeyModifiers)
        {
            case (Key.F3, KeyModifiers.None):
                TogglePreview();
                break;
            case (Key.Escape, KeyModifiers.None) when !_panes.IsVisible:
                TogglePreview();
                break;
            case (Key.F5, KeyModifiers.None):
                _ = CopyOut();
                break;
            case (Key.F9, KeyModifiers.None) when _panes.IsVisible:
                ToggleSinglePane();
                break;
            case (Key.Tab, KeyModifiers.None) when list && TwoPanes:
            case (Key.F6, KeyModifiers.None) when TwoPanes && _panes.IsVisible:
                Activate(Other);
                _active.FocusList();
                break;
            case (Key.O, KeyModifiers.Control):
                _ = PickImage();
                break;
            case (Key.F, KeyModifiers.Control):
                _active.FocusFilter();
                break;
            case (Key.F, KeyModifiers.Control | KeyModifiers.Shift):
                _search.Focus();
                _search.SelectAll();
                break;
            case (Key.R, KeyModifiers.Control):
                _ = _active.ReadAgain();
                break;
            case (Key.T, KeyModifiers.Control):
                _active.Duplicate();
                break;
            case (Key.W, KeyModifiers.Control):
                _active.CloseTab();
                break;
            case (Key.Tab, KeyModifiers.Control):
                _active.NextTab(1);
                break;
            case (Key.Tab, KeyModifiers.Control | KeyModifiers.Shift):
                _active.NextTab(-1);
                break;
            case (Key.Left, KeyModifiers.Alt) when !typing:
                _active.Back();
                break;
            case (Key.Right, KeyModifiers.Alt) when !typing:
                _active.Forward();
                break;
            case (Key.Up, KeyModifiers.Alt) when !typing:
                _active.Up();
                break;
            default:
                return;
        }

        e.Handled = true;
    }
}
