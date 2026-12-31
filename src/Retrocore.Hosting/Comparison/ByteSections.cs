// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  Finds where the bytes of two files are lined up again after some that only one has.
/// </summary>
/// <remarks>
///  <para>
///   Eight bytes that are in each file once say where one's are in the other. The longest list of those that is in order in
///   both files is what stayed in order, and each run of them that is as far apart is a section.
///  </para>
/// </remarks>
internal static class ByteSections
{
    private const int Window = sizeof(ulong);

    // Fewer than these can be alike by chance.
    private const int FewestAlike = 8;

    // Longer files are compared place by place.
    private const int Longest = 1 << 20;

    /// <summary>
    ///  Finds the sections.
    /// </summary>
    /// <param name="first">The first file.</param>
    /// <param name="second">The second.</param>
    /// <returns>
    ///  All of both, in order. Each section's bytes are compared place by place from its start, and what one side has more at its
    ///  end is not in the other.
    /// </returns>
    internal static List<DiffPair> Find(ReadOnlySpan<byte> first, ReadOnlySpan<byte> second)
    {
        List<(int First, int Second)> starts = [(0, 0)];
        if (first.Length <= Longest && second.Length <= Longest)
        {
            int shift = 0;
            (int First, int Second) end = (0, 0);
            Extend(first, second, ref end);
            foreach (((int First, int Second) from, (int First, int Second) to) in Runs(InOrder(Alike(first, second))))
            {
                if (from.Second - from.First != shift)
                {
                    // What is before it can be the same too, up to where the section before goes on.
                    (int ours, int theirs) = from;
                    while (ours > end.First && theirs > end.Second && first[ours - 1] == second[theirs - 1])
                    {
                        (ours, theirs) = (ours - 1, theirs - 1);
                    }

                    starts.Add((ours, theirs));
                    shift = theirs - ours;
                }

                end = (to.First + Window, to.Second + Window);
                Extend(first, second, ref end);
            }
        }

        List<DiffPair> sections = [];
        starts.Add((first.Length, second.Length));
        for (int index = 1; index < starts.Count; index++)
        {
            sections.Add(new(new(starts[index - 1].First, starts[index].First), new(starts[index - 1].Second, starts[index].Second)));
        }

        return sections;

        static void Extend(ReadOnlySpan<byte> first, ReadOnlySpan<byte> second, ref (int First, int Second) end)
        {
            int more = first[end.First..].CommonPrefixLength(second[end.Second..]);
            end = (end.First + more, end.Second + more);
        }
    }

    // The bytes at a place, as a number of their own. Without the multiplication, many in a table of counters have the same hash.
    private static ulong At(ReadOnlySpan<byte> bytes, int at) => BinaryPrimitives.ReadUInt64LittleEndian(bytes[at..]) * 0x9E3779B97F4A7C15;

    // Finds the places of what is once in both, in the first's order.
    private static List<(int First, int Second)> Alike(ReadOnlySpan<byte> first, ReadOnlySpan<byte> second)
    {
        Dictionary<ulong, int> ours = Once(first);
        Dictionary<ulong, int> theirs = Once(second);
        List<(int First, int Second)> alike = [];
        for (int at = 0; at + Window <= first.Length; at++)
        {
            ulong value = At(first, at);
            if (ours[value] >= 0 && theirs.TryGetValue(value, out int there) && there >= 0) { alike.Add((at, there)); }
        }

        return alike;

        // Where each is, or -1 for one that is there again.
        static Dictionary<ulong, int> Once(ReadOnlySpan<byte> bytes)
        {
            Dictionary<ulong, int> places = [];
            for (int at = 0; at + Window <= bytes.Length; at++)
            {
                ulong value = At(bytes, at);
                if (!places.TryAdd(value, at)) { places[value] = -1; }
            }

            return places;
        }
    }

    // Gets the longest list of them that is in the second's order too.
    private static List<(int First, int Second)> InOrder(List<(int First, int Second)> alike)
    {
        // The last of the best list of each length, and the one before each.
        List<int> ends = [];
        int[] before = new int[alike.Count];
        for (int index = 0; index < alike.Count; index++)
        {
            int low = 0;
            int high = ends.Count;
            while (low < high)
            {
                int middle = (low + high) / 2;
                if (alike[ends[middle]].Second < alike[index].Second) { low = middle + 1; }
                else { high = middle; }
            }

            before[index] = low == 0 ? -1 : ends[low - 1];
            if (low == ends.Count) { ends.Add(index); }
            else { ends[low] = index; }
        }

        List<(int First, int Second)> ordered = [];
        for (int index = ends.Count == 0 ? -1 : ends[^1]; index >= 0; index = before[index])
        {
            ordered.Add(alike[index]);
        }

        ordered.Reverse();
        return ordered;
    }

    // Gets the first and the last of each run that is as far apart, without the few that are so by chance.
    private static List<((int First, int Second) From, (int First, int Second) To)> Runs(List<(int First, int Second)> ordered)
    {
        List<((int First, int Second) From, (int First, int Second) To, int Count)> runs =
            [.. ordered.Select(place => (place, place, 1))];

        // One alone can be between two that are one run without it.
        runs = Join(Join(runs).Where(run => run.Count > 1));
        runs = Join(runs.Where(run => run.Count >= FewestAlike));
        return [.. runs.Select(run => (run.From, run.To))];

        static List<((int First, int Second) From, (int First, int Second) To, int Count)> Join(
            IEnumerable<((int First, int Second) From, (int First, int Second) To, int Count)> runs)
        {
            List<((int First, int Second) From, (int First, int Second) To, int Count)> joined = [];
            foreach (((int First, int Second) from, (int First, int Second) to, int count) in runs)
            {
                if (joined.Count != 0 && joined[^1].To.Second - joined[^1].To.First == from.Second - from.First)
                {
                    joined[^1] = (joined[^1].From, to, joined[^1].Count + count);
                }
                else
                {
                    joined.Add((from, to, count));
                }
            }

            return joined;
        }
    }
}
