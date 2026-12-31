// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Layout;
using Avalonia.Media;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A volume's map, with the selected sector's bytes beside it.
/// </summary>
internal sealed class DiskMapPanel : DockPanel
{
    private readonly ScrollBar _scroll = new() { Orientation = Orientation.Horizontal, SmallChange = 1 };
    private readonly FontFamily _font;

    // The bytes, or why they do not read.
    private readonly DockPanel _dump = new() { Margin = new Thickness(0, 0, 12, 8) };
    private readonly TextBlock _problem = new() { FontSize = 13, Margin = new Thickness(12, 0, 24, 0) };
    // The sectors typed over whose bytes may not be in their images yet, one after another.
    private readonly List<SectorEditor> _typed = [];
    private SectorEditor? _bytes;

    // Which sector the bytes are of, and whether they can be typed over.
    private (string Image, int? Volume, bool IsRaw, int Index, bool CanEdit) _shown;

    // The bytes with the button that collapses them, or the strip in their place.
    private readonly DockPanel _open = new();
    private readonly FlatButton _strip;
    private readonly FlatButton _stripBelow;
    private readonly FlatButton _fold;
    private readonly FlatButton _foldBelow;

    // Where the bytes are: the one that says so is down, beside the one that moves them.
    private readonly FlatButton _isBeside = FlatButton.Icon("layout-sidebar-right", "The bytes are beside the map");
    private readonly FlatButton _toBelow = FlatButton.Icon("layout-panel-dock", "Move the Bytes Under the Map");
    private readonly FlatButton _toBeside = FlatButton.Icon("layout-sidebar-right-dock", "Move the Bytes Beside the Map");
    private readonly FlatButton _isUnder = FlatButton.Icon("layout-panel", "The bytes are under the map");

    // The map with its bytes, under what finds in them.
    private readonly Grid _body = new();

    // Scrolls them when the bytes are under the map and both don't fit.
    private readonly ScrollViewer _pane = new()
    {
        HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled, BringIntoViewOnFocusChange = false
    };

    // As high as a sector of 256 bytes shows whole.
    private const double MostBelow = 334;
    private bool _canEdit;
    private ISectorVolume? _volume;
    private SectorMap? _map;
    private IReadOnlySet<int> _empty = new HashSet<int>();
    private (string Image, int? Volume, string File)? _file;

    /// <summary>
    ///  Makes the panel, with no map yet.
    /// </summary>
    /// <param name="font">The font of the bytes, whose characters are of one width.</param>
    internal DiskMapPanel(FontFamily font)
    {
        _font = font;
        _problem.Themed(TextBlock.ForegroundProperty, Palette.Dim);
        AutomationProperties.SetName(View, "Disk map");
        View.Themed(DiskMapView.FileProperty, Palette.Dim);
        View.Themed(DiskMapView.OtherFileProperty, Palette.Disabled);
        View.Themed(DiskMapView.SelectedFileProperty, Palette.Focus);
        View.Themed(DiskMapView.SystemProperty, Palette.Seeking);
        View.Themed(DiskMapView.FreeProperty, Palette.Border);
        View.Themed(DiskMapView.ProblemProperty, Palette.Error);
        View.Themed(DiskMapView.TextProperty, Palette.Text);
        View.Margin = new Thickness(12, 0, 0, 8);
        View.Moved += (_, _) => Follow();
        View.Describe = Describe;
        _scroll.Scroll += (_, e) => View.ScrollTo((int)Math.Round(e.NewValue));
        SetDock(_scroll, Dock.Bottom);
        _fold = Folder("chevron-right");
        _foldBelow = Folder("chevron-down");
        _open.Children.AddRange([_fold, _foldBelow, _dump]);
        TextBlock beside = new() { Text = "Hex", FontSize = 11 };
        TextBlock under = new() { Text = "Hex", FontSize = 11 };
        _strip = MediaWindow.Strip(beside, "Show the sector's bytes");
        _stripBelow = MediaWindow.Strip(under, "Show the sector's bytes", isBelow: true);
        _strip.Click += (_, _) => Fold();
        _stripBelow.Click += (_, _) => Fold();
        DockPanel mapped = new();
        mapped.Children.AddRange([_scroll, View]);
        _body.Children.AddRange([mapped, _open, _strip, _stripBelow]);
        _toBelow.Click += (_, _) => Move(isBelow: true);
        _toBeside.Click += (_, _) => Move(isBelow: false);
        _isBeside.Down = _isUnder.Down = true;
        View.SizeChanged += (_, _) => FitMap();
        Lay();

        Finder = new(() => View.Selected);
        Finder.Changed += (_, _) =>
        {
            View.Mark(Finder.Sectors);
            SaySelected();
        };

        Finder.Went += (_, match) =>
        {
            View.Pick(match.Parts[0].Sector);
            MarkMatch();
        };

        StackPanel places = new()
        {
            Orientation = Orientation.Horizontal, Spacing = 4, Children = { _isBeside, _toBelow, _toBeside, _isUnder }
        };

        DockPanel tools = new() { Margin = new Thickness(12, 0, 12, 8) };
        SetDock(places, Dock.Right);
        tools.Children.AddRange([places, Finder]);
        SetDock(tools, Dock.Top);
        _pane.Content = _body;
        _pane.SizeChanged += (_, _) => FitMap();
        Children.AddRange([tools, _pane]);

        FlatButton Folder(string icon)
        {
            FlatButton fold = FlatButton.Icon(icon, "Collapse the Hex Dump");
            fold.VerticalAlignment = VerticalAlignment.Top;
            fold.Margin = new Thickness(0, 0, 12, 0);
            fold.Click += (_, _) => Fold();
            SetDock(fold, Dock.Right);
            return fold;
        }
    }

