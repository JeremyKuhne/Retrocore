// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  The lines of a text.
/// </summary>
/// <param name="keys">A number for each, the same for lines that compare as the same.</param>
/// <param name="lines">The lines.</param>
/// <remarks>
///  <para>
///   After <c>LineSequence</c> of VS Code (MIT, Microsoft; see THIRD-PARTY-NOTICES).
///  </para>
/// </remarks>
internal sealed class LineSequence(int[] keys, IReadOnlyList<string> lines) : DiffSequence
{
    /// <inheritdoc/>
    internal override ReadOnlySpan<int> Elements => keys;

    /// <summary>
    ///  Gets how good a place between two lines is, which is better the less they are indented.
    /// </summary>
    /// <inheritdoc/>
    internal override int BoundaryScore(int offset)
    {
        int before = offset == 0 ? 0 : Indentation(lines[offset - 1]);
        int after = offset == lines.Count ? 0 : Indentation(lines[offset]);
        return 1000 - (before + after);

        static int Indentation(string line)
        {
            int length = line.AsSpan().IndexOfAnyExcept(' ', '\t');
            return length < 0 ? line.Length : length;
        }
    }

    /// <inheritdoc/>
    internal override bool IsExactly(int offset, int other) => lines[offset] == lines[other];

    /// <summary>
    ///  Counts the characters of some lines that are not spaces.
    /// </summary>
    /// <param name="range">Which lines.</param>
    /// <returns>How many.</returns>
    internal int CountText(DiffRange range)
    {
        int count = 0;
        for (int line = range.Start; line < range.End; line++) { count += CountText(lines[line]); }
        return count;
    }

    /// <summary>
    ///  Counts the characters of a line that are not spaces.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <returns>How many.</returns>
    internal static int CountText(string line)
    {
        int count = 0;
        foreach (char character in line)
        {
            if (!char.IsWhiteSpace(character)) { count++; }
        }

        return count;
    }
}
