// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  Reads which source line each word of code is for in the listing that the Alto's BCPL compiler writes with
///  <c>/A</c>.
/// </summary>
/// <remarks>
///  <para>
///   The listing has the source lines as the compiler comes to them, without their numbers, and after a line the code
///   made for it: each word's label if it has one, and its place in the file's code, in octal from 1. The lines of a
///   file that a source gets are among the source's. A line without code can be left out, and so are those that
///   conditional compilation skips. So each line is looked for in the source as the compiler reads it, after the one
///   before.
///  </para>
///  <para>
///   What the compiler makes at the end of a loop or a switch comes after the last line in it, with no line of its own:
///   a loop's step and test, and a switch's choice of a case. The label the test or the choice begins at tells whose it
///   is, the line that jumps there. A step, or the test of a repeat, that nothing jumps to stays the last line's. A
///   procedure's return is the closing bracket's, where that has a line.
///  </para>
/// </remarks>
internal static partial class BcplListing
{
    /// <summary>
    ///  Gives a source's lines as the compiler reads them, a file's that it gets after the line that gets it. The
    ///  compiler passes over a file it got before.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <param name="gets">
    ///  Gives the files a line gets, with the path of the file that the line is in, or null: each one's name, its path,
    ///  or null for one that isn't on the host, and its lines.
    /// </param>
    /// <returns>The lines, each with where it is, or null in a file that isn't on the host.</returns>
    /// <exception cref="IOException">A file doesn't read.</exception>
    internal static IEnumerable<(string Text, SourceLine? Line)> Lines(
        string path,
        Func<string?, string, IEnumerable<(string Name, string? Path, string[] Text)>> gets)
    {
        HashSet<string> seen = [with(StringComparer.OrdinalIgnoreCase)];
        return Lines(Path.GetFileName(path), path, File.ReadAllLines(path));

        IEnumerable<(string Text, SourceLine? Line)> Lines(string name, string? path, string[] text)
        {
            if (!seen.Add(name)) { yield break; }
            string? full = path is null ? null : Path.GetFullPath(path);
            foreach ((int index, string line) in text.Index())
            {
                yield return (line, full is null ? null : new SourceLine(full, index + 1));
                foreach ((string Name, string? Path, string[] Text) file in gets(path, line))
                {
                    foreach ((string Text, SourceLine? Line) inner in Lines(file.Name, file.Path, file.Text))
                    {
                        yield return inner;
                    }
                }
            }
        }
    }

    /// <summary>
    ///  Reads a listing.
    /// </summary>
    /// <param name="listing">The listing's text.</param>
    /// <param name="source">The source's lines as the compiler reads them.</param>
    /// <returns>The places, in order: a file's code from 1, up to the next place, is for one line.</returns>
    internal static IReadOnlyList<BcplPlace> Read(string listing, IEnumerable<(string Text, SourceLine? Line)> source)
    {
        (string Text, SourceLine? Line)[] lines = [.. source.Select(line => (line.Text.TrimEnd(), line.Line))];
        List<(int Line, List<BcplListingWord> Words)> blocks = Blocks(listing, lines);

        // The first line that jumps to each label, and to each place.
        Dictionary<string, int> jumps = [];
        Dictionary<int, int> through = [];
        for (int block = 0; block < blocks.Count; block++)
        {
            foreach (BcplListingWord word in blocks[block].Words)
            {
                if (word.JumpsTo is { } label) { jumps.TryAdd(label, block); }
                if (word.JumpsThrough is { } place) { through.TryAdd(place, block); }
            }
        }

        List<BcplPlace> places = [];
        Stack<int> procedures = [];
        for (int block = 0; block < blocks.Count; block++)
        {
            (int own, List<BcplListingWord> words) = blocks[block];
            int current = own;
            for (int index = 0; index < words.Count; index++)
            {
                BcplListingWord word = words[index];
                if (index != 0 && word.Label is { } label && From(label) is { } from)
                {
                    current = Owner(words, index, from) ?? current;
                }

                if (word.Enters) { procedures.Push(own); }
                bool begins = index == 0;
                int line = current;
                if (word.FarJump && through.TryGetValue(word.Place, out int jumping))
                {
                    line = blocks[jumping].Line;
                }
                else if (word.Returns
                    && procedures.TryPop(out int procedure)
                    && Closing(lines, procedure, own) is { } closing)
                {
                    line = current = closing;
                    begins = true;
                }

                SourceLine? place = lines[line].Line;
                if (begins || place != places[^1].Line) { places.Add(new(word.Place, place, begins)); }
            }

            // The line before this one that jumps to a label.
            int? From(string label) =>
                jumps.TryGetValue(label, out int from) && from < block ? blocks[from].Line : null;

            // Whose the code at a label inside a line's is. What jumps there is a loop or a switch, or something that
            // ends here in one, whose own label is further on. A repeat's test has none, but its line is still to come.
            // The use of a valof's value has the resultis before it. With none of these the code stays the line's.
            int? Owner(List<BcplListingWord> words, int index, int from)
            {
                foreach (BcplListingWord word in words[index..])
                {
                    if (word.Label is { } label && From(label) is { } line && Loop().IsMatch(lines[line].Text))
                    {
                        return line;
                    }
                }

                int next = block + 1 < blocks.Count ? blocks[block + 1].Line : lines.Length;
                int repeat = Array.FindIndex(lines, own, next - own, line => Repeat().IsMatch(line.Text));
                if (repeat >= 0) { return repeat; }
                int valof = Resultis().IsMatch(lines[from].Text)
                    ? Array.FindLastIndex(lines, from, line => Valof().IsMatch(line.Text))
                    : -1;

                return valof < 0 ? null : valof;
            }
        }

        return places;
    }

