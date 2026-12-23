// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Tests for <see cref="BcplListing"/>, with a listing as the Alto's compiler writes one.
/// </summary>
[TestClass]
public class BcplListingTests
{
    // The compiler's output for main.bcpl below, without some of the code between.
    private const string Listing = "BCPL.RUN 2.2 -- main.BT , main.BR = main.bcpl\n code.d INT\t     1\tOther\t\tLAB1\n EXT\t     1\tWs\n"
        + "\nget \"code.d\"\n// frame size is 10 words (10+0)\n"
        + " 55001\t        1\tsta X   1,P\t   (TEMP1) of last frame is the return address\n"
        + "  6370\t        2\tjsr    @370,Z\t   (GETNEWFRAME)\n"
        + "\n[\n\n  Ws(\"a\")\n\n  4402\t        5\tjsr     .+2 \t// load X with string pointer\n   541\t        6\t     541\t\n"
        + "\nlet Main() be\n// frame size is 10 words (10+0)\n 55001\t       17\tsta X   1,P\t   (TEMP1)\n"
        + "\n[\n\n  Ws(\"a\")\n\n  4402\t       23\tjsr     .+2 \t// load X\n"
        + "\n  Ws(\"a\")\n\n  4402\tLAB    30\tjsr     .+2 \t// load X\n  6366\t       34\tjsr    @366,Z\t   (RETURN)\n"
        + "\n\t// literals //\n\n     0\t       35\t       0\t = Ws\n\nmain.BR --     36 (30) WORDS\n";

    /// <summary>
    ///  Each line with code has its place, those of a file that is got too, and a line that is there again its own.
    /// </summary>
    [TestMethod]
    public void FindsEachLinesCode()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-listing-").FullName;
        try
        {
            string main = Path.Join(folder, "main.bcpl");
            string code = Path.Join(folder, "code.d");
            File.WriteAllText(main, """
                // Main
                external [ Ws; Main; Other ]
                get "code.d"
                let Main() be
                [
                  // Ws("a")
                  Ws("a")
                  Ws("a")
                ]
                """);

            File.WriteAllText(code, "let Other() be\n[\n  Ws(\"a\")\n]\n");

            BcplListing.Read(Listing, BcplListing.Lines(main, Gets)).Should().Equal(
                (1, new SourceLine(main, 3)),
                (5, new SourceLine(code, 3)),
                (15, new SourceLine(main, 4)),
                (19, new SourceLine(main, 7)),
                (24, new SourceLine(main, 8)));

            // A file that gets itself is read once.
            File.AppendAllText(code, "get \"code.d\"\n");
            BcplListing.Lines(main, Gets).Should().HaveCount(9 + 5);

            IEnumerable<string> Gets(string path, string line) =>
                line.StartsWith("get ", StringComparison.Ordinal) ? [Path.Join(folder, "code.d")] : [];
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
