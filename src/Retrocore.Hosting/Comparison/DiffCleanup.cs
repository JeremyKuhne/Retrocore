// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  Makes what differs between two lists easier to read, without making it as short as it can be: moves a difference to
///  where a line, a word or a list's item starts, and joins those with hardly anything the same between them.
/// </summary>
/// <remarks>
///  <para>
///   After <c>heuristicSequenceOptimizations.ts</c> of VS Code (MIT, Microsoft; see THIRD-PARTY-NOTICES), as are the
///   numbers that say how little is hardly anything.
///  </para>
/// </remarks>
internal static class DiffCleanup
{
    private const int MostRounds = 10;

    /// <summary>
    ///  Moves differences that only one list has: together where they can be one, and then to where they read best.
    /// </summary>
    /// <param name="first">The first list.</param>
    /// <param name="second">The second.</param>
    /// <param name="differences">What differs, in order.</param>
    /// <returns>What differs, in order.</returns>
    internal static List<DiffPair> Align(DiffSequence first, DiffSequence second, List<DiffPair> differences)
    {
        // Once more can join some that the first time moved closer.
        differences = JoinByMoving(first, second, JoinByMoving(first, second, differences));
        for (int index = 0; index < differences.Count; index++)
        {
            // One element that is the same stays between two differences.
            DiffPair difference = differences[index];
            (int First, int Second) from = index == 0
                ? (0, 0)
                : (differences[index - 1].First.End + 1, differences[index - 1].Second.End + 1);

            (int First, int Second) to = index == differences.Count - 1
                ? (first.Length, second.Length)
                : (differences[index + 1].First.Start - 1, differences[index + 1].Second.Start - 1);

            DiffPair allowed = new(new(from.First, to.First), new(from.Second, to.Second));
            if (difference.First.IsEmpty)
            {
                differences[index] = MoveToBoundary(difference, first, second, allowed);
            }
            else if (difference.Second.IsEmpty)
            {
                differences[index] = MoveToBoundary(difference.Swapped, second, first, allowed.Swapped).Swapped;
            }
        }

        return differences;
    }

    // Moves what only one list has back as far as it goes, and then on, and joins it with a difference it gets to. So
    // "Bar" and "Bar, Foo" differ in ", Foo" and not in "," and "Foo ".
    private static List<DiffPair> JoinByMoving(DiffSequence first, DiffSequence second, List<DiffPair> differences)
    {
        if (differences.Count == 0) { return differences; }

        List<DiffPair> moved = [differences[0]];
        foreach (DiffPair difference in differences.Skip(1))
        {
            DiffPair before = moved[^1];
            if (!difference.First.IsEmpty && !difference.Second.IsEmpty)
            {
                moved.Add(difference);
                continue;
            }

            int gap = difference.First.Start - before.First.End;
            int distance = 0;
            while (distance < gap && CanMoveBack(difference.Shift(-distance))) { distance++; }
            if (distance == gap)
            {
                moved[^1] = before.Join(difference.Shift(-gap));
            }
            else
            {
                moved.Add(difference.Shift(-distance));
            }
        }

        List<DiffPair> joined = [];
        for (int index = 0; index < moved.Count - 1; index++)
        {
            (DiffPair difference, DiffPair after) = (moved[index], moved[index + 1]);
            if (difference.First.IsEmpty || difference.Second.IsEmpty)
            {
                int gap = after.First.Start - difference.First.End;
                int distance = 0;
                while (distance < gap && CanMoveOn(difference.Shift(distance))) { distance++; }
                if (distance == gap)
                {
                    moved[index + 1] = difference.Shift(gap).Join(after);
                    continue;
                }

                difference = difference.Shift(distance);
            }

            joined.Add(difference);
        }

        joined.Add(moved[^1]);
        return joined;

        bool CanMoveBack(DiffPair at) =>
            first.Elements[at.First.Start - 1] == first.Elements[at.First.End - 1]
                && second.Elements[at.Second.Start - 1] == second.Elements[at.Second.End - 1];

        bool CanMoveOn(DiffPair at) =>
            first.IsExactly(at.First.Start, at.First.End) && second.IsExactly(at.Second.Start, at.Second.End);
    }

    // Moves what only the second list has to the best of the places it can be. The first list's part is empty.
    private static DiffPair MoveToBoundary(DiffPair difference, DiffSequence first, DiffSequence second, DiffPair allowed)
    {
        const int Farthest = 100;

        int back = 0;
        while (back < Farthest - 1
            && difference.First.Start - back > allowed.First.Start
            && difference.Second.Start - back > allowed.Second.Start
            && second.IsExactly(difference.Second.Start - back - 1, difference.Second.End - back - 1))
        {
            back++;
        }

        int on = 0;
        while (on < Farthest
            && difference.First.Start + on < allowed.First.End
            && difference.Second.End + on < allowed.Second.End
            && second.IsExactly(difference.Second.Start + on, difference.Second.End + on))
        {
            on++;
        }

        DiffPair best = difference;
        int bestScore = -1;
        for (int distance = -back; distance <= on && back + on != 0; distance++)
        {
            DiffPair at = difference.Shift(distance);
            int score = first.BoundaryScore(at.First.Start) + second.BoundaryScore(at.Second.Start) + second.BoundaryScore(at.Second.End);
            if (score > bestScore) { (best, bestScore) = (at, score); }
        }

        return best;
    }

