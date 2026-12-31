// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  A volume's sectors, each a cell in the colour of what has it: a column is a track, or as many blocks.
/// </summary>
/// <remarks>
///  <para>
///   The files take turns at two shades, in the order of their first sectors, and the file of the selected sector has a
///   colour of its own, so a file in pieces is seen whole. The selected sector's name and use are shown below the map as text.
///  </para>
/// </remarks>
internal sealed class DiskMapView : Control
{
    /// <summary>
    ///  Defines the brush of one file in two.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> FileProperty = AvaloniaProperty.Register<DiskMapView, IBrush?>(nameof(File));

    /// <summary>
    ///  Defines the brush of the other files.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> OtherFileProperty = AvaloniaProperty.Register<DiskMapView, IBrush?>(nameof(OtherFile));

    /// <summary>
    ///  Defines the brush of the selected file.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> SelectedFileProperty = AvaloniaProperty.Register<DiskMapView, IBrush?>(nameof(SelectedFile));

    /// <summary>
    ///  Defines the brush of the directory's and the system's sectors.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> SystemProperty = AvaloniaProperty.Register<DiskMapView, IBrush?>(nameof(System));

    /// <summary>
    ///  Defines the brush of the lines around the free sectors.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> FreeProperty = AvaloniaProperty.Register<DiskMapView, IBrush?>(nameof(Free));

    /// <summary>
    ///  Defines the brush of the sectors with something wrong.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> ProblemProperty = AvaloniaProperty.Register<DiskMapView, IBrush?>(nameof(Problem));

    /// <summary>
    ///  Defines the brush of the line around the selected sector.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> TextProperty = AvaloniaProperty.Register<DiskMapView, IBrush?>(nameof(Text));

    private const double SmallestCell = 6;
    private const double LowestCell = 3;
    private const double LargestCell = 22;
    private const double PlainCell = 8;

    // How many times as wide as high a cell gets to fill a wide window.
    private const double WidestCell = 4;

    private SectorMap? _map;
    private IReadOnlySet<int> _empty = new HashSet<int>();
    private IReadOnlySet<int> _found = new HashSet<int>();
    private bool[] _isOther = [];
    private int _left;

    static DiskMapView()
    {
        AffectsRender<DiskMapView>(
            FileProperty,
            OtherFileProperty,
            SelectedFileProperty,
            SystemProperty,
            FreeProperty,
            ProblemProperty,
            TextProperty);

        FocusableProperty.OverrideDefaultValue<DiskMapView>(defaultValue: true);
        ClipToBoundsProperty.OverrideDefaultValue<DiskMapView>(defaultValue: true);
    }

    /// <summary>
    ///  Raised as the selected sector or the columns shown change.
    /// </summary>
    internal event EventHandler? Moved;

    /// <summary>
    ///  Raised when a sector is selected here with the mouse or the keyboard.
    /// </summary>
    internal event EventHandler? Picked;

    /// <summary>
    ///  Raised to open the selected sector.
    /// </summary>
    internal event EventHandler? Opened;

    /// <summary>
    ///  Gets the brush of one file in two.
    /// </summary>
    internal IBrush? File => GetValue(FileProperty);

    /// <summary>
    ///  Gets the brush of the other files.
    /// </summary>
    internal IBrush? OtherFile => GetValue(OtherFileProperty);

    /// <summary>
    ///  Gets the brush of the selected file.
    /// </summary>
    internal IBrush? SelectedFile => GetValue(SelectedFileProperty);

    /// <summary>
    ///  Gets the brush of the directory's and the system's sectors.
    /// </summary>
    internal IBrush? System => GetValue(SystemProperty);

    /// <summary>
    ///  Gets the brush of the lines around the free sectors.
    /// </summary>
    internal IBrush? Free => GetValue(FreeProperty);

    /// <summary>
    ///  Gets the brush of the sectors with something wrong.
    /// </summary>
    internal IBrush? Problem => GetValue(ProblemProperty);

    /// <summary>
    ///  Gets the brush of the line around the selected sector.
    /// </summary>
    internal IBrush? Text => GetValue(TextProperty);

    /// <summary>
    ///  Gets the selected sector's place in the map.
    /// </summary>
    internal int Selected { get; private set; }

    /// <summary>
    ///  Gets the first column shown.
    /// </summary>
    internal int Left => _left;

    /// <summary>
    ///  Gets how many columns the map has.
    /// </summary>
    internal int Columns => _map?.Tracks ?? 0;

    /// <summary>
    ///  Gets how many columns fit.
    /// </summary>
    internal int ColumnsShown => Math.Max(1, (int)(Bounds.Width / CellSize.Width));

