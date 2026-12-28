// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Specialized;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.VisualTree;

namespace Retrocore.Desktop;

/// <summary>
///  Lays a list's items out as cards of one size, in as many columns as fit, and makes only those in sight.
/// </summary>
internal sealed class CardPanel : VirtualizingPanel
{
    private const double LeastWidth = 144;
    private const double CardHeight = 200;

    private readonly Dictionary<int, Control> _cards = [];
    private Rect _viewport;
    private int _columns = 1;
    private double _width = LeastWidth;

    /// <summary>
    ///  Creates it.
    /// </summary>
    internal CardPanel() => EffectiveViewportChanged += (_, e) =>
    {
        (int, int) before = InSight();
        _viewport = e.EffectiveViewport;
        if (InSight() != before) { InvalidateMeasure(); }
    };

    /// <inheritdoc/>
    protected override Size MeasureOverride(Size availableSize)
    {
        double width = double.IsFinite(availableSize.Width) ? availableSize.Width : LeastWidth * 4;
        _columns = Math.Max(1, (int)(width / LeastWidth));
        _width = width / _columns;
        (int first, int end) = InSight();

        // The one with the keyboard stays, so that the keyboard is not lost as it is scrolled out of sight.
        foreach (int index in _cards.Keys.Where(index => index < first || index >= end).ToList())
        {
            if (!_cards[index].IsKeyboardFocusWithin) { Drop(index); }
        }

        for (int index = first; index < end; index++)
        {
            if (!_cards.ContainsKey(index)) { Make(index); }
        }

        foreach (Control card in _cards.Values) { card.Measure(new Size(_width, CardHeight)); }
        return new Size(width, Rows * CardHeight);
    }

    /// <inheritdoc/>
    protected override Size ArrangeOverride(Size finalSize)
    {
        foreach ((int index, Control card) in _cards)
        {
            card.Arrange(new Rect(index % _columns * _width, index / _columns * CardHeight, _width, CardHeight));
        }

        return finalSize;
    }

    /// <inheritdoc/>
    protected override void OnItemsChanged(IReadOnlyList<object?> items, NotifyCollectionChangedEventArgs e)
    {
        base.OnItemsChanged(items, e);
        foreach (int index in _cards.Keys.ToList()) { Drop(index); }
        InvalidateMeasure();
    }

    /// <inheritdoc/>
    protected override Control? ContainerFromIndex(int index) => _cards.GetValueOrDefault(index);

    /// <inheritdoc/>
    protected override int IndexFromContainer(Control container)
    {
        foreach ((int index, Control card) in _cards)
        {
            if (card == container) { return index; }
        }

        return -1;
    }

    /// <inheritdoc/>
    protected override IEnumerable<Control>? GetRealizedContainers() => _cards.Values;

    /// <inheritdoc/>
    protected override Control? ScrollIntoView(int index)
    {
        if (index < 0 || index >= Items.Count || this.FindAncestorOfType<ScrollViewer>() is not { } viewer)
        {
            return null;
        }

        // How many columns there are is known once it is laid out.
        if (!IsMeasureValid) { UpdateLayout(); }
        double top = index / _columns * CardHeight;
        double offset = Math.Min(top, Math.Max(viewer.Offset.Y, top + CardHeight - viewer.Viewport.Height));
        if (offset != viewer.Offset.Y)
        {
            viewer.Offset = new Vector(viewer.Offset.X, offset);
            UpdateLayout();
        }

        return ContainerFromIndex(index);
    }

    /// <inheritdoc/>
    protected override IInputElement? GetControl(NavigationDirection direction, IInputElement? from, bool wrap)
    {
        int count = Items.Count;
        if (count == 0) { return null; }
        int at = from is Control control ? IndexFromContainer(control) : -1;
        int page = Math.Max(1, (int)(_viewport.Height / CardHeight)) * _columns;
        int to = direction switch
        {
            NavigationDirection.First => 0,
            NavigationDirection.Last => count - 1,
            _ when at < 0 => 0,
            NavigationDirection.Left or NavigationDirection.Previous => at - 1,
            NavigationDirection.Right or NavigationDirection.Next => at + 1,
            NavigationDirection.Up => at - _columns,

            // From above a last row that is not full, to its end.
            NavigationDirection.Down => at / _columns == Rows - 1 ? at : Math.Min(at + _columns, count - 1),
            NavigationDirection.PageUp => Math.Max(at - page, at % _columns),
            NavigationDirection.PageDown => Math.Min(at + page, count - 1),
            _ => at
        };

        if (wrap && to < 0) { to = count - 1; }
        else if (wrap && to >= count) { to = 0; }
        return to < 0 || to >= count ? from : ScrollIntoView(to);
    }

    private int Rows => (Items.Count + _columns - 1) / _columns;

    // The items in sight, with a row more on each side, from the first to the one after the last.
    private (int First, int End) InSight()
    {
        double height = _viewport.Height > 0 ? _viewport.Height : CardHeight * 4;
        int top = Math.Clamp((int)(_viewport.Y / CardHeight) - 1, 0, Math.Max(0, Rows - 1));
        int bottom = Math.Max(top, (int)((_viewport.Y + height) / CardHeight) + 2);
        return (Math.Min(top * _columns, Items.Count), Math.Min(bottom * _columns, Items.Count));
    }

    private void Make(int index)
    {
        if (ItemContainerGenerator is not { } generator) { return; }
        object? item = Items[index];
        Control? card = generator.NeedsContainer(item, index, out object? key)
            ? generator.CreateContainer(item, index, key)
            : item as Control;

        if (card is null) { return; }
        generator.PrepareItemContainer(card, item, index);
        _cards[index] = card;
        AddInternalChild(card);
        generator.ItemContainerPrepared(card, item, index);
    }

    private void Drop(int index)
    {
        if (!_cards.Remove(index, out Control? card)) { return; }
        ItemContainerGenerator?.ClearItemContainer(card);
        RemoveInternalChild(card);
    }
}
