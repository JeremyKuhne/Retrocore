// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Layout;
using Avalonia.Media;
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
    private SectorEditor? _bytes;

    // Which sector the bytes are of, and whether they can be typed over.
    private (string Image, int? Volume, bool IsRaw, int Index, bool CanEdit) _shown;

    // The bytes with the button that collapses them, or the strip in their place.
    private readonly DockPanel _open = new();
    private readonly FlatButton _strip;

    // The map with its bytes, under what finds in them.
    private readonly DockPanel _body = new();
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
        _scroll.Scroll += (_, e) => View.ScrollTo((int)Math.Round(e.NewValue));
        SetDock(_scroll, Dock.Bottom);
        FlatButton fold = FlatButton.Icon("chevron-right", "Collapse the Hex Dump");
        fold.VerticalAlignment = VerticalAlignment.Top;
        fold.Margin = new Thickness(0, 0, 12, 0);
        fold.Click += (_, _) => Fold();
        SetDock(fold, Dock.Right);
        _open.Children.AddRange([fold, _dump]);
        _strip = MediaWindow.Strip(new TextBlock { Text = "Hex", FontSize = 11 }, "Show the Sector's Bytes");
        _strip.Click += (_, _) => Fold();
        SetDock(_strip, Dock.Right);
        SetDock(_open, Dock.Right);
        ShowsBytes = true;
        _body.Children.AddRange([_strip, _open, _scroll, View]);

        Finder = new(() => View.Selected) { Margin = new Thickness(12, 0, 12, 8) };
        Finder.Changed += (_, _) => View.Mark(Finder.Sectors);
        Finder.Went += (_, match) =>
        {
            View.Pick(match.Parts[0].Sector);
            MarkMatch();
        };

        SetDock(Finder, Dock.Top);
        Children.AddRange([Finder, _body]);
    }

    /// <summary>
    ///  Occurs when the bytes are collapsed or opened here.
    /// </summary>
    internal event EventHandler? Folded;

    /// <summary>
    ///  Gets or sets whether the selected sector's bytes show, and not only the strip that opens them.
    /// </summary>
    internal bool ShowsBytes
    {
        get => _open.IsVisible;
        set
        {
            _open.IsVisible = value;
            _strip.IsVisible = !value;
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
    }

    /// <summary>
    ///  Goes back to a sector whose bytes were typed over and are not in the image yet.
    /// </summary>
    /// <param name="editor">Its bytes.</param>
    internal void Return(SectorEditor editor)
    {
        if (_bytes != editor)
        {
            View.Pick(editor.Index);
            _bytes = editor;
            _dump.Children.Clear();
            _dump.Children.Add(editor);
        }

        FocusBytes();
    }

    /// <summary>
    ///  Shows the selected sector as the image has it, without what was typed over it.
    /// </summary>
    internal void Discard()
    {
        _bytes = null;
        Follow();
    }

    /// <summary>
    ///  Gets whether the sectors are the disk's own (<see cref="RawDisk"/>), and not a volume's.
    /// </summary>
    internal bool IsRaw => _volume is RawDisk;

    // Whether the selected sector is one that did not read.
    private bool IsLost => _volume is RawDisk disk && !disk.Sectors[View.Selected].HasData;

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
        View.Show(map, empty, selected);
        Finder.Use(on, volume, map);
    }

    /// <summary>
    ///  Leaves the selected sector as it is when a file is shown next, as that is selected for its sector.
    /// </summary>
    /// <param name="file">The file's path.</param>
    internal void Expect(string file)
    {
        if (On is { } on) { _file = (on.Image.Key ?? on.Image.Name, on.Number, file); }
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
        SectorUse use = _map.Sectors[View.Selected];
        string has = OwnerOf(_map, View.Selected, IsLost);
        string name = _map.NameOf(View.Selected);
        if (_empty.Contains(View.Selected)) { has += ", empty"; }
        string problem = use.Problem is null ? "" : $"  ·  {use.Problem}";
        Said = $"{char.ToUpperInvariant(name[0])}{name[1..]}  ·  {has}{problem}{Goes(_map)}";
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

        Followed?.Invoke(this, EventArgs.Empty);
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
        if (_bytes is not null && _shown == now && _bytes.Contents.AsSpan().SequenceEqual(sector)) { return; }
        _shown = now;
        SectorEditor bytes = new(new SectorTarget(on, View.Selected, name, IsRaw), sector, canEdit, _font);
        bytes.Changed += (_, _) =>
        {
            if (bytes.IsChanged) { Edited?.Invoke(this, bytes); }
        };

        _bytes = bytes;
        _dump.Children.Clear();
        _dump.Children.Add(bytes);
        bytes.View.Loaded += (_, _) => MarkMatch();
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
