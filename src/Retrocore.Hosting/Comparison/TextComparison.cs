// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  What differs between two texts, line by line and in the lines that changed, and which lines moved.
/// </summary>
/// <remarks>
///  <para>
///   Lines that are the same are found first. Then what differs is cleaned up to read well, what changed in it is found by
///   character and cleaned up the same way, and lines that moved are looked for in the changes. The order, and when to use
///   which search, are after <c>DefaultLinesDiffComputer</c> and <c>rangeMapping.ts</c> of VS Code (MIT, Microsoft; see
///   THIRD-PARTY-NOTICES). Comparing without any spaces is Retrocore's own: VS Code leaves out only those at a line's
///   start and end.
///  </para>
/// </remarks>
internal sealed partial class TextComparison
{
    // The search with scores is better, and takes the product of the lengths.
    private const int FewLines = 1700;
    private const int FewCharacters = 500;

    private readonly IReadOnlyList<string> _first;
    private readonly IReadOnlyList<string> _second;
    private readonly bool _countsSpaces;
    private readonly DiffDeadline _deadline;

    private TextComparison(IReadOnlyList<string> first, IReadOnlyList<string> second, TextComparisonOptions options)
    {
        (_first, _second, _countsSpaces, _deadline) = (first, second, options.CountsSpaces, new(options.Limit));
        Dictionary<string, int> numbers = [];
        int[] firstKeys = Number(first, numbers);
        int[] secondKeys = Number(second, numbers);
        Changes = FindChanges(firstKeys, secondKeys);
        if (options.FindsMoves)
        {
            MovedLines moved = new(first, second, firstKeys, secondKeys, _deadline);
            Moves = [.. moved.Find([.. Changes.Select(change => new DiffPair(change.First, change.Second))]).Select(ToMove)];
        }

        IsCutShort = _deadline.WasMissed;
    }

    private TextComparison(IReadOnlyList<string> first, IReadOnlyList<string> second, IReadOnlyList<DiffPair> changes, TextComparisonOptions options)
    {
        (_first, _second, _countsSpaces, _deadline) = (first, second, options.CountsSpaces, new(options.Limit));
        Changes = [];
        string[] ours = [.. first.Select(WithoutNumbers)];
        string[] theirs = [.. second.Select(WithoutNumbers)];
        Dictionary<string, int> numbers = [];

        // Nor does how a line is spaced, which is marked as a change in what moved.
        int[] firstKeys = Number([.. ours.Select(WithoutSpaces)], numbers);
        int[] secondKeys = Number([.. theirs.Select(WithoutSpaces)], numbers);
        MovedLines moved = new(ours, theirs, firstKeys, secondKeys, _deadline);

        // Lines that are lined up by number can have moved within a change.
        Moves = [.. moved.Find(changes, isWithinChanges: true).Select(ToMove)];
        IsCutShort = _deadline.WasMissed;

        // Lines that moved go to other numbers, so what they go to doesn't tell them apart.
        static string WithoutNumbers(string line) => LinesGoneTo().Replace(LineNumber().Replace(line, ""), "$1#");
    }

    /// <summary>
    ///  Gets the lines that differ, in order.
    /// </summary>
    internal IReadOnlyList<LineChange> Changes { get; }

    /// <summary>
    ///  Gets the lines that moved, in the first text's order.
    /// </summary>
    internal IReadOnlyList<LineMove> Moves { get; } = [];

    /// <summary>
    ///  Gets whether it took too long, so that more can be the same, or have moved, than it says.
    /// </summary>
    internal bool IsCutShort { get; }

    /// <summary>
    ///  Compares two texts.
    /// </summary>
    /// <param name="first">The first one's lines, without their ends.</param>
    /// <param name="second">The second's.</param>
    /// <param name="options">How to, or null for <see cref="TextComparisonOptions.Default"/>.</param>
    /// <returns>What differs.</returns>
    internal static TextComparison Compare(IReadOnlyList<string> first, IReadOnlyList<string> second, TextComparisonOptions? options = null) =>
        new(first, second, options ?? TextComparisonOptions.Default);

