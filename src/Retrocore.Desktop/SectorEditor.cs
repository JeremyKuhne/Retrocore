// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Avalonia.Media;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The selected sector's bytes beside the map, which are typed over where they are.
/// </summary>
internal sealed class SectorEditor : FileEditor
{
    private readonly ByteDocument _document;
    private readonly HexDump _dump;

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
        View.Moved += (_, _) => RaiseChanged();
        _dump = new(View, "The selected sector's bytes", isNarrow: true);
        Children.Add(_dump);
    }

    /// <summary>
    ///  Occurs when the button over the characters is clicked, which changes between the machine's and ASCII.
    /// </summary>
    internal event EventHandler? Switched
    {
        add => _dump.Switched += value;
        remove => _dump.Switched -= value;
    }

    /// <summary>
    ///  Shows the bytes with a machine's characters, or as ASCII.
    /// </summary>
    /// <param name="characters">
    ///  The machine's characters, or null when there are none, so there is no button either.
    /// </param>
    /// <param name="isAscii">Whether to show ASCII.</param>
    internal void ShowCharacters(MachineCharacters? characters, bool isAscii) => _dump.ShowCharacters(characters, isAscii);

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
