// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Globalization;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  Reads which source line each word of code is for in the listing that the Alto's assembler writes with <c>/L</c>
///  (<i>Alto Subsystems</i>, October 1979, "ASM").
/// </summary>
/// <remarks>
///  <para>
///   Each source line is in it, after its number in its own file, the first word the line makes and that word's place,
///   in octal from 0. A file that <c>.GET</c> takes comes after the line that takes it, and one that <c>.GETNOLIST</c>
///   takes isn't there. The places are in one of three regions, which <c>.NREL</c>, <c>.SREL</c> and <c>.ZREL</c>
///   begin: the code, where a source starts, and two of statics, each with places of its own.
///  </para>
/// </remarks>
internal static partial class AltoAssemblyListing
{
    /// <summary>
    ///  Reads a listing.
    /// </summary>
    /// <param name="listing">The listing's text.</param>
    /// <param name="path">The source's path.</param>
    /// <param name="gets">
    ///  Gives the files a line takes, with the path of the file that the line is in, or null: each one's name, its
    ///  path, or null for one that isn't on the host, and its lines.
    /// </param>
    /// <returns>The lines' places, in order.</returns>
    /// <exception cref="IOException">A file doesn't read.</exception>
    internal static IReadOnlyList<BcplPlace> Read(
        string listing,
        string path,
        Func<string?, string, IEnumerable<(string Name, string? Path, string[] Text)>> gets)
    {
        Queue<Match> rows = new(listing.Split('\n').Select(row => Row().Match(row)).Where(row => row.Success));
        SortedDictionary<int, BcplPlace> places = [];
        bool isCode = true;
        int next = 0;
        foreach ((string text, int number, SourceLine? line, bool listed) in Lines(path, File.ReadAllLines(path), listed: true))
        {
            if (Region().Match(StringOrComment().Replace(text, "")) is { Success: true } region)
            {
                isCode = region.Groups["region"].Value.Equals("nrel", StringComparison.OrdinalIgnoreCase);
            }

            if (!listed)
            {
                // Code that isn't listed goes up to the next listed line. The listing doesn't say how many words the line
                // before it has, so all but that line's first, which are the data of a .TXT or a .BLK, count as this.
                if (isCode) { places.TryAdd(next, new(next, Line: null, Begins: false)); }
                continue;
            }

            if (!rows.TryDequeue(out Match? row) || int.Parse(row.Groups["line"].ValueSpan, CultureInfo.InvariantCulture) != number)
            {
                break;
            }

            // A line that makes nothing, as .BLK 0, has the place of the one after it.
            string place = row.Groups["place"].Value.Trim();
            if (!isCode || place.Length == 0) { continue; }
            int word = Convert.ToInt32(place, fromBase: 8);
            places[word] = new(word, line, Begins: true);
            next = word + 1;
        }

        return [.. places.Values];

        IEnumerable<(string Text, int Number, SourceLine? Line, bool Listed)> Lines(string? path, string[] lines, bool listed)
        {
            string? full = path is null ? null : Path.GetFullPath(path);
            foreach ((int index, string text) in lines.Index())
            {
                yield return (text, index + 1, full is null ? null : new SourceLine(full, index + 1), listed);
                bool inner = listed && !Unlisted().IsMatch(StringOrComment().Replace(text, ""));
                foreach ((_, string? gotten, string[] theirs) in gets(path, text))
                {
                    foreach (var line in Lines(gotten, theirs, inner)) { yield return line; }
                }
            }
        }
    }

    // The place, a value, the line's number and the line. The place is blank for a line that makes no word.
    [GeneratedRegex(@"^(?<place>[ 0-7]{6})[ 0-7]{8}(?<line> *[0-9]+)\t", RegexOptions.CultureInvariant)]
    private static partial Regex Row();

    [GeneratedRegex(@"(?<![\w.])\.(?<region>[nsz]rel)(?!\w)", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Region();

    [GeneratedRegex(@"(?<![\w.])\.getnolist(?!\w)", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Unlisted();

    [GeneratedRegex("\"[^\"]*\"|;.*$", RegexOptions.CultureInvariant)]
    private static partial Regex StringOrComment();
}
