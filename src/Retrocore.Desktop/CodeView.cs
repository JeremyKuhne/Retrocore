// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The instructions of the bytes in a <see cref="HexView"/>, one to a line with its address. A click selects its bytes,
///  and one on an address in the same file goes there.
/// </summary>
internal sealed class CodeView : Control
{
    /// <summary>
    ///  The width that an address and most instructions fit in, in characters.
    /// </summary>
    internal const int Columns = 30;

    /// <summary>
    ///  The instructions' colour.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> ForegroundProperty = HexView.ForegroundProperty.AddOwner<CodeView>();

    /// <summary>
    ///  The addresses' colour, and that of what may be code or data.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> DimProperty = HexView.DimProperty.AddOwner<CodeView>();

    /// <summary>
    ///  The background's colour.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> BackgroundProperty = HexView.BackgroundProperty.AddOwner<CodeView>();

    /// <summary>
    ///  The colour behind the lines of the selected bytes.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> SelectionProperty = HexView.SelectionProperty.AddOwner<CodeView>();

    /// <summary>
    ///  The colour of an operand that a click goes to.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> LinkProperty = AvaloniaProperty.Register<CodeView, IBrush?>(nameof(Link));

    private const double Edge = 12;

    private readonly Typeface _typeface;
    private readonly Size _cell;
    private IReadOnlyList<CodeLine> _lines = [];
    private Func<int, int?> _offsetOf = _ => null;
    private (int Start, int Length) _selected;

    static CodeView()
    {
        AffectsRender<CodeView>(ForegroundProperty, DimProperty, BackgroundProperty, SelectionProperty, LinkProperty);
        ClipToBoundsProperty.OverrideDefaultValue<CodeView>(defaultValue: true);
    }

    /// <summary>
    ///  Shows no instructions yet.
    /// </summary>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal CodeView(FontFamily font)
    {
        _typeface = new Typeface(font);
        FormattedText text = Line("0", brush: null);
        _cell = new Size(text.Width, Math.Ceiling(text.Height) + 1);
    }

    /// <summary>
    ///  Raised as the lines shown change.
    /// </summary>
    internal event EventHandler? Moved;

    /// <summary>
    ///  Raised as a line is clicked.
    /// </summary>
    internal event EventHandler<CodeLine>? Picked;

    /// <summary>
    ///  Raised as an operand is clicked, with the offset that it names.
    /// </summary>
    internal event EventHandler<int>? Followed;

    /// <summary>
    ///  Gets the instructions' colour.
    /// </summary>
    internal IBrush? Foreground => GetValue(ForegroundProperty);

    /// <summary>
    ///  Gets the addresses' colour.
    /// </summary>
    internal IBrush? Dim => GetValue(DimProperty);

    /// <summary>
    ///  Gets the background's colour.
    /// </summary>
    internal IBrush? Background => GetValue(BackgroundProperty);

    /// <summary>
    ///  Gets the colour behind the selected bytes' lines.
    /// </summary>
    internal IBrush? Selection => GetValue(SelectionProperty);

    /// <summary>
    ///  Gets the colour of an operand that a click goes to.
    /// </summary>
    internal IBrush? Link => GetValue(LinkProperty);

    /// <summary>
    ///  Gets the first line shown.
    /// </summary>
    internal int Top { get; private set; }

    /// <summary>
    ///  Gets the lines.
    /// </summary>
    internal IReadOnlyList<CodeLine> Lines => _lines;

    /// <summary>
    ///  Gets how many whole lines fit.
    /// </summary>
    internal int LinesShown => Math.Max(1, (int)(Bounds.Height / _cell.Height));

    /// <summary>
    ///  Gets the width that <see cref="Columns"/> takes.
    /// </summary>
    internal double WantedWidth => Edge * 2 + _cell.Width * Columns;

    /// <summary>
    ///  Shows instructions, in the place of those before.
    /// </summary>
    /// <param name="lines">The file's lines.</param>
    /// <param name="offsetOf">Where the byte of each address is in the file.</param>
    internal void Show(IReadOnlyList<CodeLine> lines, Func<int, int?> offsetOf)
    {
        _lines = lines;
        _offsetOf = offsetOf;
        ScrollTo(Top);
        ShowSelected();
    }

    /// <summary>
    ///  Marks the lines of some bytes, and shows the first.
    /// </summary>
    /// <param name="start">The first byte's offset.</param>
    /// <param name="length">How many, 0 for the one at a caret.</param>
    internal void Select(int start, int length)
    {
        if (_selected == (start, length)) { return; }
        _selected = (start, length);
        ShowSelected();
    }

