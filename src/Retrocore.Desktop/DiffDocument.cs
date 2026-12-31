// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using Retrocore.Hosting;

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

    // Of a line with more words, what changed in it isn't marked.
    private const int MostWords = 500;

    private readonly string[][] _texts = [[], []];
    private readonly SourceColour[][][] _colours = [[], []];
    private readonly bool _countsSpaces = true;
    private readonly Dictionary<int, (bool[] First, bool[] Second)> _marks = [];

    private DiffDocument(IReadOnlyList<DiffRow> rows, IReadOnlyList<CompareBlock> blocks, long first, long second)
    {
        (Rows, Blocks, Addresses) = (rows, blocks, (first, second));
        Differences = Runs(rows);
    }

    private DiffDocument(string[] first, string[] second, SourceColour[][] firstColours, SourceColour[][] secondColours, bool isListing, bool countsSpaces)
    {
        _texts = [first, second];
        _colours = [firstColours, secondColours];
        _countsSpaces = countsSpaces;
        IsListing = isListing;
        Rows = isListing && Numbers(first) is { } ours && Numbers(second) is { } theirs ? ByNumber(ours, theirs) : InOrder();
        Differences = Runs(Rows);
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
    /// <returns>The document.</returns>
    internal static DiffDocument OfText(string first, string second, bool countsSpaces = true) =>
        new(Lines(first), Lines(second), [], [], isListing: false, countsSpaces);

    /// <summary>
    ///  Lines up two BASIC programs' listings, by their lines' numbers.
    /// </summary>
    /// <param name="first">The first's preview.</param>
    /// <param name="second">The second's.</param>
    /// <param name="countsSpaces">Whether lines differ that only have other spaces.</param>
    /// <returns>The document.</returns>
    internal static DiffDocument OfListings(FilePreview first, FilePreview second, bool countsSpaces = true) => new(
        Lines(first.Text),
        Lines(second.Text),
        SourceColours.Of(first.Text, first.DialectName),
        SourceColours.Of(second.Text, second.DialectName),
        isListing: true,
        countsSpaces);

    /// <summary>
    ///  Lines up bytes, place by place.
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
            for (int start = 0; start < Math.Max(ours.Length, theirs.Length); start += RowLength)
            {
                bool differs = !Row(ours, start).SequenceEqual(Row(theirs, start));
                rows.Add(new(start < ours.Length ? start : -1, start < theirs.Length ? start : -1, differs, block));
            }
        }

        return new(rows, blocks, first, second);
    }

    /// <summary>
    ///  Gets a row's bytes.
    /// </summary>
    /// <param name="bytes">All of them.</param>
    /// <param name="start">Where the row starts.</param>
    /// <returns>Up to 16.</returns>
    internal static ReadOnlySpan<byte> Row(ReadOnlySpan<byte> bytes, int start) =>
        start < 0 || start >= bytes.Length ? [] : bytes[start..Math.Min(start + RowLength, bytes.Length)];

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
    ///  Finds which characters of a row that differs changed.
    /// </summary>
    /// <param name="index">The row's place.</param>
    /// <returns>
    ///  Whether each of the first's did, and of the second's; none where only one side has a line there.
    /// </returns>
    internal (bool[] First, bool[] Second) Marks(int index)
    {
        if (_marks.TryGetValue(index, out (bool[] First, bool[] Second) known)) { return known; }
        DiffRow row = Rows[index];
        string? first = TextOf(row, isSecond: false);
        string? second = TextOf(row, isSecond: true);
        return _marks[index] = !row.Differs || first is null || second is null ? ([], []) : Marks(first, second, _countsSpaces);
    }

    /// <summary>
    ///  Finds which characters of two lines changed, by their words.
    /// </summary>
    /// <param name="first">The first line.</param>
    /// <param name="second">The second.</param>
    /// <param name="countsSpaces">Whether spaces that changed are marked.</param>
    /// <returns>Whether each character of either did; none when nothing but spaces is the same.</returns>
    internal static (bool[] First, bool[] Second) Marks(string first, string second, bool countsSpaces)
    {
        string[] ours = [.. Words().Matches(first).Select(word => word.Value)];
        string[] theirs = [.. Words().Matches(second).Select(word => word.Value)];
        if (ours.Length > MostWords || theirs.Length > MostWords) { return ([], []); }
        List<(int First, int Second)> same = Alignment.Of(ours, theirs);
        if (!same.Any(pair => !string.IsNullOrWhiteSpace(ours[pair.First]))) { return ([], []); }
        return (
            Mark(ours, [.. same.Select(pair => pair.First)]),
            Mark(theirs, [.. same.Select(pair => pair.Second)]));

        bool[] Mark(string[] words, HashSet<int> kept)
        {
            // One space or hyphen between two words that changed is marked with them.
            List<bool> marks = [];
            for (int index = 0; index < words.Length; index++)
            {
                bool isChanged = !kept.Contains(index) && (countsSpaces || !string.IsNullOrWhiteSpace(words[index]));
                bool isBetween = words[index] is " " or "-"
                    && index > 0
                    && index < words.Length - 1
                    && !kept.Contains(index - 1)
                    && !kept.Contains(index + 1);

                marks.AddRange(Enumerable.Repeat(isChanged || isBetween, words[index].Length));
            }

            return [.. marks];
        }
    }

    // A last line's end starts no other.
    private static string[] Lines(string text) => text.Length == 0 ? [] : (text.EndsWith('\n') ? text[..^1] : text).Split('\n');

    private string[] Keys(string[] lines) => _countsSpaces ? lines : [.. lines.Select(line => Spaces().Replace(line, ""))];

    // Lines that are the same line up, and those between them as far as both sides have some.
    private List<DiffRow> InOrder()
    {
        List<DiffRow> rows = [];
        int first = 0;
        int second = 0;
        foreach ((int ours, int theirs) in Alignment.Of(Keys(_texts[0]), Keys(_texts[1])))
        {
            Differing(ours, theirs);
            rows.Add(new(first++, second++, Differs: false));
        }

        Differing(_texts[0].Length, _texts[1].Length);
        return rows;

        void Differing(int ours, int theirs)
        {
            while (first < ours || second < theirs)
            {
                rows.Add(new(first < ours ? first++ : -1, second < theirs ? second++ : -1, Differs: true));
            }
        }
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

    [GeneratedRegex(@"\w+|\s+|.")]
    private static partial Regex Words();

    [GeneratedRegex(@"\s+")]
    private static partial Regex Spaces();
}
