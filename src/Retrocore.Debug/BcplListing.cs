// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  Reads where each source line's code is in the listing that the Alto's BCPL compiler writes with <c>/A</c>.
/// </summary>
/// <remarks>
///  <para>
///   The listing has the source lines as the compiler comes to them, without their numbers, and after a line the code
///   made for it: the instruction, a label or nothing, and the word's place in the file's code, in octal from 1. A line
///   without code can be left out, and the lines of a file that a source gets are among the source's. So each line is
///   looked for in the source as the compiler reads it, after the one before.
///  </para>
/// </remarks>
internal static partial class BcplListing
{
    /// <summary>
    ///  Gives a source's lines as the compiler reads them, a file's that it gets after the line that gets it.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <param name="gets">Gives the paths of the files a line gets, those on the host only.</param>
    /// <returns>The lines, each with where it is.</returns>
    /// <exception cref="IOException">A file doesn't read.</exception>
    internal static IEnumerable<(string Text, SourceLine Line)> Lines(
        string path,
        Func<string, string, IEnumerable<string>> gets)
    {
        return Lines(path, gets, []);
    }

    /// <summary>
    ///  Reads a listing.
    /// </summary>
    /// <param name="listing">The listing's text.</param>
    /// <param name="source">The source's lines as the compiler reads them.</param>
    /// <returns>Where the code of each line begins, as a word of the file's code from 1, in order.</returns>
    internal static IReadOnlyList<(int Word, SourceLine Line)> Read(
        string listing,
        IEnumerable<(string Text, SourceLine Line)> source)
    {
        List<(int Word, SourceLine Line)> places = [];
        (string Text, SourceLine Line)[] lines = [.. source.Select(line => (line.Text.TrimEnd(), line.Line))];
        int next = 0;
        SourceLine? reading = null;
        foreach (string listed in listing.Split('\n'))
        {
            string text = listed.TrimEnd();
            if (text.Length == 0) { continue; }
            if (Code().Match(text) is { Success: true } code)
            {
                if (reading is { } line)
                {
                    places.Add((Convert.ToInt32(code.Groups["word"].Value, fromBase: 8), line));
                }

                reading = null;
            }
            else if (Array.FindIndex(lines, next, line => line.Text == text) is >= 0 and int found)
            {
                reading = lines[found].Line;
                next = found + 1;
            }
        }

        return places;
    }

    private static IEnumerable<(string Text, SourceLine Line)> Lines(
        string path,
        Func<string, string, IEnumerable<string>> gets,
        HashSet<string> within)
    {
        // A file that gets itself would go on for good.
        string full = Path.GetFullPath(path);
        if (!within.Add(full)) { yield break; }
        foreach ((int index, string text) in File.ReadAllLines(path).Index())
        {
            yield return (text, new(full, index + 1));
            foreach ((string Text, SourceLine Line) line in gets(path, text).SelectMany(file => Lines(file, gets, within)))
            {
                yield return line;
            }
        }

        within.Remove(full);
    }

    [GeneratedRegex(@"^ *[0-7]{1,6}\t(LAB)? +(?<word>[0-7]{1,6})\t", RegexOptions.CultureInvariant)]
    private static partial Regex Code();
}
