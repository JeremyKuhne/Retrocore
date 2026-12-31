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
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Volumes;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  A window of media, one of two. The media library has the libraries on the left and their titles, to start, describe and
///  sort. The image explorer has the files of disk images, of whatever computer; it copies files into images and out of
///  them, and changes those on them.
/// </summary>
/// <remarks>
///  <para>
///   The image explorer opens with one pane of tabs, and has a second to copy to. Whatever would show an image's files in the media
///   library shows them in the image explorer, so the changes to images that are not saved are in one window.
///  </para>
///  <para>
///   Images are read whole as they open. Files copied to one, deleted, renamed and so on change the window's own copy,
///   which each tab on the image shows, until Save writes it; Undo takes any change back, those saved too. A machine's
///   disk is shown as it was when it was read, the
///   machine's writes to it included; Read Again shows it as it is now.
///  </para>
/// </remarks>
internal sealed partial class MediaWindow : Window
{
    /// <summary>
    ///  The most of a preview that shows, in characters: laying out more takes longer than anyone waits for a glance.
    /// </summary>
    internal const int LongestPreview = 256 * 1024;

    // The height of a pane's header with what it says under its name, and with its name alone.
    private const double PreviewHeader = 46;
    private const double LeastHeader = 28;
    private const double LeastPanes = 120;

    // How wide the list on the left is at first, and at least.
    private const double PlacesWidth = 210;
    private const double LeastPlaces = 120;

    private static readonly FontFamily s_fixed = new("Cascadia Mono, Consolas, Menlo, DejaVu Sans Mono, monospace");

    // Cancelled as the window closes.
    private readonly CancellationTokenSource _closed = new();

    // The changes that are not saved, in case the window does not close as it should, and the last write of them.
    private readonly UnsavedImages _kept = new();
    private Task _keeping = Task.CompletedTask;
    private bool _notKept;
    private readonly MachineSession _session;
    private readonly DesktopSettings _settings;
    private readonly MediaPane _left = new("Left pane");
    private readonly MediaPane _right = new("Right pane");
    private readonly ViewTree _places = new();
    private readonly LayoutTransformControl _zoom = new();
    private readonly LayoutTransformControl _overlayZoom = new();
    private readonly Grid _panes = new();
    private readonly GridSplitter _between = new()
    {
        ResizeDirection = GridResizeDirection.Columns, Background = Brushes.Transparent
    };

    // The list on the left, which the image explorer has only for images with changes that show nowhere else.
    private readonly ColumnDefinition _placesColumn = new(new GridLength(PlacesWidth)) { MinWidth = LeastPlaces };
    private Control[] _placesParts = [];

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