    /// <summary>
    ///  Gets the height that the map can use at its width: that of its largest cells.
    /// </summary>
    internal double MostHeight =>
        Math.Max(1, _map?.PerTrack ?? 1) * Math.Clamp(Math.Floor(Bounds.Width / Math.Max(1, Columns)), SmallestCell, LargestCell);

    /// <summary>
    ///  Gets the height that the map is easy to read at, or all that it can use.
    /// </summary>
    internal double PlainHeight => Math.Min(MostHeight, Math.Max(1, _map?.PerTrack ?? 1) * PlainCell);

    private int LastLeft => Math.Max(0, Columns - ColumnsShown);

    // As large as shows the whole map, within what can be told apart and what looks like a cell. A track is always shown
    // whole, in lower cells when there is not the height for square ones, and in wider ones when there is more width.
    private Size CellSize
    {
        get
        {
            double wide = Math.Max(SmallestCell, Math.Floor(Bounds.Width / Math.Max(1, Columns)));
            double high = Math.Clamp(Math.Floor(Bounds.Height / Math.Max(1, _map?.PerTrack ?? 1)), LowestCell, LargestCell);
            high = Math.Min(wide, high);
            return new Size(Math.Max(SmallestCell, Math.Min(wide, high * WidestCell)), high);
        }
    }

    /// <summary>
    ///  Shows a map.
    /// </summary>
    /// <param name="map">The map.</param>
    /// <param name="empty">
    ///  The sectors of the directory and the system that have nothing in them, which are hollow.
    /// </param>
    /// <param name="selected">The sector to select. One past the end is the last.</param>
    internal void Show(SectorMap map, IReadOnlySet<int> empty, int selected)
    {
        _map = map;
        _empty = empty;
        _isOther = new bool[map.Sectors.Count];
        Dictionary<string, bool> shades = [];
        bool isOther = false;
        for (int index = 0; index < _isOther.Length; index++)
        {
            if (map.Sectors[index].Files is not [string file, ..]) { continue; }
            if (!shades.TryGetValue(file, out bool shade)) { shades[file] = shade = isOther = !isOther; }
            _isOther[index] = shade;
        }

        Select(selected);
    }

    /// <summary>
    ///  Selects a sector and brings it into view.
    /// </summary>
    /// <param name="index">Its place in the map. One past an end is that end's.</param>
    internal void Select(int index)
    {
        if (_map is null) { return; }
        Selected = Math.Clamp(index, 0, _map.Sectors.Count - 1);
        int column = _map.PlaceOf(Selected).Track;
        _left = Math.Clamp(Math.Clamp(_left, column - ColumnsShown + 1, column), 0, LastLeft);
        Refresh();
    }

    /// <summary>
    ///  Selects a sector as a click on it does.
    /// </summary>
    /// <param name="index">Its place in the map.</param>
    internal void Pick(int index)
    {
        Select(index);
        Picked?.Invoke(this, EventArgs.Empty);
    }

    /// <summary>
    ///  Outlines the sectors that a search found.
    /// </summary>
    /// <param name="found">Their places in the map.</param>
    internal void Mark(IReadOnlySet<int> found)
    {
        _found = found;
        InvalidateVisual();
    }

    /// <summary>
    ///  Scrolls to a column.
    /// </summary>
    /// <param name="column">The column to show first.</param>
    internal void ScrollTo(int column)
    {
        column = Math.Clamp(column, 0, LastLeft);
        if (column == _left) { return; }
        _left = column;
        Refresh();
    }

    /// <inheritdoc/>
    public override void Render(DrawingContext context)
    {
        // What is drawn on is what the pointer presses.
        context.FillRectangle(Brushes.Transparent, new Rect(Bounds.Size));
        if (_map is null) { return; }
        Size size = CellSize;
        IReadOnlyList<string> chosen = _map.Sectors[Selected].Files;
        Pen free = new(Free);

        // Thinner in small cells, which would look filled.
        double thick = Math.Clamp(Math.Floor((Math.Min(size.Width, size.Height) - 1) / 4), 1, 2);
        Pen hollow = new(System, thick);
        Pen problem = new(Problem, thickness: 2);
        Pen match = new(Text);
        int next = _left + ColumnsShown + 1;
        int last = next < Columns ? _map.IndexOf(next, 0) : _map.Sectors.Count;
        for (int index = _map.IndexOf(_left, 0); index < last; index++)
        {
            SectorUse use = _map.Sectors[index];
            if (use is { Kind: SectorKind.Outside, Files.Count: 0 }) { continue; }
            Rect cell = Cell(index, size);
            IBrush? brush = use switch
            {
                { Files.Count: 0, Kind: SectorKind.Free or SectorKind.Blank } => null,
                { Files.Count: 0, Kind: SectorKind.Written } => File,
                { Files.Count: 0 } => System,
                _ when use.Files.Any(chosen.Contains) => SelectedFile,
                _ => _isOther[index] ? OtherFile : File
            };

            if (brush is null) { context.DrawRectangle(free, cell.Deflate(0.5)); }
            else if (_empty.Contains(index)) { context.DrawRectangle(hollow, cell.Deflate(thick / 2)); }
            else { context.FillRectangle(brush, cell); }
            if (_found.Contains(index)) { context.DrawRectangle(match, cell.Deflate(0.5)); }
            if (use.Problem is not null) { context.DrawRectangle(problem, cell.Deflate(1)); }
        }

        context.DrawRectangle(new Pen(Text, thickness: IsFocused || _found.Count != 0 ? 2 : 1), Cell(Selected, size).Inflate(1));
    }

