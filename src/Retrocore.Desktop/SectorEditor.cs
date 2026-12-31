// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The selected sector's bytes beside the map, which are typed over where they are.
/// </summary>
internal sealed class SectorEditor : FileEditor
{
    private readonly ByteDocument _document;
    private readonly HexHeader _header;
    private readonly ScrollBar _scroll = new() { Orientation = Orientation.Vertical, SmallChange = 1 };

    /// <summary>
    ///  Shows a sector.
    /// </summary>
    /// <param name="target">The sector.</param>
    /// <param name="contents">Its bytes.</param>
    /// <param name="canEdit">Whether they can be changed.</param>
    /// <param name="isApple">Whether characters can have their top bits set, as an Apple II's have.</param>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal SectorEditor(SectorTarget target, byte[] contents, bool canEdit, bool isApple, FontFamily font)
        : base(target, contents)
    {
        Index = target.Index;
        _document = new ByteDocument(contents, isFixed: true);
        View = new HexView(_document, first: 0, isApple, font) { IsReadOnly = !canEdit };
        View.Width = View.RowWidth;
        View.Themed(HexView.ForegroundProperty, Palette.Text);
        View.Themed(HexView.BackgroundProperty, Palette.Editor);
        View.Themed(HexView.DimProperty, Palette.Dim);
        View.Themed(HexView.SelectionProperty, Palette.ListSelection);
        View.Themed(HexView.CaretProperty, Palette.Focus);
        AutomationProperties.SetName(View, "The selected sector's bytes");
        View.Moved += (_, _) =>
        {
            _scroll.Maximum = Math.Max(0, View.Rows - View.RowsShown);
            _scroll.ViewportSize = _scroll.LargeChange = View.RowsShown;
            _scroll.Value = View.Top;
            RaiseChanged();
        };

        _scroll.Scroll += (_, e) => View.ScrollTo((int)Math.Round(e.NewValue));
        HexHeader header = _header = new(View);
        header.Themed(HexHeader.LineProperty, Palette.Border);
        SetDock(header, Dock.Top);
        SetDock(_scroll, Dock.Right);
        Children.AddRange([header, _scroll, View]);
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
    ///  Shows the bytes with a machine's characters, or as ASCII.
    /// </summary>
    /// <param name="characters">
    ///  The machine's characters, or null when there are none, so there is no button either.
    /// </param>
    /// <param name="isAscii">Whether to show ASCII.</param>
    internal void ShowCharacters(MachineCharacters? characters, bool isAscii)
    {
        // As wide for both, so that nothing moves as they change.
        View.Glyphs = null;
        double width = View.RowWidth;
        View.Glyphs = characters;
        View.Width = Math.Max(width, View.RowWidth);
        if (isAscii) { View.Glyphs = null; }
        _header.Show(characters is not null, isAscii);
    }

    /// <summary>
    ///  Gets the bytes.
    /// </summary>
    internal HexView View { get; }

    /// <summary>
    ///  Gets the sector's place in the map.
    /// </summary>
    internal int Index { get; }

    /// <inheritdoc/>
    internal override string Kind => "Hex";

    /// <inheritdoc/>
    internal override bool IsChanged => _document.IsChanged;

    /// <inheritdoc/>
    internal override bool IsStoring
    {
        get => View.IsReadOnly;
        set => View.IsReadOnly = value;
    }

    /// <inheritdoc/>
    internal override InputElement Keyboard => View;

    /// <inheritdoc/>
    internal override byte[] Read() => _document.Bytes.ToArray();

    /// <inheritdoc/>
    internal override void Stored(byte[] contents)
    {
        _document.Stored(contents);
        base.Stored(contents);
        View.Follow();
    }
}
