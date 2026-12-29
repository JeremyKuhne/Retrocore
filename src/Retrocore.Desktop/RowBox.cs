// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Controls;

namespace Retrocore.Desktop;

/// <summary>
///  A box around a row of a <see cref="ViewTree"/> and what shows under the row while it is open.
/// </summary>
internal sealed class RowBox : Border
{
    private readonly StackPanel _content = new();
    private readonly Border _line = new() { Height = 1 };
    private TreeRow? _row;

    /// <summary>
    ///  Creates it, with no row.
    /// </summary>
    internal RowBox()
    {
        Draw(this);
        Child = _content;
        _line.Themed(BackgroundProperty, Palette.Border);
    }

    /// <summary>
    ///  Puts a box like a row's around something else.
    /// </summary>
    /// <param name="content">What goes in it.</param>
    /// <returns>The box.</returns>
    internal static Border Around(Control content)
    {
        Border box = new() { Padding = new Thickness(0, 4), Child = content };
        Draw(box);
        return box;
    }

    private static void Draw(Border box)
    {
        box.BorderThickness = new Thickness(1);
        box.CornerRadius = new CornerRadius(6);
        box.Margin = new Thickness(8, 4, 8, 4);
        box.ClipToBounds = true;
        box.Themed(BorderBrushProperty, Palette.Border);
    }

    /// <summary>
    ///  Gets what shows under the row, or null while it is closed.
    /// </summary>
    internal Control? Body { get; private set; }

    /// <summary>
    ///  Gets whether what shows under the row is more rows of the tree, whose keys are the tree's.
    /// </summary>
    internal bool HasRows { get; private set; }

    /// <summary>
    ///  Takes out what it has.
    /// </summary>
    internal void Clear()
    {
        _content.Children.Clear();
        (_row, Body, HasRows) = (null, null, false);
    }

    /// <summary>
    ///  Shows a row in place of the one before. A body that was there already is left in place, so that it keeps the
    ///  keyboard and a press on it.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="body">What shows under it, or null.</param>
    /// <param name="hasRows">Whether that is more rows of the tree.</param>
    internal void Show(TreeRow row, Control? body, bool hasRows = false)
    {
        HasRows = hasRows;
        if (_row is not null) { _content.Children.Remove(_row); }
        _row = row;
        _content.Children.Insert(0, row);
        if (body == Body) { return; }
        _content.Children.RemoveRange(1, _content.Children.Count - 1);
        Body = body;
        if (body is not null) { _content.Children.AddRange([_line, body]); }
    }
}
