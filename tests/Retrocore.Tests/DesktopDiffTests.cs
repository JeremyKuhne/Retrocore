// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Tests how a comparison lines two files up, marks what changed in them and hides what is the same.
/// </summary>
[TestClass]
public sealed class DesktopDiffTests
{
    private static readonly HashSet<int> s_none = [];

    /// <summary>
    ///  Lines of text that are the same line up, then those that have some text in common, and those between them are beside
    ///  each other as far as both have some.
    /// </summary>
    [TestMethod]
    public void TextLinesUp()
    {
        DiffDocument document = DiffDocument.OfText("one\ntwo\nthree\nfour\n", "one\n2\nand\nthree\nfour");
        document.Rows.Should().Equal(
            new DiffRow(0, 0, Differs: false),
            new DiffRow(1, 1, Differs: true),
            new DiffRow(-1, 2, Differs: true),
            new DiffRow(2, 3, Differs: false),
            new DiffRow(3, 4, Differs: false));

        document.Differences.Should().Equal((1, 3));
        (document.IsBytes, document.IsListing, document.Longest).Should().Be((false, false, 5));
        (document.TextOf(document.Rows[2], isSecond: false), document.TextOf(document.Rows[2], isSecond: true)).Should().Be((null, "and"));

        // Lines that have words in common are beside each other, whatever is added between them.
        document = DiffDocument.OfText(
            "start\n LDA #1\n STA Count\nend",
            "start\n LDA #2\n; Counts what there is\n; from the start\n STA Counter\nend");

        document.Rows.Should().Equal(
            new DiffRow(0, 0, Differs: false),
            new DiffRow(1, 1, Differs: true),
            new DiffRow(-1, 2, Differs: true),
            new DiffRow(-1, 3, Differs: true),
            new DiffRow(2, 4, Differs: true),
            new DiffRow(3, 5, Differs: false));

        // A line is beside the one that it has more in common with.
        DiffDocument.OfText("2000 LDA #1\n2002 RTS", "2000 NOP\n2001 LDA #1\n2003 RTS").Rows.Should().Equal(
            new DiffRow(-1, 0, Differs: true),
            new DiffRow(0, 1, Differs: true),
            new DiffRow(1, 2, Differs: true));

        // By all that they have in common, not its longest part.
        DiffDocument.OfText("aaaaaa bbbbb x ccccc", "aaaaaa\nbbbbb y ccccc").Rows.Should().Equal(
            new DiffRow(-1, 0, Differs: true),
            new DiffRow(0, 1, Differs: true));

        DiffDocument.OfText("", "one\n").Rows.Should().Equal(new DiffRow(-1, 0, Differs: true));
        DiffDocument.OfText("", "").Rows.Should().BeEmpty();
    }

    /// <summary>
    ///  Whatever was done to a text, each line of both is in one row, in order, and those beside each other differ when
    ///  they are not the same.
    /// </summary>
    [TestMethod]
    public void AnyTextsLineUp()
    {
        string[] lines = ["", "   ", "}", "a  b ", "a b", " STA Count", " STA Counter", " LDA #1", "RTS"];
        Random random = new(12);
        for (int round = 0; round < 5000; round++)
        {
            string first = Any();
            string second = Any();
            foreach (bool countsSpaces in (bool[])[true, false])
            {
                DiffDocument document = DiffDocument.OfText(first, second, countsSpaces);
                Side(document, isSecond: false).Should().Be(first);
                Side(document, isSecond: true).Should().Be(second);
                document.Rows.All(row => row.Differs == (Key(row, isSecond: false) != Key(row, isSecond: true))).Should().BeTrue();

                string? Key(DiffRow row, bool isSecond) =>
                    document.TextOf(row, isSecond) is { } text ? countsSpaces ? text : text.Replace(" ", "") : null;
            }
        }

        string Any() => string.Concat(Enumerable.Range(0, random.Next(9)).Select(_ => lines[random.Next(lines.Length)] + "\n"));

        static string Side(DiffDocument document, bool isSecond) =>
            string.Concat(document.Rows.Select(row => document.TextOf(row, isSecond) is { } text ? text + "\n" : ""));
    }

