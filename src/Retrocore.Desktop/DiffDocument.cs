// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using Retrocore.Hosting;
using Retrocore.Hosting.Comparison;

namespace Retrocore.Desktop;

/// <summary>
///  Two texts, or the bytes of two files or of sectors, lined up to compare.
/// </summary>
internal sealed partial class DiffDocument
{
    /// <summary>
    ///  How many bytes a row has.
    /// </summary>
    internal const int RowLength = HexView.RowLength;

    // In two lines with more than this together, compared on their own, what changed isn't marked. It would take long, and
    // is found as they are drawn.
    private const int MostCharacters = 2000;

    private readonly string[][] _texts = [[], []];

    // What of the lines is compared: all of them, or those of a program without where they are.
    private readonly string[][] _compared = [[], []];

    // Both programs' lines without where they are, or null when they are compared as they are.
    private readonly (DiffPlaces First, DiffPlaces Second)? _places;

    // The lines of each side that lead elsewhere in their program than the ones they are paired with, and which of the places
    // in them do.
    private readonly Dictionary<int, List<int>>[] _elsewhere = [[], []];

    private readonly SourceColour[][][] _colours = [[], []];
    private readonly bool _countsSpaces = true;
    private readonly Dictionary<int, (bool[] First, bool[] Second)> _marks = [];

    // What changed, or null where each line is only compared with the one beside it.
    private readonly TextComparison? _comparison;

    // The move that each side's lines are in, or null for one that did not move.
    private readonly LineMove?[][] _moves = [[], []];

    private DiffDocument(IReadOnlyList<DiffRow> rows, IReadOnlyList<CompareBlock> blocks, long first, long second)
    {
        (Rows, Blocks, Addresses) = (rows, blocks, (first, second));
        Differences = Runs(rows);
    }

    private DiffDocument(string[] first, string[] second, SourceColour[][] firstColours, SourceColour[][] secondColours, bool isListing, bool countsSpaces, bool findsMoves, bool isCode = false)
    {
        _texts = _compared = [first, second];
        if (isCode)
        {
            _places = DiffPlaces.OfCode(first, second);
        }

        _colours = [firstColours, secondColours];
        _countsSpaces = countsSpaces;
        IsListing = isListing;
        (int[] First, int[] Second)? numbers =
            isListing && Numbers(first) is { } firstNumbers && Numbers(second) is { } secondNumbers ? (firstNumbers, secondNumbers) : null;

        if (numbers is { } both && IsRenumbered(both.First, both.Second))
        {
            _places = DiffPlaces.OfListings(first, second);
        }

        if (_places is { } places) { _compared = [places.First.Texts, places.Second.Texts]; }
        TextComparisonOptions options = new() { CountsSpaces = countsSpaces, FindsMoves = findsMoves };
        if (_places is null && numbers is { } known)
        {
            Rows = ByNumber(known.First, known.Second);
            if (findsMoves) { Moves = TextComparison.FindMoves(first, second, Changes(Rows), options); }
        }
        else
        {
            _comparison = TextComparison.Compare(_compared[0], _compared[1], options);
            Rows = InOrder(_comparison);
            Moves = _comparison.Moves;
        }

        _moves = [MovesOf(isSecond: false), MovesOf(isSecond: true)];
        if (_places is { } programs) { Rows = Redirected(programs.First, programs.Second); }
        Differences = Runs(Rows);

        // A line whose number is the same has only changed.
        if (_comparison is not null) { return; }
        foreach (DiffRow row in Rows)
        {
            if (row.First < 0 || row.Second < 0) { continue; }
            ref LineMove? was = ref _moves[0][row.First];
            ref LineMove? now = ref _moves[1][row.Second];
            bool isItsOwn = was is not null && was == now && row.First - was.First.Start == row.Second - was.Second.Start;
            if (isItsOwn) { was = now = null; }
        }
    }

