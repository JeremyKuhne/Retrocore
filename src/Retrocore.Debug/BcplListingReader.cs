// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  Reads one listing for <see cref="BcplListing"/>, whose remarks say how.
/// </summary>
internal sealed partial class BcplListingReader
{
    // The words with which a procedure gets its stack frame and stores its arguments there: it keeps AC3, calls
    // GETFRAME, which takes the frame's size from the next word, and has a call for when there are more than three
    // arguments.
    private const int EntryWords = 4;

    private readonly (string Text, SourceLine? Line)[] _lines;

    // The source lines without strings, characters and comments.
    private readonly string[] _code;

    // The listing's code by the source line, an index, it is after.
    private readonly List<(int Line, List<BcplListingWord> Words)> _blocks = [];

    // The first word that jumps to each label, with its block.
    private readonly Dictionary<int, (BcplListingWord Word, int Block)> _jumps = [];

    /// <summary>
    ///  Initializes a new instance of the <see cref="BcplListingReader"/> class.
    /// </summary>
    /// <param name="listing">The listing's text.</param>
    /// <param name="source">The source's lines as the compiler reads them.</param>
    internal BcplListingReader(string listing, IEnumerable<(string Text, SourceLine? Line)> source)
    {
        _lines = [.. source.Select(line => (line.Text.TrimEnd(), line.Line))];
        _code = [.. _lines.Select(line => Quoted().Replace(line.Text, "").TrimEnd())];
        AddBlocks(listing);
        foreach ((int block, (_, List<BcplListingWord> words)) in _blocks.Index())
        {
            foreach (BcplListingWord word in words)
            {
                if (word.JumpsTo is { } label) { _jumps.TryAdd(label, (word, block)); }
            }
        }
    }

    /// <summary>
    ///  Reads the listing.
    /// </summary>
    /// <returns>The lines' places and the procedures.</returns>
    internal BcplCode Read()
    {
        List<(BcplListingWord Word, int Line, bool Begins, bool Ends)> all = [];
        Stack<int> procedures = [];
        for (int block = 0; block < _blocks.Count; block++)
        {
            (int own, List<BcplListingWord> words) = _blocks[block];
            int returns = Return().Count(_code[own]);
            int current = own;
            foreach ((int index, BcplListingWord word) in words.Index())
            {

                // A procedure inside another begins after a jump over it, which its line has too.
                bool begins = index == 0 || word.Enters;
                if (word.Enters)
                {
                    procedures.Push(own);
                    current = own;
                }

                if (index != 0 && word.Labeled && _jumps.TryGetValue(word.Place, out var jump) && jump.Block < block)
                {
                    current = Owner(block, index, jump.Word, procedures) ?? current;
                }

                // A line's own returns come first, and then the one at the end of the procedure.
                bool ends = word.Returns && returns-- <= 0;
                if (ends && procedures.TryPop(out int procedure) && Closing(procedure, own) is { } closing)
                {
                    current = closing;
                    begins = true;
                }

                all.Add((word, current, begins, ends));
            }
        }

        // A far jump is the line's that goes through it.
        Dictionary<int, int> through = [];
        foreach ((BcplListingWord word, int line, _, _) in all)
        {
            if (word.JumpsThrough is { } place) { through.TryAdd(place, line); }
        }

        List<BcplPlace> places = [];
        foreach ((BcplListingWord word, int line, bool begins, _) in all)
        {
            int own = word.FarJump ? through.GetValueOrDefault(word.Place, line) : line;
            SourceLine? place = _lines[own].Line;
            if (begins || place != places[^1].Line) { places.Add(new(word.Place, place, begins)); }
        }

        return new(places, Procedures(all));
    }

    // The procedures. One inside another has its code in the middle of that one's.
    private List<BcplProcedure> Procedures(List<(BcplListingWord Word, int Line, bool Begins, bool Ends)> code)
    {
        List<BcplProcedure> procedures = [];
        Stack<(List<(int First, int Last)> Parts, List<BcplUse> Uses)> open = [];
        int first = 0;
        int last = 0;
        int own = -1;
        int before = 0;
        foreach ((BcplListingWord word, int line, _, bool ends) in code)
        {
            if (word.Enters)
            {
                AddPart(word.Place - 1);
                before = line == own ? before + 1 : 0;
                own = line;
                List<(int First, int Last)> parts = [];
                List<BcplUse> uses = [];
                open.Push((parts, uses));
                procedures.Add(new(parts, Parameters(line, before), uses));
                first = word.Place + EntryWords;
            }

            last = word.Place;
            if (word.Use is { } use && open.TryPeek(out var current)) { current.Uses.Add(use); }
            if (!ends) { continue; }
            AddPart(last);
            open.TryPop(out _);
            first = last + 1;
        }

        AddPart(last);
        return procedures;

        void AddPart(int end)
        {
            if (open.TryPeek(out var current) && first <= end) { current.Parts.Add((first, end)); }
        }
    }