    /// <summary>
    ///  Lines that only have other spaces differ or not, as asked.
    /// </summary>
    [TestMethod]
    public void SpacesCountWhenAsked()
    {
        DiffDocument.OfText("A  B\nC", "A B\nC").Differences.Should().Equal((0, 1));
        DiffDocument.OfText("A  B\nC", "A B\nC", countsSpaces: false).Differences.Should().BeEmpty();
        Changed("A  B C", "A B D", countsSpaces: true).Should().Be((" C", "D"));
        Changed("A  B C", "A B D", countsSpaces: false).Should().Be(("C", "D"));
    }

    /// <summary>
    ///  A program's lines are lined up by their numbers, and as text when those do not go up.
    /// </summary>
    [TestMethod]
    public void ListingsLineUpByNumber()
    {
        DiffDocument document = Listings("10 A=1\n20 B=2\n40 END", " 10 A=1\n30 B=2\n40 STOP");
        document.IsListing.Should().BeTrue();
        document.Rows.Should().Equal(
            new DiffRow(0, 0, Differs: true),
            new DiffRow(1, -1, Differs: true),
            new DiffRow(-1, 1, Differs: true),
            new DiffRow(2, 2, Differs: true));

        // The second line 10 has a line of its own that is the same.
        document = Listings("10 A=1\n10 B=2", "10 B=2");
        document.Rows.Should().Equal(new DiffRow(0, -1, Differs: true), new DiffRow(1, 0, Differs: false));

        static DiffDocument Listings(string first, string second) =>
            DiffDocument.OfListings(new(FilePreviewKind.Listing, first), new(FilePreviewKind.Listing, second));
    }

    /// <summary>
    ///  Words that changed are marked, with one space or hyphen between two of them, and none where all of a line did.
    /// </summary>
    [TestMethod]
    public void ChangedWordsAreMarked()
    {
        Changed("PRINT 10", "PRINT 20").Should().Be(("10", "20"));
        Changed("REM 19 JUL 78", "REM 28 NOV 78").Should().Be(("19 JUL", "28 NOV"));
        Changed("REM 19-JUL-78", "REM 28-NOV-78").Should().Be(("19-JUL", "28-NOV"));
        Changed("A B", "A B C").Should().Be(("", " C"));
        Changed("A B", "C D").Should().Be(("", ""));

        // Nothing is marked in a line that is new.
        DiffDocument document = DiffDocument.OfText("A", "A\nB");
        document.Marks(1).First.Should().BeEmpty();
        document.Marks(1).Second.Should().BeEmpty();
    }

    /// <summary>
    ///  Lines that the other side has in another place say so, with what changed in them, but not one that is new there.
    /// </summary>
    [TestMethod]
    public void MovedLinesAreFound()
    {
        string[] loop = ["Next:   LDA Message,X", "        BEQ Done", "        JSR Print", "        INX", "        BNE Next"];
        string[] rest = [.. Enumerable.Range(0, 8).Select(index => $"Byte{index}:  .byte {index}")];
        string[] changed = ["Next:   LDA Text,X", .. loop[1..4], "; Goes on", loop[4]];
        DiffDocument document = DiffDocument.OfText(string.Join('\n', [.. loop, .. rest]), string.Join('\n', [.. rest, .. changed]));
        Moved(isSecond: false).Should().Equal(loop);
        Moved(isSecond: true).Should().Equal([.. changed[..4], loop[4]]);

        int was = document.Rows.Index().First(row => row.Item.First == 0).Index;
        int now = document.Rows.Index().First(row => row.Item.Second == rest.Length).Index;
        Marked(loop[0], document.Marks(was).First).Should().Be("Message");
        Marked(changed[0], document.Marks(now).Second).Should().Be("Text");

        IEnumerable<string?> Moved(bool isSecond) =>
            document.Rows.Where(row => document.IsMoved(row, isSecond)).Select(row => document.TextOf(row, isSecond));
    }