    /// <summary>
    ///  Gets the rows, in order.
    /// </summary>
    internal IReadOnlyList<DiffRow> Rows { get; }

    /// <summary>
    ///  Gets the first row of each run of them that differ, and the row after its last.
    /// </summary>
    internal IReadOnlyList<(int Start, int End)> Differences { get; }

    /// <summary>
    ///  Gets the lines that moved, in the first text's order, or none when they aren't looked for.
    /// </summary>
    internal IReadOnlyList<LineMove> Moves { get; } = [];

    /// <summary>
    ///  Gets the blocks of bytes, or none for text.
    /// </summary>
    internal IReadOnlyList<CompareBlock> Blocks { get; } = [];

    /// <summary>
    ///  Gets the addresses of the first bytes on each side.
    /// </summary>
    internal (long First, long Second) Addresses { get; }

    /// <summary>
    ///  Gets whether it is bytes.
    /// </summary>
    internal bool IsBytes => Blocks.Count != 0;

    /// <summary>
    ///  Gets whether it is a BASIC program's listing, whose lines have numbers of their own.
    /// </summary>
    internal bool IsListing { get; }

    /// <summary>
    ///  Gets how many characters the longest line has.
    /// </summary>
    internal int Longest => field == 0 ? field = _texts.SelectMany(lines => lines).Select(line => line.Length).DefaultIfEmpty(1).Max() : field;

    /// <summary>
    ///  Lines up two texts.
    /// </summary>
    /// <param name="first">The first, its lines ending in line feeds.</param>
    /// <param name="second">The second.</param>
    /// <param name="countsSpaces">Whether lines differ that only have other spaces.</param>
    /// <param name="findsMoves">Whether to look for lines that moved.</param>
    /// <returns>The document.</returns>
    internal static DiffDocument OfText(string first, string second, bool countsSpaces = true, bool findsMoves = true) =>
        new(Lines(first), Lines(second), [], [], isListing: false, countsSpaces, findsMoves);

    /// <summary>
    ///  Lines up two files' instructions, whatever addresses they are at.
    /// </summary>
    /// <param name="first">The first's, as <see cref="CodeListing"/> shows them.</param>
    /// <param name="second">The second's.</param>
    /// <param name="findsMoves">Whether to look for lines that moved.</param>
    /// <returns>The document.</returns>
    internal static DiffDocument OfCode(FilePreview first, FilePreview second, bool findsMoves = true) =>
        new(Lines(first.Text), Lines(second.Text), [], [], isListing: false, countsSpaces: true, findsMoves, isCode: true)
        {
            Kinds = (first.CodeKinds ?? [], second.CodeKinds ?? [])
        };

    /// <summary>
    ///  Lines up two BASIC programs' listings, by their lines' numbers, or by their text when most have other numbers.
    /// </summary>
    /// <param name="first">The first's preview.</param>
    /// <param name="second">The second's.</param>
    /// <param name="countsSpaces">Whether lines differ that only have other spaces.</param>
    /// <param name="findsMoves">Whether to look for lines that moved.</param>
    /// <returns>The document.</returns>
    internal static DiffDocument OfListings(FilePreview first, FilePreview second, bool countsSpaces = true, bool findsMoves = true) => new(
        Lines(first.Text),
        Lines(second.Text),
        SourceColours.Of(first.Text, first.DialectName),
        SourceColours.Of(second.Text, second.DialectName),
        isListing: true,
        countsSpaces,
        findsMoves);