    // The parameters of a procedure that begins on a line, after others there. Their list can go on after the line.
    private string?[] Parameters(int line, int before)
    {
        const int MostLines = 20;
        string header = string.Join(' ', _code.Skip(line).Take(MostLines));
        return Parameter().Matches(header).ElementAtOrDefault(before) is { } list && list.Index < _code[line].Length
            ? [.. list.Groups["names"].Value.Split(',', ';').Select(name => name.Trim()).TakeWhile(IsName).Select(Named)]
            : [];

        static bool IsName(string name) => name.Length != 0 && name.All(char.IsAsciiLetterOrDigit);

        // A parameter can be nil, which has a place and no name.
        static string? Named(string name) => name.Equals("nil", StringComparison.OrdinalIgnoreCase) ? null : name;
    }

    private void AddBlocks(string listing)
    {
        HashSet<string> known = [.. _lines.Select(line => line.Text)];
        List<(string? Text, BcplListingWord? Word)> listed = [];
        foreach (string line in listing.Split('\n').Select(line => line.TrimEnd()))
        {
            if (BcplListingWord.Read(line) is { } word)
            {
                listed.Add((null, word));
            }
            else if (line.Length != 0 && known.Contains(line))
            {
                listed.Add((line, null));
            }
        }

        int?[] found = Match([.. listed.Select(entry => entry.Text).OfType<string>()]);
        int text = 0;
        int? reading = null;
        foreach ((string? line, BcplListingWord? word) in listed)
        {
            if (line is not null)
            {
                reading = found[text++] ?? reading;
            }
            else if (word is not null && reading is { } at)
            {
                // For a procedure that begins on the first line of a file, the listing has the line that gets the file.
                if (at + 1 < _lines.Length
                    && _lines[at + 1].Line?.Path != _lines[at].Line?.Path
                    && Get().IsMatch(_lines[at].Text))
                {
                    at++;
                }

                _blocks.Add((at, [word]));
                reading = null;
            }
            else if (word is not null && _blocks.Count != 0)
            {
                _blocks[^1].Words.Add(word);
            }
        }
    }

    // The source line of each listed one. The compiler lists the lines in their order, and all that have code but for
    // the branches of conditional compilation that it skips, so of all ways to go through the source this takes the one
    // that leaves out the fewest others.
    private int?[] Match(string[] listed)
    {
        const int NotInSource = 1000;

        // What going on from a line, with the lines listed from another on, leaves out.
        int[][] costs = new int[_lines.Length + 1][];
        int[] own = [.. _code.Select(line => Unlisted().IsMatch(line) ? 0 : 1)];
        int?[] skips = [.. Enumerable.Range(0, _lines.Length).Select(Skipped)];
        costs[^1] = [.. Enumerable.Range(0, listed.Length + 1).Select(next => (listed.Length - next) * NotInSource)];
        for (int line = _lines.Length - 1; line >= 0; line--)
        {
            int[] costsHere = new int[listed.Length + 1];
            for (int next = listed.Length; next >= 0; next--)
            {
                int cost = Pass(line, next);
                if (skips[line] is { } to) { cost = Math.Min(cost, costs[to][next]); }
                if (next < listed.Length)
                {
                    cost = Math.Min(cost, costsHere[next + 1] + NotInSource);
                    if (Matches(line, next)) { cost = Math.Min(cost, Take(line, next)); }
                }

                costsHere[next] = cost;
            }

            costs[line] = costsHere;
        }

        int?[] found = new int?[listed.Length];
        for (int line = 0, next = 0; line < _lines.Length && next < listed.Length;)
        {
            int cost = costs[line][next];
            if (Matches(line, next) && cost == Take(line, next))
            {
                found[next++] = line;
                line = skips[line] is { } to && costs[to][next] < costs[line + 1][next] ? to : line + 1;
            }
            else if (cost == Pass(line, next))
            {
                line++;
            }
            else if (skips[line] is { } to && cost == costs[to][next])
            {
                line = to;
            }
            else
            {
                next++;
            }
        }

        return found;

        bool Matches(int line, int next) => _lines[line].Text == listed[next];

        int Pass(int line, int next) => costs[line + 1][next] + own[line];

        int Take(int line, int next) =>
            Math.Min(costs[line + 1][next + 1], skips[line] is { } to ? costs[to][next + 1] : int.MaxValue);
    }

