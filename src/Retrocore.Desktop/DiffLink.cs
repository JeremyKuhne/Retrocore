// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Comparison;

namespace Retrocore.Desktop;

/// <summary>
///  Lines that moved, as a comparison is laid out: where they were, and where they are now.
/// </summary>
/// <param name="Move">The move.</param>
/// <param name="First">
///  The first and the last line laid out that has some of them where they were, or -1 when that side isn't shown.
/// </param>
/// <param name="Second">The same where they are now.</param>
/// <param name="Lane">Which of the lines between the two sides joins the two, from 0 on the left.</param>
internal sealed record DiffLink(LineMove Move, (int Start, int End) First, (int Start, int End) Second, int Lane)
{
    /// <summary>
    ///  How many lines there can be beside each other. More than that share the last lane.
    /// </summary>
    internal const int MostLanes = 5;

    /// <summary>
    ///  Finds what moved in a comparison.
    /// </summary>
    /// <param name="document">The comparison.</param>
    /// <param name="lines">Its lines as they are laid out.</param>
    /// <param name="isOne">Whether only one side is laid out, whose moves have no other place there.</param>
    /// <returns>The moves, in the order of where they were.</returns>
    internal static List<DiffLink> Of(DiffDocument document, IReadOnlyList<DiffLine> lines, bool isOne = false)
    {
        Dictionary<LineMove, (int Start, int End)> first = [];
        Dictionary<LineMove, (int Start, int End)> second = [];
        List<LineMove> order = [];
        foreach ((int index, DiffLine line) in lines.Index())
        {
            if (line.Kind is DiffLineKind.Same or DiffLineKind.Hidden) { continue; }
            DiffRow row = document.Rows[line.Row];
            if (line.Kind != DiffLineKind.Added && document.MoveOf(row, isSecond: false) is { } from)
            {
                if (!first.ContainsKey(from)) { order.Add(from); }
                Add(first, from, index);
            }

            if (line.Kind != DiffLineKind.Removed && document.MoveOf(row, isSecond: true) is { } to)
            {
                Add(second, to, index);
            }
        }

        if (isOne)
        {
            return
            [
                .. order.Select(move => new DiffLink(move, first[move], (-1, -1), Lane: 0)),
                .. second.Select(place => new DiffLink(place.Key, (-1, -1), place.Value, Lane: 0))
            ];
        }

        // Each goes in the first lane that is free from the one end to the other, those that start higher first.
        List<DiffLink> links = [.. order.Where(second.ContainsKey).Select(move => new DiffLink(move, first[move], second[move], Lane: 0))];
        Dictionary<DiffLink, int> lanes = [];
        List<int> ends = [];
        foreach (DiffLink link in links.OrderBy(link => Math.Min(link.First.Start, link.Second.Start)))
        {
            int start = Math.Min(link.First.Start, link.Second.Start);
            int lane = ends.FindIndex(end => end < start);
            if (lane < 0)
            {
                if (ends.Count < MostLanes) { ends.Add(0); }
                lane = ends.Count - 1;
            }

            ends[lane] = Math.Max(ends[lane], Math.Max(link.First.End, link.Second.End));
            lanes[link] = lane;
        }

        return [.. links.Select(link => link with { Lane = lanes[link] })];

        static void Add(Dictionary<LineMove, (int Start, int End)> places, LineMove move, int index) =>
            places[move] = places.TryGetValue(move, out (int Start, int End) known) ? (known.Start, index) : (index, index);
    }

    /// <summary>
    ///  Gets where a side's lines of it are laid out.
    /// </summary>
    /// <param name="isSecond">Whether it is where they are now.</param>
    /// <returns>The first and the last line.</returns>
    internal (int Start, int End) PlaceOf(bool isSecond) => isSecond ? Second : First;
}