    /// <summary>
    ///  Lines up bytes, place by place, and a file's again after bytes that only one side has.
    /// </summary>
    /// <param name="blocks">The bytes.</param>
    /// <param name="first">The first byte's address on the first side.</param>
    /// <param name="second">The same on the second.</param>
    /// <returns>The document.</returns>
    internal static DiffDocument OfBytes(IReadOnlyList<CompareBlock> blocks, long first = 0, long second = 0)
    {
        List<DiffRow> rows = [];
        foreach ((int block, CompareBlock both) in blocks.Index())
        {
            if (both.Heading is not null) { rows.Add(new(0, 0, Differs: false, block, IsHeading: true)); }
            ReadOnlySpan<byte> ours = both.First;
            ReadOnlySpan<byte> theirs = both.Second;

            // A sector's bytes have their places.
            List<DiffPair> sections = both.Heading is null && both.First is not null && both.Second is not null
                ? ByteSections.Find(ours, theirs)
                : [new(new(0, ours.Length), new(0, theirs.Length))];

            foreach ((int index, DiffPair section) in sections.Index())
            {
                // The first side's rows start where they would alone, and the second's beside them. What only one has before
                // both are lined up again has rows of its own.
                int length = Math.Max(section.First.Length, section.Second.Length);
                int shared = index == sections.Count - 1 ? length : Math.Min(section.First.Length, section.Second.Length);
                for (int at = 0, next; at < length; at = next)
                {
                    (int one, int other) = (section.First.Start + at, section.Second.Start + at);
                    next = at < shared ? Math.Min(shared, at + RowLength - one % RowLength) : Math.Min(length, at + RowLength);
                    one = at < section.First.Length ? one : -1;
                    other = at < section.Second.Length ? other : -1;
                    bool differs = !Row(ours, one, next - at).SequenceEqual(Row(theirs, other, next - at));
                    rows.Add(new(one, other, differs, block, Length: index == sections.Count - 1 && next == length ? RowLength : next - at));
                }
            }
        }

        return new(rows, blocks, first, second);
    }

    /// <summary>
    ///  Gets a row's bytes.
    /// </summary>
    /// <param name="bytes">All of them.</param>
    /// <param name="start">Where the row starts.</param>
    /// <param name="length">How many it has at most.</param>
    /// <returns>The bytes.</returns>
    internal static ReadOnlySpan<byte> Row(ReadOnlySpan<byte> bytes, int start, int length = RowLength) =>
        start < 0 || start >= bytes.Length ? [] : bytes[start..Math.Min(start + length, bytes.Length)];

    /// <summary>
    ///  Gets a side's text of a row.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="isSecond">Whether it is the second side's.</param>
    /// <returns>The text, or null when that side has none there.</returns>
    internal string? TextOf(DiffRow row, bool isSecond)
    {
        int line = isSecond ? row.Second : row.First;
        return line < 0 ? null : _texts[isSecond ? 1 : 0][line];
    }

    /// <summary>
    ///  Gets the colours of that text's characters.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="isSecond">Whether it is the second side's.</param>
    /// <returns>The colours, or none when it has none.</returns>
    internal ReadOnlySpan<SourceColour> ColoursOf(DiffRow row, bool isSecond)
    {
        int line = isSecond ? row.Second : row.First;
        SourceColour[][] colours = _colours[isSecond ? 1 : 0];
        return line >= 0 && line < colours.Length ? colours[line] : [];
    }

    /// <summary>
    ///  Gets whether a side's line of a row is an instruction that may be data.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="isSecond">Whether it is the second side's.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsUnsure(DiffRow row, bool isSecond)
    {
        int line = isSecond ? row.Second : row.First;
        IReadOnlyList<CodeKind> kinds = isSecond ? Kinds.Second : Kinds.First;
        return line >= 0 && line < kinds.Count && kinds[line] == CodeKind.Unsure;
    }

    // Whether each line of instructions is code or data.
    private (IReadOnlyList<CodeKind> First, IReadOnlyList<CodeKind> Second) Kinds { get; init; } = ([], []);