    /// <summary>
    ///  Joins differences in lines with four characters or fewer the same between them, when one is of more than five
    ///  lines.
    /// </summary>
    /// <param name="first">The first text's lines.</param>
    /// <param name="differences">What differs, in order.</param>
    /// <returns>What differs, in order.</returns>
    internal static List<DiffPair> JoinOverShortLines(LineSequence first, List<DiffPair> differences)
    {
        return JoinRepeatedly(differences, ShouldJoin);

        bool ShouldJoin(DiffPair before, DiffPair after) =>
            (before.First.Length + before.Second.Length > 5 || after.First.Length + after.Second.Length > 5)
                && first.CountText(new(before.First.End, after.First.Start)) <= 4;
    }

    /// <summary>
    ///  Makes differences in characters take whole words, where more than a third of the words differs.
    /// </summary>
    /// <param name="first">The first characters.</param>
    /// <param name="second">The second.</param>
    /// <param name="differences">What differs, in order.</param>
    /// <returns>What differs, in order.</returns>
    internal static List<DiffPair> WidenToWords(CharacterSequence first, CharacterSequence second, List<DiffPair> differences)
    {
        List<DiffPair> same = DiffPair.Between(differences, first.Length, second.Length);
        List<DiffPair> words = [];
        (int First, int Second) done = (0, 0);
        int next = 0;
        while (next < same.Count)
        {
            DiffPair run = same[next++];
            if (run.First.IsEmpty) { continue; }
            AddWord(run.First.Start, run.Second.Start, run);
            AddWord(run.First.End - 1, run.Second.End - 1, run);
        }

        return Merge(differences, words);

        // Looks at the words that a character is in that both have, and at those they go on to.
        void AddWord(int ours, int theirs, DiffPair run)
        {
            if (ours < done.First || theirs < done.Second) { return; }
            if (first.WordAt(ours) is not { } one || second.WordAt(theirs) is not { } other) { return; }

            // Words can be long, so one is looked for only once.
            DiffPair word = new(one, other);
            DiffPair last = word;
            int alike = Count(word.Intersect(run));
            while (next < same.Count)
            {
                DiffPair following = same[next];
                if (!following.First.Overlaps(word.First) && !following.Second.Overlaps(word.Second)) { break; }

                // What is the same there starts in a word, so both have one.
                last = new(
                    WordAt(first, following.First.Start, last.First),
                    WordAt(second, following.Second.Start, last.Second));

                alike += Count(last.Intersect(following));
                word = word.Join(last);
                if (word.First.End < following.First.End) { break; }
                next++;
            }

            if (alike * 3 < Count(word) * 2)
            {
                word = WithAllOfBoth(word);
                words.Add(word);
            }

            done = (word.First.End, word.Second.End);
        }

        // Where spaces were left out, a word can end in the middle of what is the same in only one of the texts. Goes on
        // there as far as in the other.
        DiffPair WithAllOfBoth(DiffPair word)
        {
            int firstStart = word.First.Start;
            int secondStart = word.Second.Start;
            int firstEnd = word.First.End;
            int secondEnd = word.Second.End;

            DiffPair run = same[Find(run => run.First.End > firstStart)];
            secondStart = Math.Min(secondStart, run.Second.End - Math.Min(run.First.End - firstStart, run.First.Length));
            run = same[Find(run => run.Second.End > secondStart)];
            firstStart = Math.Min(firstStart, run.First.End - Math.Min(run.Second.End - secondStart, run.First.Length));

            run = same[Find(run => run.First.Start >= firstEnd) - 1];
            secondEnd = Math.Max(secondEnd, run.Second.Start + Math.Min(firstEnd - run.First.Start, run.First.Length));
            run = same[Find(run => run.Second.Start >= secondEnd) - 1];
            firstEnd = Math.Max(firstEnd, run.First.Start + Math.Min(secondEnd - run.Second.Start, run.First.Length));
            return new(new(firstStart, firstEnd), new(secondStart, secondEnd));
        }

        // Finds the first run that something is so of, as it is of all after it.
        int Find(Func<DiffPair, bool> isSo)
        {
            int start = 0;
            int end = same.Count;
            while (start < end)
            {
                int middle = (start + end) / 2;
                if (isSo(same[middle])) { end = middle; }
                else { start = middle + 1; }
            }

            return start;
        }

        static DiffRange WordAt(CharacterSequence characters, int offset, DiffRange last) =>
            offset >= last.Start && offset < last.End ? last : characters.WordAt(offset).GetValueOrDefault();

        static int Count(DiffPair pair) => pair.First.Length + pair.Second.Length;
    }