    /// <summary>
    ///  Occurs when the bytes are collapsed, opened, moved or shown otherwise here.
    /// </summary>
    internal event EventHandler? Folded;

    /// <summary>
    ///  Gets or sets whether the selected sector's bytes show, and not only the strip that opens them.
    /// </summary>
    internal bool ShowsBytes
    {
        get;
        set
        {
            field = value;
            Lay();
        }
    } = true;

    /// <summary>
    ///  Gets or sets whether the bytes are under the map, and not beside it.
    /// </summary>
    internal bool IsBelow
    {
        get;
        set
        {
            field = value;
            Lay();
        }
    }

    /// <summary>
    ///  Gets or sets the characters of the machine that the disk is for, or null while there are none.
    /// </summary>
    internal MachineCharacters? Characters
    {
        get;
        set
        {
            field = value;
            _bytes?.ShowCharacters(value, IsAscii);
        }
    }

    /// <summary>
    ///  Gets or sets whether the bytes are shown as ASCII, and not with the machine's characters.
    /// </summary>
    internal bool IsAscii
    {
        get;
        set
        {
            field = value;
            _bytes?.ShowCharacters(Characters, value);
        }
    }

    /// <summary>
    ///  Gets what finds text and bytes in the sectors.
    /// </summary>
    internal SectorFinder Finder { get; }

    /// <summary>
    ///  Gets the map, for its events and for the tour.
    /// </summary>
    internal DiskMapView View { get; } = new();

    /// <summary>
    ///  Gets the selected sector's place in the map, and its name.
    /// </summary>
    internal (int Index, string Name) Selected => (View.Selected, _map?.NameOf(View.Selected) ?? "");

    /// <summary>
    ///  Occurs when the selected sector's bytes are typed over.
    /// </summary>
    internal event EventHandler<SectorEditor>? Edited;

    /// <summary>
    ///  Gets the selected sector's bytes, or null when they do not read.
    /// </summary>
    internal SectorEditor? Bytes => _bytes;

    /// <summary>
    ///  Gives the selected sector's bytes the keyboard, opening them first.
    /// </summary>
    internal void FocusBytes()
    {
        if (!ShowsBytes) { Fold(); }
        UpdateLayout();
        _bytes?.FocusContents();
        _bytes?.View.ShowCaret();
    }

