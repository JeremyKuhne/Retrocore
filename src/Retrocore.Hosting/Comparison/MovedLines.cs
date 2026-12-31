// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  Finds lines that a text has in another place than another text does.
/// </summary>
/// <param name="first">The first text's lines.</param>
/// <param name="second">The second's.</param>
/// <param name="firstKeys">A number for each of the first's, the same for lines that compare as the same.</param>
/// <param name="secondKeys">The same for the second's.</param>
/// <param name="deadline">When to stop looking for them.</param>
/// <remarks>
///  <para>
///   After <c>computeMovedLines.ts</c> of VS Code (MIT, Microsoft; see THIRD-PARTY-NOTICES), as are its numbers. Unlike
///   there, whole lines are compared to find whether two are alike, and all of the longer one is counted.
///  </para>
/// </remarks>
internal sealed class MovedLines(
    IReadOnlyList<string> first,
    IReadOnlyList<string> second,
    int[] firstKeys,
    int[] secondKeys,
    DiffDeadline deadline)
{
    // Fewer lines than this can be the same by chance.
    private const int FewestLines = 3;

    // Which lines moved already.
    private readonly bool[] _firstTaken = new bool[first.Count];
    private readonly bool[] _secondTaken = new bool[second.Count];

    /// <summary>
    ///  Finds them.
    /// </summary>
    /// <param name="changes">What differs between the texts, in order.</param>
    /// <param name="isWithinChanges">Whether lines can have moved within a change too.</param>
    /// <returns>Where the lines were and where they are, in the first text's order.</returns>
    internal List<DiffPair> Find(IReadOnlyList<DiffPair> changes, bool isWithinChanges = false)
    {
        List<DiffPair> moves = FindWholeChanges(changes, out HashSet<DiffPair> used);
        if (deadline.WasMissed) { return []; }

        List<DiffPair> rest = [.. changes.Where(change => !used.Contains(change))];
        List<DiffPair> parts = FindSameLines(rest);
        if (deadline.WasMissed) { return []; }

        Extend(parts, rest);
        moves.AddRange(parts);
        return [.. JoinClose(moves).Where(move => IsWorthShowing(move.First) && (isWithinChanges || !IsInOneChange(move, changes)))];
    }

    // Pairs changes that only the first text has with those that only the second has and that have nearly the same
    // characters, whatever their order.
    private List<DiffPair> FindWholeChanges(IReadOnlyList<DiffPair> changes, out HashSet<DiffPair> used)
    {
        const double LeastAlike = 0.9;

        List<DiffPair> moves = [];
        used = [];
        List<(DiffPair Change, CharacterCounts Counts)> added =
        [
            .. changes
                .Where(change => change.First.IsEmpty && change.Second.Length >= FewestLines)
                .Select(change => (change, CharacterCounts.Of(second, change.Second)))
        ];

        foreach (DiffPair removed in changes.Where(change => change.Second.IsEmpty && change.First.Length >= FewestLines))
        {
            if (added.Count == 0 || deadline.HasPassed()) { break; }
            CharacterCounts counts = CharacterCounts.Of(first, removed.First);
            (int index, double alike) = added.Select((each, index) => (index, counts.Similarity(each.Counts))).MaxBy(each => each.Item2);
            if (alike <= LeastAlike) { continue; }

            moves.Add(new(removed.First, added[index].Change.Second));
            used.Add(removed);
            used.Add(added[index].Change);
            added.RemoveAt(index);
        }

        return moves;
    }

    // Finds lines that are the same in changes, three or more at a time, the longest first.
    private List<DiffPair> FindSameLines(List<DiffPair> changes)
    {
        Dictionary<(int, int, int), List<int>> places = [];
        foreach (DiffPair change in changes)
        {
            for (int line = change.First.Start; line <= change.First.End - FewestLines; line++)
            {
                (int, int, int) key = (firstKeys[line], firstKeys[line + 1], firstKeys[line + 2]);
                if (!places.TryGetValue(key, out List<int>? lines)) { places[key] = lines = []; }
                lines.Add(line);
            }
        }

        // Runs found so far, and those that the line before got to, by the first text's line they got to.
        List<DiffPair> runs = [];
        Dictionary<int, int> open = [];
        Dictionary<int, int> next = [];
        foreach (DiffPair change in changes)
        {
            open.Clear();
            for (int line = change.Second.Start; line <= change.Second.End - FewestLines; line++)
            {
                if (deadline.HasPassed()) { return []; }
                next.Clear();
                if (places.TryGetValue((secondKeys[line], secondKeys[line + 1], secondKeys[line + 2]), out List<int>? lines))
                {
                    foreach (int from in lines)
                    {
                        if (open.TryGetValue(from - 1, out int run))
                        {
                            runs[run] = runs[run].Widen(before: 0, after: 1);
                        }
                        else
                        {
                            run = runs.Count;
                            runs.Add(new(new(from, from + FewestLines), new(line, line + FewestLines)));
                        }

                        next[from] = run;
                    }
                }

                (open, next) = (next, open);
            }
        }

        List<DiffPair> moves = [];
        foreach (DiffPair run in runs.OrderByDescending(run => run.First.Length))
        {
            if (deadline.HasPassed()) { return []; }
            int start = 0;
            for (int line = 0; line <= run.First.Length; line++)
            {
                if (line < run.First.Length && !_firstTaken[run.First.Start + line] && !_secondTaken[run.Second.Start + line])
                {
                    continue;
                }

                if (line - start >= FewestLines)
                {
                    DiffPair move = new(new(run.First.Start + start, run.First.Start + line), new(run.Second.Start + start, run.Second.Start + line));
                    Take(move);
                    moves.Add(move);
                }

                start = line + 1;
            }
        }

        moves.Sort((one, other) => one.First.Start.CompareTo(other.First.Start));
        return moves;
    }

    private void Take(DiffPair move)
    {
        _firstTaken.AsSpan(move.First.Start, move.First.Length).Fill(value: true);
        _secondTaken.AsSpan(move.Second.Start, move.Second.Length).Fill(value: true);
    }

    // Adds the lines before and after each move that are alike, as far as one of the changes it is in goes.
    private void Extend(List<DiffPair> moves, List<DiffPair> changes)
    {
        for (int index = 0; index < moves.Count; index++)
        {
            DiffPair move = moves[index];
            int before = Math.Max(
                move.First.Start - ChangeAt(changes, move.First.Start, isSecond: false).First.Start,
                move.Second.Start - ChangeAt(changes, move.Second.Start, isSecond: true).Second.Start);

            int after = Math.Max(
                ChangeAt(changes, move.First.End - 1, isSecond: false).First.End - move.First.End,
                ChangeAt(changes, move.Second.End - 1, isSecond: true).Second.End - move.Second.End);

            int up = 0;
            while (up < before && CanAdd(move.First.Start - up - 1, move.Second.Start - up - 1)) { up++; }
            int down = 0;
            while (down < after && CanAdd(move.First.End + down, move.Second.End + down)) { down++; }
            moves[index] = move.Widen(up, down);
            Take(moves[index]);
        }

        bool CanAdd(int one, int other) =>
            one >= 0
                && other >= 0
                && one < first.Count
                && other < second.Count
                && !_firstTaken[one]
                && !_secondTaken[other]
                && AreAlike(one, other);
    }

    // Gets the last change that starts at a line or before it.
    private static DiffPair ChangeAt(IReadOnlyList<DiffPair> changes, int line, bool isSecond)
    {
        int low = 0;
        int high = changes.Count;
        while (low < high)
        {
            int middle = (low + high) / 2;
            if ((isSecond ? changes[middle].Second.Start : changes[middle].First.Start) <= line)
            {
                low = middle + 1;
            }
            else
            {
                high = middle;
            }
        }

        return low == 0 ? default : changes[low - 1];
    }

    private bool AreAlike(int one, int other)
    {
        const int LongestCompared = 300;
        const int FewestCharacters = 10;
        const double LeastAlike = 0.6;

        if (firstKeys[one] == secondKeys[other]) { return true; }
        (string ours, string theirs) = (first[one], second[other]);
        if (ours.Length > LongestCompared && theirs.Length > LongestCompared) { return false; }
        int longer = LineSequence.CountText(ours.Length > theirs.Length ? ours : theirs);
        if (longer <= FewestCharacters) { return false; }

        CharacterSequence before = new(first, WholeLine(one, ours), countsSpaces: true);
        CharacterSequence after = new(second, WholeLine(other, theirs), countsSpaces: true);
        int same = DiffPair
            .Between(DiffSearch.Shortest(before, after, deadline), before.Length, after.Length)
            .Sum(run => LineSequence.CountText(before.TextOf(run.First)));

        return same > longer * LeastAlike;

        static TextRange WholeLine(int line, string text) => new(new(line, 0), new(line, text.Length));
    }

    // Joins moves with up to two lines between them, counting both texts' lines.
    private static List<DiffPair> JoinClose(List<DiffPair> moves)
    {
        List<DiffPair> joined = [];
        foreach (DiffPair move in moves.OrderBy(move => move.First.Start))
        {
            if (joined.Count > 0)
            {
                int ours = move.First.Start - joined[^1].First.End;
                int theirs = move.Second.Start - joined[^1].Second.End;
                if (ours >= 0 && theirs >= 0 && ours + theirs <= 2)
                {
                    joined[^1] = joined[^1].Join(move);
                    continue;
                }
            }

            joined.Add(move);
        }

        return joined;
    }

    // Fewer than 15 characters, or than two lines of more than one, tell nothing, as brackets.
    private bool IsWorthShowing(DiffRange lines)
    {
        // With the line ends between them.
        int length = lines.Length - 1;
        int lengthy = 0;
        for (int line = lines.Start; line < lines.End; line++)
        {
            int text = first[line].AsSpan().Trim().Length;
            length += text;
            if (text >= 2) { lengthy++; }
        }

        return length >= 15 && lengthy >= 2;
    }

    private static bool IsInOneChange(DiffPair move, IReadOnlyList<DiffPair> changes) =>
        ChangeAt(changes, move.First.End - 1, isSecond: false) == ChangeAt(changes, move.Second.End - 1, isSecond: true);
}
