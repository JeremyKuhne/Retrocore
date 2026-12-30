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
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A volume's map, with the selected sector's bytes beside it.
/// </summary>
internal sealed class DiskMapPanel : DockPanel
{
    private readonly ScrollBar _scroll = new() { Orientation = Orientation.Horizontal, SmallChange = 1 };
    private readonly TextBox _bytes;

    // The bytes with the button that collapses them, or the strip in their place.
    private readonly DockPanel _open = new();
    private readonly FlatButton _strip;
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
        _bytes = new TextBox
        {
            IsReadOnly = true,
            AcceptsReturn = true,
            FontFamily = font,
            FontSize = 13,
            BorderThickness = new Thickness(0),
            Background = Brushes.Transparent,
            Padding = new Thickness(12, 0, 24, 0),
            TextWrapping = TextWrapping.NoWrap
        };

        AutomationProperties.SetName(_bytes, "The selected sector's bytes");
        AutomationProperties.SetName(View, "Disk map");
        _bytes.Resources["TextControlBorderThemeThicknessFocused"] = new Thickness(0);
        Palette.Alias(
            _bytes,
            ("TextControlBackground", Palette.Editor),
            ("TextControlBackgroundPointerOver", Palette.Editor),
            ("TextControlBackgroundFocused", Palette.Editor));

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
        _open.Children.AddRange([fold, _bytes]);
        _strip = MediaWindow.Strip(new TextBlock { Text = "Hex", FontSize = 11 }, "Show the Sector's Bytes");
        _strip.Click += (_, _) => Fold();
        SetDock(_strip, Dock.Right);
        SetDock(_open, Dock.Right);
        ShowsBytes = true;
        Children.AddRange([_strip, _open, _scroll, View]);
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
    ///  Gets the map, for its events and for the tour.
    /// </summary>
    internal DiskMapView View { get; } = new();

    /// <summary>
    ///  Gets the selected sector's place in the map, and its name.
    /// </summary>
    internal (int Index, string Name) Selected => (View.Selected, _map?.NameOf(View.Selected) ?? "");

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
        SectorUse use = _map.Sectors[View.Selected];
        string has = use.Files.Count != 0 ? string.Join(", ", use.Files) : _map.Parts.TryGetValue(View.Selected, out string? part) ? part : use.Kind switch
        {
            SectorKind.Free => "Free",
            SectorKind.Used => "Marked as used, but not in any file",
            SectorKind.Directory => "Disk directory",
            SectorKind.System => "Reserved for the operating system",
            SectorKind.Blank when IsLost => "Couldn't be read",
            SectorKind.Blank => "Blank",
            SectorKind.Written => "Has data",
            _ => "Not used by the file system"
        };

        string name = _map.NameOf(View.Selected);
        if (_empty.Contains(View.Selected)) { has += ", empty"; }
        string problem = use.Problem is null ? "" : $"  ·  {use.Problem}";
        string edits = !_canEdit || IsLost || _volume is RawDisk { CanWrite: false } ? "" : "  ·  Enter edits it";
        Said = $"{char.ToUpperInvariant(name[0])}{name[1..]}  ·  {has}{problem}{edits}";
        try
        {
            _bytes.Text = FilePreview.Bytes("", new MediaFile("", "", ""), _volume.ReadSector(View.Selected)).Text;
        }
        catch (InvalidDataException exception)
        {
            _bytes.Text = exception.Message;
        }

        Followed?.Invoke(this, EventArgs.Empty);
    }
}