    /// <summary>
    ///  Goes back to a sector whose bytes were typed over and are not in the image yet.
    /// </summary>
    /// <param name="editor">Its bytes.</param>
    internal void Return(SectorEditor editor)
    {
        if (_bytes != editor && On is { } on)
        {
            // The map can be another image's by now.
            bool isHere = editor.Target.On.Image.Key == on.Image.Key && editor.Target.On.Number == on.Number;
            if (isHere) { View.Pick(editor.Index); }
            if (_bytes != editor)
            {
                _shown = default;
                Place(editor);
                Said = editor.Target.Title;
                Followed?.Invoke(this, EventArgs.Empty);
            }
        }

        FocusBytes();
    }

    /// <summary>
    ///  Gets a sector that was typed over and is not in its image yet, or null.
    /// </summary>
    internal SectorEditor? Unstored => _typed.Find(editor => editor.IsChanged);

    /// <summary>
    ///  Drops what was typed over a sector, which shows as the image has it.
    /// </summary>
    /// <param name="editor">Its bytes.</param>
    internal void Discard(SectorEditor editor)
    {
        _typed.Remove(editor);
        if (_bytes != editor) { return; }
        _bytes = null;
        Follow();
    }

    /// <summary>
    ///  Gets whether the sectors are the disk's own (<see cref="RawDisk"/>), and not a volume's.
    /// </summary>
    internal bool IsRaw => _volume is RawDisk;

    // Whether the selected sector is one that did not read.
    private bool IsLost => HasNoData(View.Selected);

    private bool HasNoData(int index) => _volume is RawDisk disk && !disk.Sectors[index].HasData;

    /// <summary>
    ///  Occurs when what is said of the selected sector changes.
    /// </summary>
    internal event EventHandler? Followed;

    /// <summary>
    ///  Gets the selected sector's name, and what has it.
    /// </summary>
    internal string Said { get; private set; } = "";

    /// <summary>
    ///  Gets the paths of the files that have the selected sector.
    /// </summary>
    internal IReadOnlyList<string> Files => _map is null ? [] : _map.Sectors[View.Selected].Files;

    /// <summary>
    ///  Gets where the volume is, once there is a map.
    /// </summary>
    internal ImageLocation? On { get; private set; }

    /// <summary>
    ///  Shows a volume's map.
    /// </summary>
    /// <param name="on">Where the volume is.</param>
    /// <param name="volume">The volume.</param>
    /// <param name="map">Its map.</param>
    /// <param name="empty">The sectors of the directory and the system that have nothing in them.</param>
    /// <param name="file">
    ///  The path of the file to select the first sector of, or null. The same one as the last time, or one that has the
    ///  selected sector, leaves the selection.
    /// </param>
    /// <param name="canEdit">Whether the image can be changed.</param>
    internal void Show(ImageLocation on, ISectorVolume volume, SectorMap map, IReadOnlySet<int> empty, string? file, bool canEdit)
    {
        On = on;
        _volume = volume;
        _map = map;
        int selected = View.Selected;
        (string Image, int? Volume, string File)? shown = file is null
            ? null
            : (on.Image.Key ?? on.Image.Name, on.Number, file);

        bool hasIt = file is not null && selected < map.Sectors.Count && map.Sectors[selected].Files.Contains(file);
        if (file is not null && shown != _file && !hasIt)
        {
            for (int index = 0; index < map.Sectors.Count; index++)
            {
                if (!map.Sectors[index].Files.Contains(file)) { continue; }
                selected = index;
                break;
            }
        }

        _file = shown;
        _empty = empty;
        _canEdit = canEdit;

        // Before the sector shows, as what was found in another volume is not in this one.
        Finder.Use(on, volume, map);
        View.Show(map, empty, selected);
        FitMap();
    }

    /// <summary>
    ///  Leaves the selected sector as it is when a file is shown next, as that is selected for its sector.
    /// </summary>
    /// <param name="file">The file's path.</param>
    internal void Expect(string file)
    {
        if (On is { } on) { _file = (on.Image.Key ?? on.Image.Name, on.Number, file); }
    }

    // Puts the bytes beside the map or under it, opening them.
    private void Move(bool isBelow)
    {
        IsBelow = isBelow;
        ShowsBytes = true;
        Folded?.Invoke(this, EventArgs.Empty);
    }

