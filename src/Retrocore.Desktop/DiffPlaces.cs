// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;
using Retrocore.Hosting;
using Retrocore.Hosting.Comparison;

namespace Retrocore.Desktop;

/// <summary>
///  A program's lines without the places that they are at: the addresses of instructions, or the numbers of BASIC's lines.
/// </summary>
/// <remarks>
///  <para>
///   A line is the same wherever it is, so its own place is left out. A place in it that is in either of the programs compared,
///   as a jump has, is left open, to be compared by the lines that it leads to.
///  </para>
/// </remarks>
internal sealed partial class DiffPlaces
{
    // What is in a line's text for a place that it leads to.
    private const char Open = '#';

    private readonly int[] _starts;
    private readonly int[] _places;
    private readonly List<(int Place, int At, int Length)>[] _targets;
    private readonly Dictionary<int, int> _lineOf = [];

    private DiffPlaces(string[] lines, Func<string, (int Start, int Place, int Size)> read)
    {
        Texts = [.. lines];
        _starts = new int[lines.Length];
        _places = new int[lines.Length];
        _targets = new List<(int Place, int At, int Length)>[lines.Length];
        for (int line = 0; line < lines.Length; line++)
        {
            (_starts[line], _places[line], int size) = read(lines[line]);
            Texts[line] = lines[line][_starts[line]..];
            for (int at = 0; at < size; at++) { _lineOf.TryAdd(_places[line] + at, line); }
            _targets[line] = [];
        }
    }

    /// <summary>
    ///  Gets each line's text, with one character for each place in the programs that it leads to.
    /// </summary>
    internal string[] Texts { get; }

