// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Retrocore.Hosting;
using Retrocore.Media.Partitions;

namespace Retrocore.Desktop;

/// <summary>
///  A hard disk to scale, with its partitions and free space, where a partition is selected and its end is dragged.
/// </summary>
/// <remarks>
///  <para>
///   What is too small to see has a least width, and the rest shares what is left.
///  </para>
/// </remarks>
internal sealed class PartitionBar : Control
{
    /// <summary>
    ///  Defines the brush of the selected one.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> SelectionProperty = AvaloniaProperty.Register<PartitionBar, IBrush?>(nameof(Selection));

    /// <summary>
    ///  Defines the brush of the lines.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> LineProperty = AvaloniaProperty.Register<PartitionBar, IBrush?>(nameof(Line));

    /// <summary>
    ///  Defines the brush of the names.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> TextProperty = AvaloniaProperty.Register<PartitionBar, IBrush?>(nameof(Text));

    /// <summary>
    ///  Defines the brush of the sizes, and of the free space's name.
    /// </summary>
    internal static readonly StyledProperty<IBrush?> DimProperty = AvaloniaProperty.Register<PartitionBar, IBrush?>(nameof(Dim));

    private const double Gap = 4;
    private const double LeastWidth = 14;
    private const double LeastTextWidth = 40;

    // How near the pointer takes an end.
    private const double Reach = 5;

    // An end that is dragged stops at each 32K.
    private const int Step = 64;

    private IReadOnlyList<(BlockRun Blocks, Partition? Partition)> _parts = [];
    private int _selected = -1;
    private (int Least, int Most) _lengths;
    private (double From, int Length)? _dragged;

    static PartitionBar() => AffectsRender<PartitionBar>(SelectionProperty, LineProperty, TextProperty, DimProperty);

    /// <summary>
    ///  Raised to select one, by its place.
    /// </summary>
    internal event EventHandler<int>? Chosen;

    /// <summary>
    ///  Raised as the selected one's end is dragged, with the blocks it would have, or null as that is given up.
    /// </summary>
    internal event EventHandler<int?>? Dragged;

    /// <summary>
    ///  Raised as the selected one's end is let go elsewhere, with the blocks it is to have.
    /// </summary>
    internal event EventHandler<int>? Resized;

    /// <summary>
    ///  Gets the brush of the selected one.
    /// </summary>
    internal IBrush? Selection => GetValue(SelectionProperty);

    /// <summary>
    ///  Gets the brush of the lines.
    /// </summary>
    internal IBrush? Line => GetValue(LineProperty);

    /// <summary>
    ///  Gets the brush of the names.
    /// </summary>
    internal IBrush? Text => GetValue(TextProperty);

    /// <summary>
    ///  Gets the brush of the sizes, and of the free space's name.
    /// </summary>
    internal IBrush? Dim => GetValue(DimProperty);

    /// <summary>
    ///  Shows a disk.
    /// </summary>
    /// <param name="parts">Its partitions and free space, in the order of their places.</param>
    /// <param name="selected">The place of the selected one, or -1.</param>
    /// <param name="lengths">The fewest and the most blocks that the selected one can have.</param>
    internal void Show(IReadOnlyList<(BlockRun Blocks, Partition? Partition)> parts, int selected, (int Least, int Most) lengths)
    {
        _parts = parts;
        _selected = selected;
        _lengths = lengths;
        _dragged = null;
        InvalidateVisual();
    }

    /// <summary>
    ///  Gets what a partition is called: its volume's name, or its own, or its type; after its drive's letter.
    /// </summary>
    /// <param name="partition">The partition.</param>
    /// <returns>The name.</returns>
    internal static string NameOf(Partition partition)
    {
        string name = partition.Volume is { Name.Length: > 0 } volume ? volume.Name : partition.Name;
        return (partition.Drive, name) switch
        {
            (null, "") => partition.Type,
            (null, _) => name,
            ({ } drive, "") => $"{drive}:",
            ({ } drive, _) => $"{drive}: {name}"
        };
    }

    /// <summary>
    ///  Gets where the selected one's end is.
    /// </summary>
    /// <returns>The place, from the bar's left, or null when none is selected.</returns>
    internal double? End() => _selected >= 0 && _selected < _parts.Count ? Places()[_selected].Right : null;