    /// <summary>
    ///  A program's lines moved when their text is under other numbers, which are what is marked, with what else changed.
    /// </summary>
    [TestMethod]
    public void MovedLinesOfProgramsAreFound()
    {
        const string First = "10 HOME\n20 GOSUB 100\n30 END\n100 PRINT \"MAKE A COPY\"\n110 INPUT A$\n120 IF A$=\"\" THEN 110\n130 RETURN";
        const string Second = "10 HOME\n20 GOSUB 500\n30 END\n500 PRINT \"MAKE A COPY\"\n510 INPUT A$\n520 IF A$=\"\" THEN 510\n530 RETURN";
        DiffDocument document = Listings(First, Second);
        document.Moves.Should().ContainSingle();
        string[] first = First.Split('\n');
        string[] second = Second.Split('\n');
        Moved(document, isSecond: false).Should().Equal(first[3..]);
        Moved(document, isSecond: true).Should().Equal(second[3..]);
        int was = document.Rows.Index().First(row => row.Item.First == 5).Index;
        int now = document.Rows.Index().First(row => row.Item.Second == 5).Index;
        Marked(first[5], document.Marks(was).First).Should().Be("11");
        Marked(second[5], document.Marks(now).Second).Should().Be("55");

        // One with the same number changed there, beside those that moved.
        Marked(first[1], document.Marks(1).First).Should().Be("1");
        document = Listings(First, First.Replace("130 ", "125 REM\n140 "));
        document.Moves.Should().BeEmpty();

        // Every line has another number, so they are lined up by their text.
        document = Listings(First, Second.Replace("10 HOME", "11 HOME").Replace("20 G", "21 G").Replace("30 END", "31 END"));
        document.Differences.Should().BeEmpty();

        // Up by one number, so that both places are in the same lines, and with other spaces in one of them.
        document = Listings(
            "1 REM*\n2 REM* DISK COPY\n3 REM*  COPYRIGHT 1978\n4 REM* WOZ\n5 END",
            "1 REM* DISK COPY\n2 REM* COPYRIGHT 1978\n3 REM* WOZ\n4 REM* REVISED\n5 END");

        Moved(document, isSecond: false).Should().Equal("2 REM* DISK COPY", "3 REM*  COPYRIGHT 1978", "4 REM* WOZ");
        Moved(document, isSecond: true).Should().Equal("1 REM* DISK COPY", "2 REM* COPYRIGHT 1978", "3 REM* WOZ");

        // None are looked for.
        document = Listings(First, Second, findsMoves: false);
        document.Moves.Should().BeEmpty();
        Moved(document, isSecond: false).Should().BeEmpty();

        static DiffDocument Listings(string first, string second, bool findsMoves = true) => DiffDocument.OfListings(
            new(FilePreviewKind.Listing, first),
            new(FilePreviewKind.Listing, second),
            countsSpaces: true,
            findsMoves);

        static IEnumerable<string?> Moved(DiffDocument document, bool isSecond) =>
            document.Rows.Where(row => document.IsMoved(row, isSecond)).Select(row => document.TextOf(row, isSecond));
    }

    /// <summary>
    ///  What moved is linked from where it was to where it is, as laid out, and each has a lane that no other that is beside
    ///  it has.
    /// </summary>
    [TestMethod]
    public void MovedLinesAreLinked()
    {
        string first = Block("Alpha", 4) + Block("Same", 9) + Block("Bravo", 4) + Block("Kept", 10) + Block("Charlie", 4) + Block("Last", 12);
        string second = Block("Same", 9) + Block("Charlie", 4) + Block("Kept", 10) + Block("Alpha", 4) + Block("Last", 12) + Block("Bravo", 4);
        DiffDocument document = DiffDocument.OfText(first, second);
        foreach (DiffLayout layout in new[] { DiffLayout.Both, DiffLayout.Inline })
        {
            List<DiffLine> lines = DiffLine.Of(document.Rows, layout, hides: true, s_none);
            List<DiffLink> links = DiffLink.Of(document, lines);
            links.Select(link => link.Lane).Should().Equal(0, 1, 2);
            links.Select(link => TextAt(link, isSecond: false)).Should().Equal(("Alpha 1", "Alpha 4"), ("Bravo 1", "Bravo 4"), ("Charlie 1", "Charlie 4"));
            links.Select(link => TextAt(link, isSecond: true)).Should().Equal(("Alpha 1", "Alpha 4"), ("Bravo 1", "Bravo 4"), ("Charlie 1", "Charlie 4"));

            (string?, string?) TextAt(DiffLink link, bool isSecond)
            {
                (int start, int end) = link.PlaceOf(isSecond);
                return (document.TextOf(document.Rows[lines[start].Row], isSecond), document.TextOf(document.Rows[lines[end].Row], isSecond));
            }
        }

        // With only one side, the other place isn't there.
        DiffLink.Of(document, DiffLine.Of(document.Rows, DiffLayout.Left, hides: true, s_none), isOne: true)
            .Should().HaveCount(3).And.OnlyContain(link => link.First.Start >= 0 && link.Second.Start < 0);

        DiffLink.Of(document, DiffLine.Of(document.Rows, DiffLayout.Right, hides: true, s_none), isOne: true)
            .Should().HaveCount(3).And.OnlyContain(link => link.First.Start < 0 && link.Second.Start >= 0);

        // One that starts after another ends has its lane.
        document = DiffDocument.OfText(
            Block("Alpha", 4) + Block("Same", 9) + Block("Kept", 10) + Block("Bravo", 4) + Block("Last", 12),
            Block("Same", 9) + Block("Alpha", 4) + Block("Kept", 10) + Block("Last", 12) + Block("Bravo", 4));

        DiffLink.Of(document, DiffLine.Of(document.Rows, DiffLayout.Both, hides: false, s_none)).Select(link => link.Lane).Should().Equal(0, 0);

        static string Block(string name, int count) => string.Concat(Enumerable.Range(1, count).Select(line => $"{name} {line}\n"));
    }

