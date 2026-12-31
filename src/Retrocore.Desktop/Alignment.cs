// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  Finds what two lists have in common, in order, with Myers' greedy algorithm ("An O(ND) Difference Algorithm and Its
///  Variations", 1986).
/// </summary>
internal static class Alignment
{
    // With more differences than this, what is left lines up by its place, as finding more would take long.
    private const int MostDifferences = 2000;

    /// <summary>
    ///  Lines two lists up.
    /// </summary>
    /// <param name="first">The first list.</param>
    /// <param name="second">The second.</param>
    /// <returns>The places of what is the same in both, in order.</returns>
    internal static List<(int First, int Second)> Of(ReadOnlySpan<string> first, ReadOnlySpan<string> second)
    {
        List<(int First, int Second)> same = [];
        int before = 0;
        while (before < first.Length && before < second.Length && first[before] == second[before])
        {
            same.Add((before, before));
            before++;
        }

        int after = 0;
        int most = Math.Min(first.Length, second.Length) - before;
        while (after < most && first[^(after + 1)] == second[^(after + 1)]) { after++; }
        Dictionary<string, int> numbers = [];
        int[] ours = Number(first[before..^after], numbers);
        int[] theirs = Number(second[before..^after], numbers);
        foreach ((int one, int other) in Between(ours, theirs)) { same.Add((before + one, before + other)); }
        for (int left = after; left > 0; left--) { same.Add((first.Length - left, second.Length - left)); }
        return same;
    }

    // Compares as numbers, which is faster.
    private static int[] Number(ReadOnlySpan<string> texts, Dictionary<string, int> numbers)
    {
        int[] numbered = new int[texts.Length];
        for (int index = 0; index < texts.Length; index++)
        {
            if (!numbers.TryGetValue(texts[index], out int number)) { numbers[texts[index]] = number = numbers.Count; }
            numbered[index] = number;
        }

        return numbered;
    }

    private static List<(int First, int Second)> Between(int[] first, int[] second)
    {
        if (first.Length == 0 || second.Length == 0) { return []; }
        int most = Math.Min(first.Length + second.Length, MostDifferences);

        // How far along the first list each diagonal reaches, and what it was before each step.
        int[] reach = new int[2 * most + 3];
        int zero = most + 1;
        List<int[]> steps = [];
        for (int step = 0; step <= most; step++)
        {
            steps.Add(reach[(zero - step - 1)..(zero + step + 2)]);
            for (int diagonal = -step; diagonal <= step; diagonal += 2)
            {
                int below = reach[zero + diagonal - 1];
                int above = reach[zero + diagonal + 1];
                bool isDown = diagonal == -step || (diagonal != step && below < above);
                int at = isDown ? above : below + 1;
                while (at < first.Length && at - diagonal < second.Length && first[at] == second[at - diagonal])
                {
                    at++;
                }

                reach[zero + diagonal] = at;
                if (at >= first.Length && at - diagonal >= second.Length)
                {
                    return Back(steps, first.Length, second.Length);
                }
            }
        }

        return [.. Enumerable.Range(0, Math.Min(first.Length, second.Length)).Where(at => first[at] == second[at]).Select(at => (at, at))];
    }

    // Goes back from the ends along the steps taken.
    private static List<(int First, int Second)> Back(List<int[]> steps, int first, int second)
    {
        List<(int First, int Second)> same = [];
        for (int step = steps.Count - 1; step >= 0; step--)
        {
            int[] reach = steps[step];
            int zero = step + 1;
            int diagonal = first - second;
            bool isDown = diagonal == -step || (diagonal != step && reach[zero + diagonal - 1] < reach[zero + diagonal + 1]);
            int from = step == 0 ? 0 : isDown ? reach[zero + diagonal + 1] : reach[zero + diagonal - 1];
            int start = step == 0 ? 0 : isDown ? from : from + 1;
            while (first > start && second > 0)
            {
                first--;
                second--;
                same.Add((first, second));
            }

            if (step == 0) { break; }
            first = from;
            second = isDown ? from - diagonal - 1 : from - diagonal + 1;
        }

        same.Reverse();
        return same;
    }
}
