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

            BcplListing.Read(Listing, BcplListing.Lines(main, Gets)).Places.Should().Equal(
                new BcplPlace(1, new SourceLine(code, 1), Begins: true),
                new BcplPlace(5, new SourceLine(code, 3), Begins: true),
                new BcplPlace(15, new SourceLine(main, 4), Begins: true),
                new BcplPlace(19, new SourceLine(main, 7), Begins: true),
                new BcplPlace(24, new SourceLine(main, 8), Begins: true),
                new BcplPlace(28, new SourceLine(main, 9), Begins: true));

            // The same file from the pack, so its lines have nowhere to be.
            BcplListing.Read(Listing, BcplListing.Lines(main, OnPack)).Places.Select(place => place.Line?.Line)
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

        const string Repeats = """
            BCPL.RUN 2.2 -- c.BT , c.BR = c.bcpl
             INT|     1|Main||LAB1
             INT|     2|Odd||LAB116
             EXT|     2|Ws
            let Main() be
            // frame size is 11 words (11+0)
             55001|LAB     1|sta X   1,P|   (TEMP1) of last frame is the return address
            [
              let n = 0
            176400|        5|sub X X    |   (0)
              [
                n = n + 1
             21004|LAB     7|lda 0   4,P|   (n)
                Ws("a")
              4402|       12|jsr     .+2 |// load X with string pointer
               765|       22|jmp     .-13 |   (LAB7)
              [
                n = n - 1
             21004|LAB    23|lda 0   4,P|   (n)
                if n eq 2 loop
             21004|       27|lda 0   4,P|   (n)
               402|       32|jmp     .+2 |   (LAB34)
               406|       33|jmp     .+6 |   (LAB41)
                Ws("b")
              4402|LAB    34|jsr     .+2 |// load X with string pointer
             21004|LAB    41|lda 0   4,P|   (n)
               760|       43|jmp     .-20 |   (LAB23)
              [
                n = n + 1
             21004|LAB    44|lda 0   4,P|   (n)
                if n gr 3 break
             21004|       47|lda 0   4,P|   (n)
               402|       52|jmp     .+2 |   (LAB54)
               407|       53|jmp     .+7 |   (LAB62)
                Ws("c")
              4402|LAB    54|jsr     .+2 |// load X with string pointer
               763|       61|jmp     .-15 |   (LAB44)
              [
                if n eq 3 then
             21004|LAB    62|lda 0   4,P|   (n)
               411|       65|jmp     .+11 |   (LAB76)
                [
                  n = n + 1
             21004|       66|lda 0   4,P|   (n)
                  Ws("d")
              4402|       71|jsr     .+2 |// load X with string pointer
             21004|LAB    76|lda 0   4,P|   (n)
               761|      101|jmp     .-17 |   (LAB62)
              if n eq 6 then
             21004|      102|lda 0   4,P|   (n)
               410|      105|jmp     .+10 |   (LAB115)
              [
                let m = n
             35004|      106|lda X   4,P|   (n)
                Ws("e")
              4402|      110|jsr     .+2 |// load X with string pointer
              manifest [ last = 1 ]
              6366|LAB   115|jsr    @366,Z|   (RETURN)
            and Odd(n) = valof
            // frame size is 12 words (12+0)
             55001|      116|sta X   1,P|   (TEMP1) of last frame is the return address
            [
              let x = valof
              [
                if n gr 3 then
             21004|      122|lda 0   4,P|   (n)
               405|      125|jmp     .+5 |   (LAB132)
                  resultis 4
             20442|      126|lda 0   .+42 |   (#4)
               405|      127|jmp     .+5 |   (LAB134)(RESULT IN AC0)
            |// literals //
                 0|      130|       0| = Ws
                resultis 5
             20434|LAB   132|lda 0   .+34 |   (#5)
               401|      133|jmp     .+1 |   (LAB134)(RESULT IN AC0)
             41005|LAB   134|sta 0   5,P|   (x)
              for i = 1 to 3 do [ Ws("f")
            176520|      135|subzl X X    |   (1)
               416|      137|jmp     .+16 |   (LAB155)
              4402|LAB   140|jsr     .+2 |// load X with string pointer
                Ws("g") ]
              4402|      145|jsr     .+2 |// load X with string pointer
             21006|LAB   155|lda 0   6,P|   (i)
               760|      160|jmp     .-20 |   (LAB140)
              resultis x + 1
             21005|      161|lda 0   5,P|   (x)
               402|      163|jmp     .+2 |   (LAB165)(RESULT IN AC0)
            |// literals //
                 2|      164|       2| = #2
              6366|LAB   165|jsr    @366,Z|   (RETURN)
            |// literals //
                 5|      166|       5| = #5
            c.BR --    171 (121) WORDS
            """;

        const string RepeatsSource = """
            external [ Ws; Main; Odd ]
            let Main() be
            [
              let n = 0
              [
                n = n + 1
                Ws("a")
              ] repeatuntil n gr 3
              [
                n = n - 1
                if n eq 2 loop
                Ws("b")
              ]
              repeatwhile n gr 0
              [
                n = n + 1
                if n gr 3 break
                Ws("c")
              ] repeat
              [
                if n eq 3 then
                [
                  n = n + 1
                  Ws("d")
                ]
              ] repeatuntil n gr 5
              if n eq 6 then
              [
                let m = n
                Ws("e")
              ]
              manifest [ last = 1 ]
            ]
            and Odd(n) = valof
            [
              let x = valof
              [
                if n gr 3 then
                  resultis 4
                resultis 5
              ]
              for i = 1 to 3 do [ Ws("f")
                Ws("g") ]
              resultis x + 1
            ]
            """;

        // The loop statement and the if jump to the tests of the repeats on lines 14 and 26, and nothing to that on 8.
        Places(Repeats, RepeatsSource).Should().Equal(
            (0x01, 2, true),
            (0x05, 4, true),
            (0x07, 6, true),
            (0x0A, 7, true),
            (0x13, 10, true),
            (0x17, 11, true),
            (0x1C, 12, true),
            (0x21, 14, false),
            (0x24, 16, true),
            (0x27, 17, true),
            (0x2C, 18, true),
            (0x32, 21, true),
            (0x36, 23, true),
            (0x39, 24, true),
            (0x3E, 26, false),
            (0x42, 27, true),
            (0x46, 29, true),
            (0x48, 30, true),
            (0x4D, 33, true),
            (0x4E, 34, true),
            (0x52, 38, true),
            (0x56, 39, true),
            (0x5A, 40, true),
            (0x5C, 36, false),
            (0x5D, 42, true),
            (0x65, 43, true),
            (0x6D, 42, false),
            (0x71, 44, true),
            (0x75, 45, true));

        const string Nested = """
            BCPL.RUN 2.2 -- c.BT , c.BR = c.bcpl
             INT|     1|Main||LAB1
             INT|     2|Two||LAB134
             INT|     3|Three||LAB171
             EXT|     3|Ws
            let Main(a, b) be
            // frame size is 12 words (12+0)
             55001|LAB     1|sta X   1,P|   (TEMP1) of last frame is the return address
            [
              if a eq 0 return
             21004|        5|lda 0   4,P|   (a)
               402|        7|jmp     .+2 |   (LAB11)
              6366|       10|jsr    @366,Z|   (RETURN)
              Ws("a")
              4402|LAB    11|jsr     .+2 |// load X with string pointer
              for i = 1 to 3 do
            176520|       16|subzl X X    |   (1)
               420|       20|jmp     .+20 |   (LAB40)
              [
                [
                  if a loop
             35004|LAB    21|lda X   4,P|   (a)
               402|       23|jmp     .+2 |   (LAB25)
               406|       24|jmp     .+6 |   (LAB32)
                  Ws("b")
              4402|LAB    25|jsr     .+2 |// load X with string pointer
             35005|LAB    32|lda X   5,P|   (b)
               765|       34|jmp     .-13 |   (LAB21)
             21006|LAB    40|lda 0   6,P|   (i)
               756|       43|jmp     .-22 |   (LAB21)
              while a do
               431|       44|jmp     .+31 |   (LAB75)
              [
                let x = valof
                [
                  let y = valof [ if b resultis 1
             35005|LAB    45|lda X   5,P|   (b)
               403|       47|jmp     .+3 |   (LAB52)
               403|       51|jmp     .+3 |   (LAB54)(RESULT IN AC0)
                    resultis 2 ]
             20516|LAB    52|lda 0   .+116 |   (#2)
               401|       53|jmp     .+1 |   (LAB54)(RESULT IN AC0)
             41006|LAB    54|sta 0   6,P|   (y)
                  if y resultis 3
             35006|       55|lda X   6,P|   (y)
               403|       57|jmp     .+3 |   (LAB62)
               403|       61|jmp     .+3 |   (LAB64)(RESULT IN AC0)
                  resultis 4
             20514|LAB    62|lda 0   .+114 |   (#4)
               401|       63|jmp     .+1 |   (LAB64)(RESULT IN AC0)
             41006|LAB    64|sta 0   6,P|   (x)
                a = valof
                [
                  if b resultis 5
             35005|       65|lda X   5,P|   (b)
               403|       67|jmp     .+3 |   (LAB72)
               403|       71|jmp     .+3 |   (LAB74)(RESULT IN AC0)
                  resultis 6
             20523|LAB    72|lda 0   .+123 |   (#6)
               401|       73|jmp     .+1 |   (LAB74)(RESULT IN AC0)
             41004|LAB    74|sta 0   4,P|   (a)
             35004|LAB    75|lda X   4,P|   (a)
               746|       77|jmp     .-32 |   (LAB45)
              [
                if b then for j = 1 to 3 do
             35005|LAB   100|lda X   5,P|   (b)
               425|      102|jmp     .+25 |   (LAB127)
               416|      105|jmp     .+16 |   (LAB123)
                  Ws("wait for it")
              4407|LAB   106|jsr     .+7 |// load X with string pointer
             21006|LAB   123|lda 0   6,P|   (j)
               760|      126|jmp     .-20 |   (LAB106)
             35004|LAB   127|lda X   4,P|   (a)
               747|      131|jmp     .-31 |   (LAB100)
              6366|      132|jsr    @366,Z|   (RETURN)
            |// literals //
                 0|      133|       0| = Ws
            and Two(a) be
            // frame size is 12 words (12+0)
             55001|      134|sta X   1,P|   (TEMP1) of last frame is the return address
            [1
              for i = 1 to a do
            176520|      140|subzl X X    |   (1)
               417|      144|jmp     .+17 |   (LAB163)
              [2
                [
                  if i break
             35005|LAB   145|lda X   5,P|   (i)
               403|      147|jmp     .+3 |   (LAB152)
               410|      150|jmp     .+10 |   (LAB160)
            |// literals //
                 3|      151|       3| = #3
                  Ws("c")
              4402|LAB   152|jsr     .+2 |// load X with string pointer
               766|      157|jmp     .-12 |   (LAB145)
             21005|LAB   160|lda 0   5,P|   (i)
             21005|LAB   163|lda 0   5,P|   (i)
               757|      166|jmp     .-21 |   (LAB145)
              6366|      167|jsr    @366,Z|   (RETURN)
            |// literals //
                 2|      170|       2| = #2
            and Three(a) = valof
            // frame size is 11 words (11+0)
             55001|      171|sta X   1,P|   (TEMP1) of last frame is the return address
            [
              while a do
               413|      175|jmp     .+13 |   (LAB210)
            |// literals //
                 4|      176|       4| = #4
                if a eq 3 then
             21004|LAB   177|lda 0   4,P|   (a)
               406|      202|jmp     .+6 |   (LAB210)
                  Ws("d")
              4402|      203|jsr     .+2 |// load X with string pointer
             35004|LAB   210|lda X   4,P|   (a)
               765|      212|jmp     .-13 |   (LAB177)
              switchon a into
               434|      213|jmp     .+34 |   (LAB247)
            |// literals //
                 5|      214|       5| = #5
                case 1: for i = 1 to 3 do
            176520|LAB   216|subzl X X    |   (1)
               411|      220|jmp     .+11 |   (LAB231)
                  Ws("e")
              4402|LAB   221|jsr     .+2 |// load X with string pointer
             21005|LAB   231|lda 0   5,P|   (i)
               765|      234|jmp     .-13 |   (LAB221)
                  endcase
               425|      235|jmp     .+25 |   (LAB262)
                case 2:
                  if a then
             35004|LAB   236|lda X   4,P|   (a)
               406|      240|jmp     .+6 |   (LAB246)
                    Ws("f")
              4402|      241|jsr     .+2 |// load X with string pointer
               414|LAB   246|jmp     .+14 |   (LAB262)
             21004|LAB   247|lda 0   4,P|   (a)
               403|      250|jmp     .+3
            |// literals //
              6355|      251|jsr    @355,Z| = LONGJUMP to LAB262
              6351|      253|jsr    @351,Z|   (LOOKUP)2 cases
               401|      261|jmp     .+1 |   (LAB262)// default
              resultis 1
            102520|LAB   262|subzl 0 0    |   (1)
               401|      263|jmp     .+1 |   (LAB264)(RESULT IN AC0)
              6366|LAB   264|jsr    @366,Z|   (RETURN)
            c.BR --    265 (181) WORDS
            """;

        const string NestedSource = """
            external [ Ws; Main; Two; Three ]
            let Main(a, b) be
            [
              if a eq 0 return
              Ws("a")
              for i = 1 to 3 do
              [
                [
                  if a loop
                  Ws("b")
                ] repeatwhile b
              ]
              while a do
              [
                let x = valof
                [
                  let y = valof [ if b resultis 1
                    resultis 2 ]
                  if y resultis 3
                  resultis 4
                ]
                a = valof
                [
                  if b resultis 5
                  resultis 6
                ]
              ]
              [
                if b then for j = 1 to 3 do
                  Ws("wait for it")
              ] repeatwhile a
            ]
            and Two(a) be
            [1
              for i = 1 to a do
              [2
                [
                  if i break
                  Ws("c")
                ] repeat
              ]1
            and Three(a) = valof
            [
              while a do
                if a eq 3 then
                  Ws("d")
              switchon a into
              [
                case 1: for i = 1 to 3 do
                  Ws("e")
                  endcase
                case 2:
                  if a then
                    Ws("f")
              ]
              resultis 1
            ]
            """;

        // The test on line 11 comes before the step of the loop on line 6, and the break on 38 goes to the step of the loop
        // on line 35.
        Places(Nested, NestedSource).Should().Equal(
            (0x01, 2, true),
            (0x05, 4, true),
            (0x09, 5, true),
            (0x0E, 6, true),
            (0x11, 9, true),
            (0x15, 10, true),
            (0x1A, 11, false),
            (0x20, 6, false),
            (0x24, 13, true),
            (0x25, 17, true),
            (0x2A, 18, true),
            (0x2C, 17, false),
            (0x2D, 19, true),
            (0x32, 20, true),
            (0x34, 15, false),
            (0x35, 24, true),
            (0x3A, 25, true),
            (0x3C, 22, false),
            (0x3D, 13, false),
            (0x40, 29, true),
            (0x46, 30, true),
            (0x53, 29, false),
            (0x57, 31, false),
            (0x5A, 32, true),
            (0x5C, 33, true),
            (0x60, 35, true),
            (0x65, 38, true),
            (0x6A, 39, true),
            (0x70, 35, false),
            (0x77, 41, true),
            (0x79, 42, true),
            (0x7D, 44, true),
            (0x7F, 45, true),
            (0x83, 46, true),
            (0x88, 44, false),
            (0x8B, 47, true),
            (0x8E, 49, true),
            (0x91, 50, true),
            (0x99, 49, false),
            (0x9D, 51, true),
            (0x9E, 53, true),
            (0xA1, 54, true),
            (0xA6, 47, false),
            (0xB2, 56, true),
            (0xB4, 57, true));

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
            (0x52, 7, true),
            (0x59, 8, true),
            (0x61, 2, false),
            (0x66, 4, false),
            (0x68, 2, false),
            (0x74, 10, true));

        // The loop's far jump back is the loop's own, and the last Ws("b") is not the one that wasn't compiled. The
        // procedure after it has no brackets, so the one that closes the branch it is in isn't its.
        const string Far = """
            let Main() be
            // frame size is 10 words (10+0)
             55001|LAB     1|sta X   1,P|   (TEMP1) of last frame is the return address
              for i = 1 to 3 do
               570|        7|jmp     .+4 |   (LAB13)
              Ws("a")
              4414|LAB    10|jsr     .+14 |// load X with string pointer
              Ws("b")
              4414|       11|jsr     .+14 |// load X with string pointer
             21004|       12|lda 0   4,P|   (i)
             21004|LAB    13|lda 0   4,P|   (i)
               520|       14|jmp     .+3 |   (LAB10)
              6366|       15|jsr    @366,Z|   (RETURN)
            |// literals //
              6355|       17|jsr    @355,Z| = LONGJUMP to LAB10
            let Other() be Ws("c")
             55001|       21|sta X   1,P|   (TEMP1) of last frame is the return address
              6366|       25|jsr    @366,Z|   (RETURN)
            """;

        const string FarSource = """
            let Main() be
            [
              for i = 1 to 3 do
              [
              compiletest alto then [
              Ws("a")
              ] or [
              Ws("b")
              ]
              Ws("b")
              ]
            ]
            compileif alto then [
            let Other() be Ws("c")
            ]
            """;

        Places(Far, FarSource).Should().Equal(
            (1, 1, true),
            (7, 3, true),
            (8, 6, true),
            (9, 10, true),
            (11, 3, false),
            (13, 12, true),
            (15, 3, false),
            (17, 14, true));

        // Either branch can have the listed line, and what follows both tells.
        string either = """
            let Main() be
             55001|LAB     1|sta X   1,P|   (TEMP1) of last frame is the return address
              Init()
             64517|        5|JSRII  .+117 |   @(Init ) 0 args
              Run()
             64517|        7|JSRII  .+117 |   @(Run ) 0 args
              6366|       11|jsr    @366,Z|   (RETURN)
            """.ReplaceLineEndings("\n");

        const string First = """
            let Main() be
            [
              compiletest alto then [
              Init()
              ] or [
              Setup()
              Init()
              ]
              Run()
            ]
            """;

        const string Second = """
            let Main() be
            [
              compiletest alto
              ifso
              [
              Setup()
              Init()
              ]
              ifnot
              [
              Init()
              ]
              Run()
            ]
            """;

        const string Neither = """
            let Main() be
            [
              compileif alto then [
              compiletest dorado then [ Setup() ] or [ Run() ]
              Init()
              Run()
              ]
              compileif dorado then
              [
              Init()
              Setup()
              ]
              Init()
              Run()
            ]
            """;

        Places(either, First).Should().Equal((1, 1, true), (5, 4, true), (7, 9, true), (9, 10, true));
        Places(either, Second).Should().Equal((1, 1, true), (5, 11, true), (7, 13, true), (9, 14, true));
        Places(either.Replace("  Init()\n", "  compileif alto then [\n  Init()\n"), Neither).Should().Equal(
            (1, 1, true),
            (5, 13, true),
            (7, 14, true),
            (9, 15, true));

        const string Tests = """
            let Main() be
            [
              compiletest alto then [
              test n eq 0 then Init() or Run()
              ] or [
              test n eq 0 then Init() or Run()
              Run()
              ]
            ]
            """;

        Places(either.Replace("  Init()\n", "  test n eq 0 then Init() or Run()\n"), Tests).Should().Equal(
            (1, 1, true),
            (5, 6, true),
            (7, 7, true),
            (9, 9, true));

        const string OneLine = """
            let Main() be
            [
              compiletest alto then [
              Init()
              ] or [ Setup() ]
              compiletest dorado then [
              Init()
              ] or [
              Run()
              ]
              compileif dorado then [
              Init()
              ]
            ]
            """;

        Places(either, OneLine).Should().Equal((1, 1, true), (5, 4, true), (7, 9, true), (9, 14, true));

        const string OrOnLine = """
            let Main() be
            [
              compiletest alto then [
              Setup()
              ] or [
              Init()
              ]
              compiletest alto then [
              Init()
              Setup()
              ] or [ Run() ]
            ]
            """;

        Places(either.Replace("  Run()\n", "  ] or [ Run() ]\n"), OrOnLine).Should().Equal(
            (1, 1, true),
            (5, 6, true),
            (7, 11, true),
            (9, 12, true));

        const string TwoClose = """
            let Main() be
            [
              compiletest alto
              ifso [
              Setup()
              if n then [ Init() ] ]
              ifnot [
              if n then [ Init() ] ]
              Run()
            ]
            """;

        Places(either.Replace("  Init()\n", "  if n then [ Init() ] ]\n"), TwoClose).Should().Equal(
            (1, 1, true),
            (5, 8, true),
            (7, 9, true),
            (9, 10, true));

        // The brackets after a procedure without any are a block of the next statement's.
        const string Block = """
            let Main() be
             55001|LAB     1|sta X   1,P|   (TEMP1) of last frame is the return address
              let inner(x) = x + 1
             55001|        5|sta X   1,P|   (TEMP1) of last frame is the return address
              6366|        7|jsr    @366,Z|   (RETURN)
                Init()
             64517|LAB    10|JSRII  .+117 |   @(Init ) 0 args
              6366|       12|jsr    @366,Z|   (RETURN)
            """;

        const string BlockSource = """
            let Main() be
            [
              let inner(x) = x + 1
              [
                Init()
              ] repeatuntil inner(n) gr 3
            ]
            """;

        Places(Block, BlockSource).Should().Equal((1, 1, true), (5, 3, true), (8, 5, true), (10, 7, true));

        // The second procedure on a line begins there, and the bracket closes it, though it has no statements.
        const string Short = """
            let A(x) = x; let B() be
             55001|LAB     1|sta X   1,P|   (TEMP1) of last frame is the return address
              6366|        5|jsr    @366,Z|   (RETURN)
             55001|        6|sta X   1,P|   (TEMP1) of last frame is the return address
              6366|       11|jsr    @366,Z|   (RETURN)
            """;

        Places(Short, "let A(x) = x; let B() be\n// None.\n[\n]\n").Should()
            .ContainInOrder((6, 1, true), (9, 4, true));

        static IEnumerable<(int, int?, bool)> Places(string listing, string source)
        {
            IEnumerable<(string, SourceLine?)> lines = source.Split('\n')
                .Select((line, index) => (line, (SourceLine?)new SourceLine("/s.bcpl", index + 1)));

            return BcplListing.Read(listing.Replace('|', '\t'), lines).Places
                .Select(place => (place.Word, place.Line?.Line, place.Begins));
        }
    }

    /// <summary>
    ///  A place in the stack frame has the variable used last before the code, a parameter until then, or nothing when
    ///  the compiler has taken it. A procedure inside another has its own, and of two with a name the next used is it.
    /// </summary>
    [TestMethod]
    public void KnowsTheVariablesInUse()
    {
        // A | is a tab.
        const string Code = """
            let Main(a,  // The first.
             55001|LAB     1|sta X   1,P|   (TEMP1) of last frame is the return address
              6370|        2|jsr    @370,Z|   (GETNEWFRAME)
                12|        3|      12|
              6367|        4|jsr    @367,Z|   (STOREARGS) if more than 3
             41010|        5|sta 0   10,P|   (n) is NUMARGS
              @p = 5
             43005|        6|sta 0  @5,P|  @(p)
              let x = a
             41006|        7|sta 0   6,P|   (x)
              let inner(y) = y
               410|       10|jmp     .+10 |   (LAB16)
             55001|       11|sta X   1,P|   (TEMP1) of last frame is the return address
              6370|       12|jsr    @370,Z|   (GETNEWFRAME)
                 7|       13|       7|
              6367|       14|jsr    @367,Z|   (STOREARGS) if more than 3
              6366|       15|jsr    @366,Z|   (RETURN)
              [ let a = 1
             41007|LAB    16|sta 0   7,P|   (a)
             21007|       17|lda 0   7,P|   (a)
                Ws(a) ]
             21007|       20|lda 0   7,P|   (a)
              for i = 1 to a do Ws(i)
             55006|       21|sta X   6,P|   (TEMP6)
             21004|       22|lda 0   4,P|   (a)
              6366|       23|jsr    @366,Z|   (RETURN)
            """;

        string[] source =
        [
            "let Main(a,  // The first.",
            "  p, nil; numargs n) be",
            "[",
            "  @p = 5",
            "  let x = a",
            "  let inner(y) = y",
            "  [ let a = 1",
            "    Ws(a) ]",
            "  for i = 1 to a do Ws(i)",
            "]"
        ];

        IReadOnlyList<BcplProcedure> procedures = BcplListing.Read(
            Code.Replace('|', '\t'),
            source.Select((line, index) => (line, (SourceLine?)new SourceLine("/s.bcpl", index + 1)))).Procedures;

        procedures.Should().HaveCount(2);
        procedures[0].Uses.Should().Contain(new BcplUse(6, "p", 5));
        At(4).Should().BeEmpty("AC2 has the caller's frame");
        At(5).Should().Equal(("a", 4), ("p", 5));
        At(7).Should().Equal(("a", 4), ("p", 5), ("n", 8));
        At(8).Should().Equal(("a", 4), ("p", 5), ("x", 6), ("n", 8));
        At(9).Should().BeEmpty();
        At(13).Should().Equal(("y", 4));
        At(15).Should().Equal(("p", 5), ("x", 6), ("a", 7), ("n", 8));
        At(17).Should().Equal(("a", 4), ("p", 5), ("x", 6), ("n", 8));
        At(18).Should().Equal(("a", 4), ("p", 5), ("n", 8));
        At(20).Should().BeEmpty();

        IEnumerable<(string, int)> At(int word) => procedures.SelectMany(procedure => procedure.Variables(word));
    }
}
