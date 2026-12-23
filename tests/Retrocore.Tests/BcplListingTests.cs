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
        + "\nlet Main() be\n// frame size is 10 words (10+0)\n"
        + " 55001\t       17\tsta X   1,P\t   (TEMP1) of last frame is the return address\n"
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
                new BcplPlace(1, new SourceLine(code, 1), Begins: true),
                new BcplPlace(5, new SourceLine(code, 3), Begins: true),
                new BcplPlace(15, new SourceLine(main, 4), Begins: true),
                new BcplPlace(19, new SourceLine(main, 7), Begins: true),
                new BcplPlace(24, new SourceLine(main, 8), Begins: true),
                new BcplPlace(28, new SourceLine(main, 9), Begins: true));

            // The same file from the pack, so its lines have nowhere to be.
            BcplListing.Read(Listing, BcplListing.Lines(main, OnPack)).Select(place => place.Line?.Line)
                .Should().Equal(null, null, 4, 7, 8, 9);

            // A file that is got again, as by itself, is passed over.
            File.AppendAllText(code, "get \"code.d\"\n");
            BcplListing.Lines(main, Gets).Should().HaveCount(9 + 5);

            IEnumerable<(string Name, string? Path, string[] Text)> OnPack(string? path, string line) =>
                Gets(path, line).Select(file => (file.Name, (string?)null, file.Text));

            IEnumerable<(string Name, string? Path, string[] Text)> Gets(string? path, string line) =>
                line.StartsWith("get ", StringComparison.Ordinal) ? [("code.d", code, File.ReadAllLines(code))] : [];
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A loop's test and a switch's choice are their own lines', a return the closing bracket's, and a line that is in
    ///  a branch that wasn't compiled too is the one in the branch that was.
    /// </summary>
    [TestMethod]
    public void KnowsWhoseTheCodeWithoutALineIs()
    {
        // A | is a tab.
        const string Branches = """
            BCPL.RUN 2.2 -- c.BT , c.BR = c.bcpl
             INT|     1|Get||LAB1
             EXT|     1|Ws
             INT|     2|Main||LAB23
            let Get(v) be
            // frame size is 10 words (10+0)
             55001|LAB     1|sta X   1,P|   (TEMP1) of last frame is the return address
            [
              Ws("same")
              4404|        5|jsr     .+4 |// load X with string pointer
              Ws("bar")
              4403|       14|jsr     .+3 |// load X with string pointer
              6366|       22|jsr    @366,Z|   (RETURN)
            let Main() be
            // frame size is 10 words (10+0)
             55001|       23|sta X   1,P|   (TEMP1) of last frame is the return address
            [
              compileif alto then [ Ws("no") ]
              compileif alto then
              Ws("x")
              4402|       27|jsr     .+2 |// load X with string pointer
              for i = 1 to 3 do
            176520|       34|subzl X X    |   (1)
               427|       36|jmp     .+27 |   (LAB65)
              [
                Ws("p")
              4402|LAB    37|jsr     .+2 |// load X with string pointer
                if i eq 2 then
             21004|       44|lda 0   4,P|   (i)
               413|       47|jmp     .+13 |   (LAB62)
                [
                  Ws("q")
              4402|       50|jsr     .+2 |// load X with string pointer
                  Ws("r")
              4402|       55|jsr     .+2 |// load X with string pointer
             21004|LAB    62|lda 0   4,P|   (i)
             21004|LAB    65|lda 0   4,P|   (i)
               747|       70|jmp     .-31 |   (LAB37)
              let n = 0
            176400|       71|sub X X    |   (0)
              while n ls 3 do
               411|       73|jmp     .+11 |   (LAB104)
              [
                n = n + 1
             21004|LAB    74|lda 0   4,P|   (n)
                Ws("s")
              4402|       77|jsr     .+2 |// load X with string pointer
             21004|LAB   104|lda 0   4,P|   (n)
               765|      107|jmp     .-13 |   (LAB74)
              6366|      110|jsr    @366,Z|   (RETURN)
            |// literals //
                 0|      111|       0| = Ws
            c.BR --    114 (76) WORDS
            """;

        const string Source = """
            external [ Ws; Main; Get ]
            manifest [ alto = false ]
            compiletest alto
            ifso [
            let Get(v) be
            [
              Ws("same")
              Ws("foo")
            ]
            ]
            ifnot [
            let Get(v) be
            [
              Ws("same")
              Ws("bar")
            ]
            ]
            let Main() be
            [
              compileif alto then [ Ws("no") ]
              compileif alto then
              [
                Ws("x")
                Ws("y")
              ]
              Ws("x")
              for i = 1 to 3 do
              [
                Ws("p")
                if i eq 2 then
                [
                  Ws("q")
                  Ws("r")
                ]
              ]
              let n = 0
              while n ls 3 do
              [
                n = n + 1
                Ws("s")
              ]
            ]
            """;

        Places(Branches, Source).Should().Equal(
            (0x01, 12, true),
            (0x05, 14, true),
            (0x0C, 15, true),
            (0x12, 16, true),
            (0x13, 18, true),
            (0x17, 26, true),
            (0x1C, 27, true),
            (0x1F, 29, true),
            (0x24, 30, true),
            (0x28, 32, true),
            (0x2D, 33, true),
            (0x32, 27, false),
            (0x39, 36, true),
            (0x3B, 37, true),
            (0x3C, 39, true),
            (0x3F, 40, true),
            (0x44, 37, false),
            (0x48, 42, true));

        // The jump at the end of a case goes through the far jump among the switch's words.
        const string Switch = """
             INT|     1|Pick||LAB107
            and Pick(n) = valof switchon n into
            // frame size is 10 words (10+0)
             55001|      107|sta X   1,P|   (TEMP1) of last frame is the return address
               426|      113|jmp     .+26 |   (LAB141)
            [
              case 1: resultis 10
             20431|LAB   114|lda 0   .+31 |   (#12)
               447|      115|jmp     .+31 |   (LAB164)(RESULT IN AC0)
            |// literals //
                14|      116|      14 | = #14
              case 2:
              [
                let inner(x) = x + 1
               410|LAB   121|jmp     .+10 |   (LAB131)
            // frame size is 7 words (7+0)
             55001|      122|sta X   1,P|   (TEMP1) of last frame is the return address
              6366|      130|jsr    @366,Z|   (RETURN)
                resultis inner(n)
             21004|LAB   131|lda 0   4,P|   (n)
             21004|LAB   141|lda 0   4,P|   (n)
              6355|      146|jsr    @355,Z| = LONGJUMP to LAB164
                24|      150|      24 | = #24
              6350|      155|jsr    @350,Z|   (BRANCH)// cases 2 thru 1
              6366|LAB   164|jsr    @366,Z|   (RETURN)
            """;

        const string SwitchSource = """
            external [ Pick ]
            and Pick(n) = valof switchon n into
            [
              case 1: resultis 10
              case 2:
              [
                let inner(x) = x + 1
                resultis inner(n)
              ]  // "]"
            ]

            and Next() be [ ]
            """;

        Places(Switch, SwitchSource).Should().Equal(
            (0x47, 2, true),
            (0x4C, 4, true),
            (0x51, 7, true),
            (0x59, 8, true),
            (0x61, 2, false),
            (0x66, 4, false),
            (0x68, 2, false),
            (0x74, 10, true));

        static IEnumerable<(int, int?, bool)> Places(string listing, string source)
        {
            IEnumerable<(string, SourceLine?)> lines = source.Split('\n')
                .Select((line, index) => (line, (SourceLine?)new SourceLine("/s.bcpl", index + 1)));

            return BcplListing.Read(listing.Replace('|', '\t'), lines)
                .Select(place => (place.Word, place.Line?.Line, place.Begins));
        }
    }
}