    /// <summary>
    ///  Finds which characters of a row that differs changed.
    /// </summary>
    /// <param name="index">The row's place.</param>
    /// <returns>Whether each of the first's did, and of the second's; none of a line that all changed.</returns>
    internal (bool[] First, bool[] Second) Marks(int index)
    {
        if (_marks.TryGetValue(index, out (bool[] First, bool[] Second) known)) { return known; }
        DiffRow row = Rows[index];
        string? first = row.First < 0 ? null : _compared[0][row.First];
        string? second = row.Second < 0 ? null : _compared[1][row.Second];
        if (!row.Differs) { return _marks[index] = ([], []); }

        // Lines that there was no time to compare with the others are compared with those beside them.
        // So are a program's, by their numbers.
        bool isMoved = IsMoved(row, isSecond: false) || IsMoved(row, isSecond: true);
        if (_comparison?.IsCutShort != false && !isMoved)
        {
            (bool[] ours, bool[] theirs) = first is null || second is null ? ([], []) : Marks(first, second, _countsSpaces);
            return _marks[index] = (InLine(ours, row.First, isSecond: false), InLine(theirs, row.Second, isSecond: true));
        }

        return _marks[index] = (
            first is null ? [] : InLine(Mark(first, row.First, PartsOf(ChangesOf(row, isSecond: false), row.First, isSecond: false)), row.First, isSecond: false),
            second is null ? [] : InLine(Mark(second, row.Second, PartsOf(ChangesOf(row, isSecond: true), row.Second, isSecond: true)), row.Second, isSecond: true));

        // What moved is compared with itself where it was, or is now.
        IReadOnlyList<LineChange> ChangesOf(DiffRow row, bool isSecond) => MoveOf(row, isSecond)?.Changes ?? _comparison?.Changes ?? [];
    }

    // Puts the marks of what is compared of a line where that is in it, with the places in it that lead elsewhere.
    private bool[] InLine(bool[] marks, int line, bool isSecond)
    {
        if (_places is not { } both || marks.Length == 0) { return marks; }
        return (isSecond ? both.Second : both.First).InLine(marks, line, _elsewhere[isSecond ? 1 : 0].GetValueOrDefault(line, []));
    }

    /// <summary>
    ///  Gets whether a side's line of a row is one that moved, which the other side has in another place.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="isSecond">Whether it is the second side's.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsMoved(DiffRow row, bool isSecond) => MoveOf(row, isSecond) is not null;

    /// <summary>
    ///  Gets the number that a line goes by: its own in a BASIC program, and otherwise its place, from 1.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="isSecond">Whether it is the second side's.</param>
    /// <returns>The number, or null when that side has no line there, or a listing's line has no number.</returns>
    internal string? NumberOf(DiffRow row, bool isSecond)
    {
        if (TextOf(row, isSecond) is not { } text) { return null; }
        if (!IsListing) { return $"{(isSecond ? row.Second : row.First) + 1}"; }
        string line = text.TrimStart(' ');
        int digits = line.AsSpan().IndexOfAnyExceptInRange('0', '9');
        string number = digits < 0 ? line : line[..digits];
        return number.Length == 0 ? null : number;
    }

    /// <summary>
    ///  Gets the move that a side's line of a row is in.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="isSecond">Whether it is the second side's.</param>
    /// <returns>The move, or null when the line did not move.</returns>
    internal LineMove? MoveOf(DiffRow row, bool isSecond)
    {
        if (!row.Differs) { return null; }
        int line = isSecond ? row.Second : row.First;
        LineMove?[] moves = _moves[isSecond ? 1 : 0];
        return line >= 0 && line < moves.Length ? moves[line] : null;
    }

    // Finds the lines of a side that moved. One that is new within what moved, or gone from it, did not.
    private LineMove?[] MovesOf(bool isSecond)
    {
        string[] lines = _compared[isSecond ? 1 : 0];
        LineMove?[] moves = new LineMove?[lines.Length];
        foreach (LineMove move in Moves)
        {
            DiffRange range = isSecond ? move.Second : move.First;
            for (int line = range.Start; line < range.End; line++)
            {
                List<TextRange> parts = PartsOf(move.Changes, line, isSecond);
                if (parts.Count == 0 || Mark(lines[line], line, parts).Length != 0) { moves[line] = move; }
            }
        }

        return moves;
    }