    /// <summary>
    ///  A line goes by its place, and a program's by its own number.
    /// </summary>
    [TestMethod]
    public void LinesGoByTheirNumbers()
    {
        DiffDocument document = DiffDocument.OfText("A\nB", "A");
        document.NumberOf(document.Rows[1], isSecond: false).Should().Be("2");
        document.NumberOf(document.Rows[1], isSecond: true).Should().BeNull();

        document = DiffDocument.OfListings(new(FilePreviewKind.Listing, " 10 A=1\nEND"), new(FilePreviewKind.Listing, "200 A=1\n\nEND"));
        document.NumberOf(document.Rows[0], isSecond: false).Should().Be("10");
        document.NumberOf(document.Rows[0], isSecond: true).Should().Be("200");
        document.Rows.Skip(1).Select(row => document.NumberOf(row, isSecond: true)).Should().AllSatisfy(number => number.Should().BeNull());
    }

    /// <summary>
    ///  Bytes are compared place by place, 16 to a row, under the headings of their blocks.
    /// </summary>
    [TestMethod]
    public void BytesLineUpByPlace()
    {
        byte[] changed = new byte[40];
        changed[17] = 1;
        DiffDocument document = DiffDocument.OfBytes([new("One", new byte[40], changed), new("Two", First: null, new byte[3])], first: 0x900, second: 0x800);
        document.Rows.Should().Equal(
            new DiffRow(0, 0, Differs: false, Block: 0, IsHeading: true),
            new DiffRow(0, 0, Differs: false, Block: 0),
            new DiffRow(16, 16, Differs: true, Block: 0),
            new DiffRow(32, 32, Differs: false, Block: 0),
            new DiffRow(0, 0, Differs: false, Block: 1, IsHeading: true),
            new DiffRow(-1, 0, Differs: true, Block: 1));

        document.Differences.Should().Equal((2, 3), (5, 6));
        (document.IsBytes, document.Addresses).Should().Be((true, (0x900, 0x800)));
        DiffDocument.Row(changed, 32).Length.Should().Be(8);
        DiffDocument.Row(changed, start: -1).Length.Should().Be(0);
    }

    /// <summary>
    ///  Rows that are the same are hidden but for two beside each difference, unless there are fewer than three to hide or
    ///  they were opened.
    /// </summary>
    [TestMethod]
    public void WhatIsTheSameIsHidden()
    {
        DiffRow[] rows = [.. Enumerable.Range(0, 20).Select(row => new DiffRow(row, row, Differs: row is 8 or 15))];
        List<DiffLine> lines = DiffLine.Of(rows, DiffLayout.Both, hides: true, s_none);

        // Two between them and two at the end are not worth it.
        lines.Where(line => line.Kind == DiffLineKind.Hidden).Should().Equal(new DiffLine(DiffLineKind.Hidden, 0, 6));
        lines.Select(line => line.Row).Should().Equal([0, .. Enumerable.Range(6, 14)]);

        lines = DiffLine.Of(rows, DiffLayout.Both, hides: true, new HashSet<int> { 0 });
        lines.Should().HaveCount(20);
        DiffLine.Of(rows, DiffLayout.Both, hides: false, s_none).Should().HaveCount(20);

        // Nothing is hidden where nothing differs.
        DiffLine.Of([.. rows.Where(row => !row.Differs)], DiffLayout.Both, hides: true, s_none).Should().HaveCount(18);
    }