    private static List<DiffPair> Merge(List<DiffPair> differences, List<DiffPair> words)
    {
        List<DiffPair> merged = [];

        // Sorts words before the differences that start where they do, which are in them.
        foreach (DiffPair pair in words.Concat(differences).OrderBy(pair => pair.First.Start))
        {
            if (merged.Count > 0 && merged[^1].First.End >= pair.First.Start)
            {
                merged[^1] = merged[^1].Join(pair);
            }
            else
            {
                merged.Add(pair);
            }
        }

        return merged;
    }

    /// <summary>
    ///  Joins differences in characters with two or fewer the same between them.
    /// </summary>
    /// <param name="differences">What differs, in order.</param>
    /// <returns>What differs, in order.</returns>
    internal static List<DiffPair> JoinOverShortMatches(List<DiffPair> differences) =>
        JoinOnce(differences, (before, after) => after.First.Start - before.First.End <= 2 || after.Second.Start - before.Second.End <= 2);

    /// <summary>
    ///  Joins long differences in characters with little the same between them, and adds the few characters left of a line
    ///  before or after one.
    /// </summary>
    /// <param name="first">The first characters.</param>
    /// <param name="second">The second.</param>
    /// <param name="differences">What differs, in order.</param>
    /// <returns>What differs, in order.</returns>
    internal static List<DiffPair> JoinOverShortText(CharacterSequence first, CharacterSequence second, List<DiffPair> differences)
    {
        differences = JoinRepeatedly(differences, ShouldJoin);
        List<DiffPair> widened = [];
        for (int index = 0; index < differences.Count; index++)
        {
            DiffPair difference = differences[index];
            DiffRange lines = first.WholeLines(difference.First);
            DiffPair wider = difference.Widen(
                Leftover(difference, new(lines.Start, difference.First.Start)),
                Leftover(difference, new(difference.First.End, lines.End)));

            // Not into those beside it.
            (int First, int Second) start = index == 0 ? (0, 0) : (differences[index - 1].First.End, differences[index - 1].Second.End);
            (int First, int Second) end = index == differences.Count - 1
                ? (first.Length, second.Length)
                : (differences[index + 1].First.Start, differences[index + 1].Second.Start);

            wider = wider.Intersect(new(new(start.First, end.First), new(start.Second, end.Second)));

            // Two can both have widened over the little that was between them.
            if (widened.Count > 0 && widened[^1].First.End >= wider.First.Start && widened[^1].Second.End >= wider.Second.Start)
            {
                widened[^1] = widened[^1].Join(wider);
            }
            else
            {
                widened.Add(wider);
            }
        }

        return widened;

        int Leftover(DiffPair difference, DiffRange beside) =>
            difference.First.Length + difference.Second.Length > 100 && first.TrimmedLength(beside) <= 3 ? beside.Length : 0;

        bool ShouldJoin(DiffPair before, DiffPair after)
        {
            DiffRange between = new(before.First.End, after.First.Start);
            if (between.Length > 500 || first.CountLineEnds(between) > 5) { return false; }
            ReadOnlySpan<char> text = first.TextOf(between).AsSpan().Trim();
            return text.Length <= 20 && !text.ContainsAny('\r', '\n') && Weight(before) + Weight(after) > LongWeight * 1.3;
        }

        double Weight(DiffPair difference) => Math.Pow(
            Math.Pow(Size(first, difference.First), 1.5) + Math.Pow(Size(second, difference.Second), 1.5),
            1.5);

        static int Size(CharacterSequence characters, DiffRange range) =>
            Math.Min((characters.CountLineEnds(range) * 40) + range.Length, LongSize);
    }

    // How long a difference is that is long whatever is around it, two lines and some.
    private const int LongSize = (2 * 40) + 50;

    private static double LongWeight { get; } = Math.Pow(Math.Pow(LongSize, 1.5), 1.5);

    // Joining makes longer ones, which can then join others.
    private static List<DiffPair> JoinRepeatedly(List<DiffPair> differences, Func<DiffPair, DiffPair, bool> shouldJoin)
    {
        for (int round = 0; round <= MostRounds; round++)
        {
            List<DiffPair> joined = JoinOnce(differences, shouldJoin);
            if (joined.Count == differences.Count) { break; }
            differences = joined;
        }

        return differences;
    }

    private static List<DiffPair> JoinOnce(List<DiffPair> differences, Func<DiffPair, DiffPair, bool> shouldJoin)
    {
        List<DiffPair> joined = [];
        foreach (DiffPair difference in differences)
        {
            if (joined.Count > 0 && shouldJoin(joined[^1], difference))
            {
                joined[^1] = joined[^1].Join(difference);
            }
            else
            {
                joined.Add(difference);
            }
        }

        return joined;
    }
}
