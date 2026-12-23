// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Desktop;

/// <summary>
///  The editor of a file's bytes, in hex and as characters, with what the byte at the caret, or the first one selected,
///  is under them.
/// </summary>
internal sealed class HexFileEditor : FileEditor
{
    private readonly ByteDocument _document;
    private readonly ScrollBar _scroll = new() { Orientation = Orientation.Vertical, SmallChange = 1 };
    private readonly TextBlock _said = new()
    {
        FontSize = 12, Margin = new Thickness(12, 4), TextTrimming = TextTrimming.CharacterEllipsis
    };

    private readonly TextBlock _warning = new()
    {
        FontSize = 12, Margin = new Thickness(12, 4, 12, 0), TextTrimming = TextTrimming.CharacterEllipsis
    };

    private readonly bool _isBigEndian;

    /// <summary>
    ///  Opens a file.
    /// </summary>
    /// <param name="on">Where it is.</param>
    /// <param name="file">The file, as its volume lists it.</param>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="contents">Its contents.</param>
    /// <param name="warning">What storing a change does besides, or null.</param>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal HexFileEditor(ImageLocation on, MediaFile file, string fileSystem, byte[] contents, string? warning, FontFamily font)
        : this(new FileTarget(on, file), fileSystem, FilePreview.FirstAddress(fileSystem, file), isFixed: false, contents, warning, font)
    {
    }

    /// <summary>
    ///  Opens a sector, or a whole image, whose length stays.
    /// </summary>
    /// <param name="target">What is edited.</param>
    /// <param name="fileSystem">The file system's name, or an empty string for none.</param>
    /// <param name="contents">Its bytes.</param>
    /// <param name="warning">What to know before changing it, or null.</param>
    /// <param name="font">The font, whose characters are of one width.</param>
    internal HexFileEditor(EditTarget target, string fileSystem, byte[] contents, string? warning, FontFamily font)
        : this(target, fileSystem, first: 0, isFixed: true, contents, warning, font)
    {
    }

    private HexFileEditor(
        EditTarget target,
        string fileSystem,
        long first,
        bool isFixed,
        byte[] contents,
        string? warning,
        FontFamily font)
        : base(target, contents)
    {
        _document = new ByteDocument(contents, isFixed);
        _isBigEndian = fileSystem is "RS-DOS" or "Color Computer tape" or "Alto";
        View = new HexView(_document, first, FilePreview.IsApple(fileSystem), font);
        View.Themed(HexView.ForegroundProperty, Palette.Text);
        View.Themed(HexView.BackgroundProperty, Palette.Editor);
        View.Themed(HexView.DimProperty, Palette.Dim);
        View.Themed(HexView.SelectionProperty, Palette.ListInactiveSelection);
        View.Themed(HexView.CaretProperty, Palette.Focus);
        AutomationProperties.SetName(View, $"{target.Title}, being edited in hex");
        View.Moved += (_, _) => Show();
        View.Loaded += (_, _) => Dispatcher.UIThread.Post(FocusContents, DispatcherPriority.Input);
        _scroll.Scroll += (_, e) => View.ScrollTo((int)Math.Round(e.NewValue));
        _said.Themed(TextBlock.ForegroundProperty, Palette.Dim);
        _warning.Themed(TextBlock.ForegroundProperty, Palette.Seeking);
        _warning.Text = warning;
        _warning.IsVisible = warning is not null;
        SetDock(_said, Dock.Bottom);
        SetDock(_warning, Dock.Bottom);
        SetDock(_scroll, Dock.Right);
        Children.AddRange([_said, _warning, _scroll, View]);
        Show();
    }

    /// <summary>
    ///  Gets the bytes, for the tour to type in.
    /// </summary>
    internal HexView View { get; }

    /// <summary>
    ///  Gets what is said under the bytes.
    /// </summary>
    internal string Said => _said.Text ?? "";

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
    internal override byte[] Read() => _document.Bytes.ToArray();

    /// <inheritdoc/>
    internal override void Stored(byte[] contents)
    {
        _document.Stored(contents);
        _warning.IsVisible = false;
        base.Stored(contents);
        View.Follow();
    }

    /// <inheritdoc/>
    internal override void FocusContents() => View.Focus();

    /// <summary>
    ///  Goes to the next place that has some bytes.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <param name="mask">The bits that are compared.</param>
    /// <returns>Whether there is one.</returns>
    internal bool Find(byte[] bytes, byte mask)
    {
        int from = View.SelectionLength == 0 ? View.Caret : View.SelectionStart + 1;
        int at = _document.Find(bytes, mask, from);
        if (at < 0) { return false; }
        View.Select(at, bytes.Length);
        return true;
    }

    private void Show()
    {
        _scroll.Maximum = Math.Max(0, View.Rows - View.RowsShown);
        _scroll.ViewportSize = View.RowsShown;
        _scroll.LargeChange = View.RowsShown;
        _scroll.Value = View.Top;
        string selected = View.SelectionLength == 0 ? "" : $"{View.SelectionLength:N0} selected  ·  ";
        string mode = View.IsInserting ? "Insert" : "Overwrite";
        _said.Text = $"{selected}{_document.Describe(View.SelectionStart, _isBigEndian)}  ·  {mode}";
        RaiseChanged();
    }
}
