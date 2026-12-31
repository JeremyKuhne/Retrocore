// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  Finds what differs between two lists.
/// </summary>
/// <remarks>
///  <para>
///   Short lists take the alignment with the best score, longer ones Myers' greedy algorithm ("An O(ND) Difference
///   Algorithm and Its Variations", 1986). Both, and the score that prefers what is the same without a break, are after
///   <c>DynamicProgrammingDiffing</c> and <c>MyersDiffAlgorithm</c> of VS Code (MIT, Microsoft; see THIRD-PARTY-NOTICES).
///  </para>
/// </remarks>
internal static class DiffSearch
{
    /// <summary>
    ///  Finds the alignment with the best score, in time and memory that grow with the product of the lengths.
    /// </summary>
    /// <param name="first">The first list.</param>
    /// <param name="second">The second.</param>
    /// <param name="deadline">When to stop, after which everything differs.</param>
    /// <param name="score">What two elements that are the same score, or null for 1.</param>
    /// <returns>What differs, in order.</returns>
    internal static List<DiffPair> Best(DiffSequence first, DiffSequence second, DiffDeadline deadline, Func<int, int, double>? score = null)
    {
        ReadOnlySpan<int> ours = first.Elements;
        ReadOnlySpan<int> theirs = second.Elements;
        if (ours.IsEmpty || theirs.IsEmpty) { return Whole(ours.Length, theirs.Length); }

        // The scores, and how long what is the same without a break is, for the row before and this one. Each starts with
        // that of no elements.
        double[] scoresBefore = new double[theirs.Length + 1];
        double[] scores = new double[theirs.Length + 1];
        int[] runsBefore = new int[theirs.Length + 1];
        int[] runs = new int[theirs.Length + 1];
        DiffStep[] steps = new DiffStep[ours.Length * theirs.Length];
        for (int one = 0; one < ours.Length; one++)
        {
            if (deadline.HasPassed()) { return Whole(ours.Length, theirs.Length); }
            Span<DiffStep> row = steps.AsSpan(one * theirs.Length, theirs.Length);
            for (int other = 0; other < theirs.Length; other++)
            {
                double withoutFirst = scoresBefore[other + 1];
                double withoutSecond = scores[other];
                double both = ours[one] == theirs[other]
                    ? scoresBefore[other] + runsBefore[other] + (score?.Invoke(one, other) ?? 1)
                    : -1;

                double best = Math.Max(Math.Max(withoutFirst, withoutSecond), both);
                scores[other + 1] = best;
                runs[other + 1] = best == both ? runsBefore[other] + 1 : 0;
                row[other] = best == both ? DiffStep.Both : best == withoutFirst ? DiffStep.First : DiffStep.Second;
            }

            (scoresBefore, scores) = (scores, scoresBefore);
            (runsBefore, runs) = (runs, runsBefore);
        }

        List<DiffPair> differences = [];
        (int First, int Second) end = (ours.Length, theirs.Length);
        (int First, int Second) at = end;
        while (at.First > 0 && at.Second > 0)
        {
            switch (steps[((at.First - 1) * theirs.Length) + at.Second - 1])
            {
                case DiffStep.First:
                    at.First--;
                    break;
                case DiffStep.Second:
                    at.Second--;
                    break;
                default:
                    AddBackwards(differences, at, end);
                    end = at = (at.First - 1, at.Second - 1);
                    break;
            }
        }

        AddBackwards(differences, (0, 0), end);
        differences.Reverse();
        return differences;
    }

    /// <summary>
    ///  Finds the fewest elements to leave out and add, in time that grows with how much differs.
    /// </summary>
    /// <param name="first">The first list.</param>
    /// <param name="second">The second.</param>
    /// <param name="deadline">When to stop, after which everything differs.</param>
    /// <returns>What differs, in order.</returns>
    internal static List<DiffPair> Shortest(DiffSequence first, DiffSequence second, DiffDeadline deadline)
    {
        ReadOnlySpan<int> ours = first.Elements;
        ReadOnlySpan<int> theirs = second.Elements;
        if (ours.IsEmpty || theirs.IsEmpty) { return Whole(ours.Length, theirs.Length); }

        // How far along the first list each diagonal reaches, and what is the same on the way there. A diagonal's number is
        // how much farther along the first list it is than along the second.
        int zero = theirs.Length + 2;
        int[] reach = new int[ours.Length + theirs.Length + 5];
        SameRun?[] paths = new SameRun?[reach.Length];
        int start = ours.CommonPrefixLength(theirs);
        reach[zero] = start;
        SameRun? path = paths[zero] = start == 0 ? null : new(Before: null, 0, 0, start);
        bool isDone = start == ours.Length && start == theirs.Length;
        for (int count = 1; !isDone; count++)
        {
            if (deadline.HasPassed()) { return Whole(ours.Length, theirs.Length); }

            // A diagonal outside both lists leads nowhere.
            int lowest = -Math.Min(count, theirs.Length + (count % 2));
            int highest = Math.Min(count, ours.Length + (count % 2));
            for (int diagonal = lowest; diagonal <= highest && !isDone; diagonal += 2)
            {
                int above = diagonal == highest ? -1 : reach[zero + diagonal + 1];
                int below = diagonal == lowest ? -1 : reach[zero + diagonal - 1] + 1;
                int one = Math.Min(Math.Max(above, below), ours.Length);
                int other = one - diagonal;
                if (other > theirs.Length) { continue; }

                // The highest can be one past the first list, before the second's start.
                int length = other < 0 ? 0 : ours[one..].CommonPrefixLength(theirs[other..]);
                path = paths[zero + diagonal + (one == above ? 1 : -1)];
                if (length != 0) { path = new(path, one, other, length); }
                paths[zero + diagonal] = path;
                reach[zero + diagonal] = one + length;
                isDone = one + length == ours.Length && other + length == theirs.Length;
            }
        }

        List<DiffPair> differences = [];
        (int First, int Second) end = (ours.Length, theirs.Length);
        for (; path is not null; path = path.Before)
        {
            AddBackwards(differences, (path.First + path.Length, path.Second + path.Length), end);
            end = (path.First, path.Second);
        }

        AddBackwards(differences, (0, 0), end);
        differences.Reverse();
        return differences;
    }

    private static List<DiffPair> Whole(int first, int second) => first == 0 && second == 0 ? [] : [new(new(0, first), new(0, second))];

    private static void AddBackwards(List<DiffPair> differences, (int First, int Second) start, (int First, int Second) end)
    {
        if (start != end) { differences.Add(new(new(start.First, end.First), new(start.Second, end.Second))); }
    }
}
