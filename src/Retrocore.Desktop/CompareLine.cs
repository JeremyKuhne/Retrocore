// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A line of the bytes of two images: a few bytes of each, or a heading.
/// </summary>
/// <param name="Block">The bytes.</param>
/// <param name="Start">Where the line's are in them, or -1 for the heading.</param>
/// <param name="Length">How many it shows.</param>
internal sealed record CompareLine(CompareBlock Block, int Start, int Length)
{
    /// <summary>
    ///  Lays bytes out in lines.
    /// </summary>
    /// <param name="blocks">The bytes.</param>
    /// <param name="length">How many a line shows.</param>
    /// <returns>The lines, and which has the first byte that differs, or -1.</returns>
    internal static (List<CompareLine> Lines, int First) Of(IReadOnlyList<CompareBlock> blocks, int length)
    {
        List<CompareLine> lines = [];
        int first = -1;
        foreach (CompareBlock block in blocks)
        {
            int from = block.Differing().First;
            if (from >= 0 && first < 0) { first = lines.Count + (block.Heading is null ? 0 : 1) + from / length; }
            if (block.Heading is not null) { lines.Add(new(block, -1, length)); }
            int most = Math.Max(block.First?.Length ?? 0, block.Second?.Length ?? 0);
            for (int start = 0; start < most; start += length) { lines.Add(new(block, start, length)); }
        }

        return (lines, first);
    }
}
