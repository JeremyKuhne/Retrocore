// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A line of a comparison as it is laid out, inline or side by side.
/// </summary>
/// <param name="Kind">What it shows.</param>
/// <param name="Row">The row, or the first of those hidden.</param>
/// <param name="Count">How many rows it stands for.</param>
internal readonly record struct DiffLine(DiffLineKind Kind, int Row, int Count = 1)
{
    // How many rows that are the same show on each side of a difference, and how few are not worth hiding.
    private const int Around = 2;
    private const int FewestHidden = 3;

    /// <summary>
    ///  Finds a difference's lines. Inline, they are not in its rows' order, as the second side's are after the first's.
    /// </summary>
    /// <param name="lines">The lines.</param>
    /// <param name="difference">The difference's first row, and the row after its last.</param>
    /// <returns>The first and the last line, or -1 for both where only the side that isn't shown has some.</returns>
    internal static (int First, int Last) Of(List<DiffLine> lines, (int Start, int End) difference)
    {
        return (lines.FindIndex(IsIn), lines.FindLastIndex(IsIn));

        bool IsIn(DiffLine line) => line.Kind != DiffLineKind.Hidden && line.Row >= difference.Start && line.Row < difference.End;
    }

    /// <summary>
    ///  Lays rows out.
    /// </summary>
    /// <param name="rows">The rows.</param>
    /// <param name="layout">Whether both sides show, and how. One side has only its own lines.</param>
    /// <param name="hides">Whether rows that are the same and not near a difference are hidden.</param>
    /// <param name="opened">The first rows of those hidden that were opened.</param>
    /// <returns>The lines.</returns>
    internal static List<DiffLine> Of(IReadOnlyList<DiffRow> rows, DiffLayout layout, bool hides, IReadOnlySet<int> opened)
    {
        List<DiffLine> lines = [];

        // Where nothing differs, all of it shows.
        hides &= rows.Any(row => row.Differs);
        int at = 0;
        while (at < rows.Count)
        {
            int start = at;
            bool differs = rows[at].Differs;
            while (at < rows.Count && rows[at].Differs == differs && (at == start || !rows[at].IsHeading)) { at++; }
            if (!differs)
            {
                AddSame(start, at);
            }
            else if (layout != DiffLayout.Both)
            {
                for (int row = start; row < at && layout != DiffLayout.Right; row++)
                {
                    if (rows[row].First >= 0) { lines.Add(new(DiffLineKind.Removed, row)); }
                }

                for (int row = start; row < at && layout != DiffLayout.Left; row++)
                {
                    if (rows[row].Second >= 0) { lines.Add(new(DiffLineKind.Added, row)); }
                }
            }
            else
            {
                for (int row = start; row < at; row++) { lines.Add(new(DiffLineKind.Changed, row)); }
            }
        }

        return lines;

        void AddSame(int start, int end)
        {
            // A heading always shows.
            int from = start + (rows[start].IsHeading ? 1 : 0) + (start > 0 && rows[start - 1].Differs && !rows[start].IsHeading ? Around : 0);
            int to = end < rows.Count && rows[end].Differs ? end - Around : end;
            if (!hides || to - from < FewestHidden || opened.Contains(from)) { from = to = end; }
            for (int row = start; row < from; row++) { lines.Add(new(DiffLineKind.Same, row)); }
            if (to > from) { lines.Add(new(DiffLineKind.Hidden, from, to - from)); }
            for (int row = to; row < end; row++) { lines.Add(new(DiffLineKind.Same, row)); }
        }
    }
}