    // Where the source goes on after the branch that a line of conditional compilation begins: after the bracket that
    // closes it, or on that line when it has more. Null for a line that begins none, or one that ends on the line
    // itself.
    private int? Skipped(int line)
    {
        if (Conditional().Matches(_code[line]) is not [.., { } word] || Test().IsMatch(_code[line])) { return null; }
        Stack<(int Line, string Before, string Tag)> open = [];
        string text = _code[line][(word.Index + word.Length)..];
        for (int at = line; at < _lines.Length; at++)
        {
            if (at != line) { text = _code[at]; }
            if (Brackets(open, at, text, out int end) is true)
            {
                if (at == line) { return null; }
                return NoCode().IsMatch(text[end..]) ? at + 1 : at;
            }

            // The bracket that opens is on the line or begins the next.
            if (at > line && open.Count == 0 && text.Length != 0) { return null; }
        }

        return null;
    }

    // The line whose code begins at a label in a block, after what its own line made, or null when that isn't known. A
    // word of an earlier line jumps there.
    private int? Owner(int block, int index, BcplListingWord jump, Stack<int> procedures)
    {
        (int own, List<BcplListingWord> words) = _blocks[block];
        if (jump.Results) { return procedures.TryPeek(out int procedure) ? Valof(procedure, LineOf(jump)) : null; }

        // From here the code goes on to the end of the loop or the switch that this is in. That end has a label the
        // loop's or the switch's line jumps to, but for a repeat, which only jumps back.
        for (int at = index; at < words.Count; at++)
        {
            if (Entry(words, at) is { } entry) { return LineOf(entry); }
            if (IsBack(words[at]))
            {
                int next = block + 1 < _blocks.Count ? _blocks[block + 1].Line : _lines.Length;
                int[] repeats =
                    [.. Enumerable.Range(own, Math.Max(0, next - own)).Where(line => Repeat().IsMatch(_code[line]))];

                int before = Enumerable.Range(0, index).Count(word => IsRepeat(words, word));
                return repeats.Length == 0 ? null : repeats[Math.Min(before, repeats.Length - 1)];
            }
        }

        return null;
    }

    private int LineOf(BcplListingWord word) =>
        _blocks.Last(block => block.Words[0].Place <= word.Place).Line;

    private static bool IsBack(BcplListingWord word) => word.JumpsTo <= word.Place;

    // Whether a word is a repeat's jump back, and not that of a loop whose line jumps to the test.
    private bool IsRepeat(List<BcplListingWord> words, int index)
    {
        BcplListingWord word = words[index];
        return IsBack(word)
            && !Enumerable.Range(0, index + 1).Any(at => Entry(words, at) is { } entry && entry.Place < word.JumpsTo);
    }

    // The word with which a loop or a switch jumps to its end, for the word there: the test of a loop, that jumps back
    // to after the first jump, or the choice of a case.
    private BcplListingWord? Entry(List<BcplListingWord> words, int index)
    {
        if (!words[index].Labeled
            || !_jumps.TryGetValue(words[index].Place, out var jump)
            || jump.Word.Place > words[index].Place)
        {
            return null;
        }

        for (int at = index; at < words.Count && (at == index || !words[at].Labeled); at++)
        {
            if (words[at].Chooses) { return jump.Word; }
        }

        return words.Skip(index).FirstOrDefault(IsBack)?.JumpsTo > jump.Word.Place ? jump.Word : null;
    }

    // The line of the bracket that closes a procedure, where it is after the last line with code.
    private int? Closing(int procedure, int last)
    {
        Stack<(int Line, string Before, string Tag)> open = [];
        for (int at = procedure; at < _lines.Length; at++)
        {
            if (at > last && open.Count == 0 && !NoCode().IsMatch(_code[at]))
            {
                // A procedure without statements has its brackets here.
                bool begins = _code[at].TrimStart().StartsWith('[') && Opens().IsMatch(_code[procedure]);
                if (last != procedure || !begins) { return null; }
            }

            string text = at == procedure ? Header().Replace(_code[at], "") : _code[at];
            bool? closed = Brackets(open, at, text, out _);
            if (closed is null) { return null; }
            if (closed is true) { return at > last ? at : null; }
        }

        return null;
    }

