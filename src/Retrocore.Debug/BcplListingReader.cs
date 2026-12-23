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
    ///  Gives the places.
    /// </summary>
    /// <returns>The places, in order.</returns>
    internal IReadOnlyList<BcplPlace> Places()
    {
        List<(BcplListingWord Word, int Line, bool Begins)> all = [];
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
                if (word.Returns
                    && returns-- <= 0
                    && procedures.TryPop(out int procedure)
                    && Closing(procedure, own) is { } closing)
                {
                    current = closing;
                    begins = true;
                }

                all.Add((word, current, begins));
            }
        }

        // A far jump is the line's that goes through it.
        Dictionary<int, int> through = [];
        foreach ((BcplListingWord word, int line, _) in all)
        {
            if (word.JumpsThrough is { } place) { through.TryAdd(place, line); }
        }

        List<BcplPlace> places = [];
        foreach ((BcplListingWord word, int line, bool begins) in all)
        {
            int own = word.FarJump ? through.GetValueOrDefault(word.Place, line) : line;
            SourceLine? place = _lines[own].Line;
            if (begins || place != places[^1].Line) { places.Add(new(word.Place, place, begins)); }
        }

        return places;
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

        string[] texts = [.. listed.Select(entry => entry.Text).OfType<string>()];
        int next = 0;
        int text = 0;
        int? reading = null;
        foreach ((string? line, BcplListingWord? word) in listed)
        {
            if (line is not null)
            {
                if (Find(next, texts[text..]) is { } found)
                {
                    reading = found;
                    next = found + 1;
                }

                text++;
            }
            else if (word is not null && reading is { } at)
            {
                // For a procedure that begins on the first line of a file, the listing has the line that gets the file.
                if (at + 1 < _lines.Length
                    && _lines[at + 1].Line?.Path != _lines[at].Line?.Path
                    && Get().IsMatch(_lines[at].Text))
                {
                    next = ++at + 1;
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

    // The next source line with the first of the listed texts. Where conditional compilation can have skipped lines, it
    // is the one after which the source goes on the longest as the listing does.
    private int? Find(int next, string[] listed)
    {
        int first = Array.FindIndex(_lines, next, line => line.Text == listed[0]);
        if (first < 0) { return null; }
        int best = 0;
        int found = first;
        bool conditional = _code[Math.Max(0, next - 1)..first].Any(Conditional().IsMatch);
        for (int at = first; conditional && at >= 0;)
        {
            int same = Same(at);
            if (same > best) { (best, found) = (same, at); }
            at = Array.FindIndex(_lines, at + 1, line => line.Text == listed[0]);
        }

        return found;

        // How many listed lines are the source's from a line on, but for those that make no code and the branches of
        // conditional compilation that aren't listed. A source that ends where the listing does counts one more, to go
        // before a line further up.
        int Same(int at)
        {
            int count = 0;
            int? skip = null;
            while (at < _lines.Length)
            {
                if (count < listed.Length && _lines[at].Text == listed[count])
                {
                    count++;
                    if (!Conditional().IsMatch(_code[at])) { skip = null; }
                }
                else if (!NoCode().IsMatch(_code[at]) && !Conditional().IsMatch(_code[at]))
                {
                    if (skip is not { } to) { return count; }
                    at = to;
                    skip = null;
                    continue;
                }

                if (Conditional().IsMatch(_code[at])) { skip = Skipped(at); }
                at++;
            }

            return count == listed.Length ? count + 1 : count;
        }
    }

    // Where the source goes on after the branch that a line of conditional compilation begins: at the line of the
    // bracket that closes it, or after its one line. Null when the branch is on the line itself.
    private int? Skipped(int line)
    {
        Stack<(int Line, string Before, string Tag)> open = [];
        Match word = Conditional().Matches(_code[line])[^1];
        string text = _code[line][(word.Index + word.Length)..];
        for (int at = line; at < _lines.Length; at++)
        {
            if (at != line) { text = _code[at]; }
            if (Brackets(open, at, text) is true) { return at == line ? null : at; }
            if (at > line && open.Count == 0) { return at + 1; }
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
            if (at > last && open.Count == 0 && !NoCode().IsMatch(_code[at])) { return null; }
            string text = at == procedure ? Header().Replace(_code[at], "") : _code[at];
            bool? closed = Brackets(open, at, text);
            if (closed is null) { return null; }
            if (closed is true) { return at > last ? at : null; }
        }

        return null;
    }

    // The line of the valof that a resultis is in.
    private int? Valof(int procedure, int resultis)
    {
        Stack<(int Line, string Before, string Tag)> open = [];
        for (int at = procedure; at < resultis; at++) { Brackets(open, at, _code[at]); }
        Match word = Resultis().Match(_code[resultis]);
        Brackets(open, resultis, word.Success ? _code[resultis][..word.Index] : _code[resultis]);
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
    // all up to the one that opens with it.
    private static bool? Brackets(Stack<(int Line, string Before, string Tag)> open, int line, string text)
    {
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
            if (open.Count == 0) { return true; }
        }

        return false;
    }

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

    // An empty line, or brackets that close.
    [GeneratedRegex(@"^\s*(\][A-Za-z0-9]*\s*)*$", RegexOptions.CultureInvariant)]
    private static partial Regex NoCode();

    // What a line has that isn't code: strings, characters after a $, and a comment.
    [GeneratedRegex(@"""(?:\*.|[^""*])*""|\$.|//.*", RegexOptions.CultureInvariant)]
    private static partial Regex Quoted();
}