        // Above the bar of keys.
        Margin = new Thickness(0, 0, 12, 34),
    };

    // The right pane of the image explorer while it is collapsed: its image's name, reading upward.
    private readonly TextBlock _foldedName = new()
    {
        FontSize = 11, VerticalAlignment = VerticalAlignment.Center, MaxWidth = 300, TextTrimming = TextTrimming.CharacterEllipsis
    };

    private readonly FlatButton _folded;
    private readonly ImageTools _leftTools = new("arrow-right");
    private readonly ImageTools _rightTools = new("arrow-left");
    private readonly TextBlock _previewTitle = HeaderText();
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

    private readonly FlatButton _largePreview = FlatButton.Icon("screen-full", "Large Preview (F3)");

    // What finds in the preview, and the forms it can take, over it.
    private readonly DockPanel _previewTools = new() { Height = 28, Margin = new Thickness(12, 0, 12, 4) };
    private readonly PreviewFinder _finder;

    // The bytes in the preview's place when it shows a file's, and what it shows as text.
    private HexDump? _hex;
    private string _shown = "";

    // The preview, or the editor in its place.
    private readonly Panel _previewed = new();
    private readonly Border _previewPart = new() { BorderThickness = new Thickness(0, 1, 0, 0) };
    private readonly Panel _chevron = Chevron();

    // The preview is only its header when collapsed.
    private bool _isCollapsed;

    // Whether the preview opened for the editor alone, and collapses after it.
    private bool _foldsAfter;

    private FileEditor? _editor;

    // The map of the active pane's disk, or in its place its tape or a note.
    private readonly DiskMapPanel _map = new(s_fixed) { IsVisible = false };
    // The image whose sound the tape's panel has, and the sound, or null when it is no recording.
    private byte[]? _signalOf;
    private WaveSignal? _signal;

    private readonly TapePanel _tape = new(s_fixed) { IsVisible = false };
    // Whether each pane's disk is in a drive, as its buttons were last painted for.
    private (bool Left, bool Right) _inDrives;

    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromSeconds(1) };

    // The disk that each drive a pane shows had when last looked at, by the drive's id.
    private readonly Dictionary<string, DiskStamp?> _seen = [];

    // Whether it was said what a machine can do to a disk that was changed under it.
    private bool _warned;
    private MediaPane _active;
    private FilePreviewKind? _form;
    private int _previews;
    private bool _finding;
    private bool _findAgain;
    private Task _found = Task.CompletedTask;
    private List<(string Label, string Path, string Icon, MediaLibrary Library)> _libraries = [];

    // While files are copied or an image is changed or saved, which are done one at a time, and before the window closes.
    private bool _working;
    private bool _closing;

    /// <summary>
    ///  Creates the window: the media library at every title, or the image explorer with nothing open yet.
    /// </summary>
    /// <param name="kind">Which of the two it is.</param>
    /// <param name="session">The machine whose drives it shows, and the images opened last.</param>
    /// <param name="settings">The zoom.</param>
    internal MediaWindow(MediaWindowKind kind, MachineSession session, DesktopSettings settings)
    {
        Kind = kind;
        _session = session;
        _settings = settings;
        _folded = Folded();
        _active = _left;
        _left.Active = true;
        Title = IsExplorer ? ExplorerTitle : "Retrocore Media Library";

        // Wider for a larger zoom, as far as the screen goes, so that the three parts of the media library fit.
        Width = 1180;
        Height = 780;
        if (!IsExplorer && Screens.Primary is { } screen)
        {
            double scale = Math.Max(1, settings.Scale);
            Width = Math.Min(1270 * scale, screen.WorkingArea.Width / screen.Scaling * 0.9);
            Height = Math.Min(Height * scale, screen.WorkingArea.Height / screen.Scaling * 0.85);
        }

        MinWidth = 480;
        MinHeight = 320;
        this.Themed(BackgroundProperty, Palette.Editor);

        // The media library's is that of the activity bar's button that opens it.
        TitleIcon.Follow(this, IsExplorer ? "folder-disk" : "library-disk");

        foreach (MediaPane pane in new[] { _left, _right })
        {
            pane.Focused += (_, _) => Activate(pane);
            pane.SelectionChanged += (_, _) =>
            {
                if (pane == _active) { ShowPreview(); }
                PaintTools();
            };

            if (IsExplorer) { UseTools(pane); }
            pane.Elsewhere = GoesElsewhere;
            pane.Failed += (_, message) => Notify(message);
            pane.ImageOpened += (_, path) => OpenedImage(path);
            pane.Viewed += (_, _) =>
            {
                // In the media library it is a section, which has no more room to take.
                if (!IsExplorer) { ExpandPreview(); }
                else if (_panes.IsVisible) { TogglePreview(); }
            };

            pane.StartAsked += (_, asked) => _ = StartEntry(asked.Entry, asked.Start);
            pane.ContinueAsked += (_, asked) => ContinueAsked?.Invoke(this, asked);
            pane.CheckOutAsked += (_, entry) => CheckOutAsked?.Invoke(this, entry);
            pane.InsertAsked += (_, entry) => InsertAsked?.Invoke(this, entry);
            pane.InsertForAsked += (_, asked) => InsertForAsked?.Invoke(this, asked);
            pane.FolderAsked += (_, folder) => OpenPath(folder);
            pane.ExtrasAsked += (_, extras) => _ = OpenExtras(extras);
            pane.AttachAsked += (_, title) => _ = Attach(title);
            pane.EditAsked += (_, title) => _ = EditDetails(title);
            pane.MakePackAsked += (_, library) => _ = MakePack(library);
            pane.FindMissingAsked += (_, library) => _ = FindMissing(library);
            pane.ReplaceAsked += (_, library) => _ = ReplacePack(library);
            pane.ExtractAsked += (_, library) => _ = Extract(library);
            pane.AddImagesAsked += (_, library) => _ = PickImages(library);
            pane.Menu = RowMenu;
            pane.ImageMenu = IsExplorer ? ImageMenu : null;
            pane.RomFolders = () => session.RomFolders;
            DragDrop.SetAllowDrop(pane, value: true);
            pane.AddHandler(DragDrop.DragOverEvent, (_, e) => e.DragEffects = !CanDrop(pane, e.DataTransfer)
                ? DragDropEffects.None
                : DragDropEffects.Copy);

            pane.AddHandler(DragDrop.DropEvent, (_, e) => Drop(pane, e.DataTransfer, IsMove(e)));
        }

        _finder = new(_preview, ShowBytes, ShowMatch);
        SetUpTyping();
        _map.View.Opened += (_, _) => _map.FocusBytes();
        _map.View.Picked += (_, _) => SelectSectorFile();
        _map.ShowsBytes = settings.ExplorerBytes;
        _map.IsBelow = settings.ExplorerBytesBelow;
        _map.IsAscii = !settings.ExplorerMachineCharacters;
        _map.Folded += (_, _) =>
        {
            PaintCharacters();
            KeepOpenPanes();
        };

        _map.Followed += (_, _) => PaintMapTitle();
        _tape.Chosen += (_, path) => _active.SelectFile(path);
        AutomationProperties.SetName(_preview, "Preview");
        ScrollViewer.SetHorizontalScrollBarVisibility(_preview, ScrollBarVisibility.Auto);
        Palette.Alias(
            _preview,
            ("TextControlBackground", Palette.Editor),
            ("TextControlBackgroundPointerOver", Palette.Editor),
            ("TextControlBackgroundFocused", Palette.Editor),
            ("TextControlBorderBrushFocused", Palette.Editor));

        // As the last image explorer was left.
        _isCollapsed = !settings.ExplorerPreview;
        _isMapCollapsed = !settings.ExplorerMap;
        _zoom.Child = IsExplorer ? WithCompare(Layout()) : LibraryLayout();
        _overlayZoom.Child = new Panel { Children = { _overlay, _notifications } };
        ApplyZoom();
        Content = new Panel { Children = { _zoom, _overlayZoom } };

        // The zoom is the main window's too, so it is asked to change every window, over a dialog as well.
        AddHandler(
            KeyDownEvent,
            (_, e) =>
            {
                if (_settings.ZoomFor(e.Key, e.KeyModifiers) is not { } zoom) { return; }
                ZoomAsked?.Invoke(this, zoom);
                e.Handled = true;
            },
            RoutingStrategies.Tunnel);

        AddHandler(
            PointerWheelChangedEvent,
            (_, e) =>
            {
                if ((e.KeyModifiers & KeyModifiers.Control) == 0 || e.Delta.Y == 0) { return; }
                ZoomAsked?.Invoke(this, _settings.NextZoom(larger: e.Delta.Y > 0));
                e.Handled = true;
            },
            RoutingStrategies.Tunnel);

        AddHandler(KeyDownEvent, OnKey, RoutingStrategies.Tunnel);

        _right.IsVisible = _between.IsVisible = false;
        _panes.ColumnDefinitions[2].Width = new GridLength(0);
        if (!IsExplorer) { _left.OpenTab(new TitlesLocation()); }
        PaintForms(auto: null, hasCode: true);
        ShowPlaces();
        _refresh.Tick += (_, _) =>
        {
            ShowPlaces();
            FollowDrives();
        };

        Opened += (_, _) =>
        {
            _refresh.Start();
            _active.FocusList();
            if (IsExplorer) { _ = Recover(); }
        };

        // The libraries, as they are each time the window comes to the front.
        Activated += (_, _) =>
        {
            FindPlaces();
            _informed.Clear();
            _left.LookForRoms();
            _right.LookForRoms();
        };

        Closed += (_, _) =>
        {
            _refresh.Stop();
            _left.Stop();
            _right.Stop();
            _closed.Cancel();

            // The media library changes no images, and the image explorer can still have some with changes.
            if (IsExplorer)
            {
                ImageEdits.Clear();
                DraggedFiles.Clear();
            }

            _kept.Discard();
        };
    }

    private const string ExplorerTitle = "Retrocore Image Explorer";

    /// <summary>
    ///  Gets which of the two windows it is.
    /// </summary>
    internal MediaWindowKind Kind { get; }

    private bool IsExplorer => Kind == MediaWindowKind.Explorer;

    /// <summary>
    ///  Raised by the media library with an image, or a search of images, to show in the image explorer.
    /// </summary>
    internal event EventHandler<MediaLocation>? ExploreAsked;

    /// <summary>
    ///  Raised by the image explorer with files and folders to add to a library: the library's folder, or null to ask
    ///  which, and their paths.
    /// </summary>
    internal event EventHandler<(string? Root, IReadOnlyList<string> Paths)>? AddAsked;

    /// <summary>
    ///  Raised with an image's path once this window has written its file, as a machine's drive may hold the disk as it
    ///  was before.
    /// </summary>
    internal event EventHandler<string>? ImageWritten;

    /// <summary>
    ///  Gets or sets what ejects the disk in one of the machine's drives, by the drive's id, and says whether it did.
    /// </summary>
    internal Func<string, Task<bool>>? EjectDrive { get; set; }

    /// <summary>
    ///  Raised with a zoom asked for here, in percent, by Ctrl with =, -, 0 or the mouse wheel, for every window.
    /// </summary>
    internal event EventHandler<int>? ZoomAsked;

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
    ///  Gets the editor open in the preview's place, for the tour, or null.
    /// </summary>
    internal FileEditor? Editor => _editor;

    /// <summary>
    ///  Gets whether the preview is open, for the tour: the image explorer starts with its header alone.
    /// </summary>
    internal bool ShowsPreview => !_isCollapsed;

    /// <summary>
    ///  Gets the preview's header, for the tour.
    /// </summary>
    internal string PreviewTitle => _previewTitle.Text ?? "";

    /// <summary>
    ///  Gets the preview's text, for the tour.
    /// </summary>
    internal string PreviewText => _preview.Parent is null ? "" : _shown;

    /// <summary>
    ///  Gets whether files are being copied or images changed, for the tour.
    /// </summary>
    internal bool IsBusy => _working;

    /// <summary>
    ///  Gets the map, for the tour, or null when it is not shown.
    /// </summary>
    internal DiskMapPanel? Map => !_isMapCollapsed && _map.IsVisible ? _map : null;

    /// <summary>
    ///  Gets the tape shown in the map's place, for the tour, or null.
    /// </summary>
    internal TapePanel? Tape => !_isMapCollapsed && _tape.IsVisible ? _tape : null;

    /// <summary>
    ///  Gets the messages of the notifications showing now, for the tour.
    /// </summary>
    internal IEnumerable<string?> Notifications => _notifications.Children.Select(AutomationProperties.GetName);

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
    ///  Gets the scale its dialogs are shown at, for the tour.
    /// </summary>
    internal double DialogScale => (_overlayZoom.LayoutTransform as ScaleTransform)?.ScaleX ?? 1;

    private bool TwoPanes => _left.IsVisible && _right.IsVisible;

    private MediaPane Other => _active == _left ? _right : _left;

    /// <summary>
    ///  Opens an image in the active pane, or a local folder where the window is a media library.
    /// </summary>
    /// <param name="path">Its path.</param>
    internal void OpenPath(string path) => _ = OpenAsync(() => MediaLocation.Of(path), path);

    /// <summary>
    ///  Shows a place in the active pane.
    /// </summary>
    /// <param name="location">The place.</param>
    internal void Show(MediaLocation location) => _ = OpenAsync(() => location, (location as ImageLocation)?.Image.Path);

    // Has the image explorer show what the media library doesn't: an image's files, and what a search finds on images.
    private bool GoesElsewhere(MediaLocation location)
    {
        if (IsExplorer || location is not (ImageLocation or SearchLocation)) { return false; }
        ExploreAsked?.Invoke(this, location);
        return true;
    }

    /// <summary>
    ///  Opens the disk or tape in one of the machine's drives in the active pane.
    /// </summary>
    /// <param name="id">The drive's id.</param>
    internal void OpenDrive(string id)
    {
        string machine = _session.Host.Name;
        _ = OpenAsync(() => ImageLocation.Of(ReadDrive(machine, id)), path: null);
    }

    // The machine is another object each time it stops, so reading again asks the session's.
    private MediaImage ReadDrive(string machine, string id)
    {
        return On().DiskImage(id, On, () => ReadDrive(machine, id));

        MachineHost On() => _session.Host is { } host && host.Name == machine
            ? host
            : throw new IOException($"The machine is not {machine} now.");
    }

    /// <summary>
    ///  Searches the image or library the active pane shows, and shows what it finds in a tab.
    /// </summary>
    /// <param name="text">The text sought.</param>
    /// <param name="contents">Whether to search what files hold too.</param>
    internal void Search(string text, bool contents)
    {
        if (text.Length == 0) { return; }
        if (_active.Location?.SearchPath is not { } place)
        {
            Notify(
                _active.Location is { IsLibrary: true }
                    ? "Search looks through one library's images. Open the library first, or type in Find titles to find a title."
                    : "What is in a machine's drive cannot be searched. Save it as an image, and search that.",
                "info");

            return;
        }

        SearchLocation search = new(text, place, contents);
        if (GoesElsewhere(search)) { return; }
        ShowPanes();
        _active.OpenTab(search);
        _active.FocusList();
    }

    /// <summary>
    ///  Copies the active pane's selected files to the folder or image the other pane shows, or to a folder asked for.
    /// </summary>
    /// <param name="ask">Whether to ask for the folder.</param>
    /// <param name="move">Whether to delete them from their own image, as one change with the copy.</param>
    /// <param name="readable">Whether text and BASIC programs become text files to read here.</param>
    /// <returns>When they are copied.</returns>
    internal async Task Copy(bool ask = false, bool move = false, bool readable = false)
    {
        MediaPane from = _active;
        IReadOnlyList<MediaItem> items = from.Selected;
        if (items.Count == 0 || from.Location is ImagesLocation || IsWorking()) { return; }
        if (!IsExplorer)
        {
            Notify("Select titles to copy to another library. Files are copied in the image explorer.", "info");
            return;
        }

        // The place as it is now, as the pane can show another before the copy is done.
        ImageLocation? source = move ? from.Location as ImageLocation : null;
        if (move && source?.CanChange != true)
        {
            Notify("Files are moved only from an image that Retrocore changes. Copy these with F5.", "info");
            return;
        }

        if (items.All(item => item.File is null && item.LocalPath is null))
        {
            Notify("Open a volume, and select files on it.", "info");
            return;
        }

        MediaLocation? to = !ask && TwoPanes ? Other.Location : null;
        if (to is ImageLocation { Number: not null } image)
        {
            await CopyIn(items, paths: [], image, source);
            return;
        }

        if (items.Any(item => item.File is null))
        {
            Notify("Open an image in the other pane to copy these to, or select files on an image.", "info");
            return;
        }

        string? folder = (to as LocalLocation)?.Folder;
        if (to is not null && folder is null)
        {
            Notify("Choose an image in the other pane to copy to, or use Extract….", "info");
            return;
        }

        if (folder is null)
        {
            IReadOnlyList<IStorageFolder> picked = await StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
            {
                Title = readable ? "Extract as Text" : "Extract"
            });

            if (picked.Count == 0 || picked[0].TryGetLocalPath() is not { } path) { return; }
            folder = path;
        }

        if (!CanWriteInto(folder)) { return; }
        await Work(async () =>
        {
            bool all = await CopyTo(items, folder, readable);
            await _left.FolderChanged(folder);
            await _right.FolderChanged(folder);
            if (source is null) { return; }

            // A copy that lacks anything leaves the originals.
            if (!all)
            {
                Notify("Nothing was deleted, as not every file was copied whole.", "info");
                return;
            }

            await Delete(source, items);
        });
    }

    /// <summary>
    ///  Deletes the active pane's selected files from their image.
    /// </summary>
    /// <returns>When they are deleted.</returns>
    internal async Task Delete()
    {
        if (OnImage("Files are deleted only") is not { } on) { return; }
        IReadOnlyList<MediaItem> items = _active.Selected;
        await Work(() => Delete(on, items));
    }

    /// <summary>
    ///  Renames the selected file on its image, asking for the name.
    /// </summary>
    /// <returns>When it is renamed.</returns>
    internal async Task Rename()
    {
        if (OnImage("Files are renamed only") is not { } on || _active.Selected is not [{ File: { } file }]) { return; }
        string? name = await InputBox.Show(_overlay, $"Rename {file.Name}", "The new name.", file.Name, _ => null);
        if (name is null || name == file.Name) { return; }
        await Change(on, $"Rename {file.Name}", editor => editor.Change(volume => volume.Rename(file.Path, name)));
    }

    /// <summary>
    ///  Copies the selected files beside themselves, under their names with a number, and selects the copies.
    /// </summary>
    /// <returns>When they are copied.</returns>
    internal async Task Duplicate()
    {
        if (OnImage("Files are duplicated only") is not { } on || on.Volume is not { } volume) { return; }
        MediaFile[] files = [.. _active.Selected.Select(item => item.File).OfType<MediaFile>().Where(file => !file.IsDirectory)];
        if (files.Length == 0) { return; }
        MediaPane pane = _active;
        VolumeImport? made = null;
        await Work(async () =>
        {
            await ChangeNow(on, $"Duplicate {Named(files)}", editor =>
            {
                made = new(editor, _ => NameTaken.KeepBoth);
                made.Files(volume, files, on.Directory);
            });
        });

        if (made is null) { return; }
        if (made.Renamed is [(_, { } copy)]) { pane.SelectFile(copy); }
        if (made.Problems.Count != 0) { Say($"Duplicated {Count(made.Copies)}.", [], made.Problems); }
    }

    /// <summary>
    ///  Moves the selected file one place along its tape.
    /// </summary>
    /// <param name="later">Whether it goes after the next file, rather than before the one before it.</param>
    /// <returns>When it is moved.</returns>
    internal async Task Reorder(bool later)
    {
        if (_active.Location is not ImageLocation { Volume: ITapeVolume tape }
            || OnImage("Files are put in order only") is not { } on
            || _active.Selected is not [{ File: { } file }])
        {
            return;
        }

        int place = tape.Parts.ToList().FindIndex(part => part.Path == file.Path) + (later ? 1 : -1);
        if (place < 0 || place >= tape.Parts.Count) { return; }
        bool done = false;
        await Work(async () =>
        {
            await ChangeNow(on, $"Move {file.Name} {(later ? "Later" : "Earlier")}", editor => editor.Change(
                volume => volume is ITapeVolume each ? each.Move(file.Path, place) : throw new NotSupportedException("It is no tape now.")));

            done = true;
        });

        // Of files with one name, the paths go by their order.
        if (done
            && _active.Location is ImageLocation now
            && now.Path == on.Path
            && now.Volume is ITapeVolume moved
            && place < moved.Parts.Count)
        {
            _active.SelectFile(moved.Parts[place].Path);
        }
    }

    /// <summary>
    ///  Makes a directory where the active pane is, asking for its name.
    /// </summary>
    /// <returns>When it is made.</returns>
    internal async Task MakeDirectory()
    {
        if (OnImage("Directories are made only") is not { } on) { return; }
        if (on.Volume is not IDirectoryVolume)
        {
            Notify($"Retrocore makes no directories on a {on.Volume?.FileSystem} volume.", "info");
            return;
        }

        string? name = await InputBox.Show(_overlay, "New Directory", "The directory's name.", "", _ => null);
        if (string.IsNullOrEmpty(name)) { return; }
        string path = on.Directory.Length == 0 ? name : $"{on.Directory}/{name}";
        await Change(on, $"Make {name}", editor => editor.Change(volume => ((IDirectoryVolume)volume).MakeDirectory(path)));
    }

    /// <summary>
    ///  Edits the active pane's selected file, in the preview's place: as text when it is text or a program and the
    ///  preview is not asked for its bytes, and else in hex. A file being edited is put in its image first.
    /// </summary>
    /// <returns>When it is open.</returns>
    internal async Task Edit()
    {
        if (_map.IsKeyboardFocusWithin)
        {
            _map.FocusBytes();
            return;
        }

        if (_editor is { } open)
        {
            // One not changed here is read again, as the image can have another by now.
            bool isKept = open.IsChanged || open.IsKeyboardFocusWithin;
            if (isKept && SelectedFile() is { } same && open.Target.IsSame(new FileTarget(same.On, same.File)))
            {
                ExpandPreview();
                open.FocusContents();
                return;
            }

            // Its changes go in its image, which can be this one and is then another.
            if (!await LeaveEditor()) { return; }
        }

        if (OnImage("Files are edited only") is null || SelectedFile() is not { } selected) { return; }
        (ImageLocation on, MediaFile file) = selected;
        FilePreviewKind? form = _form;
        MediaItem item = _active.Selected[0];
        await Work(async () =>
        {
            (FileText? text, byte[] contents, string fileSystem, string? warning) = await Task.Run(() =>
            {
                // Asked first, so that nothing is typed that cannot be stored.
                VolumeEditor editor = new(ImageEdits.For(on.Image), on.Number ?? 1);
                if (file.Locked) { throw new IOException($"{file.Name} is locked. Unlock it to edit it."); }
                if (file.Problem is { } problem)
                {
                    throw new IOException($"{file.Name} is damaged, and is not edited. {problem}");
                }

                byte[] contents = editor.Volume.Read(file.Path);
                string fileSystem = editor.Volume.FileSystem;

                // As the preview does, one with no code is as its type says.
                bool asBytes = form == FilePreviewKind.Bytes || (form == FilePreviewKind.Code && item.HasCode);
                FileText? text = asBytes ? null : AsText(fileSystem, contents);

                string? warning = editor.TryStore(file, contents);
                return (text, contents, fileSystem, warning);
            });

            FileEditor editor = text is null
                ? new HexFileEditor(on, file, fileSystem, contents, warning, s_fixed)
                : new TextFileEditor(on, file, text, contents, warning, s_fixed);

            Open(editor);

            FileText? AsText(string fileSystem, byte[] contents)
            {
                try
                {
                    return FileText.Open(fileSystem, file, contents);
                }
                catch (NotSupportedException)
                {
                    // Its bytes are edited instead.
                    return null;
                }
            }
        });
    }

    // Shows an editor in the preview's place.
    private void Open(FileEditor editor)
    {
        _foldsAfter = _isCollapsed || (_editor is not null && _foldsAfter);

        _isMapLarge = false;
        LayPreview();
        ExpandPreview();
        _previews++;
        if (editor is HexFileEditor hex)
        {
            hex.Ask = (title, prompt, value, validate) =>
                InputBox.Show(_overlay, title, prompt, value, validate).WaitAsync(_closed.Token);

            hex.Tell = message => Notify(message, "info");
            hex.Switched += (_, _) => SwitchCharacters();
            hex.ShowCharacters(CharactersOf(editor.Target.On), _map.IsAscii);
        }

        _preview.IsVisible = false;
        _hex?.IsVisible = false;
        _previewed.Children.Add(editor);
        _unlock.IsVisible = false;
        Attach(editor);
        editor.Read();
    }

    // Takes an editor as the one whose changes go in its image.
    private void Attach(FileEditor editor)
    {
        _editor = editor;

        // A sector's is taken again when it is typed in after its changes went in the image.
        editor.Changed -= OnEdited;
        editor.Changed += OnEdited;
        OnEdited(editor, EventArgs.Empty);
    }

    private void OnEdited(object? sender, EventArgs e)
    {
        if (_editor is not { } editor || sender != editor) { return; }
        ShowEdited(editor);
        PaintTools();
    }

    // Says in the header over what is edited whether it changed.
    private void ShowEdited(FileEditor editor)
    {
        if (editor is SectorEditor)
        {
            PaintMapTitle();
            return;
        }

        _previewTitle.Text = $"{editor.Target.Title}  ·  {editor.Kind}{(editor.IsChanged ? "  ·  changed" : "")}";
    }

    // The file selected in the active pane, and where it is, or null when it is not one file of an image.
    private (ImageLocation On, MediaFile File)? SelectedFile()
    {
        if (_active.Location is not ImageLocation on) { return null; }
        return _active.Selected is [{ File: { IsDirectory: false } file }] ? (on, file) : null;
    }

    /// <summary>
    ///  Puts what is edited in its image, and shows the selected file's preview again. Asks when it cannot be
    ///  stored.
    /// </summary>
    /// <param name="all">
    ///  Whether to do it for a sector too that is typed in meanwhile, and not only for what the keyboard left.
    /// </param>
    /// <returns>Whether nothing is being edited now.</returns>
    internal Task<bool> LeaveEditor(bool all = true)
    {
        _leavesAll = all || (_leavesAll && !_leaving.IsCompleted);

        // The keyboard can go to several places while the changes go in the image.
        if (_leaving.IsCompleted) { _leaving = Leave(); }
        return _leaving;
    }

    private async Task<bool> Leave()
    {
        await _storing;
        if (_editor is not { } editor) { return true; }
        if (editor.IsStoring || (editor.IsChanged && IsWorking())) { return false; }
        if (!await StoreText(editor))
        {
            string? answer = await Dialog.Ask(
                _overlay,
                $"The changes to {editor.Target.Title} are not in the image{(editor.Problem is { } problem ? $". {problem}" : ".")}",
                ["Keep Editing", "Discard Changes"]).WaitAsync(_closed.Token);

            if (answer != "Discard Changes")
            {
                GoBackTo(editor);
                return false;
            }

            _discarded++;
        }

        // Another can have been answered first.
        if (_editor != editor) { return _editor is null; }
        CloseEditor(editor);

        // Another sector can have been typed in meanwhile.
        return _editor is not { } next || ((_leavesAll || !next.IsKeyboardFocusWithin) && await Leave());
    }

    // Shows the selected file's preview in the editor's place.
    private void CloseEditor(FileEditor editor)
    {
        bool focused = editor.IsKeyboardFocusWithin;
        editor.Stop();
        _editor = null;
        if (editor is SectorEditor sector)
        {
            if (editor.IsChanged) { _map.Discard(sector); }
            if (focused) { _map.View.Focus(); }
            PaintMapTitle();
            PaintTools();
            ShowPreview();
            TakeUnstored();
            return;
        }

        _previewed.Children.Remove(editor);
        ShowPreview();
        if (_foldsAfter)
        {
            _foldsAfter = false;
            CollapsePreview();
        }

        // The keyboard can be elsewhere by now, as in what finds.
        if (!_panes.IsVisible)
        {
            if (focused || FocusManager?.GetFocusedElement() is null) { FocusPreview(); }
        }
        else if (focused)
        {
            _active.FocusList();
        }

        TakeUnstored();
    }

    // Whether something was typed that is not in its image yet.
    private bool HasTyped => _editor is { IsChanged: true } || _map.Unstored is not null;

    // Edits a sector that was typed in while something else was being edited.
    private void TakeUnstored()
    {
        if (_map.Unstored is { } sector) { Attach(sector); }
    }

    // Closes the editor when its image has another text for the file, as after an undo, and it has no changes of its own.
    private async Task LeaveStale(string path)
    {
        if (_editor is not { IsStoring: false, IsChanged: false } editor) { return; }
        if (!ImageEdits.IsSame(path, editor.Target.ImagePath) || ImageEdits.Find(path) is not { } edit) { return; }
        bool isSame = await Task.Run(() =>
        {
            try
            {
                return editor.Target.Read(edit).AsSpan().SequenceEqual(editor.Contents);
            }
            catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
            {
                // Such as a file that was deleted.
                return false;
            }
        });

        if (!isSame && _editor == editor && !editor.IsChanged) { CloseEditor(editor); }
    }

    // Puts the changes in its image as one change. Gives whether the image has it.
    private async Task<bool> StoreText(FileEditor editor)
    {
        await _storing;
        Task<bool> storing = Store(editor);
        _storing = storing;
        return await storing;
    }

    // Goes to what keeps an editor's changes out of its image.
    private void GoBackTo(FileEditor editor)
    {
        if (editor is SectorEditor sector)
        {
            // Opens the sectors, also from under the large preview.
            if (_isMapCollapsed || (!_panes.IsVisible && !_isMapLarge)) { FoldMap(); }
            _map.Return(sector);
            return;
        }

        ExpandPreview();
        editor.GoToProblem();
    }

    private async Task<bool> Store(FileEditor editor)
    {
        if (!editor.IsChanged) { return true; }
        if (IsWorking()) { return false; }
        if (editor.Read() is not { } contents) { return false; }
        bool stored = false;
        EditTarget target = editor.Target;
        editor.IsStoring = true;
        try
        {
            await Work(async () =>
            {
                (ImageEdit edit, byte[] now) = await Task.Run(() =>
                {
                    // A sector's image is one to change only now, and a file's since its editor opened.
                    ImageEdit? found = ImageEdits.Find(target.ImagePath);
                    ImageEdit edit = target is SectorTarget && found is not { IsChanged: true }
                        ? ImageEdits.For(target.On.Image)
                        : found ?? throw new IOException($"{target.On.Title} is no longer open.");

                    if (!target.Read(edit).AsSpan().SequenceEqual(editor.Contents))
                    {
                        throw new IOException($"{target.Title} was changed in the image since it was opened here. Copy what you typed, press Escape, and edit it again.");
                    }

                    return (edit, target.Store(edit, contents));
                });

                editor.Stored(now);
                stored = true;
                await Changed(edit.Path);
            });
        }
        finally
        {
            editor.IsStoring = false;
        }

        return stored;
    }

    // The image that the active pane shows, or whose row in a folder is selected there, as one with no files is changed.
    // The media library changes none.
    private string? ActiveImage => ImageOf(_active);

    private string? ImageOf(MediaPane pane)
    {
        if (!IsExplorer) { return null; }
        ImageLocation? on = pane.Location as ImageLocation ?? (pane.Location as SearchLocation)?.Within;
        if (on is not null) { return on.Image.Key; }
        return pane.Selected is [{ Kind: MediaItemKind.Image, LocalPath: { } path }] ? path : null;
    }

    // Has a pane's own buttons act on the image there, whichever pane is active.
    private void UseTools(MediaPane pane)
    {
        ImageTools tools = pane == _left ? _leftTools : _rightTools;
        tools.Open.Click += (_, _) =>
        {
            Activate(pane);
            _ = PickImage();
        };

        tools.New.Click += (_, _) =>
        {
            Activate(pane);
            _ = PickNewImage();
        };

        tools.Close.Click += (_, _) => Close(pane);
        tools.Eject.Click += (_, _) => _ = Eject(pane);
        tools.Save.Click += (_, _) => _ = Save(pane);
        tools.Undo.Click += (_, _) => _ = Undo(pane: pane);
        tools.Redo.Click += (_, _) => _ = Undo(redo: true, pane);
        tools.Add.Click += (_, _) => _ = AddFiles(pane);
        tools.Extract.Click += (_, _) =>
        {
            Activate(pane);
            _ = Copy(ask: true);
        };

        tools.Copy.Click += (_, _) =>
        {
            Activate(pane);
            _ = Copy();
        };

        tools.Compare.Click += (_, _) =>
        {
            Activate(pane);
            _ = CompareShown();
        };

        tools.More.Click += (_, _) =>
        {
            Activate(pane);
            pane.OpenMenu(tools.More);
        };

        UseInfo(pane);
        pane.UseFor(tools);
        pane.FindAsked += (_, asked) => Find(pane, asked);
    }

    // Shows what each pane's buttons do now, by name: which change Undo takes back, and which files go where.
    private void PaintTools()
    {
        if (!IsExplorer) { return; }
        string name = _right.Location?.Title ?? "No Image";
        _foldedName.Text = _right.Location?.IsUnsaved == true ? $"● {name}" : name;
        Paint(_left, _right, _leftTools);
        Paint(_right, _left, _rightTools);

        void Paint(MediaPane pane, MediaPane other, ImageTools tools)
        {
            string? path = ImageOf(pane);
            ImageEdit? edit = path is null ? null : ImageEdits.Find(path);
            DeviceState? drive = DriveOf(pane);
            tools.Close.IsVisible = drive is null;
            tools.Close.Tip = $"Close {(pane.Location as SearchLocation)?.Within?.Title ?? pane.Location?.Title}";
            tools.Close.Blocked = pane.Location is null or ImagesLocation ? "Close: no image here" : null;
            tools.Eject.IsVisible = drive is not null;
            tools.Eject.Tip = $"Eject {Path.GetFileName(drive?.Media?.Label)} from {drive?.Info.Name}";
            tools.Eject.Blocked = edit?.IsChanged == true ? "Eject: save or undo the changes made here first" : null;
            RefreshInfo(pane);
            tools.Save.Tip = $"Save {edit?.Name ?? pane.Location?.Title} (Ctrl+S)";

            // What is typed in an editor goes in its image as that is saved.
            string? typedIn = _editor is { IsChanged: true } open ? open.Target.On.Image.Key : null;
            bool typed = typedIn is not null && path is not null && ImageEdits.IsSame(typedIn, path);
            tools.Save.Blocked = typed || edit?.IsChanged == true ? null : "Save (Ctrl+S): no changes to save";
            tools.Undo.Tip = $"Undo {edit?.LastDone?.Name} (Ctrl+Z)";
            tools.Undo.Blocked = typed || edit?.LastDone is not null ? null : "Undo (Ctrl+Z): nothing to undo";
            tools.Redo.Tip = $"Redo {edit?.NextUndone?.Name} (Ctrl+Y)";
            tools.Redo.Blocked = edit?.NextUndone is not null ? null : "Redo (Ctrl+Y): nothing to redo";
            tools.Add.Blocked = IsFiles(pane) ? null : "Add Files…: open an image that Retrocore changes";

            IReadOnlyList<MediaItem> selected = pane.Selected;
            bool files = selected.Count != 0 && selected.All(item => item.File is not null);
            string what = selected.Count == 1 ? selected[0].File?.Name ?? "" : Count(selected.Count);
            tools.Extract.Tip = $"Extract {what}…";
            tools.Extract.Blocked = files ? null : "Extract…: select files first";
            string? to = (other.Location as ImageLocation)?.Title;
            tools.Compare.Tip = pane.Location is ImageLocation && other.Location is ImageLocation beside
                ? $"Compare with {beside.Title}"
                : "Compare With…";

            tools.Compare.Blocked = pane.Location is ImageLocation ? null : "Compare With…: open an image first";
            tools.Copy.IsVisible = TwoPanes;
            tools.Copy.Tip = $"Copy {what} to {to} (F5)";
            tools.Copy.Blocked = to is null
                ? "Copy (F5): choose an image in the other pane first"
                : !IsFiles(other) ? $"Copy (F5): Retrocore doesn't change {to}" : files ? null : $"Copy to {to} (F5): select files here first";
        }
    }

    // Leaves a pane with no image, for another to be dropped on, or closes its tab where it has others. An image with
    // changes that are not saved keeps them, and is listed at the side.
    private void Close(MediaPane pane)
    {
        if (pane.HasTabs) { pane.CloseTab(); }
        else { pane.Go(Images()); }
        ShowPlaces();
    }

    // Takes a disk out of its drive, and closes it here once it is out. A disk with changes is asked about first.
    private async Task Eject(MediaPane pane)
    {
        if (DriveOf(pane) is not { } drive || EjectDrive is not { } eject || !await eject(drive.Id)) { return; }
        if (InfoOf(pane)?.Drive?.Id == drive.Id && DriveOf(pane) is null) { Close(pane); }
    }

    // The drive that has the disk a pane shows, or null for a file, and for a disk that has left its drive since.
    private DeviceState? DriveOf(MediaPane pane)
    {
        if (InfoOf(pane)?.Drive is not { } disk || disk.Machine != _session.Host.Name) { return null; }
        return _session.Host.DeviceStates()
            .FirstOrDefault(drive => drive.Id == disk.Id && drive.Media is { } media && (media.Label ?? "") == disk.Label && drive.Can(MediaOperations.Eject));
    }

    private static MediaImage? InfoOf(MediaPane pane) => (pane.Location as ImageLocation ?? (pane.Location as SearchLocation)?.Within)?.Image;

    // Asks for files of the system's and copies them to the image in a pane.
    private async Task AddFiles(MediaPane pane)
    {
        if (!IsFiles(pane) || pane.Location is not ImageLocation on || IsWorking()) { return; }
        IReadOnlyList<IStorageFile> files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = $"Add Files to {on.Title}",
            AllowMultiple = true
        });

        string[] paths = [.. files.Select(file => file.TryGetLocalPath()).OfType<string>()];
        if (paths.Length != 0) { await CopyIn([], paths, on, source: null); }
    }

    /// <summary>
    ///  Finds files by name on the image in a pane, a machine's drive too, and shows them there. Up goes back to the image.
    /// </summary>
    /// <param name="pane">The pane.</param>
    /// <param name="text">What to find.</param>
    internal static void Find(MediaPane pane, string text)
    {
        ImageLocation? on = pane.Location as ImageLocation ?? (pane.Location as SearchLocation)?.Within;
        if (on is null) { return; }
        string place = on.Image.Path ?? $"{on.Image.Name}{on.Image.Extension}";
        pane.Go(new SearchLocation(text, place, contents: false, on));
    }

    // What to choose an image from: the drives of the machine that is on, those opened lately, and the libraries.
    private ImagesLocation Images()
    {
        string machine = _session.Host.Name;
        List<MediaItem> drives = [];
        IReadOnlyList<DeviceState> devices = _session.Host.DeviceStates();
        foreach (QuickPickItem<GoToChoice> drive in GoTo.Drives(devices, _session.Name))
        {
            if (drive.Value?.Target is not { } id) { continue; }
            MediaItem row = new(MediaItemKind.Image, drive.Label, drive.Description ?? "")
            {
                Words = drive.Words ?? "",
                DriveIcon = devices.FirstOrDefault(device => device.Id == id) is { } on ? DriveBar.IconOf(on) : null,
                Describe = () => $"{drive.Label}\n{drive.Description}",
                Open = () => ImageLocation.Of(ReadDrive(machine, id))
            };

            drives.Add(row);
        }

        return new(drives, [.. _session.RecentImages], Images, machine);
    }

    /// <summary>
    ///  Takes back the last change to the image the active pane shows, or else to libraries in a library's list: to
    ///  their details or to what is in which title. Or makes one taken back again.
    /// </summary>
    /// <param name="redo">Whether to make it again.</param>
    /// <returns>When it is shown.</returns>
    /// <param name="pane">The pane, or null for the active one.</param>
    internal async Task Undo(bool redo = false, MediaPane? pane = null)
    {
        // What is being typed is the change to undo, also when the question of a store under way discards it.
        int discarded = _discarded;
        await _leaving;
        if (_discarded != discarded || (HasTyped && (!await LeaveEditor() || _discarded != discarded))) { return; }
        if (ImageOf(pane ?? _active) is { } path && ImageEdits.Find(path) is { } edit && (redo ? edit.NextUndone : edit.LastDone) is not null)
        {
            await Undo(edit, redo);
        }
        else if (!IsExplorer || _active.Location is { IsLibrary: true })
        {
            await UndoDetails(redo);
        }
    }

    private async Task Undo(ImageEdit edit, bool redo)
    {
        if ((redo ? edit.NextUndone : edit.LastDone) is null) { return; }
        await Work(async () =>
        {
            IReadOnlyCollection<ImageEdit> changed = await Task.Run(() => redo ? ImageEdits.Redo(edit) : ImageEdits.Undo(edit));
            foreach (ImageEdit each in changed) { await Changed(each.Path); }
        });
    }

    /// <summary>
    ///  Saves the image a pane shows, or, with no pane given, that of the file edited with the keyboard or else the
    ///  active pane's.
    /// </summary>
    /// <returns>When it is saved.</returns>
    /// <param name="pane">The pane, or null for the active one.</param>
    internal async Task Save(MediaPane? pane = null)
    {
        await _leaving;
        string? path = ImageOf(pane ?? _active);
        if (_editor is { } editor)
        {
            // The text being edited goes in its image first, wherever the keyboard is.
            if (pane is null && editor.IsKeyboardFocusWithin) { path = editor.Target.ImagePath; }
            if (path is not null && ImageEdits.IsSame(path, editor.Target.ImagePath) && !await StoreText(editor))
            {
                GoBackTo(editor);
                return;
            }
        }

        if (path is not null && ImageEdits.Find(path) is { } edit && edit.IsChanged) { _ = await Save(edit); }
    }

    /// <summary>
    ///  Shows only the active pane, or both.
    /// </summary>
    internal void ToggleSinglePane()
    {
        ShowPanes();
        bool single = TwoPanes;

        // The right pane is the one that collapses, to a strip that has its name.
        if (single) { Activate(_left); }
        else if (_right.Location is null or ImagesLocation) { _right.OpenTab(Images()); }
        _folded.IsVisible = single;

        Other.IsVisible = !single;
        _between.IsVisible = !single;
        int hidden = Other == _left ? 0 : 2;
        _panes.ColumnDefinitions[hidden].Width = single ? new GridLength(0) : new GridLength(1, GridUnitType.Star);
        ShowPlaces();
        _active.FocusList();
    }

    /// <summary>
    ///  Makes the strip that a pane at the right, or under something, is while it is collapsed.
    /// </summary>
    /// <param name="named">Its name, which reads upward at the right.</param>
    /// <param name="tip">What a click on it does.</param>
    /// <param name="isBelow">Whether the pane is under something.</param>
    /// <returns>The strip.</returns>
    internal static FlatButton Strip(TextBlock named, string tip, bool isBelow = false)
    {
        named.Themed(TextBlock.ForegroundProperty, Palette.Dim);
        StackPanel name = new() { Orientation = Orientation.Horizontal, Spacing = 6 };
        name.Children.AddRange([Codicon.Create("triangle-down", Palette.Dim, 14), named, Codicon.Create("triangle-down", Palette.Dim, 14)]);
        if (isBelow)
        {
            name.HorizontalAlignment = HorizontalAlignment.Center;
            return new(name, tip, Palette.SideBar, Palette.ToolbarHover) { Height = 22 };
        }

        LayoutTransformControl upward = new()
        {
            Child = name, LayoutTransform = new RotateTransform(-90), VerticalAlignment = VerticalAlignment.Center
        };

        return new(upward, tip, Palette.SideBar, Palette.ToolbarHover) { Width = 22 };
    }

    // The strip that the right pane collapses to, as the memory editor's columns do. A click on it, or a drag over it,
    // expands the pane.
    private FlatButton Folded()
    {
        FlatButton strip = Strip(_foldedName, "Expand the Right Pane (F9)");
        strip.Click += (_, _) => ToggleSinglePane();
        DragDrop.SetAllowDrop(strip, value: true);
        strip.AddHandler(DragDrop.DragEnterEvent, (_, _) =>
        {
            if (!TwoPanes) { ToggleSinglePane(); }
        });

        return strip;
    }

    private static LocalLocation Home()
    {
        string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        return new(home.Length == 0 ? Path.GetFullPath(".") : home);
    }

    // Leaves the preview's header alone at the bottom.
    private void CollapsePreview()
    {
        if (_isCollapsed) { return; }
        if (!IsMapLarge) { ShowPanes(); }
        bool focused = (IsExplorer ? _previewPart : (Control)_previewed).IsKeyboardFocusWithin;

        KeepShares();
        _isCollapsed = true;
        LayPreview();
        ShowPreview();
        if (focused && _panes.IsVisible) { _active.FocusList(); }
    }

    private void ExpandPreview()
    {
        if (!_isCollapsed) { return; }
        KeepShares();
        _isCollapsed = false;
        LayPreview();
        ShowPreview();
    }

    /// <summary>
    ///  Collapses the preview to its header, or opens it again.
    /// </summary>
    internal void FoldPreview()
    {
        // Under the large sectors it does not show, so what opens it is to have both again.
        bool isShut = IsMapLarge && !_isCollapsed;
        if (IsMapLarge) { ShowPanes(); }
        if (isShut) { return; }
        if (_isCollapsed) { ExpandPreview(); }
        else { CollapsePreview(); }
        KeepOpenPanes();
    }

    /// <summary>
    ///  Gives the preview the panes' room, or gives it back.
    /// </summary>
    internal void TogglePreview()
    {
        if (!IsExplorer)
        {
            // Its preview is a section of what is on the right.
            FoldPreview();
            return;
        }

        ExpandPreview();
        Grow(isMap: false);
    }

    // Gives the preview or the sectors the panes' room, or gives it back when that one has it.
    private void Grow(bool isMap)
    {
        bool grow = _panes.IsVisible || _isMapLarge != isMap;
        KeepShares();
        _panes.IsVisible = !grow;
        _isMapLarge = grow && isMap;
        LayPreview();
        if (!grow)
        {
            _active.FocusList();
        }
        else if (isMap)
        {
            Map?.View.Focus();
            Tape?.FocusTimes();
        }
        else if (_editor is { } editor)
        {
            editor.FocusContents();
        }
        else
        {
            FocusPreview();
        }
    }

    private void FocusPreview() => (_hex?.View ?? (Control)_preview).Focus();

    /// <summary>
    ///  Shows the preview in a form.
    /// </summary>
    /// <param name="kind">Text, bytes or instructions, or null for what the file's type says.</param>
    internal void ShowAs(FilePreviewKind? kind)
    {
        _form = kind;
        ShowPreview();
    }

    // Shows the preview in hex, for bytes to be found in.
    private Task ShowBytes()
    {
        _form = FilePreviewKind.Bytes;
        return ReadPreview();
    }

    // Selects the file of a match that is in all the files, and shows it in the match's form.
    private void ShowMatch(PreviewMatch match)
    {
        if (match.Path is not { } path || Explored is not { } on) { return; }
        _form = match.IsBytes ? FilePreviewKind.Bytes : null;
        if (_active.Rows.FirstOrDefault(row => row.File?.Path == path && row.VolumeNumber == match.Number) is not { } item)
        {
            int slash = path.LastIndexOf('/');
            _active.Go(new ImageLocation(on.Image, match.Number, slash < 0 ? "" : path[..slash]), path[(slash + 1)..]);
        }
        else if (_active.Selected is [{ } only] && only == item)
        {
            ShowPreview();
        }
        else
        {
            _active.SelectItem(item);
        }
    }

    // The image that the active pane shows, a search of it too, or null.
    private ImageLocation? Explored => _active.Location switch
    {
        ImageLocation on => on,
        SearchLocation { Within: { } within } => within,
        _ => null
    };

    // The image explorer's. The media library has its own (LibraryLayout).
    private Grid Layout()
    {
        _largePreview.Click += (_, _) => TogglePreview();
        _panes.ColumnDefinitions = ColumnDefinitions.Parse("*,Auto,*");
        _between.Width = 5;
        Grid.SetColumn(_between, 1);
        Grid.SetColumn(_right, 2);
        _panes.Children.AddRange([_left, _between, _right]);
        _panes.ColumnDefinitions.Add(new(GridLength.Auto));
        Grid.SetColumn(_folded, 3);
        _panes.Children.Add(_folded);
        FlatButton fold = FlatButton.Icon("chevron-right", "Collapse the Right Pane (F9)");
        fold.Click += (_, _) => ToggleSinglePane();
        _right.AddCorner(fold);
        _right.BorderThickness = new Thickness(1, 0, 0, 0);

        LayBottom(Heading("Preview", "Show or Hide the Preview (Shift+F3)", _chevron, _previewTitle, _largePreview, FoldPreview, link: _unlock));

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
            ColumnDefinitions = [_placesColumn, new(GridLength.Auto), new(GridLength.Star)]
        };

        Grid.SetColumn(side, 1);
        Grid.SetColumn(_body, 2);
        middle.Children.AddRange([places, side, _body]);
        _placesParts = [places, side];

        return middle;
    }

    /// <summary>
    ///  Makes a pane the one that commands act on.
    /// </summary>
    /// <param name="pane">The pane.</param>
    internal void Activate(MediaPane pane)
    {
        if (_active == pane) { return; }
        _active = pane;
        _left.Active = pane == _left;
        _right.Active = pane == _right;
        ShowPlaces();
        ShowPreview();
    }

    /// <summary>
    ///  Shows a notification at the bottom right.
    /// </summary>
    /// <param name="message">The message.</param>
    /// <param name="icon"><c>error</c>, <c>warning</c> or <c>info</c>.</param>
    /// <param name="actions">The notification's buttons, first the primary one; or none.</param>
    internal void Notify(string message, string icon = "error", IReadOnlyList<(string Label, Action Act)>? actions = null) =>
        Notification.Show(_notifications, message, icon, actions);

    // Opens a place in the pane given, or the one active as it is asked for, though another may be by the time it is
    // read. Of several asked for in turn, the last shows, and the others are tabs behind it.
    private async Task OpenAsync(Func<MediaLocation> open, string? path, MediaPane? into = null)
    {
        StopComparing();
        MediaPane pane = into ?? _active;
        int asked = pane.Ask();
        try
        {
            MediaLocation location = await Task.Run(open);
            if (GoesElsewhere(location)) { return; }
            if (IsExplorer && location is LocalLocation)
            {
                Notify($"{location.Title} is a folder. Open or drop an image, or drop files on an open image to copy them to it.", "info");
                if (pane.Tab is null && pane.IsLast(asked)) { pane.OpenTab(Images()); }
                return;
            }

            if (path is not null && location is ImageLocation) { OpenedImage(Path.GetFullPath(path)); }
            bool last = pane.IsLast(asked);

            // Its pane may have been hidden since. It is then a tab in the other, behind what that one shows.
            if (!pane.IsVisible)
            {
                pane = _active;
                last = false;
            }

            if (last && pane.Location is ImagesLocation) { pane.Go(location); }
            else { pane.OpenTab(location, last); }
            if (!last || pane != _active) { return; }
            ShowPanes();
            pane.FocusList();
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Notify(exception.Message);

            // A window opened for it still has somewhere to go on from.
            if (pane.Tab is null && pane.IsLast(asked)) { pane.OpenTab(IsExplorer ? Images() : Home()); }
        }
    }

    // Gives the panes their room back from the preview or the sectors.
    private void ShowPanes()
    {
        if (!_panes.IsVisible) { Grow(_isMapLarge); }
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
            if (file.TryGetLocalPath() is { } path)
            {
                await OpenAsync(() => MediaLocation.Of(path), path, pane);
            }
        }
    }

    // Asks what disk to make and where, and makes it.
    private async Task PickNewImage()
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        MediaPane pane = _active;
        const string Title = "New Image";
        QuickPickItem<NewImageKind>? picked = await QuickPick.Show<NewImageKind>(
            _overlay,
            NewImageGroup.List(_session.CatalogMachine),
            Title,
            "Select a disk or tape, or type to find one, such as prodos, tape or .d64");

        if (picked?.Value is not { } kind) { return; }
        NewImageChoice? asked = await NewImageForm.Show(_overlay, StorageProvider, kind);
        if (asked is null) { return; }
        await MakeImage(asked.Path, kind, asked.Name, asked.Kilobytes, asked.System, pane, asked.Partitions);
    }

    private static FilePickerFileType ImageFilter(string extension) => new($"{extension} image")
    {
        Patterns = [$"*{extension}"]
    };

    /// <summary>
    ///  Makes a formatted disk's image, in place of the file there if there is one, and opens it.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="name">The volume's name, or null for a plain one.</param>
    /// <param name="kilobytes">What it holds, in K, or null for the kind's usual size.</param>
    /// <param name="system">The image of a disk whose system it takes, or null for none.</param>
    /// <param name="into">The pane that shows it, or null for the active one.</param>
    /// <param name="partitions">
    ///  A hard disk's partitions' sizes, with commas between them, or none for the usual ones.
    /// </param>
    /// <returns>When it is shown.</returns>
    internal Task MakeImage(
        string path,
        NewImageKind kind,
        string? name,
        int? kilobytes,
        string? system,
        MediaPane? into = null,
        string? partitions = null)
    {
        return WriteImage(path, system is null ? [] : [system], Make, into);

        byte[] Make()
        {
            IReadOnlyList<int?>? sizes = string.IsNullOrWhiteSpace(partitions) ? null : PartitionSize.ReadAll(partitions);
            return NewImageFile.Write(path, kind, name, kilobytes, system, overwrite: true, sizes);
        }
    }

    /// <summary>
    ///  Says why partitions' sizes will not do.
    /// </summary>
    /// <param name="sizes">The sizes, with commas between them, or nothing for the usual ones.</param>
    /// <returns>What is wrong, or null.</returns>
    internal static string? PartitionsProblem(string sizes)
    {
        try
        {
            if (!string.IsNullOrWhiteSpace(sizes)) { _ = PartitionSize.ReadAll(sizes); }
            return null;
        }
        catch (ArgumentException)
        {
            return "Enter sizes in K, or in MB with an M after each, such as 10M,5M,rest.";
        }
    }

    // Asks what format to convert an image to and where, saying what each would lose, and converts it.
    private async Task PickConversion(Func<MediaImage> open, int? volume)
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        MediaPane pane = _active;
        MediaImage? image = null;
        IReadOnlyList<ConvertedImage> images = [];
        await Work(async () => (image, images) = await Task.Run(() => Conversions(open(), volume)));
        if (image is null) { return; }
        string title = $"Convert {image.Name}";
        if (images.Count == 0)
        {
            Notify($"No other format holds {image.Name}.", "info");
            return;
        }

        IEnumerable<QuickPickItem<ConvertedImage>> items = images.Select(converted => new QuickPickItem<ConvertedImage>
        {
            Label = converted.Format,
            Description = $".{converted.Extension}",
            Detail = string.Join(" ", [Losses(converted.Image.Losses), .. converted.Image.Notes]),
            Value = converted
        });

        QuickPickItem<ConvertedImage>? picked = await QuickPick.Show(_overlay, [.. items], title, "Select the format");

        if (picked?.Value is not { } chosen) { return; }
        IStorageFile? file = await StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
        {
            Title = title,
            SuggestedFileName = $"{HostFile.SafeName(image.Path is null ? image.Name : Path.GetFileNameWithoutExtension(PackedImage.IsGzip(image.Name) ? PackedImage.NameIn(image.Path) : image.Name))}.{chosen.Extension}",
            FileTypeChoices = [ImageFilter($".{chosen.Extension}")],
            ShowOverwritePrompt = true
        });

        if (file?.TryGetLocalPath() is { } path) { await SaveConverted(path, chosen, pane); }
    }

    /// <summary>
    ///  Lists what is wrong with the active pane's volume, and makes the repair that is picked, until none is.
    /// </summary>
    /// <returns>When the list is closed, or nothing is wrong.</returns>
    internal async Task CheckVolume()
    {
        if (_overlay.Children.Count != 0 || OnImage("Volumes are checked") is not { } on)
        {
            return;
        }

        await CheckVolume(on);

        // A repair makes the rows anew, so the one that had the keyboard before the list is gone.
        _active.FocusList();
    }

    private async Task CheckVolume(ImageLocation on)
    {
        for (string? repaired = null; ;)
        {
            IReadOnlyList<VolumeFault>? faults = null;
            await Work(async () => faults = await Task.Run(() =>
            {
                on = (ImageLocation)on.Current();
                return VolumeCheck.Check(on.Volume ?? throw new InvalidDataException($"{on.Title} no longer has the volume."));
            }));

            if (faults is null) { return; }
            if (faults.Count == 0)
            {
                string found = on.Volume is ISectorVolume ? "Every file reads, and each sector has one use." : "Every file reads.";
                Notify($"{(repaired is null ? "" : $"{repaired}: done. ")}{on.Title} has no damage. {found}", "info");
                return;
            }

            IEnumerable<QuickPickItem<VolumeRepair>> items = faults.Select(fault => new QuickPickItem<VolumeRepair>
            {
                Label = fault.Repair?.Name ?? "No repair here",
                Detail = fault.Text,
                Wraps = true,
                Value = fault.Repair
            });

            string title = $"{on.Title}: {faults.Count:N0} {(faults.Count == 1 ? "Fault" : "Faults")}";
            QuickPickItem<VolumeRepair>? picked = await QuickPick.Show(_overlay, [.. items], title, "Select a repair, which is not saved until you save it");
            if (picked is null) { return; }
            if (picked.Value is not { } repair) { continue; }
            bool done = false;
            await Work(async () =>
            {
                await ChangeNow(on, repair.Name, editor => editor.Change(repair.Apply));
                done = true;
            });

            if (!done) { return; }
            repaired = repair.Name;
        }
    }

    /// <summary>
    ///  Lists the deleted files of the active pane's volume that are still whole, and puts back the one that is picked,
    ///  until none is.
    /// </summary>
    /// <returns>When the list is closed, or no such file is left.</returns>
    internal async Task RecoverFiles()
    {
        if (_overlay.Children.Count != 0 || OnImage("Deleted files are found") is not { } on)
        {
            return;
        }

        await RecoverFiles(on);

        // A file that came back makes the rows anew, so the one that had the keyboard before the list is gone.
        _active.FocusList();
    }

    private async Task RecoverFiles(ImageLocation on)
    {
        for (string? recovered = null; ;)
        {
            IReadOnlyList<DeletedFile>? files = null;
            await Work(async () => files = await Task.Run(() =>
            {
                on = (ImageLocation)on.Current();
                return on.Volume is IRecoverableVolume volume
                    ? volume.Deleted()
                    : throw new NotSupportedException($"Retrocore does not find the deleted files of this {on.Volume?.FileSystem} volume.");
            }));

            if (files is null) { return; }
            if (files.Count == 0)
            {
                string none = recovered is null ? "has no deleted file that is still whole." : "has no other deleted file that is still whole.";
                Notify($"{(recovered is null ? "" : $"{recovered} is back. ")}{on.Title} {none}", "info");
                return;
            }

            IEnumerable<QuickPickItem<DeletedFile>> items = files.Select(file => new QuickPickItem<DeletedFile>
            {
                Label = file.Path,
                Detail = Described(file),
                Wraps = true,
                Value = file
            });

            string title = $"{on.Title}: {files.Count:N0} Deleted {(files.Count == 1 ? "File" : "Files")}";
            QuickPickItem<DeletedFile>? picked = await QuickPick.Show(_overlay, [.. items], title, "Select a file to recover, which is not saved until you save it");
            if (picked?.Value is not { } chosen) { return; }
            bool done = false;
            await Work(async () =>
            {
                await ChangeNow(on, $"Recover {chosen.Path}", editor => editor.Change(volume => ((IRecoverableVolume)volume).Recover(chosen)));
                done = true;
            });

            if (!done) { return; }
            recovered = chosen.Name;
        }

        static string Described(DeletedFile file)
        {
            string own = file.Path[(file.Path.LastIndexOf('/') + 1)..];
            string size = file.Length is { } bytes ? $"{bytes:N0} bytes" : $"{file.Sectors:N0} sectors";
            string name = file.Path == file.Name || own == file.Name ? "" : $" Another file has its name now, so it comes back as {file.Name}.";
            return $"{(file.Type.Length == 0 ? "" : $"{file.Type}, ")}{size}.{name}{(file.Doubt is null ? "" : $" {file.Doubt}")}";
        }
    }

    private static string Losses(IReadOnlyList<string> losses) => losses switch
    {
        [] => "Keeps all the data.",
        [string only] => $"Loses: {only}",
        _ => $"Loses: {losses[0]} (and {losses.Count - 1} more)"
    };

    /// <summary>
    ///  Writes an image in every other format that holds it.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="volume">The number of the volume that says how it reads, or null for the first reading.</param>
    /// <returns>The image, and what it is in the other formats.</returns>
    internal static (MediaImage Image, IReadOnlyList<ConvertedImage> Images) Conversions(MediaImage image, int? volume) =>
        (image, ImageConverter.All(image.Bytes, image.Extension, volume is { } number ? image.ReadingOf(number) : image.Readings[0]));

    /// <summary>
    ///  Saves a converted image, in place of the file there if there is one, once a person agrees to what it loses, and
    ///  opens it.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <param name="converted">The image.</param>
    /// <param name="into">The pane that shows it.</param>
    /// <returns>When it is shown, or not saved.</returns>
    internal async Task SaveConverted(string path, ConvertedImage converted, MediaPane into)
    {
        const int Most = 12;
        IReadOnlyList<string> losses = converted.Image.Losses;
        if (losses.Count != 0)
        {
            string more = losses.Count > Most ? $"\nAnd {losses.Count - Most} more." : "";
            string? answer = await Dialog.Ask(
                _overlay,
                $"{converted.Format} does not hold all of this image. {Path.GetFileName(path)} would be without:\n\n{string.Join('\n', losses.Take(Most))}{more}",
                ["Convert Anyway"]);

            if (answer is null) { return; }
        }

        await WriteImage(path, [], () => NewImageFile.Save(path, () => converted.Image.Bytes, overwrite: true), into);
    }

    // Writes an image, in place of the file there if there is one, and opens it; unless it, or another that it is made
    // from, has changes that are not saved.
    private async Task WriteImage(string path, string[] from, Func<byte[]> write, MediaPane? into) => await Work(async () =>
    {
        foreach (string each in (string[])[path, .. from])
        {
            if (ImageEdits.Find(each) is { IsChanged: true } edit)
            {
                Notify($"{edit.Name} has changes that are not saved. Save or undo them first.");
                return;
            }
        }

        if (Path.GetDirectoryName(Path.GetFullPath(path)) is { } parent && !CanWriteInto(parent)) { return; }
        byte[] image = await Task.Run(write);
        ImageEdits.Replace(path, image);
        await Changed(path);
        ImageWritten?.Invoke(this, path);
        if (Path.GetDirectoryName(Path.GetFullPath(path)) is { } folder)
        {
            await _left.FolderChanged(folder);
            await _right.FolderChanged(folder);
        }

        // An image with neither files nor sectors that read has nothing to show.
        if (!await Task.Run(() => Shows(image, Path.GetExtension(path))))
        {
            Notify($"Wrote {Path.GetFileName(path)}.", "info");
            return;
        }

        await OpenAsync(() => MediaLocation.Of(path), path, into);
    });

    // Whether files can go in a folder: not in a read-only library or a pack, which is said.
    private bool CanWriteInto(string folder)
    {
        if (!LibraryFolders.IsReadOnly(folder)) { return true; }
        Notify($"{folder} is in a read-only library or a pack, into which nothing is written. Choose another folder.");
        return false;
    }

    private static bool Shows(byte[] image, string extension)
    {
        if (MediaRecognizer.Read(image, extension)[0].Volumes.Count != 0) { return true; }
        try
        {
            _ = RawDisk.Open(image, extension);
            return true;
        }
        catch (InvalidDataException)
        {
            return false;
        }
    }

    // What is on the left: the libraries, or in the image explorer the images with changes that neither pane has in
    // sight, which have no other way back to them. Drawing the same again draws nothing, so this runs each second too.
    private void ShowPlaces()
    {
        PaintTools();
        if (IsExplorer)
        {
            Title = _active.Location is { } shown ? $"{shown.Title} · {ExplorerTitle}" : ExplorerTitle;
            List<TreeNode> unsaved = [.. ImageEdits.Unsaved.Where(edit => !Shows(_left, edit) && !Shows(_right, edit)).Select(UnsavedNode)];
            ShowSide(unsaved.Count != 0);
            _places.Show(unsaved.Count == 0 ? [] : [Section("unsaved", "Unsaved", unsaved)]);
            return;
        }

        ShowLibrarySide();
    }

    // A collapsed pane has only the name of the image it shows in sight, and not its other tabs.
    private static bool Shows(MediaPane pane, ImageEdit edit) => pane.IsVisible
        ? pane.HasImage(edit.Path)
        : pane.Location is ImageLocation { Image.Key: { } key } && ImageEdits.IsSame(key, edit.Path);

    private void ShowSide(bool show)
    {
        if (_placesParts is not [{ } first, ..] || first.IsVisible == show) { return; }
        foreach (Control part in _placesParts) { part.IsVisible = show; }
        _placesColumn.MinWidth = show ? LeastPlaces : 0;
        _placesColumn.Width = new GridLength(show ? PlacesWidth : 0);
    }

    private List<TreeNode> ReviewNodes()
    {
        if (_toReview == 0) { return []; }
        return
        [
        new()
        {
            Id = "library/review",
            Label = ReviewLocation.Name,
            Description = $"{_toReview:N0}",
            Icon = "checklist",
            Tooltip = "Details that programs filled in, for you to accept, correct or clear",
            Command = ShowReview
        }

        ];
    }

    /// <summary>
    ///  Shows every library's titles in the active pane.
    /// </summary>
    internal void ShowTitles() => _ = OpenAsync(() => new TitlesLocation(), path: null);

    /// <summary>
    ///  Shows the titles that a drive takes, in the active pane, to insert one.
    /// </summary>
    /// <param name="fit">The drive.</param>
    internal void ShowFor(DriveFit fit) => _ = OpenAsync(() => new TitlesLocation { Fit = fit }, path: null);

    /// <summary>
    ///  Shows the titles that have some words, in the active pane.
    /// </summary>
    /// <param name="words">The words, or none for every title.</param>
    /// <returns>A task that completes once their tab is open, which may still be reading them.</returns>
    internal async Task FindTitles(string words)
    {
        MediaPane pane = _active;
        await OpenAsync(() => new TitlesLocation(), path: null, pane);
        if (pane.Location is not TitlesLocation) { return; }
        pane.ShowOnly(TitleFilter.Every);
        pane.FilterBy(words);
    }

    /// <summary>
    ///  Shows a title's releases in the active pane.
    /// </summary>
    /// <param name="title">The title.</param>
    internal void OpenTitle(TitleEntry title) => _ = OpenAsync(title.Open, path: null);

    /// <summary>
    ///  Raised to show Go To over this window.
    /// </summary>
    internal event EventHandler? GoToAsked;

    /// <summary>
    ///  Gets the layer its dialogs show in.
    /// </summary>
    internal Panel Overlay => _overlay;

    /// <summary>
    ///  Shows a library in the active pane: its titles, or its folder when it has none.
    /// </summary>
    /// <param name="root">The library's folder.</param>
    internal void OpenLibrary(string root) => _ = OpenAsync(() => TitlesLocation.Open(root), path: null);

    /// <summary>
    ///  Raised with how a title of a library starts, and its name, when it is to be started.
    /// </summary>
    internal event EventHandler<(LibraryStart Start, string Title)>? StartAsked;

    /// <summary>
    ///  Raised when a machine started from a title before is to be gone back to.
    /// </summary>
    internal event EventHandler<(TitleEntry Title, StartedMachine Machine)>? ContinueAsked;

    /// <summary>
    ///  Raised with a release whose images are to be checked out.
    /// </summary>
    internal event EventHandler<TitleEntry>? CheckOutAsked;

    /// <summary>
    ///  Raised with a release to insert in the machine shown.
    /// </summary>
    internal event EventHandler<TitleEntry>? InsertAsked;

    /// <summary>
    ///  Raised to insert a title in the drive that the titles are listed for.
    /// </summary>
    internal event EventHandler<(DriveFit Fit, TitleEntry Title)>? InsertForAsked;

    /// <summary>
    ///  Reads the titles again, as the machines started from them changed.
    /// </summary>
    internal void TitlesStarted()
    {
        foreach (MediaPane pane in (MediaPane[])[_left, _right])
        {
            _ = pane.TitlesChanged();
        }
    }

    private async Task StartEntry(TitleEntry entry, string? name)
    {
        try
        {
            LibraryStart start = await Task.Run(() => entry.Starting(name));
            StartAsked?.Invoke(this, (start, entry.Name));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Notify($"{entry.Name} can't start. {exception.Message}");
        }
    }

    // An image with changes that are not saved: a file's path, or a drive.
    private TreeNode UnsavedNode(ImageEdit edit)
    {
        if (edit.Drive is not { } drive)
        {
            return new()
            {
                Id = $"unsaved/{edit.Path}",
                Label = edit.Name,
                Icon = MediumIcon.Known(edit.Path),
                Tooltip = Tip.Escape(edit.Path),
                Command = () => OpenPath(edit.Path)
            };
        }

        return new()
        {
            Id = $"unsaved/{drive.Key}",
            Label = drive.Name,
            Icon = "device-desktop",
            Description = Path.GetFileName(drive.Label),

            // Another disk may be in the drive by now, or another machine on.
            Command = () => _ = OpenAsync(
                () => ImageLocation.Of(new(drive.Name, drive, edit.Bytes, () => ReadDrive(drive.Machine, drive.Id))),
                path: null)
        };
    }

    // Reads a drive that a pane shows again once the machine has written to it, or has another disk there, and has then
    // left it alone for a moment. One with changes made here stays as it is.
    private void FollowDrives()
    {
        (bool Left, bool Right) inDrives = (DriveOf(_left) is not null, DriveOf(_right) is not null);
        if (_inDrives != inDrives)
        {
            _inDrives = inDrives;
            PaintTools();
        }

        foreach (MediaPane pane in new[] { _left, _right })
        {
            // A list of images to choose from has the drives' disks, which change too.
            if (!pane.IsVisible || pane.Tab?.Listing is null) { continue; }
            if (pane.Location is ImagesLocation listed && !listed.IsSame(Images())) { _ = pane.ReadAgain(); }
        }

        if (_working || _editor is not null) { return; }
        MediaPane[] panes = [.. new[] { _left, _right }.Where(pane => pane.IsVisible && Followed(pane) is not null)];
        foreach (IGrouping<string, MediaPane> drive in panes.GroupBy(pane => Followed(pane)?.Id ?? ""))
        {
            DiskStamp? now = _session.Host.StampOf(drive.Key);
            DiskStamp? seen = _seen.GetValueOrDefault(drive.Key);
            _seen[drive.Key] = now;
            if (now is null || now != seen) { continue; }
            foreach (MediaPane pane in drive)
            {
                // Once for each, as a disk that no longer reads leaves the pane at the one before.
                if (Followed(pane)?.Stamp == now || pane.Tab is not { } tab || tab.Followed == now)
                {
                    continue;
                }

                tab.Followed = now;
                _ = pane.ReadAgain();
            }
        }
    }

    // The drive of the machine that is on whose disk a pane lists, with no changes made here.
    private DriveDisk? Followed(MediaPane pane)
    {
        if (pane.Tab is not { Listing: not null, Location: ImageLocation { IsUnsaved: false } on }) { return null; }
        return on.Image.Drive is { } drive && drive.Machine == _session.Host.Name ? drive : null;
    }

    /// <summary>
    ///  Looks for the libraries again. It does so off the window's thread, as a network drive that is gone can take
    ///  seconds to say so.
    /// </summary>
    internal void FindPlaces() => _ = FindLibraries();

    // Asked meanwhile, it looks once more, as what it found may be from before a library was added.
    private Task FindLibraries()
    {
        _findAgain = _finding;
        return _finding ? _found : _found = Find();
    }

    private async Task Find()
    {
        _finding = true;
        do
        {
            _findAgain = false;

            // They are listed first, as counting what is in them can mean reading every file.
            List<(string Label, string Path, string Icon, MediaLibrary Library)> found = await Task.Run(Listed);
            if (!found.Select(library => library.Path).SequenceEqual(_libraries.Select(library => library.Path)))
            {
                _libraries = found;
                ShowPlaces();
            }

            (_libraries, _toReview, _held) = await Task.Run(Libraries);
        }
        while (_findAgain);

        _finding = false;
        _areCounted = true;
        ShowPlaces();
    }

    // Lists another folder as a library, and shows it here.
    private async Task AddLibraryFolder()
    {
        if (await AddLibrary.Ask(this, _overlay, (message, icon) => Notify(message, icon)) is not { } added) { return; }
        LibraryAdded?.Invoke();
        OpenLibrary(added.Root);
    }

    /// <summary>
    ///  Raised when a library was added here.
    /// </summary>
    internal event Action? LibraryAdded;

    /// <summary>
    ///  Raised when titles or their details were changed here.
    /// </summary>
    internal event Action? TitlesEdited;

    /// <summary>
    ///  Gets the names of the libraries on the left.
    /// </summary>
    internal IEnumerable<string> LibraryNames => _libraries.Select(library => library.Label);

    private static List<(string Label, string Path, string Icon, MediaLibrary Library)> Listed()
    {
        try
        {
            return PlacesOf(MediaLibrary.Find(RetrocorePlaces.Current, []));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            return [];
        }
    }

    private static List<(string Label, string Path, string Icon, MediaLibrary Library)> PlacesOf(List<MediaLibrary> found) =>
        [.. found.Select(library => (library.Name, library.Root, library.Archive ? "archive" : "library", library))];

    private static (List<(string Label, string Path, string Icon, MediaLibrary Library)> Places, int ToReview, Dictionary<string, HeldLibrary> Held) Libraries()
    {
        try
        {
            List<MediaLibrary> found = MediaLibrary.Find(RetrocorePlaces.Current, []);
            return (PlacesOf(found), ReviewLocation.Count(found), found.ToDictionary(library => library.Root, HeldBy));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            return ([], 0, []);
        }
    }

    private static TreeNode Section(string id, string label, IReadOnlyList<TreeNode> children) =>
        new() { Id = id, Label = label, State = TreeState.Expanded, Children = children };

    // Shows the active pane's first selected file, read off the window's thread. Of several asked for in turn, only the
    // last shows.
    private async void ShowPreview() => await ReadPreview();

    private async Task ReadPreview()
    {
        int asked = ++_previews;
        if (IsExplorer) { ShowPlaces(); }

        RefreshMap();
        if (_editor is not null and not SectorEditor) { return; }
        IReadOnlyList<MediaItem> selected = _active.Selected;
        MediaItem? item = null;
        if (_isCollapsed)
        {
            _previewTitle.Text = selected is [{ } first, ..] ? first.Name : "";
            _unlock.IsVisible = false;
            return;
        }

        // What a library says of a title has one form only.
        _formChoice.IsVisible = selected is not [{ Describe: not null }, ..];
        (_hex ?? (Control)_preview).IsVisible = _finder.IsVisible = true;
        if (selected.Count == 0)
        {
            Show("", "");
            return;
        }

        item = selected[0];
        string title = selected.Count > 1 ? $"{item.Name}, first of {selected.Count:N0} selected" : item.Name;
        FilePreviewKind? form = _form;
        try
        {
            ImageLocation? on = IsExplorer ? _active.Location as ImageLocation : null;
            (FilePreview? preview, byte[]? bytes, FilePreviewKind? auto, bool hasCode, string? fixedBy) = await Task.Run(() =>
            {
                // A form that the file does not have is as its type says.
                bool hasCode = item.HasCode;
                if (form == FilePreviewKind.Code && !hasCode) { form = null; }
                if (form == FilePreviewKind.Listing) { form = null; }
                FilePreview? made = item.Preview(form);
                if (!IsExplorer) { return (made, (byte[]?)null, made?.Kind, hasCode, ""); }
                FilePreviewKind? auto = form is null ? made?.Kind : item.Preview(kind: null)?.Kind;
                return (made, made?.Kind == FilePreviewKind.Bytes ? item.Contents() : null, auto, hasCode, WhyFixed(item, on, made, form));
            });

            if (asked != _previews) { return; }
            string text = preview?.Text ?? "";
            string dialect = preview?.Dialect is { } basic ? $"  ·  {basic}" : "";
            string size = item.Describe is null && item.Size is { } length ? $"  ·  {length:N0} bytes" : "";
            string cut = (bytes is null ? text.Length > LongestPreview : bytes.Length == MediaItem.LongestPreview)
                ? "  ·  the start only"
                : "";

            string why = string.IsNullOrEmpty(fixedBy) ? "" : $"  ·  {fixedBy}";
            PaintForms(auto, hasCode);
            Show(
                $"{title}{dialect}{size}{cut}{why}",
                text.Length <= LongestPreview ? text : text[..LongestPreview],
                bytes,
                canType: fixedBy is null && selected.Count == 1,
                isAuto: preview?.Kind == auto);

            _unlock.IsVisible = fixedBy == "Locked" && selected.Count == 1;
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            if (asked == _previews) { Show(title, exception.Message); }
        }

        void Show(string title, string text, byte[]? bytes = null, bool canType = false, bool isAuto = false)
        {
            _preview.IsReadOnly = !canType;
            _unlock.IsVisible = false;
            _previewTitle.Text = title;
            _shown = text;
            ShowHex(item, bytes);
            _preview.Text = bytes is null ? text : "";
            _preview.CaretIndex = 0;
            if (!IsExplorer) { return; }
            _finder.Use(new(Explored, item?.VolumeNumber ?? 0, item?.File?.Path, item?.Volume?.FileSystem ?? "", bytes, isAuto), _hex?.View);
        }
    }

    private static bool IsArchive(MediaItem item) => ArchivedImages.IsArchive(item.Name);

    // The menu of the rows selected.
    private List<IReadOnlyList<TreeAction>> RowMenu()
    {
        IReadOnlyList<MediaItem> selected = _active.Selected;
        List<IReadOnlyList<TreeAction>> menu = [];
        if (selected is [{ Open: not null } item])
        {
            string open = IsExplorer ? "Open" : item.Kind == MediaItemKind.Image ? "Explore Files" : item.Entry is null ? "Open" : item.Entry.Release is null ? "Show Releases" : "Show Images";
            menu.Add([new(Icon: null, open, () => _active.Open(item), item.Entry is null ? new(Key.Enter) : null)]);
        }

        bool isForDrive = _active.Location is TitlesLocation { Fit: not null };
        if (selected is [{ Entry: not null }] && _active.Location is TitlesLocation { Fit: { } fit })
        {
            menu.Add([new(Icon: null, $"Insert in {fit.Name}", () => _active.InsertForDrive(), new(Key.Enter, KeyModifiers.Control))]);
        }

        if (!isForDrive && selected is [{ Entry: { Machines: [{ } last, ..] } }])
        {
            menu.Add([new(Icon: null, $"Continue {last.Name}", () => _active.StartSelected(), new(Key.Enter, KeyModifiers.Control))]);
        }

        // The row's problem is with its first start, and another can work.
        if (selected is [
        {
            Entry:
            {
                Startable: not null
            } entry
        } title] && !isForDrive && (title.Problem is null || entry.Starts.Count != 0))
        {
            menu.Add(entry.Starts.Count == 0
                ? [entry.Machines.Count == 0
                    ? new(Icon: null, "Start", () => _active.StartSelected(), new(Key.Enter, KeyModifiers.Control))
                    : new(Icon: null, "Start New", () => _active.StartSelected(anew: true))]
                : [.. entry.Starts.Select(start => new TreeAction(Icon: null, $"Start: {start}", () => _active.StartSelected(start, anew: true)))]);
        }

        if (selected is [{ Entry: { } explored }] && explored.Images.Count is var images and not 0)
        {
            menu.Add([new(Icon: null, images == 1 ? "Explore Files" : "Explore Files…", () => _ = Explore(explored)),
                new(Icon: null, "Compare With…", () => _ = CompareWith(explored))]);
        }

        if (selected.Count is > 1 and <= TitleDetails.MostCompared && Compared(selected) is { Count: > 1 } several)
        {
            menu.Add([new(Icon: null, "Compare Files", () =>
            {
                if (IsExplorer) { _ = Compare(several); }
                else { CompareAsked?.Invoke(this, several); }
            })]);
        }

        if (selected is [{ Entry.Startable: not null }])
        {
            menu.Add([new(Icon: null, "Check Out…", _active.CheckOutSelected),
                new(Icon: null, $"Insert in {_session.Name}…", _active.InsertSelected)]);
        }

        if (selected.Count != 0 && selected.All(item => item.ReviewKey is not null))
        {
            menu.Add([new(Icon: null, "Accept", () => _ = _details?.Press(), new(Key.Enter, KeyModifiers.Control))]);
        }

        if (selected is [{ Described: not null }])
        {
            List<TreeAction> details = [new(Icon: null, "Edit Details…", () => _ = EditDetails(), new(Key.F2))];
            if (selected.Count == 1
                && selected[0].Entry is { Release: null } titled
                && !LibraryFolders.IsReadOnly(titled.Library.Root)
                && LibraryEditor.Within(titled.Title).Any(entry => LibraryEditor.Unreviewed(entry).Any()))
            {
                details.Add(new(Icon: null, "Review Details…", () => _ = OpenAsync(
                    () => new ReviewLocation(titled.Library.Root, LibraryTitles.Text(titled.Title, "id"), titled.Name),
                    path: null)));
            }

            menu.Add(details);
        }

        if (Movable(_active) is { } entries)
        {
            menu.Add(
            [
                .. entries[0].Keys == LibraryTitles.TitleKeys
                    ? (TreeAction[])[new(Icon: null, "Copy to Another Library…", () => _ = CopyTitles(), new(Key.F5))]
                    : [],
                new(Icon: null, "Move To…", () => _ = MoveEntries(), new(Key.F6))
            ]);

            if (entries.TrueForAll(entry => !LibraryFolders.IsReadOnly(entry.Library.Root)))
            {
                menu.Add(
                [
                    new(Icon: null, entries.Count == 1 ? "Convert Image Format…" : "Convert Image Formats…", () => _ = ConvertEntries(entries)),
                    new(Icon: null, "Remove from Library…", () => _ = RemoveEntries(entries))
                ]);
            }
        }

        AddUntitledMenu(menu, selected);
        if (LocalPaths(_active) is
            {
            Length: > 0
        } paths && selected.Any(item => item.Kind is MediaItemKind.Folder or MediaItemKind.Image || IsArchive(item)))
        {
            menu.Add([new(Icon: null, "Add to a Library…", () => _ = AddToLibrary(paths))]);
        }

        if (IsExplorer && selected is [{ Kind: MediaItemKind.Image, LocalPath: { } local }])
        {
            menu.Add([Hinted("Convert…", "Save a copy in another image format", () => _ = PickConversion(() => MediaImage.Open(local), volume: null))]);
        }

        bool files = selected.Count != 0 && selected.All(each => each.File is not null);
        List<TreeAction> copies = [];
        if (files && TwoPanes && Other.Location is ImageLocation { Number: not null } beside)
        {
            copies.Add(new(Icon: null, $"Copy to {beside.Title}", () => _ = Copy(), new(Key.F5)));
        }

        if (files)
        {
            copies.Add(Hinted("Extract…", "Copy the selected files to a folder on this PC", () => _ = Copy(ask: true)));
            copies.Add(Hinted("Extract as Text…", "Copy them as text you can read, such as a BASIC listing", () => _ = Copy(ask: true, readable: true)));
        }

        ImageLocation? on = IsFiles(_active) ? _active.Location as ImageLocation : null;
        if (files && on is not null && TwoPanes && Other.Location is ImageLocation { Number: not null } target)
        {
            copies.Add(new(Icon: null, $"Move to {target.Title}", () => _ = Copy(move: true), new(Key.F6)));
        }

        if (on is not null)
        {
            List<TreeAction> changes = [];
            if (selected is [{ File: not null }])
            {
                changes.Add(new(Icon: null, "Rename…", () => _ = Rename(), new(Key.F2)));
            }

            if (files && on.Volume is not ITapeVolume && selected.All(each => each.File is { IsDirectory: false }))
            {
                changes.Add(new(Icon: null, "Duplicate", () => _ = Duplicate()));
            }

            if (selected is [{ File: { } program }] && CanSetStartup(on, program))
            {
                changes.Add(Hinted("Set as Startup Program", "DOS runs this program when the disk starts", () => _ = SetStartup()));
            }

            if (on.Volume is ITapeVolume && selected is [{ File: not null }])
            {
                changes.Add(new(Icon: null, "Move Earlier on the Tape", () => _ = Reorder(later: false)));
                changes.Add(new(Icon: null, "Move Later on the Tape", () => _ = Reorder(later: true)));
            }

            if (files)
            {
                bool locked = selected.All(each => each.Locked);
                if (on.Volume is not ITapeVolume)
                {
                    changes.Add(new(Icon: null, locked ? "Unlock" : "Lock", () => _ = SetLocked(!locked)));
                }

                changes.Add(new(Icon: null, "Delete", () => _ = Delete(), new(Key.F8)));
            }

            if (changes.Count != 0) { menu.Add(changes); }
        }

        if (copies.Count != 0) { menu.Add(copies); }

        // The image explorer has these in the image's menu.
        if (!IsExplorer) { menu.Add(OfPane()); }
        return menu;
    }

    // The menu of a pane's whole image, under the dots of its buttons and where its list has no row: what no button does.
    private List<IReadOnlyList<TreeAction>> ImageMenu()
    {
        List<IReadOnlyList<TreeAction>> menu = [];
        if (_active.Location is ImageLocation shown)
        {
            List<TreeAction> whole =
            [
                Hinted($"Convert {shown.Title}…", "Save a copy in another image format", () => _ = PickConversion(() => shown.Image, shown.Number))
            ];

            if (shown.Volume is IRenamableVolume && ImageEdits.CanChange(shown.Image))
            {
                whole.Add(new(Icon: null, "Change the Volume…", () => _ = RenameVolume(_active)));
            }

            menu.Add(whole);
        }

        if (_active.Location is ImageLocation { Number: not null, Volume: { } volume and not ITapeVolume })
        {
            List<TreeAction> rescue = [Hinted("Check for Damage…", "Look for files that don't read or share sectors, and offer repairs", () => _ = CheckVolume())];
            if (volume is IRecoverableVolume)
            {
                rescue.Add(Hinted("Recover Deleted Files…", "List deleted files that are still whole", () => _ = RecoverFiles()));
            }

            menu.Add(rescue);
        }

        ImageLocation? disk = _active.Location as ImageLocation;
        if (disk is not null && disk.Volume is not ITapeVolume && (disk.Volume is not null || !disk.Image.IsRecording))
        {
            List<TreeAction> actions = [Hinted("Format Disk…", "Replace everything on the disk with an empty one", () => _ = FormatDisk())];
            if (PartitionTables.Takes(disk.Image.Bytes, disk.Image.Extension, disk.Image.Readings))
            {
                actions.Add(new(Icon: null, "Partitions…", () => _ = ShowPartitions()));
            }

            menu.Add(actions);
        }

        if (IsFiles(_active) && _active.Location is ImageLocation { Volume: IDirectoryVolume })
        {
            menu.Add([new(Icon: null, "New Directory…", () => _ = MakeDirectory(), new(Key.F7))]);
        }

        menu.Add(OfPane());
        return menu;
    }

    private TreeAction[] OfPane()
    {
        TreeAction read = new(Icon: null, "Read Again", () => _ = _active.ReadAgain(), new(Key.R, KeyModifiers.Control))
        {
            Hint = _active.Location is ImageLocation ? "Read the image again, to see what has changed" : null
        };

        // The media library has no tabs.
        return
        [
            .. IsExplorer ? (TreeAction[])[new(Icon: null, "New Tab", _active.Duplicate, new(Key.T, KeyModifiers.Control))] : [],
            read,
            new(Icon: null, "Select All", _active.SelectAll)
        ];
    }

    private static TreeAction Hinted(string title, string hint, Action run, KeyGesture? keys = null) =>
        new(Icon: null, title, run, keys) { Hint = hint };

    /// <summary>
    ///  Gets whether a pane takes what is dragged over it.
    /// </summary>
    /// <param name="pane">The pane, one of this window's.</param>
    /// <param name="data">What is dragged.</param>
    /// <returns>Whether it can be dropped there.</returns>
    /// <remarks>
    ///  <para>
    ///   A local folder takes files dragged from an image in the other pane, and an image takes any. What is dropped from
    ///   the system is copied to an image's files, added to a library, and opened anywhere else. From the other window's
    ///   panes only local files are taken, as this window's commands are for its own.
    ///  </para>
    /// </remarks>
    internal bool CanDrop(MediaPane pane, IDataTransfer data)
    {
        if (data.TryGetValue(MediaPane.Dragged) is not { } from) { return data.Contains(DataFormat.File); }
        if (!IsOwn(from))
        {
            bool takes = IsFiles(pane) || pane.Location is ImagesLocation || LibraryOf(pane) is not null;
            return takes && LocalPaths(from).Length != 0;
        }

        return from != pane && from.Location is not ImagesLocation && ((IsFiles(pane) && !IsInTitles(from))
            || (pane.Location is LocalLocation && from.Selected.All(item => item.File is not null))
            || (LibraryOf(pane) is not null && LocalPaths(from).Length != 0));
    }

    private bool IsOwn(MediaPane pane) => pane == _left || pane == _right;

    private static bool IsFiles(MediaPane pane) => pane.Location is ImageLocation { CanChange: true };

    // Whether a pane has titles or releases selected, which only another library takes. A release's image is a file too.
    private static bool IsInTitles(MediaPane pane) => Movable(pane) is { } entries && entries[0].Keys != LibraryTitles.ImageKeys;

    // Files dragged from an image with Shift are moved.
    private bool IsMove(DragEventArgs e) => e.KeyModifiers.HasFlag(KeyModifiers.Shift)
        && e.DataTransfer.TryGetValue(MediaPane.Dragged) is { } from
        && IsOwn(from)
        && from.Location is ImageLocation { CanChange: true };

    private void Drop(MediaPane pane, IDataTransfer data, bool move)
    {
        if (!CanDrop(pane, data)) { return; }
        if (data.TryGetValue(MediaPane.Dragged) is { } from)
        {
            if (LibraryOf(pane) is { } to && LocalPaths(from) is { Length: > 0 } files)
            {
                Activate(pane);
                _ = AddImages(to, files);
                return;
            }

            if (!IsOwn(from))
            {
                Activate(pane);
                string[] dropped = LocalPaths(from);
                if (pane.Location is ImageLocation image)
                {
                    _ = CopyIn([], dropped, image, source: null);
                    return;
                }

                foreach (string path in dropped) { OpenPath(path); }
                return;
            }

            Activate(from);
            _ = Copy(move: move);
            return;
        }

        Activate(pane);
        string[] paths = [.. (data.TryGetFiles() ?? []).Select(item => item.TryGetLocalPath()).OfType<string>()];
        if (IsFiles(pane) && pane.Location is ImageLocation on)
        {
            _ = CopyIn([], paths, on, source: null);
            return;
        }

        if (LibraryOf(pane) is { } library && paths.Length != 0)
        {
            _ = AddImages(library, paths);
            return;
        }

        foreach (string path in paths) { OpenPath(path); }
    }

    // The place whose files the active pane's commands change, or null with a word on why there is none.
    private ImageLocation? OnImage(string what)
    {
        if (IsWorking()) { return null; }
        if (_active.Location is ImageLocation on && on.Number is not null) { return on; }
        Notify(IsExplorer ? $"{what} on an image here. Open one first." : $"{what} on an image, in the image explorer.", "info");
        return null;
    }

    private async Task SetLocked(bool locked)
    {
        if (OnImage($"Files are {(locked ? "locked" : "unlocked")} only") is not { } on) { return; }
        MediaFile[] files = [.. _active.Selected.Select(item => item.File).OfType<MediaFile>()];
        await Change(on, $"{(locked ? "Lock" : "Unlock")} {Named(files)}", editor =>
        {
            foreach (MediaFile file in files)
            {
                editor.Change(volume => volume.SetLocked(file.Path, locked));
            }

        });
    }

    private async Task Delete(ImageLocation on, IReadOnlyList<MediaItem> items)
    {
        MediaFile[] files = [.. items.Select(item => item.File).OfType<MediaFile>()];
        if (files.Length == 0) { return; }
        await ChangeNow(on, $"Delete {Named(files)}", editor => editor.Delete(files, on.Directory));
    }

    private static string Named(MediaFile[] files) => files is [{ } only] ? only.Name : $"{files.Length:N0} Files";

    // Makes one change to an image, off the window's thread, and shows it. All of it is made, or none.
    private Task Change(ImageLocation on, string name, Action<VolumeEditor> change) => Work(() => ChangeNow(on, name, change));

    private async Task ChangeNow(ImageLocation on, string name, Action<VolumeEditor> change)
    {
        ImageEdit edit = await Task.Run(() =>
        {
            ImageEdit edit = ImageEdits.For(on.Image);
            VolumeEditor editor = new(edit, on.Number ?? 1);
            change(editor);
            editor.Commit(name);
            return edit;
        });

        await Changed(edit.Path);
    }

    // Gives whether files are being copied or images changed, with a word on it.
    private bool IsWorking()
    {
        if (_working) { Notify("Files are still being copied, changed or saved. Do this once that is done.", "info"); }
        return _working;
    }

    // Does one thing to files at a time, and says why it could not.
    private async Task Work(Func<Task> work)
    {
        if (IsWorking()) { return; }
        _working = true;
        try
        {
            await work();
        }
        catch (OperationCanceledException)
        {
            // Stopped by its question, with nothing changed.
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Notify(exception.Message);
        }
        finally
        {
            _working = false;
        }
    }

    // Shows an image as it is now, wherever it is open.
    private async Task Changed(string path)
    {
        KeepUnsaved();
        await _left.ImageChanged(path);
        await _right.ImageChanged(path);
        await LeaveStale(path);
        ShowPlaces();

        // A folder's row is not read again, but its preview describes the image.
        if (_active.Selected is [{ Kind: MediaItemKind.Image, LocalPath: { } row }] && ImageEdits.IsSame(row, path))
        {
            ShowPreview();
        }
    }

    // Keeps the image files with changes that are not saved as they are now, off the window's thread, each time in its turn.
    private void KeepUnsaved()
    {
        UnsavedImage[] images = [.. ImageEdits.Unsaved.Select(edit => edit.ToKeep()).OfType<UnsavedImage>()];
        Task before = _keeping;
        _keeping = Keep();

        async Task Keep()
        {
            await before;
            try
            {
                await Task.Run(() => _kept.Keep(images));
                _notKept = false;
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // Said once, until it works again.
                if (_notKept) { return; }
                _notKept = true;
                Notify($"Changes are not kept in case Retrocore stops, so save them soon. {exception.Message}", "warning");
            }
        }
    }

    /// <summary>
    ///  Offers the changes of each window that did not close as it should. Cancel leaves them for the next time.
    /// </summary>
    /// <returns>When every question is answered.</returns>
    internal async Task Recover()
    {
        IReadOnlyList<UnsavedImages> left = [];
        try
        {
            left = await Task.Run(() => UnsavedImages.Left());
            foreach (UnsavedImages window in left)
            {
                IReadOnlyCollection<UnsavedImage> still = await BringBack(window.Images);
                await Task.Run(() =>
                {
                    if (still.Count == 0) { window.Discard(); }
                    else { window.Keep(still); }
                });
            }
        }
        catch (OperationCanceledException)
        {
            // The window closed before the changes were back; they are still kept.
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Notify($"The changes that were not saved could not be brought back, and are still kept. {exception.Message}");
        }
        finally
        {
            foreach (UnsavedImages window in left) { window.Dispose(); }
        }
    }

    // Asks about the images one window left, and brings them back or not. Gives those to keep for the next time.
    private async Task<IReadOnlyCollection<UnsavedImage>> BringBack(IReadOnlyCollection<UnsavedImage> images)
    {
        string? answer = await Dialog.Ask(
            _overlay,
            $"Retrocore stopped with changes to {NamesOf(images)} that were not saved. Bring them back?",
            ["Bring Back", "Discard"]).WaitAsync(_closed.Token);

        if (answer != "Bring Back") { return answer is null ? images : []; }
        IReadOnlyCollection<UnsavedImage> still = images;

        // Something begun before the question, such as a long copy, is finished first.
        while (_working) { await Task.Delay(100, _closed.Token); }

        // As work, so that the window does not close, or change an image, before they are back.
        await Work(async () =>
        {
            IReadOnlyList<UnsavedImage> changed = await Task.Run(() => ImageEdits.Recover(images));
            foreach (UnsavedImage image in images) { await Changed(image.Path); }

            // Kept as this window's own before the other's are deleted.
            await _keeping;
            if (!_notKept) { still = changed; }
            if (changed.Count != images.Count)
            {
                Notify($"The changes to {NamesOf(images.Except(changed))} are back, not saved yet. A dot marks the tabs that show them, and the others are under Unsaved.", "info");
            }

            if (changed.Count != 0)
            {
                Notify($"{NamesOf(changed)} has other changes here, so those from before are still kept, for the next time.", "warning");
            }
        });

        return still;

        static string NamesOf(IEnumerable<UnsavedImage> images) => Names([.. images.Select(image => Path.GetFileName(image.Path))]);
    }

    // The first few names of a list.
    private static string Names(IReadOnlyList<string> names) => string.Join(", ", names.Take(5)) + (names.Count > 5 ? "…" : "");

    // Copies files, those of the rows and those at the paths, to a volume's directory, as one change; and when they are
    // moved, deletes those copied whole from the place they are in, as one with it. All of that is done, or none.
    private async Task CopyIn(IReadOnlyList<MediaItem> items, IReadOnlyList<string> paths, ImageLocation to, ImageLocation? source) => await Work(async () =>
    {
        NameTaken? answer = null;
        List<ImageEdit> changed = [];
        VolumeImport import = await Task.Run(() =>
        {
            ImageEdit edit = ImageEdits.For(to.Image);
            ImageEdit? moved = source is null ? null : ImageEdits.For(source.Image);
            if (moved == edit)
            {
                if (source?.Number != to.Number)
                {
                    throw new IOException("Files are not moved between the volumes of one image. Copy them, then delete them.");
                }

                VolumeImport.CheckMove([.. items.Select(item => item.File).OfType<MediaFile>()], source?.Directory ?? "", to.Directory);
            }

            VolumeEditor editor = new(edit, to.Number ?? 1);
            VolumeEditor? originals = moved is null ? null : moved == edit ? editor : new(moved, source?.Number ?? 1);
            VolumeImport import = new(editor, Taken, path => Converts(path, to.Volume?.FileSystem ?? "The other system"));
            import.Files([.. items.Select(item => item.LocalPath).OfType<string>(), .. paths], to.Directory);
            foreach (IGrouping<IMediaVolume?, MediaItem> volume in items.GroupBy(item => item.Volume))
            {
                if (volume.Key is { } from)
                {
                    import.Files(from, volume.Select(item => item.File).OfType<MediaFile>(), to.Directory);
                }
            }

            originals?.Delete(import.Copied, source?.Directory ?? "");
            string name = $"{(source is null ? "Copy" : "Move")} {(import.Copies == 1 ? "1 File" : $"{import.Copies:N0} Files")}";
            editor.Commit(name, changed);
            if (originals != editor) { originals?.Commit(name, changed); }
            return import;
        });

        foreach (ImageEdit edit in changed) { await Changed(edit.Path); }
        if (changed.Count == 0 && import.Problems.Count == 0) { return; }
        List<string> notes = [.. import.Renamed.Select(each => $"{each.From} is {each.To} there.")];
        if (import.Untyped != 0)
        {
            notes.Add($"{to.Volume?.FileSystem} keeps no types or addresses, so {Count(import.Untyped)} lost theirs.");
        }

        if (import.Conversions != 0)
        {
            notes.Add($"{Count(import.Conversions)} converted to {to.Volume?.FileSystem}'s form of text or BASIC.");
        }

        int kept = source is null ? 0 : items.Count - import.Copied.Count;
        if (kept != 0)
        {
            notes.Add($"{kept:N0} of the {items.Count:N0} selected stayed where they were, skipped or not copied whole.");
        }

        string verb = source is null || import.Copied.Count == 0 ? "Copied" : "Moved";
        Say($"{verb} {Count(import.Copies)} to {to.Image.Name}{(changed.Count == 0 ? "" : ", not saved yet")}.", notes, import.Problems);

        NameTaken Taken(string path) => answer ??= Dispatcher.UIThread.InvokeAsync(() => AskTaken(path)).GetAwaiter().GetResult();
        bool Converts(string path, string system) => Dispatcher.UIThread.InvokeAsync(() => AskConvert(path, system)).GetAwaiter().GetResult();
    });

    private static string Count(int files) => $"{files:N0} {(files == 1 ? "file" : "files")}";

    /// <summary>
    ///  Writes an image, asking first when its file is another than was read.
    /// </summary>
    /// <param name="edit">The image.</param>
    /// <returns>Whether it was written.</returns>
    internal async Task<bool> Save(ImageEdit edit)
    {
        bool saved = false;
        await Work(async () =>
        {
            if (!await MayChangeArchive(edit)) { return; }
            (ImageWrite write, string? note) = await Task.Run(() => edit.Save());
            if (write.Outcome == "conflict")
            {
                // The question is in this window, though the main window may have asked for the save.
                Activate();
                bool gone = edit.Drive is null && write.Revision is null;
                string question = gone
                    ? $"{edit.Name} is no longer there. Save it again?"
                    : $"{edit.Name} changed on disk since it was opened here. Replace it with yours? The one there is kept as its backup.";

                if (edit.Drive is { } on)
                {
                    question = $"The machine wrote to the {on.Medium} in {edit.Name} since it was read here, or the {on.Medium} was inserted again. Replace it with yours?";
                }

                string? answer = await Dialog.Ask(_overlay, question, [gone ? "Save" : "Replace"]).WaitAsync(_closed.Token);
                if (answer is null) { return; }
                (write, note) = await Task.Run(() => edit.Save(new Overwrite(write.Revision?.Sha256)));
                if (write.Outcome == "written" && edit is { Drive: { } drive, Replaced: { } undo })
                {
                    OfferUndo(drive, undo);
                }
            }

            saved = write.Outcome == "written";
            if (!saved)
            {
                note = edit.Drive is null
                    ? $"{edit.Name} could not be written: it or its folder is read-only, or it changed again."
                    : $"The {edit.Drive.Medium} in {edit.Name} changed again, so it was not replaced. Save once the machine leaves it alone.";
            }

            if (saved && edit.Drive is { IsTape: true })
            {
                note = $"The changed tape is in {edit.Name}, at its start. Save it from the drive's row in the main window to keep it in its image.";
            }
            else if (saved && edit.Drive is not null && !_warned)
            {
                _warned = true;
                note = $"The changed disk is in {edit.Name}. A program that has files open, or a system that keeps the directory in memory, can still write old data over it. Save it from the drive's row in the main window to keep it in its image.";
            }

            if (note is not null) { Notify(note, saved ? "info" : "error"); }
            await Changed(edit.Path);
            if (saved && edit.Drive is null) { ImageWritten?.Invoke(this, edit.Path); }
        });

        return saved;
    }

    // Offers to put back the disk with the machine's changes that a save replaced.
    private void OfferUndo(DriveDisk drive, string undo)
    {
        MachineHost host = _session.Host;
        string message = $"Your {drive.Medium} replaced the one that the machine wrote to in {drive.Name}.";
        Notification.Show(_notifications, message, "info", [("Put the Machine's Back", PutBack)]);

        void PutBack()
        {
            try
            {
                if (_session.Host != host)
                {
                    throw new InvalidOperationException("The machine has stopped or started since.");
                }

                // The disk it takes the place of is kept for Undo in its turn, and is still in this window's changes.
                _session.Device(drive.Id, "undo", new JsonObject { ["medium"] = undo, ["discard"] = true });
            }
            catch (Exception exception) when (exception is InvalidOperationException || MediaLocation.IsReadFailure(exception))
            {
                Notify(exception.Message);
            }
        }
    }

    /// <inheritdoc/>
    protected override void OnClosing(WindowClosingEventArgs e)
    {
        base.OnClosing(e);
        if (!_closing && AddingImages is { IsChanged: true } adding)
        {
            // It asks first, as what was changed is only there.
            e.Cancel = true;
            _closeAfterAdding = true;
            adding.Close();
            return;
        }

        if (!_closing && EditingStartup is { IsChanged: true } editing)
        {
            e.Cancel = true;
            _closeAfterStartup = true;
            editing.Close();
            return;
        }

        if (!_closing && Viewing is { IsChanged: true } viewing)
        {
            e.Cancel = true;
            _ = CloseKeeping(viewing);
            return;
        }

        if (_closing || (!_working && Unsaved.Count == 0 && !HasTyped)) { return; }
        e.Cancel = true;
        if (_overlay.Children.Count != 0) { return; }
        if (!IsWorking()) { _ = CloseAsync(); }
    }

    // The images that closing this window loses the changes of.
    private IReadOnlyList<ImageEdit> Unsaved => IsExplorer ? ImageEdits.Unsaved : [];

    // Asks what to do about the images with changes, and closes the window unless that is to stay.
    private async Task CloseAsync()
    {
        if (!await LeaveEditor()) { return; }
        IReadOnlyList<ImageEdit> unsaved = Unsaved;
        if (unsaved.Count == 0)
        {
            _closing = true;
            Close();
            return;
        }

        string names = Names([.. unsaved.Select(edit => edit.Name)]);
        string? answer = await Dialog.Ask(_overlay, $"Save the changes to {names}?", ["Save", "Don't Save"]);
        if (answer is null) { return; }
        if (answer == "Save")
        {
            foreach (ImageEdit edit in unsaved)
            {
                if (!await Save(edit)) { return; }
            }

            if (ImageEdits.Unsaved.Count != 0) { return; }
        }

        _closing = true;
        Close();
    }

    // Copies files, of one volume or of several as a search finds them, off the window's thread, asking there once what
    // to do about names that are taken. Gives whether every file was copied, with nothing wrong.
    private async Task<bool> CopyTo(IReadOnlyList<MediaItem> items, string folder, bool readable)
    {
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
                    VolumeCopy copy = new(from, Taken, copies.LastOrDefault()) { Readable = readable };
                    copies.Add(copy);
                    copy.Files(volume.Select(item => item.File).OfType<MediaFile>(), folder);
                }
            });
        }
        catch (OperationCanceledException)
        {
            stopped = true;
        }

        int copied = copies.Sum(copy => copy.Copies.Count);
        VolumeCopyProblem[] problems = [.. copies.SelectMany(copy => copy.Problems)];
        string files = Count(copied);
        string said = stopped ? $"Stopped after copying {files} to {folder}." : $"Copied {files} to {folder}.";
        Say(said, [], problems);
        return !stopped && problems.Length == 0 && copies.Sum(copy => copy.Skipped) == 0;

        NameTaken Taken(string path) => answer ??= Dispatcher.UIThread.InvokeAsync(() => AskTaken(path)).GetAwaiter().GetResult();
    }

    // Says what a copy came to, with the first few notes and problems.
    private void Say(string said, IReadOnlyList<string> notes, IReadOnlyList<VolumeCopyProblem> problems)
    {
        string[] lines = [.. notes, .. problems.Select(problem => $"{problem.Path}{(problem.Copied ? " (copied)" : "")}: {problem.Problem}")];
        string rest = lines.Length > 5 ? $"\n…and {lines.Length - 5:N0} more." : "";
        Notify($"{string.Join("\n", [said, .. lines.Take(5)])}{rest}", problems.Count == 0 ? "info" : "warning");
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

    // Whether text and BASIC programs of another system get this one's form. Cancel stops the copy.
    private async Task<bool> AskConvert(string path, string system) => await Dialog.Ask(
        _overlay,
        $"{path} is text or BASIC that {system} does not read as it is stored. Convert such files to {system}'s text? A program in a BASIC that it does not have becomes a listing.",
        ["Convert", "Copy as Stored"]).WaitAsync(_closed.Token) switch
    {
        "Convert" => true,
        "Copy as Stored" => false,
        _ => throw new OperationCanceledException()
    };

    // Whether a key pressed in the editor is the window's own.
    private static bool IsEditorKey(KeyEventArgs e) => (e.Key, e.KeyModifiers) switch
    {
        (Key.S or Key.F, KeyModifiers.Control) or (Key.F4, KeyModifiers.None) or (Key.P, KeyModifiers.Control | KeyModifiers.Shift) => true,
        (Key.F3 or Key.Escape, KeyModifiers.None) or (Key.F3, KeyModifiers.Shift) => true,
        (Key.F3, KeyModifiers.Control) => true,
        _ => false
    };

    // Whether details to review show beside the list, of the rows selected or in place of a title's.
    private bool IsReviewing => _details?.IsReviewing == true || _active.Selected.Any(item => item.ReviewKey is not null);

    private void OnKey(object? sender, KeyEventArgs e)
    {
        // A dialog has its own keys, and so does a box being typed in, but for the window's own.
        if (_overlay.Children.Count != 0) { return; }

        if (Comparing is { } compare)
        {
            switch (e.Key, e.KeyModifiers)
            {
                case (Key.F8, KeyModifiers.None):
                    compare.Step(1);
                    break;
                case (Key.F8, KeyModifiers.Shift):
                    compare.Step(-1);
                    break;
                case (Key.Escape, KeyModifiers.None):
                    StopComparing();
                    break;
                default:
                    return;
            }

            e.Handled = true;
            return;
        }

        if (_editor is { IsKeyboardFocusWithin: true } && !IsEditorKey(e)) { return; }

        // What acts on the panes brings them back from under the large preview or sectors first, but for what finds in those.
        bool isInLarge = e is { KeyModifiers: KeyModifiers.Control, Key: Key.F }
            && (_previewPart.IsKeyboardFocusWithin || _mapPart.IsKeyboardFocusWithin);

        if (!isInLarge && e is { KeyModifiers: KeyModifiers.Control, Key: Key.F or Key.R or Key.T or Key.W }
            or { KeyModifiers: KeyModifiers.Control or (KeyModifiers.Control | KeyModifiers.Shift), Key: Key.Tab }
            or { KeyModifiers: KeyModifiers.Alt, Key: Key.Left or Key.Right or Key.Up })
        {
            ShowPanes();
        }

        bool typing = FocusManager?.GetFocusedElement() is TextBox { IsReadOnly: false } box && box != _preview;
        bool list = _active.IsKeyboardFocusWithin && !typing;
        switch (e.Key, e.KeyModifiers)
        {
            case (Key.F3, KeyModifiers.Shift):
                FoldPreview();
                break;
            case (Key.F3, KeyModifiers.Control) when IsExplorer:
                FoldMap();
                break;
            case (Key.F3, KeyModifiers.None):
                TogglePreview();
                break;
            case (Key.F4, KeyModifiers.None):
                _ = Edit();
                break;
            case (Key.Escape, KeyModifiers.None) when _editor is { IsKeyboardFocusWithin: true }:
                _ = LeaveEditor();
                break;
            case (Key.Escape, KeyModifiers.None) when _map.Bytes is { IsKeyboardFocusWithin: true }:
                _map.View.Focus();
                break;
            case (Key.Escape, KeyModifiers.None) when !_panes.IsVisible:
                ShowPanes();
                break;
            case (Key.F5, KeyModifiers.None) when IsInTitles(_active):
                _ = CopyTitles();
                break;
            case (Key.F5, KeyModifiers.None):
                _ = Copy();
                break;
            case (Key.F6, KeyModifiers.None) when Movable(_active) is not null:
                _ = MoveEntries();
                break;
            case (Key.F6, KeyModifiers.None):
                _ = Copy(move: true);
                break;
            case (Key.Enter, KeyModifiers.Control) when !typing && IsReviewing:
                // Before the boxes beside the list, where Enter would change a check.
                _ = _details?.Press();
                break;
            case (Key.F2, KeyModifiers.None) when _active.Selected is [{ ReviewKey: not null }]:
                _details?.Reviewed.FocusFirst();
                break;
            case (Key.F2, KeyModifiers.None) when _active.Selected is [{ Described: not null }]:
                _ = EditDetails();
                break;
            case (Key.F2, KeyModifiers.None):
                _ = Rename();
                break;
            case (Key.Up or Key.Down, KeyModifiers.Alt | KeyModifiers.Shift) when list:
                _ = Reorder(later: e.Key == Key.Down);
                break;
            case (Key.F7, KeyModifiers.None):
                _ = MakeDirectory();
                break;
            case (Key.Delete, KeyModifiers.None) when list && _active.Location is ReviewLocation:
                // A key for one detail would take out all of a release's.
                break;
            case (Key.F8, KeyModifiers.None):
            case (Key.Delete, KeyModifiers.None) when list:
                _ = Delete();
                break;
            case (Key.S, KeyModifiers.Control):
                _ = Save();
                break;
            case (Key.Z, KeyModifiers.Control) when !typing:
                _ = Undo();
                break;
            case (Key.Y, KeyModifiers.Control) when !typing:
            case (Key.Z, KeyModifiers.Control | KeyModifiers.Shift) when !typing:
                _ = Undo(redo: true);
                break;
            case (Key.F9, KeyModifiers.None) when IsExplorer && _panes.IsVisible:
                ToggleSinglePane();
                break;
            case (Key.Tab, KeyModifiers.None) when list && TwoPanes:
                Activate(Other);
                _active.FocusList();
                break;
            case (Key.O, KeyModifiers.Control) when IsExplorer:
                _ = PickImage();
                break;
            case (Key.N, KeyModifiers.Control) when IsExplorer:
                _ = PickNewImage();
                break;
            case (Key.F, KeyModifiers.Control) when _mapPart.IsKeyboardFocusWithin && Map is not null:
                _map.Finder.FocusText();
                break;
            case (Key.F, KeyModifiers.Control) when _previewPart.IsKeyboardFocusWithin:
                _finder.FocusText();
                break;
            case (Key.F, KeyModifiers.Control):
                _active.FocusFilter();
                break;
            case (Key.P, KeyModifiers.Control | KeyModifiers.Shift):
                GoToAsked?.Invoke(this, EventArgs.Empty);
                break;
            case (Key.F, KeyModifiers.Control | KeyModifiers.Shift):
                if (IsExplorer)
                {
                    _active.FocusFilter();
                    break;
                }

                _ = SearchInside();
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
