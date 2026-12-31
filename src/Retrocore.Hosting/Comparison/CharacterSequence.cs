// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  The characters of some of a text's lines, with a line feed between two lines.
/// </summary>
/// <remarks>
///  <para>
///   After <c>LinesSliceCharSequence</c> of VS Code (MIT, Microsoft; see THIRD-PARTY-NOTICES). Leaving out every
///   space is Retrocore's own: VS Code leaves out only those at a line's start and end.
///  </para>
/// </remarks>
internal sealed class CharacterSequence : DiffSequence
{
    private readonly int[] _elements;

    // Each element's column, and that of the end.
    private readonly int[] _columns;

    // Whether spaces were left out before each element that is not a line's end. Those still separate words.
    private readonly bool[] _followsSpace;

    // Where each line starts in the elements, and in its text.
    private readonly int[] _lineStarts;
    private readonly int[] _lineColumns;
    private readonly int _firstLine;

    /// <summary>
    ///  Creates it.
    /// </summary>
    /// <param name="lines">The text's lines.</param>
    /// <param name="range">The part of the text.</param>
    /// <param name="countsSpaces">Whether spaces are some of its characters. If not, they still part words.</param>
    internal CharacterSequence(IReadOnlyList<string> lines, TextRange range, bool countsSpaces)
    {
        _firstLine = range.Start.Line;
        int count = range.End.Line - range.Start.Line + 1;
        _lineStarts = new int[count];
        _lineColumns = new int[count];
        List<int> elements = [];
        List<int> columns = [];
        List<bool> followsSpace = [];
        for (int index = 0; index < count; index++)
        {
            string line = lines[_firstLine + index];
            int column = index == 0 ? range.Start.Column : 0;
            int end = index == count - 1 ? range.End.Column : line.Length;
            _lineStarts[index] = elements.Count;
            _lineColumns[index] = column;
            while (!countsSpaces && end > column && char.IsWhiteSpace(line[end - 1])) { end--; }
            bool isAfterSpace = false;
            for (; column < end; column++)
            {
                if (!countsSpaces && char.IsWhiteSpace(line[column]))
                {
                    isAfterSpace = true;
                    continue;
                }

                elements.Add(line[column]);
                columns.Add(column);
                followsSpace.Add(isAfterSpace);
                isAfterSpace = false;
            }

            if (index < count - 1) { elements.Add('\n'); }
            columns.Add(end);
            followsSpace.Add(item: false);
        }

        _elements = [.. elements];
        _columns = [.. columns];
        _followsSpace = [.. followsSpace];
    }

    /// <inheritdoc/>
    internal override ReadOnlySpan<int> Elements => _elements;

    /// <summary>
    ///  Gets how good a place between two characters is: best after a line's end, then beside a comma, and better between
    ///  words than in one.
    /// </summary>
    /// <inheritdoc/>
    internal override int BoundaryScore(int offset)
    {
        CharacterClass before = offset > 0 ? Classify(_elements[offset - 1]) : CharacterClass.End;
        CharacterClass after = offset < _elements.Length ? Classify(_elements[offset]) : CharacterClass.End;
        if (before == CharacterClass.CarriageReturn && after == CharacterClass.LineFeed) { return 0; }
        if (before == CharacterClass.LineFeed) { return 150; }

        int score = Score(before) + Score(after);
        if (before != after || _followsSpace[offset]) { score += 10; }
        if (before == CharacterClass.Lower && after == CharacterClass.Upper) { score++; }
        return score;

        static int Score(CharacterClass character) => character switch
        {
            CharacterClass.End or CharacterClass.CarriageReturn or CharacterClass.LineFeed => 10,
            CharacterClass.Other => 2,
            CharacterClass.Separator => 30,
            CharacterClass.Space => 3,
            _ => 0
        };
    }

    /// <inheritdoc/>
    internal override bool IsExactly(int offset, int other) => _elements[offset] == _elements[other];