    // The listing's code by the source line, an index, it is after.
    private static List<(int Line, List<BcplListingWord> Words)> Blocks(
        string listing,
        (string Text, SourceLine? Line)[] lines)
    {
        HashSet<string> known = [.. lines.Select(line => line.Text)];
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
        List<(int Line, List<BcplListingWord> Words)> blocks = [];
        int next = 0;
        int text = 0;
        int? reading = null;
        foreach ((string? line, BcplListingWord? word) in listed)
        {
            if (line is not null)
            {
                if (Find(lines, next, texts[text..]) is { } found)
                {
                    reading = found;
                    next = found + 1;
                }

                text++;
            }
            else if (word is not null && reading is { } at)
            {
                // For a procedure that begins on the first line of a file, the listing has the line that gets the file.
                if (at + 1 < lines.Length
                    && lines[at + 1].Line?.Path != lines[at].Line?.Path
                    && Get().IsMatch(lines[at].Text))
                {
                    next = ++at + 1;
                }

                blocks.Add((at, [word]));
                reading = null;
            }
            else if (word is not null && blocks.Count != 0)
            {
                blocks[^1].Words.Add(word);
            }
        }

        return blocks;
    }

    // The next source line with the first of the listed texts. Where conditional compilation can have skipped lines, it
    // is the one after which the source goes on the longest as the listing does.
    private static int? Find((string Text, SourceLine? Line)[] lines, int next, string[] listed)
    {
        int first = Array.FindIndex(lines, next, line => line.Text == listed[0]);
        if (first < 0) { return null; }
        int best = 0;
        int found = first;
        bool conditional = lines[Math.Max(0, next - 1)..first].Any(line => Conditional().IsMatch(line.Text));
        for (int at = first; conditional && at >= 0;)
        {
            int same = Same(at);
            if (same > best) { (best, found) = (same, at); }
            at = Array.FindIndex(lines, at + 1, line => line.Text == listed[0]);
        }

        return found;

        // How many listed lines are the source's from a line on, but for those that make no code.
        int Same(int at)
        {
            int count = 0;
            for (; at < lines.Length && count < listed.Length; at++)
            {
                if (lines[at].Text == listed[count]) { count++; }
                else if (!NoCode().IsMatch(lines[at].Text)) { break; }
            }

            return count;
        }
    }

    // The line of the bracket that closes a procedure, where it is after the last line with code.
    private static int? Closing((string Text, SourceLine? Line)[] lines, int procedure, int last)
    {
        int depth = 0;
        for (int at = procedure; at < lines.Length; at++)
        {
            string text = lines[at].Text;
            if (at > last && depth <= 0 && !NoCode().IsMatch(text)) { return null; }
            foreach (char bracket in Quoted().Replace(text, ""))
            {
                depth += bracket switch { '[' => 1, ']' => -1, _ => 0 };
                if (bracket == ']' && depth <= 0) { return depth == 0 && at > last ? at : null; }
            }
        }

        return null;
    }

    // A line with a loop or a switch, whose end has code. A comment can't be told from // in a string, which is as
    // rare.
    [GeneratedRegex(@"^(?:(?!//).)*\b(for|while|until|switchon)\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Loop();

    [GeneratedRegex(@"^(?:(?!//).)*\bcompile(if|test)\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Conditional();

    [GeneratedRegex(@"^(?:(?!//).)*\bget\s*""", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Get();

    // An empty line, a comment, or brackets that close.
    [GeneratedRegex(@"^\s*(\]\s*)*(//.*)?$", RegexOptions.CultureInvariant)]
    private static partial Regex NoCode();

    // What a line has that isn't code: strings, characters after a $, and a comment.
    [GeneratedRegex(@"""(?:\*.|[^""*])*""|\$.|//.*", RegexOptions.CultureInvariant)]
    private static partial Regex Quoted();

    [GeneratedRegex(@"^(?:(?!//).)*\brepeat(while|until)?\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Repeat();

    [GeneratedRegex(@"^(?:(?!//).)*\bresultis\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Resultis();

    [GeneratedRegex(@"^(?:(?!//).)*\bvalof\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Valof();
}