    /// <summary>
    ///  Inline, all of a difference's first side goes over all of its second.
    /// </summary>
    [TestMethod]
    public void InlineHasTheFirstSideOverTheSecond()
    {
        DiffRow[] rows = [new(0, 0, Differs: true), new(1, -1, Differs: true), new(2, 1, Differs: false)];
        DiffLine.Of(rows, DiffLayout.Inline, hides: true, s_none).Should().Equal(
            new DiffLine(DiffLineKind.Removed, 0),
            new DiffLine(DiffLineKind.Removed, 1),
            new DiffLine(DiffLineKind.Added, 0),
            new DiffLine(DiffLineKind.Same, 2));
    }

    /// <summary>
    ///  A program whose lines nearly all have other numbers is lined up by their text.
    /// </summary>
    [TestMethod]
    public void RenumberedProgramsAreComparedByText()
    {
        const string First = "1 HOME\n2 GOSUB 5\n3 ON A GOTO 1,4\n4 END\n5 PRINT 1\n6 RETURN";
        const string Second = "10 HOME\n20 GOSUB 50\n30 ON A GOTO 10,40\n40 END\n50 PRINT 1\n60 RETURN";
        Listings(First, Second).Rows.Should().HaveCount(6).And.OnlyContain(row => !row.Differs);

        // One that goes to another line differs, with only its number boxed, as does one with other text.
        DiffDocument document = Listings(First, Second.Replace("10,40", "10,60").Replace("PRINT 1", "PRINT 2"));
        document.Rows.Index().Where(row => row.Item.Differs).Select(row => row.Index).Should().Equal(2, 4);
        (bool[] ours, bool[] theirs) = document.Marks(2);
        Marked("3 ON A GOTO 1,4", ours).Should().Be("4");
        Marked("30 ON A GOTO 10,60", theirs).Should().Be("60");
        Marked("50 PRINT 2", document.Marks(4).Second).Should().Be("2");

        // What moved is compared with itself, not with what is beside it now.
        const string Kept = "20 A=1\n30 B=2\n40 C=3\n50 D=4\n60 E=5\n70 F=6";
        const string KeptNow = "200 A=1\n300 B=2\n400 C=3\n500 D=4\n600 E=5\n700 F=6";
        string was = $"10 GOSUB 90\n11 PRINT \"ONE\"\n12 PRINT \"TWO\"\n{Kept}\n80 END\n90 RETURN";
        string now = $"100 GOTO 800\n{KeptNow}\n710 GOSUB 900\n711 PRINT \"ONE\"\n712 PRINT \"TWO\"\n800 END\n900 RETURN";
        document = Listings(was, now);
        document.IsMoved(document.Rows[0], isSecond: false).Should().BeTrue();
        document.Rows[0].Second.Should().Be(0);
        Marked("10 GOSUB 90", document.Marks(0).First).Should().Be("");

        // One between two that moved stayed, and leads to another line now.
        const string Stayed = "A=1\nB=2\nC=3\nD=4\nE=5\nF=6\nG=7\nH=8";
        const string Ends = "END\nRETURN\nPRINT 9:RETURN";
        was = Numbered($"PRINT 1\nPRINT 2\nPRINT 3\nGOSUB 16\nINPUT A\nINPUT B\nINPUT C\n{Stayed}\n{Ends}", 1);
        now = Numbered($"GOSUB 180\n{Stayed}\nPRINT 1\nPRINT 2\nPRINT 3\nINPUT A\nINPUT B\nINPUT C\n{Ends}", 10);
        document = Listings(was, now);
        document.Moves.Should().ContainSingle().Which.First.Length.Should().Be(7);
        DiffRow stayed = document.Rows.Single(row => row.First == 3);
        stayed.Should().Be(new DiffRow(3, 0, Differs: true));
        document.IsMoved(stayed, isSecond: false).Should().BeFalse();
        Marked("4 GOSUB 16", document.Marks(document.Rows.Index().First(row => row.Item == stayed).Index).First).Should().Be("16");

        // Where fewer do, the numbers say which go together.
        Listings("1 A=1\n2 B=1\n3 C=1\n4 D=1", "1 A=1\n2 B=1\n3 C=1\n5 D=1").Rows.Should().HaveCount(5);

        static string Numbered(string lines, int step) => string.Join('\n', lines.Split('\n').Select((line, index) => $"{(index + 1) * step} {line}"));

        static DiffDocument Listings(string first, string second) =>
            DiffDocument.OfListings(new(FilePreviewKind.Listing, first), new(FilePreviewKind.Listing, second));
    }