    // The line of the valof that a resultis is in.
    private int? Valof(int procedure, int resultis)
    {
        Stack<(int Line, string Before, string Tag)> open = [];
        for (int at = procedure; at < resultis; at++) { Brackets(open, at, _code[at], out _); }
        Match word = Resultis().Match(_code[resultis]);
        Brackets(open, resultis, word.Success ? _code[resultis][..word.Index] : _code[resultis], out _);
        foreach ((int line, string before, _) in open)
        {
            if (EndsInValof().IsMatch(before)) { return line; }
            if (!string.IsNullOrWhiteSpace(before)) { continue; }

            // The bracket begins a line, and what it is of is on the one before.
            int above = Array.FindLastIndex(_code, line - 1, line, text => !string.IsNullOrWhiteSpace(text));
            if (above >= 0 && EndsInValof().IsMatch(_code[above])) { return above; }
        }

        return null;
    }

    // Opens and closes a line's section brackets, and gives whether that closes the last one open, or null when it
    // closes one that isn't. Each has its line and the text before it. A bracket that closes with a tag, as ]a, closes
    // all up to the one that opens with it. The end is the place after the one that closes the last.
    private static bool? Brackets(
        Stack<(int Line, string Before, string Tag)> open,
        int line,
        string text,
        out int end)
    {
        end = 0;
        foreach (Match bracket in Bracket().Matches(text))
        {
            string tag = bracket.Groups["tag"].Value;
            if (bracket.Value[0] == '[')
            {
                open.Push((line, text[..bracket.Index], tag));
                continue;
            }

            if (open.Count == 0) { return null; }
            bool tagged = tag.Length != 0 && open.Any(entry => entry.Tag == tag);
            while (open.TryPop(out (int Line, string Before, string Tag) entry) && tagged && entry.Tag != tag) { }
            if (open.Count == 0)
            {
                end = bracket.Index + bracket.Length;
                return true;
            }
        }

        return false;
    }

    // What the compiler doesn't list, or not always: an empty line, brackets, and conditional compilation's own words.
    // A test's ifso, ifnot and or are the same words, but mostly with code after them that isn't in brackets.
    [GeneratedRegex(
        @"\bcompile(if|test)\b|^\s*([\[\]][A-Za-z0-9]*\s*|(ifso|ifnot|or)\b\s*(\[.*\]\s*$)?)*$",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Unlisted();

    [GeneratedRegex(@"\btest\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Test();

    // A procedure's line whose body is on others.
    [GeneratedRegex(@"\b(be|valof|into|do|then)\s*$", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Opens();

    [GeneratedRegex(@"\bcompile(if|test)\b|\b(ifso|ifnot|or)\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Conditional();

    [GeneratedRegex(@"^(?:(?!//).)*\bget\s*""", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Get();

    [GeneratedRegex(@"\brepeat(while|until)?\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Repeat();

    [GeneratedRegex(@"\breturn\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Return();

    [GeneratedRegex(@"\bresultis\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Resultis();

    [GeneratedRegex(@"\bvalof\s*$", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex EndsInValof();

    // What is before a procedure on its line.
    [GeneratedRegex(@"^.*?\b(?=(let|and)\b)", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Header();

    [GeneratedRegex(@"[\[\]](?<tag>[A-Za-z0-9]*)", RegexOptions.CultureInvariant)]
    private static partial Regex Bracket();

    [GeneratedRegex(
        @"\b(let|and)\s+[A-Za-z0-9]+\s*\((?<names>[^)]*)\)",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Parameter();

    // An empty line, or brackets that close.
    [GeneratedRegex(@"^\s*(\][A-Za-z0-9]*\s*)*$", RegexOptions.CultureInvariant)]
    private static partial Regex NoCode();

    // What a line has that isn't code: strings, characters after a $, and a comment.
    [GeneratedRegex(@"""(?:\*.|[^""*])*""|\$.|//.*", RegexOptions.CultureInvariant)]
    private static partial Regex Quoted();
}
