// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Tests how a comparison lines two files up, marks what changed in them and hides what is the same.
/// </summary>
[TestClass]
public sealed class DesktopDiffTests
{
    private static readonly HashSet<int> s_none = [];

    /// <summary>
    ///  What two lists have in common is found in order, and as much of it as there is.
    /// </summary>
    /// <param name="first">The first list, a character each.</param>
    /// <param name="second">The second.</param>
    /// <param name="length">How long what they have in common is.</param>
    [TestMethod]
    [DataRow("", "", 0)]
    [DataRow("ABC", "", 0)]
    [DataRow("ABC", "ABC", 3)]
    [DataRow("ABC", "XYZ", 0)]
    [DataRow("ABCABBA", "CBABAC", 4)]
    [DataRow("AXB", "AB", 2)]
    [DataRow("AB", "AXYB", 2)]
    [DataRow("KITTEN", "SITTING", 4)]
    public void WhatIsTheSameIsFound(string first, string second, int length)
    {
        List<(int First, int Second)> same = Alignment.Of(Each(first), Each(second));
        IsInOrder(same, Each(first), Each(second));
        same.Count.Should().Be(length);
    }

    /// <summary>
    ///  Any two lists line up as well as the longest list they have in common, which is found another way.
    /// </summary>
    [TestMethod]
    public void AnyListsLineUp()
    {
        Random random = new(12);
        for (int round = 0; round < 200; round++)
        {
            string[] first = Any();
            string[] second = Any();
            List<(int First, int Second)> same = Alignment.Of(first, second);
            IsInOrder(same, first, second);
            same.Count.Should().Be(Longest(first, second));
        }

        string[] Any() => [.. Enumerable.Range(0, random.Next(20)).Select(_ => random.Next(4).ToString())];
    }

    /// <summary>
    ///  Lists with too much that differs still line up where their places are the same.
    /// </summary>
    [TestMethod]
    public void ListsThatDifferMuchLineUpByPlace()
    {
        string[] first = [.. Enumerable.Range(0, 3000).Select(index => index == 1500 ? "same" : $"a{index}")];
        string[] second = [.. Enumerable.Range(0, 3000).Select(index => index == 1500 ? "same" : $"b{index}")];
        Alignment.Of(first, second).Should().Equal((1500, 1500));
    }

    /// <summary>
    ///  Lines of text that are the same line up, and those between them are beside each other as far as both have some.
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

        DiffDocument.OfText("", "one\n").Rows.Should().Equal(new DiffRow(-1, 0, Differs: true));
        DiffDocument.OfText("", "").Rows.Should().BeEmpty();
    }

    /// <summary>
    ///  Lines that only have other spaces differ or not, as asked.
    /// </summary>
    [TestMethod]
    public void SpacesCountWhenAsked()
    {
        DiffDocument.OfText("A  B\nC", "A B\nC").Differences.Should().Equal((0, 1));
        DiffDocument.OfText("A  B\nC", "A B\nC", countsSpaces: false).Differences.Should().BeEmpty();
        Changed("A  B C", "A B D", countsSpaces: true).Should().Be(("  C", " D"));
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

        // A line of only one side has nothing that changed in it.
        DiffDocument document = DiffDocument.OfText("A", "A\nB");
        document.Marks(1).First.Should().BeEmpty();
        document.Marks(1).Second.Should().BeEmpty();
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
        List<DiffLine> lines = DiffLine.Of(rows, isInline: false, hides: true, s_none);

        // Two between them and two at the end are not worth it.
        lines.Where(line => line.Kind == DiffLineKind.Hidden).Should().Equal(new DiffLine(DiffLineKind.Hidden, 0, 6));
        lines.Select(line => line.Row).Should().Equal([0, .. Enumerable.Range(6, 14)]);

        lines = DiffLine.Of(rows, isInline: false, hides: true, new HashSet<int> { 0 });
        lines.Should().HaveCount(20);
        DiffLine.Of(rows, isInline: false, hides: false, s_none).Should().HaveCount(20);

        // Nothing is hidden where nothing differs.
        DiffLine.Of([.. rows.Where(row => !row.Differs)], isInline: false, hides: true, s_none).Should().HaveCount(18);
    }

    /// <summary>
    ///  Inline, all of a difference's first side goes over all of its second.
    /// </summary>
    [TestMethod]
    public void InlineHasTheFirstSideOverTheSecond()
    {
        DiffRow[] rows = [new(0, 0, Differs: true), new(1, -1, Differs: true), new(2, 1, Differs: false)];
        DiffLine.Of(rows, isInline: true, hides: true, s_none).Should().Equal(
            new DiffLine(DiffLineKind.Removed, 0),
            new DiffLine(DiffLineKind.Removed, 1),
            new DiffLine(DiffLineKind.Added, 0),
            new DiffLine(DiffLineKind.Same, 2));
    }

    /// <summary>
    ///  A difference starts at its first line, though inline that need not be its first row's.
    /// </summary>
    [TestMethod]
    public void ADifferenceStartsAtItsFirstLine()
    {
        DiffRow[] rows = [new(0, 0, Differs: false), new(-1, 1, Differs: true), new(1, -1, Differs: true), new(2, 2, Differs: false)];
        List<DiffLine> lines = DiffLine.Of(rows, isInline: true, hides: true, s_none);
        lines[1].Should().Be(new DiffLine(DiffLineKind.Removed, 2));
        DiffLine.Of(lines, (1, 3)).Should().Be((1, 2));
        DiffLine.Of(DiffLine.Of(rows, isInline: false, hides: true, s_none), (1, 3)).Should().Be((1, 2));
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
        List<DiffLine> lines = DiffLine.Of(document.Rows, isInline: false, hides: true, s_none);
        lines.Select(line => line.Kind).Should().Equal(
            DiffLineKind.Same, DiffLineKind.Hidden, DiffLineKind.Same, DiffLineKind.Same, DiffLineKind.Changed,
            DiffLineKind.Same, DiffLineKind.Hidden, DiffLineKind.Same, DiffLineKind.Same, DiffLineKind.Changed);
    }

    private static string[] Each(string text) => [.. text.Select(character => character.ToString())];

    private static (string First, string Second) Changed(string first, string second, bool countsSpaces = true)
    {
        (bool[] ours, bool[] theirs) = DiffDocument.Marks(first, second, countsSpaces);
        return (Marked(first, ours), Marked(second, theirs));

        static string Marked(string text, bool[] marks) => string.Concat(text.Where((_, index) => index < marks.Length && marks[index]));
    }

    private static void IsInOrder(List<(int First, int Second)> same, string[] first, string[] second)
    {
        (int First, int Second) last = (-1, -1);
        foreach ((int First, int Second) pair in same)
        {
            (pair.First > last.First && pair.Second > last.Second).Should().BeTrue();
            first[pair.First].Should().Be(second[pair.Second]);
            last = pair;
        }
    }

    private static int Longest(string[] first, string[] second)
    {
        int[,] lengths = new int[first.Length + 1, second.Length + 1];
        for (int one = 1; one <= first.Length; one++)
        {
            for (int other = 1; other <= second.Length; other++)
            {
                lengths[one, other] = first[one - 1] == second[other - 1]
                    ? lengths[one - 1, other - 1] + 1
                    : Math.Max(lengths[one - 1, other], lengths[one, other - 1]);
            }
        }

        return lengths[first.Length, second.Length];
    }
}