    /// <summary>
    ///  Finds which characters of two lines changed.
    /// </summary>
    /// <param name="first">The first line.</param>
    /// <param name="second">The second.</param>
    /// <param name="countsSpaces">Whether spaces that changed are marked.</param>
    /// <returns>
    ///  Whether each character of either did; none of a line that all changed, or of lines that are too long.
    /// </returns>
    internal static (bool[] First, bool[] Second) Marks(string first, string second, bool countsSpaces)
    {
        if (first.Length + second.Length > MostCharacters) { return ([], []); }
        TextComparison comparison = TextComparison.Compare([first], [second], new()
        {
            CountsSpaces = countsSpaces, FindsMoves = false
        });

        List<TextChange> parts = [.. comparison.Changes.SelectMany(change => change.Parts)];
        return (Mark(first, line: 0, [.. parts.Select(part => part.First)]), Mark(second, line: 0, [.. parts.Select(part => part.Second)]));
    }

    // Marks what of a line is in the parts that changed, or nothing when all of it is.
    private static bool[] Mark(string text, int line, List<TextRange> parts)
    {
        bool[] marks = new bool[text.Length];
        foreach (TextRange part in parts)
        {
            DiffRange columns = part.ColumnsOf(line, text.Length);
            marks.AsSpan(columns.Start, columns.Length).Fill(value: true);
        }

        return text.Index().All(character => marks[character.Index] || char.IsWhiteSpace(character.Item)) ? [] : marks;
    }

    // Gets the parts of the change that a line is in, or none when it is in none. The changes are in order on both sides.
    private static List<TextRange> PartsOf(IReadOnlyList<LineChange> changes, int line, bool isSecond)
    {
        int start = 0;
        int end = changes.Count;
        while (start < end)
        {
            int middle = (start + end) / 2;
            if (Lines(middle).End > line) { end = middle; }
            else { start = middle + 1; }
        }

        return start == changes.Count || Lines(start).Start > line
            ? []
            : [.. changes[start].Parts.Select(part => isSecond ? part.Second : part.First)];

        DiffRange Lines(int change) => isSecond ? changes[change].Second : changes[change].First;
    }

    // A last line's end starts no other.
    private static string[] Lines(string text) => text.Length == 0 ? [] : (text.EndsWith('\n') ? text[..^1] : text).Split('\n');

    private string[] Keys(string[] lines) => _countsSpaces ? lines : [.. lines.Select(line => Spaces().Replace(line, ""))];

    // Lines that are the same line up, and in a change those that have some text in common. What is between those is beside
    // each other as far as both sides have some.
    private List<DiffRow> InOrder(TextComparison comparison)
    {
        List<DiffRow> rows = [];
        int first = 0;
        int second = 0;

        // A change can have lines in it that are the same.
        string[] firstKeys = Keys(_compared[0]);
        string[] secondKeys = Keys(_compared[1]);
        foreach (LineChange change in comparison.Changes)
        {
            Same(change.First.Start);
            foreach ((int one, int other) in Alike(change))
            {
                Differing(one, other);
                Add(first++, second++);
            }

            Differing(change.First.End, change.Second.End);
        }

        Same(_texts[0].Length);
        return rows;

        void Same(int end)
        {
            while (first < end) { rows.Add(new(first++, second++, Differs: false)); }
        }

        void Differing(int ours, int theirs)
        {
            while (first < ours || second < theirs)
            {
                Add(first < ours ? first++ : -1, second < theirs ? second++ : -1);
            }
        }

        void Add(int ours, int theirs) =>
            rows.Add(new(ours, theirs, ours < 0 || theirs < 0 || firstKeys[ours] != secondKeys[theirs]));
    }

