// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Retrocore.Hosting;
using Retrocore.Hosting.Comparison;

namespace Retrocore.Desktop;

/// <summary>
///  Two texts or two files' bytes compared, inline, side by side or one side alone, as Visual Studio shows them: what only
///  the first has in red, what only the second has in green and lines that moved in blue, with a box around what of a line
///  changed, and lines that are the same hidden behind one that opens them. What moved says where to, and a click on that
///  goes there.
/// </summary>
internal sealed class DiffView : Control
{
    private const double Edge = 12;
    private const double Gutter = 22;
    private const double Ruler = 12;
    private const double Bar = 3;

    // How far apart the lines between the sides are that join what moved, and how much room is beside them.
    private const double Lane = 8;
    private const double Beside = 14;
    private const double Arrow = 7;

    // How far from the middle of the lines each end is, so that one that starts beside another's end is not on it.
    private const double Off = 5;

    private static readonly Cursor s_hand = new(StandardCursorType.Hand);

    private readonly Typeface _typeface;
    private readonly Size _cell;
    private readonly Dictionary<string, IBrush> _brushes = [];
    private readonly HashSet<int> _opened = [];
    private readonly GlyphSheet?[] _sheets = new GlyphSheet?[2];
    private (MachineCharacters? First, MachineCharacters? Second) _glyphs;
    private DiffDocument? _document;
    private int _digits = 4;
    private List<DiffLine> _lines = [];
    private List<DiffLink> _links = [];

    // How far past its end the longest line can be scrolled, so that no label is over it.
    private double _labelRoom;

    // What moved that was last gone to, and what the pointer is on, and where that is.
    private LineMove? _followed;
    private Point? _pointer;
    private LineMove? _pointed;

    static DiffView()
    {
        FocusableProperty.OverrideDefaultValue<DiffView>(defaultValue: true);
        ClipToBoundsProperty.OverrideDefaultValue<DiffView>(defaultValue: true);
    }

    /// <summary>
    ///  Shows nothing yet.
    /// </summary>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal DiffView(FontFamily font)
    {
        _typeface = new Typeface(font);
        FormattedText text = Text("0", Brushes.Black);
        _cell = new Size(text.Width, Math.Ceiling(text.Height) + 1);
        RenderOptions.SetBitmapInterpolationMode(this, BitmapInterpolationMode.None);
        ActualThemeVariantChanged += (_, _) =>
        {
            _brushes.Clear();
            DropSheets();
            InvalidateVisual();
        };
    }

    /// <summary>
    ///  Raised as what shows changes: the lines, how far they are scrolled, or the size.
    /// </summary>
    internal event EventHandler? Moved;

    /// <summary>
    ///  Raised with the side to show, when what moved is followed to the one that isn't shown.
    /// </summary>
    internal event EventHandler<DiffLayout>? Switched;

    /// <summary>
    ///  Gets the lines as they are laid out.
    /// </summary>
    internal IReadOnlyList<DiffLine> Lines => _lines;

    /// <summary>
    ///  Gets what moved, as it is laid out.
    /// </summary>
    internal IReadOnlyList<DiffLink> Links => _links;

