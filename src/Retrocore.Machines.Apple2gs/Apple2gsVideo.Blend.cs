// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Apple2gs;

/// <content>The RGB picture with Super Hi-Res's fine stripes blended into solid colors.</content>
/// <remarks>
///  <para>
///   Super Hi-Res has four colors to a pixel at 640 across, and programs put two side by side to stand for a third
///   [1 ch. 4, "Dithering"]. Here pixels that repeat every two or every four of the frame's, which is every two at 320
///   across, are their mean color, where there are enough of them that they aren't part of a letter: dimmed text is
///   drawn in such dots too. A run of <see cref="ShortRun"/> pixels has to go on for <see cref="LongRun"/>, or down
///   the picture for <see cref="TallRuns"/> lines, or touch a run that does, of the same color, on the line above or
///   below. So the background around an icon is blended up to the icon, and text on it stays as it is.
///  </para>
///  <para>
///   The sizes are by eye. A composite signal would blur text as well (<see cref="Apple2gsMonitor.Television"/>).
///  </para>
/// </remarks>
public sealed partial class Apple2gsVideo
{
    // The fewest pixels of the frame in a run that is blended wherever it is, the fewest in any, and the lines that runs
    // of the same color have to go on for, more than a line of text's.
    private const int LongRun = 64;
    private const int ShortRun = 8;
    private const int TallRuns = 12;

    // The runs in a frame's Super Hi-Res lines, the long ones first in each.
    private readonly List<SuperHiResRun>[] _runs = [.. Enumerable.Range(0, SuperHiResRows).Select(_ => new List<SuperHiResRun>())];

    private void Blend(Span<byte> pixels, bool scanned)
    {
        bool any = false;
        for (int row = 0; row < SuperHiResRows; row++)
        {
            _runs[row].Clear();
            if (!(scanned ? _isSuperHiRes[row] : (_megaII.NewVideo & SuperHiRes) != 0)) { continue; }
            FindRuns(SuperHiResLine(pixels, row), _runs[row], LongRun);
            FindRuns(SuperHiResLine(pixels, row), _runs[row], ShortRun);
            any = true;
        }

        if (!any) { return; }

        // The lines that runs of a color have gone on for, down the picture. The last of enough is blended.
        for (int row = 1; row < SuperHiResRows; row++) { Count(_runs[row - 1], _runs[row]); }

        // A run passes its blending on to those it touches, down the picture and then up.
        for (int row = 1; row < SuperHiResRows; row++) { Spread(_runs[row - 1], _runs[row]); }
        for (int row = SuperHiResRows - 2; row >= 0; row--) { Spread(_runs[row + 1], _runs[row]); }

        for (int row = 0; row < SuperHiResRows; row++)
        {
            Span<uint> line = SuperHiResLine(pixels, row);
            foreach (SuperHiResRun run in _runs[row])
            {
                if (run.IsBlended) { line[run.First..run.End].Fill(run.Color); }
            }
        }
    }

    private static Span<uint> SuperHiResLine(Span<byte> pixels, int row) => MemoryMarshal.Cast<byte, uint>(
        pixels.Slice((((DisplayTop + row) * Width) + ActiveLeft) * 4, Columns * PixelsPerCycle * 4));

    // Finds a line's runs of pixels that repeat every two, and then every four, clear of the runs found before.
    private static void FindRuns(ReadOnlySpan<uint> line, List<SuperHiResRun> runs, int least)
    {
        for (int period = 2; period <= 4; period += 2)
        {
            int first = 0;
            while (first + least <= line.Length)
            {
                int end = first + period;
                while (end < line.Length && line[end] == line[end - period]) { end++; }
                int next = end - period + 1;
                uint color = Mean(line.Slice(first, period));
                bool varies = line.Slice(first, period).ContainsAnyExcept(line[first]);

                // Pixels at an end that are like those beyond it are of what is there, such as a white box's edge.
                int start = first;
                while (varies && start > 0 && start < end && line[start] == line[first - 1]) { start++; }
                int last = end;
                while (varies && last < line.Length && last > start && line[last - 1] == line[end]) { last--; }
                if (varies && last - start >= least && !Overlaps(runs, start, last))
                {
                    runs.Add(new(start, last, color, Lines: 1, IsBlended: least == LongRun));
                }

                first = next;
            }
        }
    }

    private static bool Overlaps(List<SuperHiResRun> runs, int first, int end)
    {
        foreach (SuperHiResRun run in runs)
        {
            if (run.First < end && first < run.End) { return true; }
        }

        return false;
    }

    // Counts the lines that a line's runs have gone on for, from the line above's.
    private static void Count(List<SuperHiResRun> above, List<SuperHiResRun> runs)
    {
        for (int i = 0; i < runs.Count; i++)
        {
            SuperHiResRun run = runs[i];
            int lines = 1;
            foreach (SuperHiResRun other in above)
            {
                if (Touch(other, run)) { lines = Math.Max(lines, other.Lines + 1); }
            }

            runs[i] = run with { Lines = lines, IsBlended = run.IsBlended || lines >= TallRuns };
        }
    }

    private static bool Touch(SuperHiResRun one, SuperHiResRun other) =>
        one.Color == other.Color && one.First < other.End && other.First < one.End;

    // Blends the runs of a line that touch a blended one of the same color in the line before.
    private static void Spread(List<SuperHiResRun> from, List<SuperHiResRun> to)
    {
        for (int i = 0; i < to.Count; i++)
        {
            SuperHiResRun run = to[i];
            if (run.IsBlended) { continue; }
            foreach (SuperHiResRun beside in from)
            {
                if (beside.IsBlended && Touch(beside, run))
                {
                    to[i] = run with { IsBlended = true };
                    break;
                }
            }
        }
    }

    // The mean of opaque pixels' colors, as the signal's voltages give it.
    private static uint Mean(ReadOnlySpan<uint> pixels)
    {
        uint red = 0;
        uint green = 0;
        uint blue = 0;
        foreach (uint pixel in pixels)
        {
            red += pixel & 0xFF;
            green += (pixel >> 8) & 0xFF;
            blue += (pixel >> 16) & 0xFF;
        }

        uint count = (uint)pixels.Length;
        return 0xFF00_0000 | (blue / count << 16) | (green / count << 8) | (red / count);
    }
}
