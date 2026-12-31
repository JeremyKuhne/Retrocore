// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Controls;
using Avalonia.Media;
using AvaloniaEdit.Document;
using AvaloniaEdit.Rendering;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Colours a BASIC program's listing where it is shown or edited, each line by itself as it comes into view.
/// </summary>
/// <param name="view">What shows it.</param>
internal sealed class SourceColourizer(TextView view) : DocumentColorizingTransformer
{
    // As many lines as are remembered.
    private const int MostLines = 4000;

    private readonly Dictionary<string, SourceColour[]> _lines = [];

    /// <summary>
    ///  Gets or sets the BASIC's name, or null for text, which has no colours.
    /// </summary>
    internal string? Dialect
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            _lines.Clear();
            view.Redraw();
        }
    }

    /// <summary>
    ///  Gets or sets whether each line of instructions is code or data, or null for other text.
    /// </summary>
    internal IReadOnlyList<CodeKind>? CodeKinds
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            view.Redraw();
        }
    }

    /// <inheritdoc/>
    protected override void ColorizeLine(DocumentLine line)
    {
        if (CodeKinds is { } kinds)
        {
            // Text that was cut short, or has an empty line at its end.
            if (line.Length != 0
                && line.LineNumber <= kinds.Count
                && kinds[line.LineNumber - 1] == CodeKind.Unsure
                && view.TryFindResource(Palette.Dim, view.ActualThemeVariant, out object? there)
                && there is IBrush whole)
            {
                ChangeLinePart(line.Offset, line.EndOffset, part => part.TextRunProperties.SetForegroundBrush(whole));
            }

            return;
        }

        if (Dialect is not { } dialect || line.Length == 0) { return; }
        string text = CurrentContext.Document.GetText(line);
        if (!_lines.TryGetValue(text, out SourceColour[]? colours))
        {
            if (_lines.Count == MostLines) { _lines.Clear(); }
            _lines[text] = colours = SourceColours.Of(text, dialect) is [var only, ..] ? only : [];
        }

        for (int at = 0; at < colours.Length;)
        {
            int start = at;
            while (at < colours.Length && colours[at] == colours[start]) { at++; }
            if (DiffView.KeyOf(colours[start]) is { } key
                && view.TryFindResource(key, view.ActualThemeVariant, out object? found)
                && found is IBrush brush)
            {
                ChangeLinePart(line.Offset + start, line.Offset + at, part => part.TextRunProperties.SetForegroundBrush(brush));
            }
        }
    }
}
