// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal.Source;

/// <summary>
///  A file of a program, as the program reads it.
/// </summary>
/// <param name="Path">Its path.</param>
/// <param name="Text">Its text.</param>
/// <param name="Tokens">Its tokens.</param>
public sealed record PascalSourceFile(string Path, string Text, IReadOnlyList<PascalToken> Tokens)
{
    private (string Source, string[] Items)? _lines;

    /// <summary>
    ///  Creates a source file with pre-split lines.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <param name="text">Its text.</param>
    /// <param name="tokens">Its tokens.</param>
    /// <param name="lines">Its lines without endings.</param>
    internal PascalSourceFile(string path, string text, IReadOnlyList<PascalToken> tokens, string[] lines)
        : this(path, text, tokens) => _lines = (text, lines);

    /// <summary>
    ///  Gets its lines.
    /// </summary>
    public string[] Lines
    {
        get
        {
            if (_lines is { } cached && ReferenceEquals(cached.Source, Text))
            {
                return cached.Items;
            }

            string[] split = PascalLexer.Lines(Text);
            _lines = (Text, split);
            return split;
        }
    }

    /// <summary>
    ///  Gets its documentation comment: its first <c>(** *)</c>, when a blank line or the end of the file follows it.
    /// </summary>
    public PascalDocComment? Doc { get; internal set; }

    /// <inheritdoc/>
    public bool Equals(PascalSourceFile? other) =>
        other is not null
            && (ReferenceEquals(this, other)
                || (EqualityComparer<string>.Default.Equals(Path, other.Path)
                    && EqualityComparer<string>.Default.Equals(Text, other.Text)
                    && EqualityComparer<IReadOnlyList<PascalToken>>.Default.Equals(Tokens, other.Tokens)
                    && EqualityComparer<PascalDocComment?>.Default.Equals(Doc, other.Doc)));

    /// <inheritdoc/>
    public override int GetHashCode() => HashCode.Combine(Path, Text, Tokens, Doc);
}
