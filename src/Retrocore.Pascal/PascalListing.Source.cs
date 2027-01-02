// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections;

namespace Retrocore.Pascal;

// The Compiler numbers every line it reads, and not all of them are the source's: at USES it reads the interface of each
// unit it takes from a library, before it lists the line that names the unit, and after an include directive it reads the
// other file. The source's lines after those have higher numbers in the listing.
public sealed partial class PascalListing
{
    // What it costs to pair a source line with one of another text, against one for lines of other texts between two of
    // the source's, however many they are.
    private const int OtherText = 2;

    // The most pairs of lines to compare, far past what Apple Pascal's Compiler can compile.
    private const int PairLimit = 1 << 25;

    /// <summary>
    ///  Gets the listing's number for each line of its source, which are the same until the Compiler reads something else,
    ///  such as a library unit's interface.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The lines are paired in order, so that few differ and there are few breaks between them. A source changed since it
    ///   was compiled can have lines whose text is not the listing's.
    ///  </para>
    /// </remarks>
    /// <param name="source">The source's lines.</param>
    /// <returns>The listing's line number, from 1, for each of the source's lines.</returns>
    public int[] LinesOf(IReadOnlyList<string> source)
    {
        ArgumentNullException.ThrowIfNull(source);
        int[] numbers = [.. Enumerable.Range(1, source.Count)];

        // The Compiler reads no more after the program's END, so the source can go on where the listing stops.
        if (Lines.LastOrDefault(line => !string.IsNullOrWhiteSpace(line.Text)) is not { } last) { return numbers; }
        int listed = last.Line;
        int count = source.Count;
        string end = last.Text.TrimEnd();
        while (count > 0 && !string.Equals(source[count - 1].TrimEnd(), end, StringComparison.OrdinalIgnoreCase))
        {
            count--;
        }

        if (count == 0) { count = source.Count; }
        int extra = listed - count;
        if (count == 0 || extra <= 0 || (long)count * (extra + 1) > PairLimit) { return numbers; }

        // Each text as a number; zero for a line that the listing leaves out, as {$L-} makes it, which can be any.
        Dictionary<string, int> texts = [with(StringComparer.OrdinalIgnoreCase)];
        int[] theirs = new int[listed];
        foreach (PascalListingLine line in Lines)
        {
            if (line.Line < 1 || line.Line > listed || theirs[line.Line - 1] != 0) { continue; }
            theirs[line.Line - 1] = TextNumber(line.Text);
        }

        int[] own = [.. source.Take(count).Select(TextNumber)];

        // The least cost of pairing the source from a line on with the listing from so many lines further on, and whether
        // it passes over the listing's line: after a line of the source, and after one passed over.
        int width = extra + 1;
        int[] costs = new int[width];
        int[] passing = new int[width];
        BitArray passes = new(count * width);
        BitArray passesOn = new(count * width);
        for (int skipped = 0; skipped < extra; skipped++) { costs[skipped] = 1; }

        for (int line = count - 1; line >= 0; line--)
        {
            for (int skipped = extra; skipped >= 0; skipped--)
            {
                int their = theirs[line + skipped];
                int pair = costs[skipped] + (their == 0 || their == own[line] ? 0 : OtherText);
                int pass = skipped < extra ? passing[skipped + 1] : int.MaxValue - 1;

                // Of two equal ways, the one that passes over lines sooner: those of an include follow its directive.
                int at = (line * width) + skipped;
                passes[at] = pass + 1 <= pair;
                passesOn[at] = pass <= pair;
                costs[skipped] = Math.Min(pair, pass + 1);
                passing[skipped] = Math.Min(pair, pass);
            }
        }

        int offset = 0;
        for (int line = 0; line < count; line++)
        {
            if (passes[(line * width) + offset])
            {
                do { offset++; }
                while (passesOn[(line * width) + offset]);
            }

            numbers[line] = line + offset + 1;
        }

        for (int line = count; line < numbers.Length; line++) { numbers[line] = line + offset + 1; }
        return numbers;

        int TextNumber(string text)
        {
            string trimmed = text.TrimEnd();
            if (!texts.TryGetValue(trimmed, out int number)) { texts.Add(trimmed, number = texts.Count + 1); }
            return number;
        }
    }
}
