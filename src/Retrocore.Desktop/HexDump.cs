// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Layout;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Bytes in hex with their headings and scroll bar, as the preview, the editor of a file and the selected sector all
///  show them.
/// </summary>
internal sealed class HexDump : DockPanel
{
    private readonly HexHeader _header;
    private readonly ScrollBar _scroll = new() { Orientation = Orientation.Vertical, SmallChange = 1 };
    private readonly bool _isNarrow;

    /// <summary>
    ///  Shows bytes.
    /// </summary>
    /// <param name="view">The bytes.</param>
    /// <param name="name">What they are, for a screen reader.</param>
    /// <param name="isNarrow">Whether the bytes are only as wide as a row, with the scroll bar next to them.</param>
    internal HexDump(HexView view, string name, bool isNarrow = false)
    {
        View = view;
        _isNarrow = isNarrow;
        if (isNarrow) { view.Width = view.RowWidth; }
        view.Themed(HexView.ForegroundProperty, Palette.Text);
        view.Themed(HexView.BackgroundProperty, Palette.Editor);
        view.Themed(HexView.DimProperty, Palette.Dim);
        view.Themed(HexView.SelectionProperty, Palette.ListSelection);
        view.Themed(HexView.CaretProperty, Palette.Focus);
        AutomationProperties.SetName(view, name);
        view.Moved += (_, _) =>
        {
            _scroll.Maximum = Math.Max(0, view.Rows - view.RowsShown);
            _scroll.ViewportSize = _scroll.LargeChange = view.RowsShown;
            _scroll.Value = view.Top;
            _header?.Follow();
        };

        _scroll.Scroll += (_, e) => view.ScrollTo((int)Math.Round(e.NewValue));
        _header = new(view);
        _header.Themed(HexHeader.LineProperty, Palette.Border);
        SetDock(_header, Dock.Top);
        SetDock(_scroll, Dock.Right);
        Children.AddRange([_header, _scroll, view]);
    }

    /// <summary>
    ///  Occurs when the button over the characters is clicked, which changes between the machine's and ASCII.
    /// </summary>
    internal event EventHandler? Switched
    {
        add => _header.Switched += value;
        remove => _header.Switched -= value;
    }

    /// <summary>
    ///  Gets the bytes.
    /// </summary>
    internal HexView View { get; }

    /// <summary>
    ///  Shows the bytes with a machine's characters, or as ASCII.
    /// </summary>
    /// <param name="characters">
    ///  The machine's characters, or null when there are none, so there is no button either.
    /// </param>
    /// <param name="isAscii">Whether to show ASCII.</param>
    internal void ShowCharacters(MachineCharacters? characters, bool isAscii)
    {
        if (_isNarrow)
        {
            // As wide for both, so that nothing moves as they change.
            View.Glyphs = null;
            double width = View.RowWidth;
            View.Glyphs = characters;
            View.Width = Math.Max(width, View.RowWidth);
        }

        View.Glyphs = isAscii ? null : characters;
        _header.Show(characters is not null, isAscii);
    }
}