    /// <summary>
    ///  A file's bytes are lined up again after some that only one side has, but a sector's are not.
    /// </summary>
    [TestMethod]
    public void BytesAreLinedUpAfterInsertedOnes()
    {
        byte[] first = [.. Enumerable.Range(0, 64).Select(value => (byte)(value * 7))];
        byte[] second = [.. first[..20], 0xFF, 0xFE, 0xFD, .. first[20..]];
        second[40] ^= 1;
        DiffDocument document = DiffDocument.OfBytes([new(Heading: null, first, second)]);
        document.Rows.Should().Equal(
            new DiffRow(0, 0, Differs: false, Block: 0),
            new DiffRow(16, 16, Differs: false, Block: 0, Length: 4),
            new DiffRow(-1, 20, Differs: true, Block: 0, Length: 3),
            new DiffRow(20, 23, Differs: false, Block: 0, Length: 12),
            new DiffRow(32, 35, Differs: true, Block: 0),
            new DiffRow(48, 51, Differs: false, Block: 0));

        // And the other way round.
        DiffDocument.OfBytes([new(Heading: null, second, first)]).Rows.Where(row => row.Differs).Should().Equal(
            new DiffRow(20, -1, Differs: true, Block: 0, Length: 3),
            new DiffRow(32, 29, Differs: true, Block: 0));

        DiffDocument.OfBytes([new("Sector", first, second)]).Rows.Count(row => row.Differs).Should().Be(4);

        // What is the same everywhere says nothing of where it goes.
        DiffDocument.OfBytes([new(Heading: null, new byte[64], new byte[70])]).Rows.Should().HaveCount(5);
    }

    /// <summary>
    ///  Instructions are the same at other addresses, and when they lead to the same ones there.
    /// </summary>
    [TestMethod]
    public void InstructionsAreComparedWithoutTheirAddresses()
    {
        // LDX #$00, JSR to the RTS, BNE to the JSR, JMP out of the file, RTS; and with a NOP first.
        byte[] first = [0xA2, 0x00, 0x20, 0x0A, 0x09, 0xD0, 0xFB, 0x4C, 0xED, 0xFD, 0x60];
        byte[] second = [0xEA, 0xA2, 0x00, 0x20, 0x0B, 0x09, 0xD0, 0xFB, 0x4C, 0xED, 0xFD, 0x60];
        Code(first, second).Rows.Where(row => row.Differs).Should().Equal(new DiffRow(-1, 0, Differs: true));

        // One that leads elsewhere differs, with only the address boxed.
        second[4] = 0x08;
        DiffDocument document = Code(first, second);
        document.Rows.Where(row => row.Differs).Should().Equal(new DiffRow(-1, 0, Differs: true), new DiffRow(1, 2, Differs: true));
        (bool[] ours, bool[] theirs) = document.Marks(2);
        Marked(document.TextOf(document.Rows[2], isSecond: false), ours).Should().Be("090A");
        Marked(document.TextOf(document.Rows[2], isSecond: true), theirs).Should().Be("0908");

        // So does another value, but not the address it is at.
        second[4] = 0x0B;
        second[2] = 0x07;
        document = Code(first, second);
        document.Rows.Where(row => row.Differs).Should().HaveCount(2);
        (_, theirs) = document.Marks(1);
        Marked(document.TextOf(document.Rows[1], isSecond: true), theirs).Should().Contain("07").And.NotContain("09");

        // Each side has its own lines that may be data.
        document = DiffDocument.OfCode(OfKind(CodeKind.Code), OfKind(CodeKind.Unsure));
        document.IsUnsure(document.Rows[0], isSecond: false).Should().BeFalse();
        document.IsUnsure(document.Rows[0], isSecond: true).Should().BeTrue();

        // The address of a buffer that only the longer one reaches is the same in both.
        first = [0x8D, 0x05, 0x09, 0x60];
        Code(first, [.. first, 0xEA, 0xEA]).Rows.Where(row => row.Differs).Should().Equal(new DiffRow(-1, 2, Differs: true), new DiffRow(-1, 3, Differs: true));

        static DiffDocument Code(byte[] first, byte[] second) => DiffDocument.OfCode(Listing(first), Listing(second));

        static FilePreview OfKind(CodeKind kind) => new(FilePreviewKind.Code, "0900  60  RTS") { CodeKinds = [kind] };

        static FilePreview Listing(byte[] bytes)
        {
            MediaFile file = new("CODE", "CODE", "B") { Address = 0x0900 };
            return CodeListing.Of("DOS 3.3", file, bytes);
        }

        static string Marked(string? text, bool[] marks) => string.Concat((text ?? "").Where((_, at) => marks[at]));
    }