    /// <inheritdoc/>
    protected override void OnSizeChanged(SizeChangedEventArgs e)
    {
        base.OnSizeChanged(e);

        // The scroll bar beside it is not changed while it is being laid out.
        Avalonia.Threading.Dispatcher.UIThread.Post(() => Select(Selected));
    }

    /// <inheritdoc/>
    protected override void OnGotFocus(FocusChangedEventArgs e)
    {
        base.OnGotFocus(e);
        InvalidateVisual();
    }

    /// <inheritdoc/>
    protected override void OnLostFocus(FocusChangedEventArgs e)
    {
        base.OnLostFocus(e);
        InvalidateVisual();
    }

    /// <inheritdoc/>
    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        base.OnPointerWheelChanged(e);
        double turned = e.Delta.Y != 0 ? e.Delta.Y : e.Delta.X;
        int left = _left;
        ScrollTo(_left - (int)Math.Round(turned * 3));

        // With nowhere to go, the pane that it is in scrolls.
        e.Handled = _left != left;
    }

    /// <inheritdoc/>
    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        if (_map is null || !e.GetCurrentPoint(this).Properties.IsLeftButtonPressed) { return; }
        Focus();
        e.Handled = true;
        Size size = CellSize;
        Point at = e.GetPosition(this);
        int column = _left + (int)(at.X / size.Width);
        int row = (int)(at.Y / size.Height);
        int index = _map.IndexOf(column, row);
        if (index < 0) { return; }
        bool isSame = index == Selected;
        Select(index);
        Picked?.Invoke(this, EventArgs.Empty);
        if (isSame && e.ClickCount == 2) { Opened?.Invoke(this, EventArgs.Empty); }
    }

    /// <inheritdoc/>
    protected override void OnKeyDown(KeyEventArgs e)
    {
        base.OnKeyDown(e);
        if (_map is null || e.KeyModifiers is not (KeyModifiers.None or KeyModifiers.Control)) { return; }
        bool control = e.KeyModifiers == KeyModifiers.Control;
        (int track, int place) = _map.PlaceOf(Selected);
        int first = Selected - place;
        int? to = (e.Key, control) switch
        {
            (Key.Up, false) => Selected - 1,
            (Key.Down, false) => Selected + 1,
            (Key.Left, false) => On(track - 1),
            (Key.Right, false) => On(track + 1),
            (Key.PageUp, false) => On(Math.Max(0, track - ColumnsShown)),
            (Key.PageDown, false) => On(Math.Min(Columns - 1, track + ColumnsShown)),
            (Key.Home, false) => first,
            (Key.End, false) => End(track),
            (Key.Home, true) => 0,
            (Key.End, true) => _map.Sectors.Count - 1,
            _ => null
        };

        if (to is { } index)
        {
            Select(index);
            Picked?.Invoke(this, EventArgs.Empty);
            e.Handled = true;
        }
        else if (e.Key == Key.Enter && !control)
        {
            Opened?.Invoke(this, EventArgs.Empty);
            e.Handled = true;
        }

        // The sector beside this one on a track, or that track's last when it has fewer, or this one past the disk.
        int On(int other) => other < 0 || other >= Columns
            ? Selected
            : _map.IndexOf(other, place) is >= 0 and int index ? index : End(other);

        int End(int track) => (track + 1 < Columns ? _map.IndexOf(track + 1, 0) : _map.Sectors.Count) - 1;
    }

    // A sector's cell, with a line between it and the next.
    private Rect Cell(int index, Size size)
    {
        (int track, int place) = _map?.PlaceOf(index) ?? default;
        return new(
            ((track - _left) * size.Width) + 1,
            (place * size.Height) + 1,
            size.Width - 1,
            size.Height - 1);
    }

    private void Refresh()
    {
        InvalidateVisual();
        Moved?.Invoke(this, EventArgs.Empty);
    }
}