    /// <summary>
    ///  Finds the lines that moved between two BASIC programs, which are lined up by their lines' numbers.
    /// </summary>
    /// <param name="first">The first one's lines, with their numbers.</param>
    /// <param name="second">The second's.</param>
    /// <param name="changes">What differs between them, in order.</param>
    /// <param name="options">How to compare them.</param>
    /// <returns>The lines whose text is under other numbers, in the first program's order.</returns>
    internal static IReadOnlyList<LineMove> FindMoves(
        IReadOnlyList<string> first,
        IReadOnlyList<string> second,
        IReadOnlyList<DiffPair> changes,
        TextComparisonOptions options) => new TextComparison(first, second, changes, options).Moves;

    // Lines without what doesn't count have the same number where they are the same.
    private int[] Number(IReadOnlyList<string> lines, Dictionary<string, int> numbers)
    {
        int[] keys = new int[lines.Count];
        for (int line = 0; line < keys.Length; line++)
        {
            string text = _countsSpaces ? lines[line].Trim() : WithoutSpaces(lines[line]);
            if (!numbers.TryGetValue(text, out int number)) { numbers[text] = number = numbers.Count; }
            keys[line] = number;
        }

        return keys;
    }

    private static string WithoutSpaces(string line) =>
        line.Any(char.IsWhiteSpace) ? string.Concat(line.Where(character => !char.IsWhiteSpace(character))) : line;

    private List<LineChange> FindChanges(int[] firstKeys, int[] secondKeys)
    {
        if (_first.Count == 0 || _second.Count == 0)
        {
            return _first.Count == _second.Count
                ? []
                : [new(new(0, _first.Count), new(0, _second.Count), [new(Everything(_first), Everything(_second))])];
        }

        LineSequence first = new(firstKeys, _first);
        LineSequence second = new(secondKeys, _second);
        List<DiffPair> differences = first.Length + second.Length < FewLines
            ? DiffSearch.Best(first, second, _deadline, Score)
            : DiffSearch.Shortest(first, second, _deadline);

        differences = DiffCleanup.JoinOverShortLines(first, DiffCleanup.Align(first, second, differences));

        // Lines whose only difference is the spaces at their ends lined up, and are compared on their own.
        List<TextChange> parts = [];
        List<DiffPair> same = DiffPair.Between(differences, first.Length, second.Length);
        for (int index = 0; index < same.Count; index++)
        {
            for (int line = 0; line < same[index].First.Length && _countsSpaces; line++)
            {
                (int ours, int theirs) = (same[index].First.Start + line, same[index].Second.Start + line);
                if (_first[ours] != _second[theirs])
                {
                    parts.AddRange(FindParts(new(new(ours, ours + 1), new(theirs, theirs + 1))));
                }
            }

            if (index < differences.Count) { parts.AddRange(FindParts(differences[index])); }
        }

        return ToLines(parts);

        // Long lines that are exactly the same are the best to line up, and empty ones the worst.
        double Score(int ours, int theirs) => _first[ours] != _second[theirs] ? 0.99
            : _first[ours].Length == 0 ? 0.1
                : 1 + Math.Log(1 + _first[ours].Length);

        static TextRange Everything(IReadOnlyList<string> lines) =>
            lines.Count == 0 ? default : new(new(0, 0), new(lines.Count - 1, lines[^1].Length));
    }

    // Finds what changed in lines, by character.
    private List<TextChange> FindParts(DiffPair lines)
    {
        TextChange whole = ToText(lines);
        CharacterSequence first = new(_first, whole.First, _countsSpaces);
        CharacterSequence second = new(_second, whole.Second, _countsSpaces);
        List<DiffPair> differences = first.Length + second.Length < FewCharacters
            ? DiffSearch.Best(first, second, _deadline)
            : DiffSearch.Shortest(first, second, _deadline);

        differences = DiffCleanup.Align(first, second, differences);
        differences = DiffCleanup.WidenToWords(first, second, differences);
        differences = DiffCleanup.JoinOverShortMatches(differences);
        differences = DiffCleanup.JoinOverShortText(first, second, differences);
        return
        [
            .. differences.Select(difference => new TextChange(first.PlaceOf(difference.First), second.PlaceOf(difference.Second)))
        ];
    }