    /// <summary>
    ///  Shows the lines from one on.
    /// </summary>
    /// <param name="line">The line.</param>
    internal void ScrollTo(int line)
    {
        Top = Math.Clamp(line, 0, Math.Max(0, _lines.Count - LinesShown));
        InvalidateVisual();
        Moved?.Invoke(this, EventArgs.Empty);
    }

    /// <summary>
    ///  Gives the offset in the file that a line's operand names.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <returns>The offset, or null when it names none there.</returns>
    internal int? TargetOf(in CodeLine line)
    {
        if (line.Instruction is not { } instruction) { return null; }
        (int? address, _) = ListingOperands.OperandAddress(instruction, ListingOperands.UnknownPage);
        return address is { } going ? _offsetOf(going) : null;
    }

    /// <inheritdoc/>
    public override void Render(DrawingContext context)
    {
        context.FillRectangle(Background ?? Brushes.Transparent, new Rect(Bounds.Size));
        int last = Math.Min(_lines.Count, Top + LinesShown + 1);
        int end = _selected.Start + Math.Max(1, _selected.Length);
        for (int index = Top; index < last; index++)
        {
            CodeLine line = _lines[index];
            double y = (index - Top) * _cell.Height;
            if (line.Offset < end && line.Offset + line.Size > _selected.Start && Selection is { } selection)
            {
                context.FillRectangle(selection, new Rect(0, y, Bounds.Width, _cell.Height));
            }

            if (line.Address is { } address)
            {
                context.DrawText(Line(address.ToString("X4", CultureInfo.InvariantCulture), Dim), new Point(Edge, y));
            }

            int operand = TargetOf(line) is null ? line.Text.Length : Operand(line);
            IBrush? brush = line.Kind == CodeKind.Unsure || line.Address is null ? Dim : Foreground;
            context.DrawText(Line(line.Text[..operand], brush), new Point(TextAt, y));
            if (operand == line.Text.Length) { continue; }
            context.DrawText(Line(line.Text[operand..], Link), new Point(TextAt + operand * _cell.Width, y));
        }
    }

    /// <inheritdoc/>
    protected override void OnSizeChanged(SizeChangedEventArgs e)
    {
        base.OnSizeChanged(e);

        // The scroll bar beside it is not changed while it is being laid out.
        Avalonia.Threading.Dispatcher.UIThread.Post(() => ScrollTo(Top));
    }

    /// <inheritdoc/>
    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        base.OnPointerWheelChanged(e);
        ScrollTo(Top - (int)Math.Round(e.Delta.Y * 3));
        e.Handled = true;
    }

    /// <inheritdoc/>
    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        (_, int? target) = At(e.GetPosition(this));
        Cursor = target is null ? Cursor.Default : s_hand;
    }

    /// <inheritdoc/>
    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        if (!e.GetCurrentPoint(this).Properties.IsLeftButtonPressed) { return; }
        e.Handled = true;
        (CodeLine? line, int? target) = At(e.GetPosition(this));
        if (target is { } offset)
        {
            Followed?.Invoke(this, offset);
        }
        else if (line is { } picked)
        {
            Picked?.Invoke(this, picked);
        }
    }

    private static readonly Cursor s_hand = new(StandardCursorType.Hand);

    // Past the longest address and two spaces.
    private double TextAt => Edge + _cell.Width * 8;

    // Where the operand is in a line's text.
    private static int Operand(in CodeLine line) => line.Text.IndexOf(' ') + 1;

    // The line at a point, and the offset that a click there goes to.
    private (CodeLine? Line, int? Target) At(Point point)
    {
        int index = Top + (int)Math.Floor(point.Y / _cell.Height);
        if (index < 0 || index >= _lines.Count) { return (null, null); }
        CodeLine line = _lines[index];
        double column = (point.X - TextAt) / _cell.Width;
        bool isOnOperand = column >= Operand(line) && column < line.Text.Length;
        return (line, isOnOperand ? TargetOf(line) : null);
    }

    private void ShowSelected()
    {
        int line = CodeListing.LineAt(_lines, _selected.Start);

        // Some of the lines before it are shown too, where it was not.
        bool isShown = line >= Top && line < Top + LinesShown;
        ScrollTo(isShown ? Top : line - LinesShown / 3);
    }

    private FormattedText Line(string text, IBrush? brush) =>
        new(text, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, _typeface, HexView.TextSize, brush);
}