    /// <inheritdoc/>
    public override void Render(DrawingContext context)
    {
        // What is drawn on is what the pointer presses.
        context.FillRectangle(Brushes.Transparent, new Rect(Bounds.Size));
        List<Rect> places = Places();
        for (int index = 0; index < places.Count; index++)
        {
            (BlockRun blocks, Partition? partition) = _parts[index];
            Rect place = places[index].Deflate(1);
            bool isSelected = index == _selected;
            if (isSelected && Selection is { } fill)
            {
                using (context.PushOpacity(0.15)) { context.FillRectangle(fill, place); }
            }

            Pen pen = new(isSelected ? Selection : Line, thickness: isSelected ? 2 : 1, partition is null ? DashStyle.Dash : null);
            context.DrawRectangle(pen, place);
            if (place.Width < LeastTextWidth) { continue; }
            string name = partition is null ? "Free" : NameOf(partition);
            Write(name, partition is null ? Dim : Text, FontWeight.SemiBold, 13, (place.Height / 2) - 18);
            int length = isSelected && _dragged is { } drag ? drag.Length : blocks.Length;
            Write(PartitionSize.Text(length), Dim, FontWeight.Normal, 11.5, (place.Height / 2) + 1);

            void Write(string text, IBrush? brush, FontWeight weight, double size, double top)
            {
                FormattedText formatted = new(
                    text,
                    CultureInfo.CurrentCulture,
                    FlowDirection.LeftToRight,
                    new Typeface(FontFamily.Default, FontStyle.Normal, weight),
                    size,
                    brush)
                {
                    MaxTextWidth = place.Width - 8,
                    MaxLineCount = 1,
                    Trimming = TextTrimming.CharacterEllipsis,
                    TextAlignment = TextAlignment.Center
                };

                context.DrawText(formatted, new Point(place.X + 4, place.Y + top));
            }
        }

        if (_dragged is not null && End() is { } end)
        {
            double at = Math.Clamp(end + ((_dragged.Value.Length - _parts[_selected].Blocks.Length) * Scale()), 1, Bounds.Width - 1);
            context.DrawLine(new Pen(Selection, thickness: 2), new Point(at, 0), new Point(at, Bounds.Height));
        }
    }

    /// <summary>
    ///  Selects what is at a place, or takes the selected one's end there.
    /// </summary>
    /// <param name="at">The place, from the bar's left.</param>
    /// <returns>Whether an end is taken, which <see cref="Drag"/> moves and <see cref="Drop"/> lets go.</returns>
    internal bool Press(double at)
    {
        if (IsAtEnd(at))
        {
            _dragged = (at, _parts[_selected].Blocks.Length);
            return true;
        }

        int index = Places().FindIndex(place => at < place.Right + (Gap / 2));
        if (index >= 0) { Chosen?.Invoke(this, index); }
        return false;
    }

    /// <summary>
    ///  Moves the end that is taken, as far as it goes.
    /// </summary>
    /// <param name="at">The place, from the bar's left.</param>
    internal void Drag(double at)
    {
        double scale = Scale();
        if (_dragged is not { } drag || scale <= 0) { return; }
        long moved = (long)Math.Round((at - drag.From) / scale / Step) * Step;
        int length = (int)Math.Clamp(_parts[_selected].Blocks.Length + moved, _lengths.Least, _lengths.Most);
        _dragged = (drag.From, length);
        InvalidateVisual();
        Dragged?.Invoke(this, length);
    }

    /// <summary>
    ///  Lets the end that is taken go, which resizes the partition.
    /// </summary>
    internal void Drop()
    {
        if (_dragged is not { } drag) { return; }
        GiveUp();
        if (drag.Length != _parts[_selected].Blocks.Length) { Resized?.Invoke(this, drag.Length); }
    }

    /// <inheritdoc/>
    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        if (!e.GetCurrentPoint(this).Properties.IsLeftButtonPressed) { return; }
        e.Handled = true;
        if (Press(e.GetPosition(this).X)) { e.Pointer.Capture(this); }
    }

    /// <inheritdoc/>
    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        double at = e.GetPosition(this).X;
        if (_dragged is not null)
        {
            Drag(at);
            return;
        }

        Cursor = new Cursor(IsAtEnd(at) ? StandardCursorType.SizeWestEast : StandardCursorType.Arrow);
    }

    /// <inheritdoc/>
    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        Drop();
    }

    /// <inheritdoc/>
    protected override void OnPointerCaptureLost(PointerCaptureLostEventArgs e)
    {
        base.OnPointerCaptureLost(e);
        GiveUp();
    }

    private void GiveUp()
    {
        if (_dragged is null) { return; }
        _dragged = null;
        InvalidateVisual();
        Dragged?.Invoke(this, e: null);
    }

    private bool IsAtEnd(double at) => _lengths.Least < _lengths.Most && End() is { } end && Math.Abs(end - at) <= Reach;

    // The width of a block of those that are not too small to see.
    private double Scale()
    {
        double room = Bounds.Width - (Gap * (_parts.Count - 1));
        long blocks = _parts.Sum(part => (long)part.Blocks.Length);
        HashSet<int> small = [];
        while (true)
        {
            double scale = blocks <= 0 || room <= 0 ? 0 : room / blocks;
            bool found = false;
            for (int index = 0; index < _parts.Count; index++)
            {
                int length = _parts[index].Blocks.Length;
                if (length * scale >= LeastWidth || !small.Add(index)) { continue; }
                room -= LeastWidth;
                blocks -= length;
                found = true;
            }

            if (!found) { return scale; }
        }
    }

    private List<Rect> Places()
    {
        double scale = Scale();
        double left = 0;
        List<Rect> places = [];
        foreach ((BlockRun blocks, _) in _parts)
        {
            double width = Math.Max(LeastWidth, blocks.Length * scale);
            places.Add(new(left, 0, width, Bounds.Height));
            left += width + Gap;
        }

        return places;
    }
}