    /// <summary>
    ///  Gets or sets whether both sides show, and how.
    /// </summary>
    internal DiffLayout Layout
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            LayAgain();
        }
    }

    /// <summary>
    ///  Gets or sets whether lines that are the same are hidden.
    /// </summary>
    internal bool HidesSame
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            _opened.Clear();
            LayAgain();
        }
    }

    // Whether the lines are in one column.
    private bool IsOne => Layout != DiffLayout.Both;

    /// <summary>
    ///  Gets which difference is the one gone to, from 0, or -1 when there is none.
    /// </summary>
    internal int Current { get; private set; } = -1;

    /// <summary>
    ///  Gets the first line shown.
    /// </summary>
    internal int Top { get; private set; }

    /// <summary>
    ///  Gets how far the lines are scrolled to the side.
    /// </summary>
    internal double Along { get; private set; }

    /// <summary>
    ///  Gets how many whole lines fit.
    /// </summary>
    internal int LinesShown => Math.Max(1, (int)(Bounds.Height / _cell.Height));

    /// <summary>
    ///  Gets how wide a side's lines are where they show, and how wide the longest is.
    /// </summary>
    internal (double Shown, double All) Widths =>
        (Math.Max(0, WidthOf(IsOne ? 0 : 1) - TextStart), (_document?.IsBytes == true ? BytesWidth : (_document?.Longest ?? 0) * _cell.Width + _labelRoom) + Edge);

    /// <summary>
    ///  Gets where the sides start.
    /// </summary>
    internal IReadOnlyList<double> Sides => IsOne ? [0] : [0, WidthOf(0) + Between];

    /// <summary>
    ///  Gets how wide what is between the sides is: a line, or room for those that join what moved.
    /// </summary>
    internal double Between { get; private set; } = 1;

    /// <summary>
    ///  Gets or sets how much room there is after it, as a scroll bar has, which goes to the second side: the two then
    ///  meet in the middle of the window, as what is over them does.
    /// </summary>
    internal double After
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            Follow();
        }
    }

    /// <summary>
    ///  Gets where the addresses are in a side.
    /// </summary>
    internal static double AddressAt => Edge;

    // Where a line's text is in a side, after its number and mark. A BASIC program's lines have their own numbers.
    private double TextStart => _document switch
    {
        null or { IsListing: true } => Gutter + 4,
        { IsBytes: true } => Edge + _digits * _cell.Width + Gutter,
        _ => Edge + Math.Max(3, $"{_document.Rows.Count}".Length) * _cell.Width + Gutter
    };

    private double BytesWidth => CharacterAt(DiffDocument.RowLength);

    private double GlyphWidth =>
        _glyphs is (null, null) ? _cell.Width : Math.Max(WidthOf(_glyphs.First), WidthOf(_glyphs.Second));

    private double WidthOf(MachineCharacters? glyphs) => glyphs is null ? _cell.Width : GlyphSheet.DrawnWidth(glyphs);

    /// <summary>
    ///  Gets how wide a side is.
    /// </summary>
    /// <param name="side">The side, 0 or 1.</param>
    /// <returns>Its width.</returns>
    internal double WidthOf(int side)
    {
        double first = Math.Floor((Bounds.Width + After - Between) / 2);
        return Math.Max(0, IsOne ? Bounds.Width - Ruler : side == 0 ? first : Bounds.Width - Ruler - first - Between);
    }

    /// <summary>
    ///  Shows a comparison from its start.
    /// </summary>
    /// <param name="document">The comparison, or null for nothing.</param>
    internal void Show(DiffDocument? document)
    {
        _document = document;
        _digits = document is null ? 4 : DigitsOf(document);
        _opened.Clear();
        Current = -1;
        _followed = _pointed = null;
        (Top, Along) = (0, 0);
        LayOut();
    }

    /// <summary>
    ///  Shows the bytes with machines' characters.
    /// </summary>
    /// <param name="first">The first side's machine's, or null for ASCII.</param>
    /// <param name="second">The second's.</param>
    internal void ShowCharacters(MachineCharacters? first, MachineCharacters? second)
    {
        if (_glyphs == (first, second)) { return; }
        _glyphs = (first, second);
        DropSheets();
        Follow();
    }

    /// <summary>
    ///  Goes to a difference, which shows with the lines before it.
    /// </summary>
    /// <param name="index">Which, from 0.</param>
    internal void GoTo(int index)
    {
        if (_document is not { } document || index < 0 || index >= document.Differences.Count) { return; }
        Current = index;
        (int line, int end) = DiffLine.Of(_lines, document.Differences[index]);
        if (line < 0) { line = end = LineOf(document.Differences[index].End); }

        // Where it already shows, nothing moves.
        if (line < Top || end >= Top + LinesShown) { Top = Math.Max(0, line - 3); }
        Follow();
    }

    /// <summary>
    ///  Goes to the other place of what moved, in the difference that it is in.
    /// </summary>
    /// <param name="link">What moved.</param>
    /// <param name="isSecond">Whether to go to where it is now.</param>
    internal void GoTo(DiffLink link, bool isSecond)
    {
        if (_document is not { } document) { return; }
        if (link.PlaceOf(isSecond).Start < 0)
        {
            // Only the other side is shown.
            Switched?.Invoke(this, isSecond ? DiffLayout.Right : DiffLayout.Left);
            DiffLink? there = _links.Find(other => ReferenceEquals(other.Move, link.Move));
            if (there is null || there.PlaceOf(isSecond).Start < 0) { return; }
            link = there;
        }

        _followed = link.Move;
        (int start, int end) = link.PlaceOf(isSecond);
        int row = _lines[start].Row;
        Current = document.Differences.Index().First(difference => row < difference.Item.End).Index;
        if (start < Top || end >= Top + LinesShown) { Top = Math.Max(0, start - 3); }
        Follow();

        // What went under the pointer doesn't take its place.
        _pointed = null;
    }

    /// <summary>
    ///  Finds the label at a point, which says where lines moved.
    /// </summary>
    /// <param name="point">The point.</param>
    /// <returns>What moved, and whether the label is where it is now; or null when none is there.</returns>
    internal (DiffLink Link, bool IsSecond)? LabelAt(Point point)
    {
        foreach (DiffLink link in _links)
        {
            if (LabelPlace(link, isSecond: false)?.Contains(point) == true) { return (link, false); }
            if (LabelPlace(link, isSecond: true)?.Contains(point) == true) { return (link, true); }
        }

        return null;
    }

    /// <summary>
    ///  Gets where a label is.
    /// </summary>
    /// <param name="link">What moved.</param>
    /// <param name="isSecond">Whether it is the label where it is now.</param>
    /// <returns>Its place, or null when it doesn't show.</returns>
    internal Rect? LabelPlace(DiffLink link, bool isSecond)
    {
        int line = link.PlaceOf(isSecond).Start;
        if (line < Top || line > Top + LinesShown) { return null; }
        int side = isSecond && !IsOne ? 1 : 0;
        double width = Label(link, isSecond).Width + Edge;
        double room = WidthOf(side);
        return width > room - TextStart ? null : new Rect(Sides[side] + room - width, (line - Top) * _cell.Height, width, _cell.Height);
    }

    /// <summary>
    ///  Scrolls to a line.
    /// </summary>
    /// <param name="line">The first line to show.</param>
    internal void ScrollTo(int line)
    {
        Top = line;
        Follow();
    }

    /// <summary>
    ///  Scrolls to the side.
    /// </summary>
    /// <param name="along">How far.</param>
    internal void ScrollAlong(double along)
    {
        Along = along;
        Follow();
    }

    /// <summary>
    ///  Gives where a column's hex digits are in a side, before it is scrolled.
    /// </summary>
    /// <param name="index">The column.</param>
    /// <returns>Its left edge.</returns>
    internal double HexPlace(int index) => TextStart + HexAt(index);

    /// <summary>
    ///  Gives where the characters are in a side, before it is scrolled.
    /// </summary>
    internal double CharactersPlace => TextStart + CharacterAt(0);

    /// <summary>
    ///  Lays out text in the font of the lines.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="brush">Its colour.</param>
    /// <returns>The text.</returns>
    internal FormattedText Text(string text, IBrush brush) =>
        new(text, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, _typeface, HexView.TextSize, brush);

    /// <summary>
    ///  Gets one of the theme's colours.
    /// </summary>
    /// <param name="key">Its key in <see cref="Palette"/>.</param>
    /// <returns>The brush.</returns>
    internal IBrush Colour(string key)
    {
        if (_brushes.TryGetValue(key, out IBrush? known)) { return known; }
        return this.TryFindResource(key, ActualThemeVariant, out object? found) && found is IBrush brush
            ? _brushes[key] = brush
            : Brushes.Gray;
    }

    /// <inheritdoc/>
    public override void Render(DrawingContext context)
    {
        context.FillRectangle(Colour(Palette.Editor), new Rect(Bounds.Size));
        if (_document is not { } document) { return; }
        (int Start, int End) current = Current < 0 ? (-1, -1) : document.Differences[Current];
        IReadOnlyList<double> sides = Sides;
        int last = Math.Min(_lines.Count, Top + LinesShown + 1);
        for (int index = Top; index < last; index++)
        {
            DiffLine line = _lines[index];
            double y = (index - Top) * _cell.Height;
            for (int side = 0; side < sides.Count; side++)
            {
                double width = WidthOf(side);
                using (context.PushClip(new Rect(sides[side], y, width, _cell.Height)))
                using (context.PushTransform(Matrix.CreateTranslation(sides[side], y)))
                {
                    bool isSecond = IsSecond(line, side);
                    if (line.Kind == DiffLineKind.Hidden) { DrawHidden(context, document, line, isSecond, width); }
                    else { DrawLine(context, document, line, isSecond, width); }
                    if (line.Kind != DiffLineKind.Hidden && line.Row >= current.Start && line.Row < current.End)
                    {
                        context.FillRectangle(Colour(Palette.Focus), new Rect(0, 0, Bar, _cell.Height));
                    }
                }
            }
        }

        DrawLabels(context);
        if (IsOne) { DrawAbsent(context, document); }
        else { DrawBetween(context); }
        DrawRuler(context, document);
    }

    /// <inheritdoc/>
    protected override void OnPropertyChanged(AvaloniaPropertyChangedEventArgs change)
    {
        base.OnPropertyChanged(change);
        if (change.Property == BoundsProperty) { Follow(); }
    }

    /// <inheritdoc/>
    protected override void OnDetachedFromVisualTree(VisualTreeAttachmentEventArgs e)
    {
        base.OnDetachedFromVisualTree(e);
        DropSheets();
    }

    /// <inheritdoc/>
    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        base.OnPointerWheelChanged(e);
        if (e.Handled) { return; }
        e.Handled = true;
        bool isAlong = (e.KeyModifiers & KeyModifiers.Shift) != 0;
        double across = isAlong && e.Delta.X == 0 ? e.Delta.Y : e.Delta.X;
        if (across != 0) { ScrollAlong(Along - across * 4 * _cell.Width); }
        int down = isAlong ? 0 : (int)Math.Round(e.Delta.Y * 3, MidpointRounding.AwayFromZero);
        if (down != 0) { ScrollTo(Top - down); }
    }

    /// <inheritdoc/>
    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        Point at = e.GetPosition(this);
        bool isHidden = LineAt(at) is { Kind: DiffLineKind.Hidden };
        bool isLink = isHidden || at.X >= Bounds.Width - Ruler || LabelAt(at) is not null;
        Cursor = isLink ? s_hand : null;
        _pointer = at;
        PointAt(MoveAt(at));
    }

    /// <inheritdoc/>
    protected override void OnPointerExited(PointerEventArgs e)
    {
        base.OnPointerExited(e);
        _pointer = null;
        PointAt(move: null);
    }

    /// <inheritdoc/>
    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        if (!e.GetCurrentPoint(this).Properties.IsLeftButtonPressed) { return; }
        Focus();
        e.Handled = true;
        Point at = e.GetPosition(this);
        if (at.X >= Bounds.Width - Ruler)
        {
            double share = at.Y / Math.Max(1, RulerHeight);
            ScrollTo((int)(share * _lines.Count) - LinesShown / 2);
            return;
        }

        if (LabelAt(at) is { } label)
        {
            GoTo(label.Link, !label.IsSecond);
            return;
        }

        if (LineAt(at) is not { Kind: DiffLineKind.Hidden } hidden) { return; }
        _opened.Add(hidden.Row);
        LayOut();
    }

    /// <inheritdoc/>
    protected override void OnKeyDown(KeyEventArgs e)
    {
        base.OnKeyDown(e);
        if (e.Handled) { return; }
        switch (e.Key, e.KeyModifiers)
        {
            case (Key.Up, KeyModifiers.None):
                ScrollTo(Top - 1);
                break;
            case (Key.Down, KeyModifiers.None):
                ScrollTo(Top + 1);
                break;
            case (Key.PageUp, KeyModifiers.None):
                ScrollTo(Top - LinesShown);
                break;
            case (Key.PageDown, KeyModifiers.None):
                ScrollTo(Top + LinesShown);
                break;
            case (Key.Home, _):
                ScrollTo(0);
                break;
            case (Key.End, _):
                ScrollTo(_lines.Count);
                break;
            case (Key.Left, KeyModifiers.None):
                ScrollAlong(Along - 4 * _cell.Width);
                break;
            case (Key.Right, KeyModifiers.None):
                ScrollAlong(Along + 4 * _cell.Width);
                break;
            default:
                return;
        }

        e.Handled = true;
    }

    private double HexAt(int index) => _cell.Width * (index * 3 + (index >= DiffDocument.RowLength / 2 ? 1 : 0));

    private double CharacterAt(int index) => HexAt(DiffDocument.RowLength) + _cell.Width + GlyphWidth * index;

    // The line at a point of either side.
    private DiffLine? LineAt(Point point)
    {
        if (IsBetween(point)) { return null; }
        int line = Top + (int)(point.Y / _cell.Height);
        return line >= 0 && line < _lines.Count ? _lines[line] : null;
    }

    private void PointAt(LineMove? move)
    {
        if (ReferenceEquals(move, _pointed)) { return; }
        _pointed = move;
        InvalidateVisual();
    }

    private bool IsBetween(Point point) => !IsOne && point.X >= WidthOf(0) && point.X < Sides[1];

    // What moved that a point is on: its lines on either side, or the line that joins them.
    private LineMove? MoveAt(Point point)
    {
        if (_document is not { } document || point.X >= Bounds.Width - Ruler) { return null; }
        if (IsBetween(point)) { return _links.LastOrDefault(IsOn)?.Move; }
        if (LineAt(point) is not { } line || line.Kind is DiffLineKind.Same or DiffLineKind.Hidden) { return null; }
        return document.MoveOf(document.Rows[line.Row], IsSecond(line, !IsOne && point.X >= Sides[1] ? 1 : 0));

        bool IsOn(DiffLink link)
        {
            List<Point>? path = PathOf(link);
            return path is not null && path.Zip(path.Skip(1)).Any(IsNear);
        }

        bool IsNear((Point From, Point To) part) => new Rect(part.From, part.To).Normalize().Inflate(3).Contains(point);
    }

    // How long its addresses are, as wide for both sides.
    private static int DigitsOf(DiffDocument document)
    {
        long longest = document.Blocks.Select(block => (long)Math.Max(block.First?.Length ?? 0, block.Second?.Length ?? 0)).DefaultIfEmpty().Max();
        return Math.Max(document.Addresses.First, document.Addresses.Second) + longest > 0x10000 ? 8 : 4;
    }

    // The line that shows a row, or that stands for it while it is hidden. For one that only the side that isn't shown has,
    // it is the next line, or the end.
    private int LineOf(int row)
    {
        int line = _lines.FindIndex(line => row >= line.Row && row < line.Row + line.Count);
        if (line < 0) { line = _lines.FindIndex(line => line.Row > row); }
        return line < 0 ? _lines.Count : line;
    }

    // Which side's a line in a column is.
    private bool IsSecond(DiffLine line, int side) => Layout switch
    {
        DiffLayout.Both => side == 1,
        DiffLayout.Inline => line.Kind != DiffLineKind.Removed,
        _ => Layout == DiffLayout.Right
    };

    private void LayOut()
    {
        _lines = _document is null ? [] : DiffLine.Of(_document.Rows, Layout, HidesSame, _opened);
        _links = _document is null ? [] : DiffLink.Of(_document, _lines, Layout is DiffLayout.Left or DiffLayout.Right);
        Between = _links.Count == 0 ? 1 : 2 * Beside + Lane * _links.Max(link => link.Lane);
        _labelRoom = _links.Count == 0 ? 0 : Edge + _links.Max(link => Math.Max(Label(link, isSecond: false).Width, Label(link, isSecond: true).Width));
        Follow();
    }

    // Keeps the same row at the top.
    private void LayAgain()
    {
        int row = Top < _lines.Count ? _lines[Top].Row : 0;
        LayOut();
        if (_document is not { } document) { return; }
        ScrollTo(LineOf(row));
        if (Current >= 0 && Current < document.Differences.Count) { GoTo(Current); }
    }

    private void Follow()
    {
        Top = Math.Clamp(Top, 0, Math.Max(0, _lines.Count - LinesShown));
        (double shown, double all) = Widths;
        Along = Math.Clamp(Along, 0, Math.Max(0, all - shown));
        _pointed = _pointer is { } at ? MoveAt(at) : null;
        InvalidateVisual();
        Moved?.Invoke(this, EventArgs.Empty);
    }

    private void DropSheets()
    {
        foreach (GlyphSheet? sheet in _sheets) { sheet?.Dispose(); }
        Array.Clear(_sheets);
    }

    private string NumberOf(DiffDocument document, DiffRow row, bool isSecond)
    {
        int at = isSecond ? row.Second : row.First;
        if (at < 0 || document.IsListing || row.IsHeading) { return ""; }
        if (!document.IsBytes) { return (at + 1).ToString(CultureInfo.InvariantCulture); }
        long address = ((isSecond ? document.Addresses.Second : document.Addresses.First) + at) & (_digits == 4 ? 0xFFFF : 0xFFFFFFFF);
        return address.ToString($"X{_digits}", CultureInfo.InvariantCulture);
    }

    // The line's number, which ends where its mark starts.
    private void DrawNumber(DrawingContext context, string number)
    {
        if (number.Length == 0) { return; }
        FormattedText text = Text(number, Colour(Palette.Dim));
        context.DrawText(text, new Point(TextStart - Gutter - text.Width, 0));
    }

    private void DrawHidden(DrawingContext context, DiffDocument document, DiffLine line, bool isSecond, double width)
    {
        context.FillRectangle(Colour(Palette.Folded), new Rect(0, 0, width, _cell.Height));
        DrawNumber(context, NumberOf(document, document.Rows[line.Row], isSecond));
        FormattedText arrow = Codicon.Text("chevron-right", Colour(Palette.Icon), 14);
        context.DrawText(arrow, new Point(TextStart - Gutter + 4, (_cell.Height - arrow.Height) / 2));
        FormattedText says = Text($"{line.Count:N0} hidden lines", Colour(Palette.Text));
        context.DrawText(says, new Point(TextStart, 0));
        double middle = Math.Floor(_cell.Height / 2) + 0.5;
        Pen dashes = new(Colour(Palette.Dim), dashStyle: new DashStyle([3, 3], 0));
        context.DrawLine(dashes, new Point(TextStart + says.Width + Edge, middle), new Point(width - Edge, middle));
    }

    private void DrawLine(DrawingContext context, DiffDocument document, DiffLine line, bool isSecond, double width)
    {
        DiffRow row = document.Rows[line.Row];
        if (row.IsHeading)
        {
            context.DrawText(Text(document.Blocks[row.Block].Heading ?? "", Colour(Palette.Text)), new Point(Edge, 0));
            return;
        }

        if ((isSecond ? row.Second : row.First) < 0)
        {
            DrawGap(context, width);
            return;
        }

        if (row.Differs)
        {
            bool isMoved = document.IsMoved(row, isSecond);
            context.FillRectangle(Colour(isMoved ? Palette.Moved : isSecond ? Palette.Added : Palette.Removed), new Rect(0, 0, width, _cell.Height));
            Rect mark = new(TextStart - Gutter + 2, 0, Gutter - 4, _cell.Height);
            context.FillRectangle(Colour(isMoved ? Palette.MovedEdge : isSecond ? Palette.AddedEdge : Palette.RemovedEdge), mark);
            FormattedText sign = Text(isSecond ? "+" : "\u2212", Colour(Palette.Text));
            context.DrawText(sign, new Point(mark.Center.X - sign.Width / 2, 0));
        }

        DrawNumber(context, NumberOf(document, row, isSecond));
        using (context.PushClip(new Rect(TextStart - 1, 0, Math.Max(0, width - TextStart + 1), _cell.Height)))
        using (context.PushTransform(Matrix.CreateTranslation(TextStart - Along, 0)))
        {
            if (document.IsBytes) { DrawBytes(context, document, row, isSecond); }
            else { DrawText(context, document, line.Row, isSecond, width); }
        }
    }

    private FormattedText Label(DiffLink link, bool isSecond)
    {
        string? number = null;
        if (_document is { } document)
        {
            int line = link.PlaceOf(!isSecond).Start;
            DiffRow other = line >= 0
                ? document.Rows[_lines[line].Row]
                : document.Rows.FirstOrDefault(row => ReferenceEquals(document.MoveOf(row, !isSecond), link.Move), new(-1, -1, Differs: false));

            number = document.NumberOf(other, !isSecond);
        }

        string says = number is null ? "Moved" : $"Moved {(isSecond ? "from" : "to")} line {number}";
        FormattedText text = new(says, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, Typeface.Default, 12, Colour(Palette.MovedText));
        text.SetTextDecorations(TextDecorations.Underline);
        return text;
    }

    // Over the end of the line, whose colour is behind it so that it can be read over a long one.
    private void DrawLabels(DrawingContext context)
    {
        foreach (DiffLink link in _links)
        {
            for (int side = 0; side < 2; side++)
            {
                if (LabelPlace(link, side == 1) is not { } place) { continue; }
                FormattedText label = Label(link, side == 1);
                context.FillRectangle(Colour(Palette.Moved), place);
                context.DrawText(label, new Point(place.X + Edge / 2, place.Y + Math.Floor((_cell.Height - label.Height) / 2)));
            }
        }
    }

    // What joins the two places of what moved, or null when none of it would show. It goes from the middle of what shows of
    // the first to that of the second, and to the edge for one that is scrolled away.
    private List<Point>? PathOf(DiffLink link)
    {
        double height = Bounds.Height;
        (double from, bool isFromShown) = PlaceOf(link.First, -Off);
        (double to, bool isToShown) = PlaceOf(link.Second, Off);
        if (!isFromShown && !isToShown && from == to) { return null; }
        double left = WidthOf(0);
        double lane = left + Beside + Lane * link.Lane;
        List<Point> path = [];
        if (isFromShown) { path.Add(new(left, from)); }
        path.Add(new(lane, from));
        path.Add(new(lane, to));
        if (isToShown) { path.Add(new(Sides[1], to)); }
        return path;

        (double Y, bool IsShown) PlaceOf((int Start, int End) lines, double off)
        {
            double top = (lines.Start - Top) * _cell.Height;
            double bottom = (lines.End + 1 - Top) * _cell.Height;
            if (bottom <= 0) { return (0, false); }
            if (top >= height) { return (height, false); }
            (top, bottom) = (Math.Max(0, top), Math.Min(height, bottom));
            return (Math.Clamp((top + bottom) / 2 + off, top, bottom), true);
        }
    }

    // The lines that join what moved, with an arrow where it is now. They are faint but for the one that is pointed at or
    // was gone to, or the only one.
    private void DrawBetween(DrawingContext context)
    {
        double left = WidthOf(0);
        if (_links.Count == 0)
        {
            context.FillRectangle(Colour(Palette.Border), new Rect(left, 0, 1, Bounds.Height));
            return;
        }

        Rect strip = new(left, 0, Between, Bounds.Height);
        using (context.PushClip(strip))
        {
            context.FillRectangle(Colour(Palette.Folded), strip);
            LineMove? strong = _pointed ?? _followed ?? (_links.Count == 1 ? _links[0].Move : null);
            foreach (DiffLink link in _links.OrderBy(link => ReferenceEquals(link.Move, strong)))
            {
                IBrush brush = Colour(ReferenceEquals(link.Move, strong) ? Palette.MovedText : Palette.MovedEdge);
                DrawEnd(link.First, left, brush);
                DrawEnd(link.Second, strip.Right - 2, brush);
                if (PathOf(link) is not { } path) { continue; }
                DrawPath(path, brush);
            }
        }

        void DrawEnd((int Start, int End) lines, double x, IBrush brush) =>
            context.FillRectangle(brush, new Rect(x, (lines.Start - Top) * _cell.Height + 1, 2, (lines.End + 1 - lines.Start) * _cell.Height - 2));

        void DrawPath(List<Point> path, IBrush brush)
        {
            Point tip = path[^1];
            Vector along = tip - path[^2];
            double length = Math.Max(1, along.Length);
            along /= length;
            Point start = tip - along * Math.Min(Arrow, length);
            Pen pen = new(brush, 2);
            for (int index = 1; index < path.Count; index++)
            {
                context.DrawLine(pen, path[index - 1], index == path.Count - 1 ? start : path[index]);
            }

            Vector across = new(along.Y * 5, along.X * 5);
            StreamGeometry arrow = new();
            using (StreamGeometryContext shape = arrow.Open())
            {
                shape.BeginFigure(tip, isFilled: true);
                shape.LineTo(start + across);
                shape.LineTo(start - across);
                shape.EndFigure(isClosed: true);
            }

            context.DrawGeometry(brush, pen: null, arrow);
        }
    }

    // Between two lines, where only the side that isn't shown has some, in the colour that they have there.
    private void DrawAbsent(DrawingContext context, DiffDocument document)
    {
        if (Layout == DiffLayout.Inline) { return; }
        bool isSecond = Layout == DiffLayout.Left;
        foreach ((int index, (int start, int end)) in document.Differences.Index())
        {
            IEnumerable<DiffRow> rows = document.Rows.Skip(start).Take(end - start);
            if (rows.Any(row => (isSecond ? row.First : row.Second) >= 0)) { continue; }
            if (Top < _lines.Count && end < _lines[Top].Row) { continue; }
            int line = LineOf(end);
            if (line < Top) { continue; }
            if (line > Top + LinesShown + 1) { break; }
            double y = Math.Max(0, (line - Top) * _cell.Height - 1);
            string colour = BoxColour(document.IsMoved(document.Rows[start], isSecond), isSecond);
            context.FillRectangle(Colour(colour), new Rect(TextStart - Gutter + 2, y, Bounds.Width - Ruler - TextStart + Gutter - 2, 2));
            if (index != Current) { continue; }
            context.FillRectangle(Colour(Palette.Focus), new Rect(0, y - _cell.Height / 2, Bar, _cell.Height));
        }
    }

    // Where the other side has a line that this one doesn't.
    private void DrawGap(DrawingContext context, double width)
    {
        Pen stripe = new(Colour(Palette.Border));
        for (double x = -_cell.Height; x < width; x += 6)
        {
            context.DrawLine(stripe, new Point(x, _cell.Height), new Point(x + _cell.Height, 0));
        }
    }

    private void DrawText(DrawingContext context, DiffDocument document, int index, bool isSecond, double width)
    {
        DiffRow row = document.Rows[index];
        string text = document.TextOf(row, isSecond) ?? "";

        // A long line is only laid out where it shows.
        int from = Math.Min(text.Length, (int)(Along / _cell.Width));
        int to = Math.Min(text.Length, from + (int)(width / _cell.Width) + 2);
        if (from == to) { return; }
        string colour = document.IsUnsure(row, isSecond) ? Palette.Dim : Palette.Text;
        FormattedText shown = Text(text[from..to].Replace('\t', ' '), Colour(colour));
        ReadOnlySpan<SourceColour> colours = document.ColoursOf(row, isSecond);
        for (int at = from; at < Math.Min(to, colours.Length);)
        {
            int start = at;
            while (at < Math.Min(to, colours.Length) && colours[at] == colours[start]) { at++; }
            if (KeyOf(colours[start]) is { } key) { shown.SetForegroundBrush(Colour(key), start - from, at - start); }
        }

        context.DrawText(shown, new Point(from * _cell.Width, 0));
        (bool[] first, bool[] second) = document.Marks(index);
        DrawBoxes(context, isSecond ? second : first, BoxColour(document.IsMoved(row, isSecond), isSecond), at => at * _cell.Width, _cell.Width);
    }

    /// <summary>
    ///  Gets the colour of a part of a listing.
    /// </summary>
    /// <param name="part">The part.</param>
    /// <returns>Its key in <see cref="Palette"/>, or null for the text's own.</returns>
    internal static string? KeyOf(SourceColour part) => part switch
    {
        SourceColour.LineNumber => Palette.Dim,
        SourceColour.Keyword => Palette.SourceKeyword,
        SourceColour.String => Palette.SourceString,
        SourceColour.Number => Palette.SourceNumber,
        SourceColour.Remark => Palette.SourceRemark,
        _ => null
    };

    private void DrawBytes(DrawingContext context, DiffDocument document, DiffRow row, bool isSecond)
    {
        CompareBlock block = document.Blocks[row.Block];
        int start = isSecond ? row.Second : row.First;
        ReadOnlySpan<byte> own = DiffDocument.Row(isSecond ? block.Second : block.First, start, row.Length);
        ReadOnlySpan<byte> other = DiffDocument.Row(isSecond ? block.First : block.Second, isSecond ? row.First : row.Second, row.Length);
        bool[] marks = new bool[own.Length];
        Span<char> digits = stackalloc char[DiffDocument.RowLength * 3 + 1];
        Span<char> characters = stackalloc char[own.Length];
        digits.Fill(' ');
        for (int index = 0; index < own.Length; index++)
        {
            // Where the other has no line at all, the whole line says so.
            marks[index] = !other.IsEmpty && (index >= other.Length || own[index] != other[index]);
            own[index].TryFormat(digits[(index * 3 + (index >= DiffDocument.RowLength / 2 ? 1 : 0))..], out _, "X2", CultureInfo.InvariantCulture);
            int character = own[index] & 0x7F;
            characters[index] = character is >= 0x20 and < 0x7F ? (char)character : '.';
        }

        context.DrawText(Text(digits.ToString(), Colour(Palette.Text)), origin: default);
        if ((isSecond ? _glyphs.Second : _glyphs.First) is { } glyphs)
        {
            Color color = Colour(Palette.Text) is ISolidColorBrush brush ? brush.Color : Colors.Gray;
            GlyphSheet sheet = _sheets[isSecond ? 1 : 0] ??= new(glyphs, color);
            Size size = new(GlyphSheet.DrawnWidth(glyphs), GlyphSheet.DrawnHeight);
            for (int index = 0; index < own.Length; index++)
            {
                sheet.Draw(context, own[index], new Rect(new Point(CharacterAt(index), 0), size), isFlashed: false);
            }
        }
        else if (GlyphWidth == _cell.Width)
        {
            context.DrawText(Text(characters.ToString(), Colour(Palette.Text)), new Point(CharacterAt(0), 0));
        }
        else
        {
            // As far apart as the other side's machine's.
            for (int index = 0; index < own.Length; index++)
            {
                context.DrawText(Text(characters[index].ToString(), Colour(Palette.Text)), new Point(CharacterAt(index), 0));
            }
        }

        DrawBoxes(context, marks, BoxColour(isMoved: false, isSecond), HexAt, 2 * _cell.Width);
        DrawBoxes(context, marks, BoxColour(isMoved: false, isSecond), CharacterAt, GlyphWidth);
    }

    // The colour of the boxes in a line, and of the line on the ruler.
    private static string BoxColour(bool isMoved, bool isSecond) =>
        isMoved ? Palette.MovedText : isSecond ? Palette.AddedText : Palette.RemovedText;

    // A box around each run of what changed.
    private void DrawBoxes(DrawingContext context, bool[] marks, string colour, Func<int, double> place, double width)
    {
        Pen pen = new(Colour(colour));
        for (int at = 0; at < marks.Length; at++)
        {
            if (!marks[at]) { continue; }
            int start = at;
            while (at + 1 < marks.Length && marks[at + 1]) { at++; }
            double left = Math.Floor(place(start));
            context.DrawRectangle(pen, new Rect(left - 0.5, 0.5, Math.Ceiling(place(at) + width) - left + 1, _cell.Height - 1));
        }
    }

    private double RulerHeight => Math.Min(Bounds.Height, _lines.Count * _cell.Height);

    // Where the differences are in all of the lines, the first side's on the left and the second's on the right.
    private void DrawRuler(DrawingContext context, DiffDocument document)
    {
        double x = Bounds.Width - Ruler;
        context.FillRectangle(Colour(Palette.Editor), new Rect(x, 0, Ruler, Bounds.Height));
        context.FillRectangle(Colour(Palette.Border), new Rect(x, 0, 1, Bounds.Height));
        double each = RulerHeight / Math.Max(1, _lines.Count);
        (double First, double Second) drawn = (-1, -1);
        for (int index = 0; index < _lines.Count; index++)
        {
            DiffLine line = _lines[index];
            if (line.Kind is DiffLineKind.Same or DiffLineKind.Hidden) { continue; }
            DiffRow row = document.Rows[line.Row];
            double y = Math.Floor(index * each);
            double height = Math.Max(2, Math.Ceiling(each));

            // Many lines share a place where there are more than the ruler is high.
            if (line.Kind != DiffLineKind.Added && row.First >= 0 && y != drawn.First)
            {
                context.FillRectangle(Colour(BoxColour(document.IsMoved(row, isSecond: false), isSecond: false)), new Rect(x + 1, y, 5, height));
                drawn.First = y;
            }

            if (line.Kind != DiffLineKind.Removed && row.Second >= 0 && y != drawn.Second)
            {
                context.FillRectangle(Colour(BoxColour(document.IsMoved(row, isSecond: true), isSecond: true)), new Rect(x + 7, y, 5, height));
                drawn.Second = y;
            }
        }
    }
}
