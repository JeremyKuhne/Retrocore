// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  A part of a text. One that goes on to another line has the line's end in it.
/// </summary>
/// <param name="Start">Where it starts.</param>
/// <param name="End">Where it ends, or <paramref name="Start"/> for nothing.</param>
internal readonly record struct TextRange(TextPosition Start, TextPosition End)
{
    /// <summary>
    ///  Gets which of a line's characters are in it.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="length">How long the line is.</param>
    /// <returns>The characters, or an empty run.</returns>
    internal DiffRange ColumnsOf(int line, int length)
    {
        if (line < Start.Line || line > End.Line) { return default; }
        return new(line == Start.Line ? Start.Column : 0, line == End.Line ? End.Column : length);
    }
}