    /// <summary>
    ///  Gets the characters of a part of it.
    /// </summary>
    /// <param name="range">The part.</param>
    /// <returns>The text.</returns>
    internal string TextOf(DiffRange range) => string.Create(range.Length, _elements.AsMemory(range.Start, range.Length), static (text, elements) =>
    {
        for (int index = 0; index < text.Length; index++) { text[index] = (char)elements.Span[index]; }
    });

    /// <summary>
    ///  Counts the characters of a part of it without the spaces and line ends that it starts and ends with.
    /// </summary>
    /// <param name="range">The part.</param>
    /// <returns>How many.</returns>
    internal int TrimmedLength(DiffRange range)
    {
        (int start, int end) = (range.Start, range.End);
        while (start < end && char.IsWhiteSpace((char)_elements[start])) { start++; }
        while (end > start && char.IsWhiteSpace((char)_elements[end - 1])) { end--; }
        return end - start;
    }

    /// <summary>
    ///  Gets the word that a character is in.
    /// </summary>
    /// <param name="offset">The character's place.</param>
    /// <returns>The letters and digits around it, or null when it is neither.</returns>
    internal DiffRange? WordAt(int offset)
    {
        if (offset >= _elements.Length || !IsInWord(_elements[offset])) { return null; }
        int start = offset;
        while (start > 0 && !_followsSpace[start] && IsInWord(_elements[start - 1])) { start--; }
        int end = offset + 1;
        while (end < _elements.Length && !_followsSpace[end] && IsInWord(_elements[end])) { end++; }
        return new(start, end);

        static bool IsInWord(int element) => Classify(element) is CharacterClass.Lower or CharacterClass.Upper or CharacterClass.Digit;
    }

    /// <summary>
    ///  Counts the line ends in a part of it.
    /// </summary>
    /// <param name="range">The part.</param>
    /// <returns>How many.</returns>
    internal int CountLineEnds(DiffRange range) => LineAt(range.End) - LineAt(range.Start);

    /// <summary>
    ///  Gets the whole lines that a part of it is in.
    /// </summary>
    /// <param name="range">The part.</param>
    /// <returns>The lines, with the last one's end.</returns>
    internal DiffRange WholeLines(DiffRange range)
    {
        int next = Array.BinarySearch(_lineStarts, range.End);
        if (next < 0) { next = ~next; }
        return new(_lineStarts[LineAt(range.Start)], next < _lineStarts.Length ? _lineStarts[next] : _elements.Length);
    }

    /// <summary>
    ///  Gets where a part of it is in the text.
    /// </summary>
    /// <param name="range">The part.</param>
    /// <returns>The part of the text, without spaces at its ends that were left out.</returns>
    internal TextRange PlaceOf(DiffRange range)
    {
        int line = LineAt(range.Start);
        TextPosition start = new(_firstLine + line, _columns[range.Start]);

        // A part that ends with a line's end has none of the next line, not even the spaces that line starts with. Any other
        // ends right after its last character, before any spaces.
        line = LineAt(range.End);
        TextPosition end = new(_firstLine + line, range.End == _lineStarts[line] ? _lineColumns[line] : _columns[range.End - 1] + 1);
        return new((end.Line, end.Column).CompareTo((start.Line, start.Column)) < 0 ? end : start, end);
    }

    private int LineAt(int offset)
    {
        int line = Array.BinarySearch(_lineStarts, offset);
        return line < 0 ? ~line - 1 : line;
    }

    private static CharacterClass Classify(int element) => element switch
    {
        '\n' => CharacterClass.LineFeed,
        '\r' => CharacterClass.CarriageReturn,
        ' ' or '\t' => CharacterClass.Space,
        >= 'a' and <= 'z' => CharacterClass.Lower,
        >= 'A' and <= 'Z' => CharacterClass.Upper,
        >= '0' and <= '9' => CharacterClass.Digit,
        ',' or ';' => CharacterClass.Separator,
        _ => CharacterClass.Other
    };
}