    // Gets the text of lines, with the end of the last one, or of the one before them where they are the text's last.
    private TextChange ToText(DiffPair lines)
    {
        if (lines.First.End < _first.Count && lines.Second.End < _second.Count)
        {
            return new(
                new(new(lines.First.Start, 0), new(lines.First.End, 0)),
                new(new(lines.Second.Start, 0), new(lines.Second.End, 0)));
        }

        // These are the last lines of a text. Where one of the texts has none here, both start at the end of the line before,
        // which there is as neither text is empty.
        bool hasBoth = !lines.First.IsEmpty && !lines.Second.IsEmpty;
        return new(
            new(hasBoth ? new(lines.First.Start, 0) : EndOf(_first, lines.First.Start - 1), EndOf(_first, lines.First.End - 1)),
            new(hasBoth ? new(lines.Second.Start, 0) : EndOf(_second, lines.Second.Start - 1), EndOf(_second, lines.Second.End - 1)));

        static TextPosition EndOf(IReadOnlyList<string> lines, int line) => new(line, lines[line].Length);
    }

    // Gets the lines that changes are in. Those with no line between them that is the same are one.
    private List<LineChange> ToLines(List<TextChange> parts)
    {
        List<LineChange> changes = [];
        List<TextChange> gathered = [];
        DiffPair lines = default;
        foreach (TextChange part in parts)
        {
            DiffPair next = LinesOf(part);
            if (gathered.Count > 0 && !next.Touches(lines))
            {
                changes.Add(new(lines.First, lines.Second, gathered));
                gathered = [];
            }

            lines = gathered.Count == 0 ? next : lines.Join(next);
            gathered.Add(part);

            // The rest of the line that a part ends in is the same in both, so as many lines are left of either from there.
            // When one part ends and the next starts in the same empty line, their lines together can be one too few.
            int more = part.First.End.Line - part.Second.End.Line - (lines.First.End - lines.Second.End);
            lines = new(
                new(lines.First.Start, lines.First.End + Math.Max(0, more)),
                new(lines.Second.Start, lines.Second.End + Math.Max(0, -more)));
        }

        if (gathered.Count > 0) { changes.Add(new(lines.First, lines.Second, gathered)); }
        return changes;
    }

    private DiffPair LinesOf(TextChange part)
    {
        (TextRange first, TextRange second) = (part.First, part.Second);

        // One that ends at the start of a line leaves that line as it is.
        int end = first.End.Column == 0 && second.End.Column == 0 ? 0 : 1;

        // And so does one that starts at a line's end, unless there is nothing after it.
        int start = IsAtEnd(_first, first.Start)
            && IsAtEnd(_second, second.Start)
            && first.Start.Line < first.End.Line + end
            && second.Start.Line < second.End.Line + end
                ? 1
                : 0;

        return new(new(first.Start.Line + start, first.End.Line + end), new(second.Start.Line + start, second.End.Line + end));

        bool IsAtEnd(IReadOnlyList<string> lines, TextPosition position)
        {
            ReadOnlySpan<char> rest = lines[position.Line].AsSpan(position.Column);
            return _countsSpaces ? rest.IsEmpty : rest.IsWhiteSpace();
        }
    }

    /// <summary>
    ///  Finds the number of a BASIC program's line.
    /// </summary>
    /// <returns>What finds it.</returns>
    [GeneratedRegex(@"^ *\d+")]
    internal static partial Regex LineNumber();

    /// <summary>
    ///  Finds the numbers of the lines that a BASIC program's line goes to.
    /// </summary>
    /// <returns>What finds them, each a <c>number</c>.</returns>
    [GeneratedRegex(@"(GO ?TO|GO ?SUB|THEN|ELSE|RESTORE|RESUME|RUN) *(?<number>\d+)( *, *(?<number>\d+))*", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    internal static partial Regex LinesGoneTo();

    private LineMove ToMove(DiffPair lines) => new(lines.First, lines.Second, ToLines(FindParts(lines)));
}
