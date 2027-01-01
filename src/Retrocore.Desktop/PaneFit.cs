// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;

namespace Retrocore.Desktop;

/// <summary>
///  Keeps a control as wide as what a scrolling pane shows, however wide the rest of the pane's content is, so that its
///  text wraps or is trimmed, and its buttons are in sight, without scrolling sideways.
/// </summary>
internal sealed class PaneFit : Decorator
{
    private readonly ScrollViewer _pane;
    private readonly bool _widens;

    /// <summary>
    ///  Creates the decorator around a control.
    /// </summary>
    /// <param name="pane">The pane it is in.</param>
    /// <param name="child">The control.</param>
    /// <param name="widens">
    ///  Whether a pane that fits itself to its content makes room for the control's whole width, as for a name; otherwise
    ///  the control takes the width the rest of the pane has, as a sentence does.
    /// </param>
    internal PaneFit(ScrollViewer pane, Control child, bool widens)
    {
        _pane = pane;
        _widens = widens;
        Child = child;
        pane.PropertyChanged += (_, e) =>
        {
            if (e.Property == ScrollViewer.ViewportProperty) { InvalidateMeasure(); }
        };
    }

    /// <inheritdoc/>
    protected override Size MeasureOverride(Size availableSize)
    {
        if (Child is not { } child) { return default; }
        double natural = 0;
        if (_widens)
        {
            child.Measure(Size.Infinity);
            natural = child.DesiredSize.Width;
        }

        // Before the pane is first laid out nothing is known of its width, and it is measured again once it is.
        double shown = _pane.Viewport.Width;
        child.Measure(shown > 0 ? new Size(shown, double.PositiveInfinity) : Size.Infinity);
        return new Size(natural, child.DesiredSize.Height);
    }

    /// <inheritdoc/>
    protected override Size ArrangeOverride(Size finalSize)
    {
        double shown = _pane.Viewport.Width;
        Child?.Arrange(new Rect(0, 0, shown > 0 ? shown : finalSize.Width, finalSize.Height));
        return finalSize;
    }
}