    /// <summary>
    ///  Reads two files' instructions, without their addresses and bytes.
    /// </summary>
    /// <param name="first">The first's lines, as <see cref="CodeListing"/> shows them.</param>
    /// <param name="second">The second's.</param>
    /// <returns>The lines without their places.</returns>
    internal static (DiffPlaces First, DiffPlaces Second) OfCode(string[] first, string[] second)
    {
        return Of(first, second, Read, Find);

        static (int Start, int Place, int Size) Read(string line)
        {
            Match match = Instruction().Match(line);
            return match.Success ? (match.Length, Hex(match.Groups["address"].ValueSpan), match.Groups["byte"].Captures.Count) : default;
        }

        // Data has no addresses that are known to be some.
        static IEnumerable<(int Place, Capture Digits)> Find(string text) => text.StartsWith('.')
            ? []
            : Target().Matches(text).Select(match => (Hex(match.Groups["digits"].ValueSpan), (Capture)match.Groups["digits"]));

        static int Hex(ReadOnlySpan<char> digits) => int.Parse(digits, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
    }

    /// <summary>
    ///  Reads two BASIC programs, without their lines' numbers.
    /// </summary>
    /// <param name="first">The first's lines, which all have numbers.</param>
    /// <param name="second">The second's.</param>
    /// <returns>The lines without their places.</returns>
    internal static (DiffPlaces First, DiffPlaces Second) OfListings(string[] first, string[] second)
    {
        return Of(first, second, Read, Find);

        static (int Start, int Place, int Size) Read(string line)
        {
            Match match = TextComparison.LineNumber().Match(line);
            return (match.Length, Number(match), 1);
        }

        static IEnumerable<(int Place, Capture Digits)> Find(string text) =>
            TextComparison.LinesGoneTo().Matches(text).SelectMany(match => match.Groups["number"].Captures).Select(digits => (Number(digits), digits));

        static int Number(Capture digits) => int.TryParse(digits.ValueSpan, NumberStyles.AllowLeadingWhite, CultureInfo.InvariantCulture, out int number) ? number : -1;
    }

    private static (DiffPlaces First, DiffPlaces Second) Of(
        string[] first,
        string[] second,
        Func<string, (int Start, int Place, int Size)> read,
        Func<string, IEnumerable<(int Place, Capture Digits)>> find)
    {
        DiffPlaces ours = new(first, read);
        DiffPlaces theirs = new(second, read);
        ours.LeaveOpen(theirs, find);
        theirs.LeaveOpen(ours, find);
        return (ours, theirs);
    }

    // A place that only one of the programs has is left open in both, so that a line with it is the same in both.
    private void LeaveOpen(DiffPlaces other, Func<string, IEnumerable<(int Place, Capture Digits)>> find)
    {
        for (int line = 0; line < Texts.Length; line++)
        {
            if (_starts[line] == 0) { continue; }
            StringBuilder text = new();
            int next = 0;
            foreach ((int place, Capture digits) in find(Texts[line]))
            {
                if (!_lineOf.ContainsKey(place) && !other._lineOf.ContainsKey(place)) { continue; }
                text.Append(Texts[line], next, digits.Index - next);
                _targets[line].Add((place, text.Length, digits.Length));
                text.Append(Open);
                next = digits.Index + digits.Length;
            }

            Texts[line] = $"{text}{Texts[line][next..]}";
        }
    }

    /// <summary>
    ///  Finds the places that two lines lead to which are not the same in their programs.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="other">The other program.</param>
    /// <param name="otherLine">Its line.</param>
    /// <param name="isSame">Whether a line of this program and one of the other are in the same place.</param>
    /// <returns>Which of the lines' places they are, or none when the lines don't have as many.</returns>
    internal List<int> Elsewhere(int line, DiffPlaces other, int otherLine, Func<int, int, bool> isSame)
    {
        (List<(int Place, int At, int Length)> ours, List<(int Place, int At, int Length)> theirs) = (_targets[line], other._targets[otherLine]);
        if (ours.Count != theirs.Count) { return []; }
        List<int> elsewhere = [];
        for (int index = 0; index < ours.Count; index++)
        {
            // The same one is written the same, whatever is there now.
            if (ours[index].Place == theirs[index].Place) { continue; }
            bool isInBoth = _lineOf.TryGetValue(ours[index].Place, out int first) & other._lineOf.TryGetValue(theirs[index].Place, out int second);
            bool isAsFar = isInBoth && ours[index].Place - _places[first] == theirs[index].Place - other._places[second];
            if (!isAsFar || !isSame(first, second)) { elsewhere.Add(index); }
        }

        return elsewhere;
    }

    /// <summary>
    ///  Puts the marks of a line's text where they are in the whole line.
    /// </summary>
    /// <param name="marks">The marks of the text.</param>
    /// <param name="line">The line.</param>
    /// <param name="elsewhere">Which of the places that it leads to are marked too.</param>
    /// <returns>The marks of the line.</returns>
    internal bool[] InLine(bool[] marks, int line, IReadOnlyCollection<int> elsewhere)
    {
        List<bool> all = [.. new bool[_starts[line]]];
        int next = 0;
        for (int at = 0; at < marks.Length; at++)
        {
            bool isTarget = next < _targets[line].Count && _targets[line][next].At == at;
            bool isMarked = marks[at] || (isTarget && elsewhere.Contains(next));
            all.AddRange(Enumerable.Repeat(isMarked, isTarget ? _targets[line][next].Length : 1));
            if (isTarget) { next++; }
        }

        return [.. all];
    }

    // The address, and as many columns of bytes as the processor's listing has.
    [GeneratedRegex("^(?:(?<address>[0-9A-F]{4}) (?=.{15}  )(?: (?<byte>[0-9A-F]{2})){1,5}|(?<address>[0-9A-F]{6}) (?=.{30}  )(?: (?<byte>[0-9A-F]{2})){1,10}) +", RegexOptions.ExplicitCapture)]
    private static partial Regex Instruction();

    [GeneratedRegex(@"\$(?<digits>[0-9A-F]{4,6})(?![0-9A-F])", RegexOptions.ExplicitCapture)]
    private static partial Regex Target();
}