    // Finds the lines that are the same but for where in their program they lead to, which then differ. A place is the same
    // when its lines are beside each other, or in what moved, or when what differs starts there on both sides.
    private List<DiffRow> Redirected(DiffPlaces first, DiffPlaces second)
    {
        int[] pairs = new int[_texts[0].Length];
        Array.Fill(pairs, -1);
        foreach (DiffRow row in Rows)
        {
            if (row.First >= 0) { pairs[row.First] = row.Second; }
        }

        HashSet<(int First, int Second)> starts = [.. Changes(Rows).Select(change => (change.First.Start, change.Second.Start))];
        HashSet<(int First, int Second)> moved = [];
        foreach (LineMove move in Moves)
        {
            // What is between the changes in what moved is the same, line by line.
            int ours = move.First.Start;
            int theirs = move.Second.Start;
            foreach (LineChange change in move.Changes)
            {
                Pair(change.First.Start);
                if (change.First.Length == change.Second.Length) { Pair(change.First.End); }
                (ours, theirs) = (change.First.End, change.Second.End);
            }

            Pair(move.First.End);

            void Pair(int end)
            {
                while (ours < end && theirs < move.Second.End) { moved.Add((ours++, theirs++)); }
            }
        }

        foreach ((int ours, int theirs) in moved) { Check(ours, theirs); }

        List<DiffRow> rows = [];
        foreach (DiffRow row in Rows)
        {
            // What moved is compared with itself, and not with what is beside it.
            bool isBoth = row.First >= 0 && row.Second >= 0;
            bool isCompared = isBoth && (!row.Differs || (_moves[0][row.First] is null && _moves[1][row.Second] is null));
            if (!isCompared || Check(row.First, row.Second))
            {
                rows.Add(row);
                continue;
            }

            // One that was the same has not moved.
            if (!row.Differs) { _moves[0][row.First] = _moves[1][row.Second] = null; }
            rows.Add(row with { Differs = true });
        }

        return rows;

        bool Check(int ours, int theirs)
        {
            List<int> elsewhere = first.Elsewhere(ours, second, theirs, IsSame);
            if (elsewhere.Count == 0) { return true; }
            _elsewhere[0][ours] = _elsewhere[1][theirs] = elsewhere;
            return false;
        }

        bool IsSame(int ours, int theirs) => pairs[ours] == theirs || moved.Contains((ours, theirs)) || starts.Contains((ours, theirs));
    }

    // Finds the lines of a change that have some text in common, in order. One that has some in common with two others is
    // paired with the one that it shares more with.
    private List<(int First, int Second)> Alike(LineChange change)
    {
        List<(int First, int Second, int Length)> shared = [];
        TextPosition ours = new(change.First.Start, 0);
        TextPosition theirs = new(change.Second.Start, 0);
        foreach (TextChange part in change.Parts)
        {
            // What is the same up to the part can end in another line than it starts in.
            Add(ours, theirs.Line, part.First.Start);
            if (part.First.Start.Line > ours.Line)
            {
                Add(new(part.First.Start.Line, 0), part.Second.Start.Line, part.First.Start);
            }

            (ours, theirs) = (part.First.End, part.Second.End);
        }

        Add(ours, theirs.Line, new(change.First.End, 0));
        List<(int First, int Second, int Length)> alike = [];
        foreach ((int First, int Second, int Length) pair in shared)
        {
            if (alike.Count == 0 || (alike[^1].First < pair.First && alike[^1].Second < pair.Second))
            {
                alike.Add(pair);
            }
            else if (pair.Length > alike[^1].Length) { alike[^1] = pair; }
        }

        return [.. alike.Select(pair => (pair.First, pair.Second))];

        void Add(TextPosition start, int other, TextPosition end)
        {
            // Where one side has none of the lines, the first part starts in the line before.
            if (start.Line < change.First.Start || start.Line >= change.First.End || end.Line < start.Line) { return; }
            if (other < change.Second.Start || other >= change.Second.End) { return; }
            string line = _compared[0][start.Line];
            int last = end.Line == start.Line ? end.Column : line.Length;
            int length = last <= start.Column ? 0 : line.AsSpan(start.Column..last).Trim().Length;
            if (length == 0) { return; }
            if (shared.Count > 0 && (shared[^1].First, shared[^1].Second) == (start.Line, other))
            {
                shared[^1] = (start.Line, other, shared[^1].Length + length);
            }
            else
            {
                shared.Add((start.Line, other, length));
            }
        }
    }

