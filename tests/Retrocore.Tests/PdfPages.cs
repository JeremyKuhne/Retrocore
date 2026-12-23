// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.IO.Compression;
using System.Text;
using System.Text.RegularExpressions;

namespace Retrocore.Tests;

/// <summary>
///  Reads back the pages of a PDF document as <see cref="Machines.Devices.PdfPageWriter"/> writes them, through its
///  cross-reference tables as a viewer does.
/// </summary>
internal static partial class PdfPages
{
    /// <summary>
    ///  Reads a document's pages.
    /// </summary>
    /// <param name="document">The document.</param>
    /// <returns>Each page's paper size in points, and its image: rows from the top, 1 for black.</returns>
    public static List<(string Paper, int Width, int Height, byte[] Dots)> Read(ReadOnlySpan<byte> document)
    {
        byte[] bytes = document.ToArray();
        string text = Encoding.Latin1.GetString(bytes);
        text.Should().StartWith("%PDF-1.4\n").And.EndWith("%%EOF\n");

        // The last table is read first, so the newest place of an object counts.
        Dictionary<int, int> places = [];
        int table = Number(text, text.LastIndexOf("startxref\n", StringComparison.Ordinal) + 10);
        int root = 0;
        while (true)
        {
            Match sections = Table().Match(text, table);
            (sections.Success && sections.Index == table).Should().BeTrue("a table is where the file says");
            string[] lines = sections.Groups["entries"].Value.Split('\n', StringSplitOptions.RemoveEmptyEntries);
            int number = 0;
            foreach (string line in lines)
            {
                if (line.Length != 19)
                {
                    number = Number(line, 0);
                    continue;
                }

                if (line[17] == 'n')
                {
                    places.TryAdd(number, Number(line, 0));
                }

                number++;
            }

            string trailer = sections.Groups["trailer"].Value;
            root = Reference(trailer, "/Root");
            int previous = trailer.IndexOf("/Prev ", StringComparison.Ordinal);
            if (previous < 0)
            {
                break;
            }

            table = Number(trailer, previous + 6);
        }

        string pages = Object(Reference(Object(root), "/Pages"));
        MatchCollection kids = ObjectReference().Matches(pages[pages.IndexOf('[')..]);
        Number(pages, pages.IndexOf("/Count ", StringComparison.Ordinal) + 7).Should().Be(kids.Count);

        List<(string Paper, int Width, int Height, byte[] Dots)> result = [];
        foreach (Match kid in kids)
        {
            string page = Object(int.Parse(kid.Groups[1].Value, CultureInfo.InvariantCulture));
            int image = Reference(page, "/Page ");
            string dictionary = Object(image);
            int start = places[image] + dictionary.IndexOf("stream\n", StringComparison.Ordinal) + 7;
            using MemoryStream packed = new(bytes, start, Value(dictionary, "/Length "));
            using ZLibStream unpacked = new(packed, CompressionMode.Decompress);
            using MemoryStream dots = new();
            unpacked.CopyTo(dots);
            string paper = MediaBox().Match(page).Groups[1].Value;
            result.Add((paper, Value(dictionary, "/Width "), Value(dictionary, "/Height "), dots.ToArray()));
        }

        return result;

        string Object(int number)
        {
            int place = places[number];
            string heading = $"{number} 0 obj\n";
            text.AsSpan(place, heading.Length).ToString().Should().Be(heading);
            return text[place..text.IndexOf("endobj", place, StringComparison.Ordinal)];
        }

        static int Value(string dictionary, string key) =>
            Number(dictionary, dictionary.IndexOf(key, StringComparison.Ordinal) + key.Length);

        static int Reference(string dictionary, string key) =>
            Number(dictionary, dictionary.LastIndexOf(key, StringComparison.Ordinal) + key.Length);

        static int Number(string text, int start) =>
            int.Parse(Digits().Match(text, start).Value, CultureInfo.InvariantCulture);
    }

    [GeneratedRegex(@"xref\n(?<entries>(\d+ \d+\n|\d{10} \d{5} [nf] \n)+)trailer\n<<(?<trailer>[^>]*)>>\n")]
    private static partial Regex Table();

    [GeneratedRegex(@"(\d+) 0 R")]
    private static partial Regex ObjectReference();

    [GeneratedRegex(@"/MediaBox \[0 0 ([^\]]*)\]")]
    private static partial Regex MediaBox();

    [GeneratedRegex(@"\d+")]
    private static partial Regex Digits();
}