    /// <summary>
    ///  One side has only its own lines, and none where only the other has some.
    /// </summary>
    [TestMethod]
    public void OneSideHasItsOwnLines()
    {
        DiffRow[] rows = [new(0, 0, Differs: true), new(1, -1, Differs: true), new(2, 1, Differs: false), new(-1, 2, Differs: true)];
        List<DiffLine> left = DiffLine.Of(rows, DiffLayout.Left, hides: true, s_none);
        left.Select(line => (line.Kind, line.Row)).Should().Equal((DiffLineKind.Removed, 0), (DiffLineKind.Removed, 1), (DiffLineKind.Same, 2));
        DiffLine.Of(left, (3, 4)).Should().Be((-1, -1));
        DiffLine.Of(rows, DiffLayout.Right, hides: true, s_none).Should().Equal(
            new DiffLine(DiffLineKind.Added, 0),
            new DiffLine(DiffLineKind.Same, 2),
            new DiffLine(DiffLineKind.Added, 3));
    }

    /// <summary>
    ///  A difference starts at its first line, though inline that need not be its first row's.
    /// </summary>
    [TestMethod]
    public void ADifferenceStartsAtItsFirstLine()
    {
        DiffRow[] rows = [new(0, 0, Differs: false), new(-1, 1, Differs: true), new(1, -1, Differs: true), new(2, 2, Differs: false)];
        List<DiffLine> lines = DiffLine.Of(rows, DiffLayout.Inline, hides: true, s_none);
        lines[1].Should().Be(new DiffLine(DiffLineKind.Removed, 2));
        DiffLine.Of(lines, (1, 3)).Should().Be((1, 2));
        DiffLine.Of(DiffLine.Of(rows, DiffLayout.Both, hides: true, s_none), (1, 3)).Should().Be((1, 2));
    }

    /// <summary>
    ///  A block's heading always shows.
    /// </summary>
    [TestMethod]
    public void HeadingsAreNotHidden()
    {
        byte[] changed = new byte[160];
        changed[^1] = 1;
        DiffDocument document = DiffDocument.OfBytes([new("One", new byte[160], changed), new("Two", new byte[160], changed)]);
        List<DiffLine> lines = DiffLine.Of(document.Rows, DiffLayout.Both, hides: true, s_none);
        lines.Select(line => line.Kind).Should().Equal(
            DiffLineKind.Same, DiffLineKind.Hidden, DiffLineKind.Same, DiffLineKind.Same, DiffLineKind.Changed,
            DiffLineKind.Same, DiffLineKind.Hidden, DiffLineKind.Same, DiffLineKind.Same, DiffLineKind.Changed);
    }

    private static (string First, string Second) Changed(string first, string second, bool countsSpaces = true)
    {
        (bool[] ours, bool[] theirs) = DiffDocument.Marks(first, second, countsSpaces);
        return (Marked(first, ours), Marked(second, theirs));
    }

    private static string Marked(string text, bool[] marks) =>
        string.Concat(text.Where((_, index) => index < marks.Length && marks[index]));
}