    // Whether two lines in three have the same text under other numbers, so that their numbers don't say which go together.
    private bool IsRenumbered(int[] ours, int[] theirs)
    {
        int most = Math.Min(ours.Length, theirs.Length);
        if (ByNumber(ours, theirs).Count(row => !row.Differs) * 3 > most) { return false; }
        (DiffPlaces first, DiffPlaces second) = DiffPlaces.OfListings(_texts[0], _texts[1]);
        TextComparisonOptions options = new() { CountsSpaces = false, FindsMoves = false };
        TextComparison comparison = TextComparison.Compare(first.Texts, second.Texts, options);

        List<DiffPair> same = DiffPair.Between([.. comparison.Changes.Select(change => new DiffPair(change.First, change.Second))], ours.Length, theirs.Length);
        int renumbered = same.Sum(pair => Enumerable.Range(0, pair.First.Length).Count(line => ours[pair.First.Start + line] != theirs[pair.Second.Start + line]));
        return renumbered * 3 >= most * 2;
    }

    private List<DiffRow> ByNumber(int[] ours, int[] theirs)
    {
        List<DiffRow> rows = [];
        string[] firstKeys = Keys(_texts[0]);
        string[] secondKeys = Keys(_texts[1]);
        int first = 0;
        int second = 0;
        while (first < ours.Length || second < theirs.Length)
        {
            int one = first < ours.Length ? ours[first] : int.MaxValue;
            int other = second < theirs.Length ? theirs[second] : int.MaxValue;
            if (one == other)
            {
                rows.Add(new(first, second, firstKeys[first] != secondKeys[second]));
                first++;
                second++;
            }
            else
            {
                rows.Add(one < other ? new(first++, -1, Differs: true) : new(-1, second++, Differs: true));
            }
        }

        return rows;
    }

    // Gets the lines of each run of rows that differ.
    private static List<DiffPair> Changes(IReadOnlyList<DiffRow> rows)
    {
        List<DiffPair> changes = [];
        int first = 0;
        int second = 0;
        int row = 0;
        foreach ((int start, int end) in Runs(rows))
        {
            for (; row < start; row++) { (first, second) = (first + 1, second + 1); }
            (int ours, int theirs) = (first, second);
            for (; row < end; row++)
            {
                if (rows[row].First >= 0) { first++; }
                if (rows[row].Second >= 0) { second++; }
            }

            changes.Add(new(new(ours, first), new(theirs, second)));
        }

        return changes;
    }

    // Each line's number, or null when they do not go up, as in a program that was changed by hand.
    private static int[]? Numbers(string[] lines)
    {
        int[] numbers = new int[lines.Length];
        int last = -1;
        for (int index = 0; index < lines.Length; index++)
        {
            ReadOnlySpan<char> line = lines[index].AsSpan().TrimStart(' ');
            int digits = line.IndexOfAnyExceptInRange('0', '9');
            if (!int.TryParse(digits < 0 ? line : line[..digits], out int number)) { return null; }
            if (number <= last || number == int.MaxValue) { return null; }
            numbers[index] = last = number;
        }

        return numbers;
    }

    private static List<(int Start, int End)> Runs(IReadOnlyList<DiffRow> rows)
    {
        List<(int Start, int End)> runs = [];
        for (int index = 0; index < rows.Count; index++)
        {
            if (!rows[index].Differs) { continue; }
            int start = index;
            while (index < rows.Count && rows[index].Differs) { index++; }
            runs.Add((start, index));
        }

        return runs;
    }

    [GeneratedRegex(@"\s+")]
    private static partial Regex Spaces();
}