    // Gives the map no more height than it uses, so that bytes under it follow it, and scrolls both when
    // there is not the height for a map that is easy to read and a whole sector of 256 bytes.
    private void FitMap()
    {
        double height = _pane.Bounds.Height;
        if (height == 0) { return; }
        if (!IsBelow || !ShowsBytes)
        {
            _body.RowDefinitions[0].MaxHeight = double.PositiveInfinity;
            _body.Height = height;
            return;
        }

        double around = View.Margin.Bottom + (_scroll.IsVisible ? _scroll.Bounds.Height : 0);
        _body.RowDefinitions[0].MaxHeight = View.MostHeight + around;
        _body.Height = Math.Max(height, View.PlainHeight + around + MostBelow);
    }

    // Lays out the map and the bytes, or the strip in their place.
    private void Lay()
    {
        _isBeside.IsVisible = _toBelow.IsVisible = !IsBelow;
        _toBeside.IsVisible = _isUnder.IsVisible = IsBelow;
        _open.IsVisible = ShowsBytes;
        _fold.IsVisible = _strip.IsVisible = !IsBelow;
        _foldBelow.IsVisible = _stripBelow.IsVisible = IsBelow;
        _strip.IsVisible &= !ShowsBytes;
        _stripBelow.IsVisible &= !ShowsBytes;
        _dump.HorizontalAlignment = IsBelow ? HorizontalAlignment.Left : HorizontalAlignment.Stretch;
        _body.ColumnDefinitions = ColumnDefinitions.Parse(IsBelow ? "*" : "*,Auto");
        _body.RowDefinitions = RowDefinitions.Parse(!IsBelow ? "*" : ShowsBytes ? $"*,{MostBelow}" : "*,22");
        FitMap();
        foreach (Control part in new Control[] { _open, _strip, _stripBelow })
        {
            Grid.SetColumn(part, IsBelow ? 0 : 1);
            Grid.SetRow(part, IsBelow ? 1 : 0);
        }
    }

    private void Fold()
    {
        ShowsBytes = !ShowsBytes;
        View.Focus();
        Folded?.Invoke(this, EventArgs.Empty);
    }

    // Shows the selected sector's bytes, and what has it.
    private void Follow()
    {
        if (_volume is null || _map is null) { return; }
        _scroll.Maximum = Math.Max(0, View.Columns - View.ColumnsShown);
        _scroll.ViewportSize = View.ColumnsShown;
        _scroll.LargeChange = View.ColumnsShown;
        _scroll.Value = View.Left;
        _scroll.IsVisible = View.Columns > View.ColumnsShown;
        Finder.Follow();
        string name = _map.NameOf(View.Selected);
        try
        {
            Dump(_volume.ReadSector(View.Selected), name);
        }
        catch (InvalidDataException exception)
        {
            _bytes = null;
            _problem.Text = exception.Message;
            _dump.Children.Clear();
            _dump.Children.Add(_problem);
        }

        SaySelected();
    }

    // Says what the selected sector is, which a map that is about to show does not have yet.
    private void SaySelected()
    {
        if (_map is null || View.Selected >= _map.Sectors.Count) { return; }
        Said = $"{Describe(View.Selected)}{Goes(_map)}";
        Followed?.Invoke(this, EventArgs.Empty);
    }

    // A sector's name and what has it.
    private string Describe(int index)
    {
        if (_map is null) { return ""; }
        string name = _map.NameOf(index);
        string empty = _empty.Contains(index) ? ", empty" : "";
        string problem = _map.Sectors[index].Problem is { } wrong ? $"  ·  {wrong}" : "";
        return $"{char.ToUpperInvariant(name[0])}{name[1..]}  ·  {OwnerOf(_map, index, HasNoData(index))}{empty}{problem}";
    }

    // Says where the rest of a match is that is in several sectors.
    private string Goes(SectorMap map)
    {
        IReadOnlyList<SectorPart> parts = Finder.Match?.Parts ?? [];
        if (parts.Count < 2) { return ""; }
        int at = parts.TakeWhile(part => part.Sector != View.Selected).Count();
        return at < parts.Count - 1
            ? $"  ·  the match continues in {map.NameOf(parts[at + 1].Sector)}"
            : $"  ·  the match starts in {map.NameOf(parts[0].Sector)}";
    }

    // Shows a sector's bytes. The same ones stay, with what is typed over them.
    private void Dump(byte[] sector, string name)
    {
        if (On is not { } on) { return; }
        bool canEdit = _canEdit && !IsLost && _volume is not RawDisk { CanWrite: false };
        (string, int?, bool, int, bool) now = (on.Image.Key ?? on.Image.Name, on.Number, IsRaw, View.Selected, canEdit);
        if (_bytes is not null && _shown == now && _bytes.Contents.AsSpan().SequenceEqual(sector))
        {
            _bytes.Target.Renew(on);
            return;
        }

        _shown = now;
        SectorTarget target = new(on, View.Selected, name, IsRaw);

        // One that was typed over and left before it could be stored is as it was left.
        if (_typed.Find(editor => editor.IsChanged && editor.Target.IsSame(target) && editor.Contents.AsSpan().SequenceEqual(sector)) is { } typed)
        {
            typed.Target.Renew(on);
            Place(typed);
            return;
        }

        bool isApple = _volume is { } volume && FilePreview.IsApple(volume.FileSystem);
        SectorEditor bytes = new(target, sector, canEdit, isApple, _font);
        bytes.Changed += (_, _) =>
        {
            if (!bytes.IsChanged) { return; }
            if (!_typed.Contains(bytes))
            {
                _typed.RemoveAll(editor => !editor.IsChanged);
                _typed.Add(bytes);
            }

            Edited?.Invoke(this, bytes);
        };

        bytes.Switched += (_, _) =>
        {
            IsAscii = !IsAscii;
            Folded?.Invoke(this, EventArgs.Empty);
        };

        Place(bytes);
        bytes.View.Loaded += (_, _) => MarkMatch();
    }

    // Shows a sector's bytes in the place of another's, which can have the keyboard, as when a match is gone to.
    private void Place(SectorEditor bytes)
    {
        SectorEditor? before = _bytes;
        bool focused = before?.IsKeyboardFocusWithin == true;
        _bytes = bytes;
        bytes.ShowCharacters(Characters, IsAscii);
        _dump.Children.Clear();
        _dump.Children.Add(bytes);

        // The same sector, read again after a change, goes on at the same byte.
        bool isAgain = before is not null && !bytes.IsChanged && before.Target.IsSame(bytes.Target);
        if (before is not null && isAgain) { bytes.View.Follow(before.View); }
        if (focused) { bytes.FocusContents(); }
    }

    // Selects what was found in the bytes shown, once they are laid out, which says how many rows fit.
    private void MarkMatch()
    {
        SectorPart match = Finder.Match?.Parts.FirstOrDefault(part => part.Sector == _shown.Index) ?? default;
        if (_bytes?.View is { IsLoaded: true } bytes && match.Length != 0)
        {
            bytes.Select(match.Offset, match.Length);

            // One that goes on in the next row shows whole.
            int last = (match.Offset + match.Length - 1) / HexView.RowLength;
            bytes.ScrollTo(Math.Max(bytes.Top, last - bytes.RowsShown + 1));
        }
    }

    /// <summary>
    ///  Says what has a sector.
    /// </summary>
    /// <param name="map">The map.</param>
    /// <param name="index">The sector's place in it.</param>
    /// <param name="isLost">Whether the sector did not read.</param>
    /// <returns>The files' names, or what else it is.</returns>
    internal static string OwnerOf(SectorMap map, int index, bool isLost)
    {
        SectorUse use = map.Sectors[index];
        if (use.Files.Count != 0) { return string.Join(", ", use.Files); }
        return map.Parts.TryGetValue(index, out string? part) ? part : use.Kind switch
        {
            SectorKind.Free => "Free",
            SectorKind.Used => "Marked as used, but not in any file",
            SectorKind.Directory => "Disk directory",
            SectorKind.System => "Reserved for the operating system",
            SectorKind.Blank when isLost => "Couldn't be read",
            SectorKind.Blank => "Blank",
            SectorKind.Written => "Has data",
            _ => "Not used by the file system"
        };
    }
}
