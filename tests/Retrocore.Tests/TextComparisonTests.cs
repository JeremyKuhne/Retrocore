// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Comparison;

namespace Retrocore.Tests;

/// <summary>
///  Tests how two texts are compared: which lines and which words changed, and which lines moved.
/// </summary>
[TestClass]
public sealed class TextComparisonTests
{
    private static readonly TextComparisonOptions s_unlimited = new() { Limit = Timeout.InfiniteTimeSpan };
    private static readonly TextComparisonOptions s_withoutSpaces = s_unlimited with { CountsSpaces = false };

    private static readonly string[] s_routine =
    [
        "Beep:   LDY #$20",
        "        LDA #$02",
        "        JSR Wait",
        "        STA Speaker",
        "        DEY",
        "        BNE Beep",
        "        RTS"
    ];

    private static readonly string[] s_program =
    [
        "Start:  JSR Home",
        "        LDX #0",
        "Next:   LDA Message,X",
        "        BEQ Done",
        "        JSR Print",
        "        INX",
        "        BNE Next",
        "Done:   JMP Monitor"
    ];

    /// <summary>
    ///  Changes in a line are marked as a person would: whole items of a list, whole words, and no more than changed.
    /// </summary>
    /// <param name="first">The line, with what changed in brackets.</param>
    /// <param name="second">The other line, likewise.</param>
    [TestMethod]
    [DataRow("PRINT [10]", "PRINT [20]")]
    [DataRow("import { Baz, Bar[] } from X", "import { Baz, Bar[, Foo] } from X")]
    [DataRow("import {[] IBar } from X", "import {[ IArr,] IBar } from X")]
    [DataRow("(level + 1,[] levelPerBracketType)", "(level + 1,[ levelPerBracket + 1,] levelPerBracketType)")]
    [DataRow("LDA [Table],X", "LDA [Count],X")]
    [DataRow("A=1[]", "A=1[:B=2]")]
    [DataRow("[  ]RTS", "[]RTS")]
    [DataRow("RTS[ ]", "RTS[]")]
    public void ChangedWordsAreMarked(string first, string second) =>
        MarkedLines(first, second, s_unlimited).Should().Be((first, second));

    /// <summary>
    ///  Two long changes with little between them are one, that has what is between them once.
    /// </summary>
    [TestMethod]
    public void LongChangesJoinOverLittle()
    {
        string[] first = [" +-*"];
        string[] second = [$"{new string('X', 101)}+-*{new string('Y', 101)}"];
        LineChange change = TextComparison.Compare(first, second, s_unlimited).Changes.Should().ContainSingle().Subject;
        change.Parts.Should().ContainSingle();
        Replace(first, second, [change]).Should().Be(second[0]);
    }

    /// <summary>
    ///  Lines that only have other spaces differ or not, as asked, and the rest of a line is compared without them.
    /// </summary>
    [TestMethod]
    public void SpacesCountWhenAsked()
    {
        string[] first = ["10 PRINT  A", "20 END"];
        string[] second = ["10  PRINT A ", "20 END"];
        TextComparison.Compare(first, second).Changes.Should().ContainSingle().Which.First.Should().Be(new DiffRange(0, 1));
        TextComparison.Compare(first, second, s_withoutSpaces).Changes.Should().BeEmpty();
        TextComparison.Compare(["FORI=1TO9"], ["FOR I = 1 TO 9"], s_withoutSpaces).Changes.Should().BeEmpty();
        MarkedLines("A  B [C]", "  A B [D]", s_withoutSpaces).Should().Be(("A  B [C]", "  A B [D]"));

        // Nor do spaces near a change, or in lines that moved, count.
        MarkedLines("FOR I = 1 TO 9:PRINT [A]", "FORI=1TO9:PRINT [B]", s_withoutSpaces).Should().Be(("FOR I = 1 TO 9:PRINT [A]", "FORI=1TO9:PRINT [B]"));
        MarkedLines("X=1:PRINT [A]", "X = 1:PRINT [B]", s_withoutSpaces).Should().Be(("X=1:PRINT [A]", "X = 1:PRINT [B]"));
        TextComparison.Compare(["10 FOR I = 1 TO 9", "20 PRINT I", "30 NEXT I", .. s_program], [.. s_program, "10 FORI=1TO9", "20 PRINT I", "30 NEXT I"], s_withoutSpaces)
            .Moves.Should().ContainSingle().Which.Changes.Should().BeEmpty();

        // A word that is two in the other text is marked in both.
        MarkedLines("[Xabcd]", "[YYYYYYYab cd]", s_withoutSpaces).Should().Be(("[Xabcd]", "[YYYYYYYab cd]"));

        // The line before one that was added is the same, whatever spaces it ends with.
        TextComparison.Compare(["A "], ["A", "B"], s_withoutSpaces).Changes.Should().ContainSingle().Which.Second.Should().Be(new DiffRange(1, 2));

        // An empty line more is still a line more.
        TextComparison.Compare(["A", "B"], ["A", "", "B"], s_withoutSpaces).Changes.Should().ContainSingle();
    }

    /// <summary>
    ///  Texts with nothing in them, or nothing different, compare.
    /// </summary>
    [TestMethod]
    public void EmptyTextsCompare()
    {
        TextComparison.Compare([], []).Changes.Should().BeEmpty();
        TextComparison.Compare([""], [""]).Changes.Should().BeEmpty();
        TextComparison.Compare(s_program, s_program).Changes.Should().BeEmpty();

        LineChange added = TextComparison.Compare([], s_program).Changes.Should().ContainSingle().Subject;
        (added.First, added.Second).Should().Be((new DiffRange(0, 0), new DiffRange(0, s_program.Length)));
        added.Parts.Should().Equal(new TextChange(new(new(0, 0), new(0, 0)), new(new(0, 0), new(s_program.Length - 1, s_program[^1].Length))));

        // Spaces in an empty line and another empty line after it are one change, with both lines.
        LineChange last = TextComparison.Compare(["x", ""], ["x", "   ", ""]).Changes.Should().ContainSingle().Subject;
        (last.First, last.Second).Should().Be((new DiffRange(1, 2), new DiffRange(1, 3)));
        last = TextComparison.Compare(["x", "   ", ""], ["x", ""]).Changes.Should().ContainSingle().Subject;
        (last.First, last.Second).Should().Be((new DiffRange(1, 3), new DiffRange(1, 2)));

        LineChange removed = TextComparison.Compare(s_program, []).Changes.Should().ContainSingle().Subject;
        (removed.First, removed.Second).Should().Be((new DiffRange(0, s_program.Length), new DiffRange(0, 0)));
    }

    /// <summary>
    ///  Lines added at the start, the middle and the end are changes of their own, with only them in it.
    /// </summary>
    [TestMethod]
    public void AddedLinesAreChanges()
    {
        string[] second = ["; One", .. s_program[..4], "        NOP", .. s_program[4..], "; Two"];
        TextComparison.Compare(s_program, second).Changes.Select(change => (change.First, change.Second)).Should().Equal(
            (new(0, 0), new(0, 1)),
            (new(4, 4), new(5, 6)),
            (new(8, 8), new(10, 11)));
    }

    /// <summary>
    ///  Lines that moved are found, with what changed in them.
    /// </summary>
    [TestMethod]
    public void MovedLinesAreFound()
    {
        string[] changed = [.. s_routine];
        changed[3] = "        STA Speaker ; Click";
        LineMove move = Compare(s_routine).Moves.Should().ContainSingle().Subject;
        (move.First, move.Second).Should().Be((new DiffRange(0, 7), new DiffRange(8, 15)));
        move.Changes.Should().BeEmpty();

        move = Compare(changed).Moves.Should().ContainSingle().Subject;
        (move.First, move.Second).Should().Be((new DiffRange(0, 7), new DiffRange(8, 15)));
        LineChange change = move.Changes.Should().ContainSingle().Subject;
        (change.First, change.Second).Should().Be((new DiffRange(3, 4), new DiffRange(11, 12)));
        change.Parts.Should().Equal(new TextChange(new(new(3, 19), new(3, 19)), new(new(11, 19), new(11, 27))));

        TextComparison.Compare([.. s_routine, .. s_program], [.. s_program, .. s_routine], s_unlimited with
        {
            FindsMoves = false
        })
            .Moves.Should().BeEmpty();

        static TextComparison Compare(string[] moved) =>
            TextComparison.Compare([.. s_routine, .. s_program], [.. s_program, .. moved], s_unlimited);
    }

    /// <summary>
    ///  Lines that moved are found in changes with other lines, up to where they stop being alike.
    /// </summary>
    [TestMethod]
    public void MovedLinesAreFoundAmongOthers()
    {
        string[] changed = [.. s_routine];
        changed[0] = "Beep:   LDY #$40";
        TextComparison comparison = TextComparison.Compare(
            ["; Clicks the speaker", .. s_routine, "", .. s_program],
            [.. s_program, "Column: .byte 0", "Row:    .byte 0", .. changed, "Last:   .byte 0"],
            s_unlimited);

        LineMove move = comparison.Moves.Should().ContainSingle().Subject;
        (move.First, move.Second).Should().Be((new DiffRange(1, 8), new DiffRange(10, 17)));
        move.Changes.Should().ContainSingle().Which.First.Should().Be(new DiffRange(1, 2));
    }

    /// <summary>
    ///  A few lines, or short ones, that are the same elsewhere did not move.
    /// </summary>
    /// <param name="lines">The lines, with a bar between two.</param>
    [TestMethod]
    [DataRow("        JSR SomethingLong|        JSR SomethingLonger")]
    [DataRow("}|}|}|}")]
    [DataRow("|||")]
    public void LittleThatIsElsewhereDidNotMove(string lines)
    {
        string[] some = lines.Split('|');
        TextComparison.Compare([.. some, .. s_program], [.. s_program, .. some], s_unlimited).Moves.Should().BeEmpty();
    }

    /// <summary>
    ///  Without time, what was not compared is a change as a whole, and it says so.
    /// </summary>
    [TestMethod]
    public void RunningOutOfTimeIsSaid()
    {
        TextComparison comparison = TextComparison.Compare(s_routine, s_program, new() { Limit = TimeSpan.Zero });
        comparison.IsCutShort.Should().BeTrue();
        comparison.Moves.Should().BeEmpty();
        LineChange change = comparison.Changes.Should().ContainSingle().Subject;
        (change.First, change.Second).Should().Be((new DiffRange(0, 7), new DiffRange(0, 8)));
        TextComparison.Compare(s_routine, s_program, s_unlimited).IsCutShort.Should().BeFalse();
    }

    /// <summary>
    ///  Whatever was done to a text, its changes make the one into the other, what is between them is the same, and what
    ///  moved is in them.
    /// </summary>
    /// <param name="count">How many lines the text has, few enough for one search or for the other.</param>
    /// <param name="rounds">How many texts to try.</param>
    [TestMethod]
    [DataRow(12, 1000)]
    [DataRow(120, 100)]
    [DataRow(1200, 10)]
    public void ChangesMakeOneTextTheOther(int count, int rounds)
    {
        Random random = new(count);
        int moves = 0;
        for (int round = 0; round < rounds; round++)
        {
            string[] first = [.. Enumerable.Range(0, 1 + random.Next(count)).Select(_ => AnyLine(random))];
            string[] second = Edit(first, random);
            TextComparison comparison = TextComparison.Compare(first, second, s_unlimited);
            Replace(first, second, comparison.Changes).Should().Be(string.Join('\n', second));
            IsTheSameBetween(comparison, first, second, line => line);
            moves += comparison.Moves.Count;

            comparison = TextComparison.Compare(first, second, s_withoutSpaces);
            Replace(first, second, comparison.Changes).Replace(" ", "").Should().Be(string.Join('\n', second).Replace(" ", ""));
            IsTheSameBetween(comparison, first, second, line => line.Replace(" ", ""));
        }

        // The texts are ones that lines moved in.
        moves.Should().BePositive();
    }

    /// <summary>
    ///  The search for the fewest changes finds the fewest, by the longest text both have, which is found another way.
    /// </summary>
    [TestMethod]
    public void TheFewestChangesAreFound()
    {
        Random random = new(12);
        for (int round = 0; round < 2000; round++)
        {
            string first = Any();
            string second = Any();
            List<DiffPair> differences = DiffSearch.Shortest(Characters(first), Characters(second), new(Timeout.InfiniteTimeSpan));
            int same = 0;
            foreach (DiffPair run in DiffPair.Between(differences, first.Length, second.Length))
            {
                first[run.First.Start..run.First.End].Should().Be(second[run.Second.Start..run.Second.End]);
                same += run.First.Length;
            }

            same.Should().Be(LongestInBoth(first, second));
        }

        string Any() => string.Concat(Enumerable.Range(0, random.Next(25)).Select(_ => (char)('A' + random.Next(4))));

        static CharacterSequence Characters(string line) => new([line], new(new(0, 0), new(0, line.Length)), countsSpaces: true);
    }

    /// <summary>
    ///  The columns of a line in a part of a text are those the part has of it.
    /// </summary>
    [TestMethod]
    public void PartsHaveColumns()
    {
        TextRange part = new(new(1, 4), new(3, 2));
        part.ColumnsOf(line: 0, length: 9).IsEmpty.Should().BeTrue();
        part.ColumnsOf(line: 1, length: 9).Should().Be(new DiffRange(4, 9));
        part.ColumnsOf(line: 2, length: 9).Should().Be(new DiffRange(0, 9));
        part.ColumnsOf(line: 3, length: 9).Should().Be(new DiffRange(0, 2));
        part.ColumnsOf(line: 4, length: 9).IsEmpty.Should().BeTrue();
    }

    private static (string First, string Second) MarkedLines(string first, string second, TextComparisonOptions options)
    {
        (first, second) = (Unmarked(first), Unmarked(second));
        LineChange change = TextComparison.Compare([first], [second], options).Changes.Should().ContainSingle().Subject;
        return (Mark(first, change.Parts.Select(part => part.First)), Mark(second, change.Parts.Select(part => part.Second)));

        static string Unmarked(string line) => line.Replace("[", "").Replace("]", "");

        static string Mark(string line, IEnumerable<TextRange> parts)
        {
            foreach (TextRange part in parts.Reverse())
            {
                line = line.Insert(part.End.Column, "]").Insert(part.Start.Column, "[");
            }

            return line;
        }
    }

    private static string AnyLine(Random random)
    {
        string[] words = ["LDA", "STA", "Count", "Table,X", "#$20", "; one, two", "A", "  ", "", "}"];
        return string.Join(' ', Enumerable.Range(0, random.Next(5)).Select(_ => words[random.Next(words.Length)]));
    }

    private static string[] Edit(string[] lines, Random random)
    {
        List<string> edited = [.. lines];
        for (int edit = random.Next(8); edit > 0; edit--)
        {
            int at = random.Next(edited.Count + 1);
            int count = Math.Min(random.Next(12), edited.Count - at);
            switch (random.Next(4))
            {
                case 0:
                    edited.RemoveRange(at, count);
                    break;
                case 1:
                    edited.InsertRange(at, Enumerable.Range(0, count).Select(_ => AnyLine(random)));
                    break;
                case 2:
                    List<string> moved = edited.GetRange(at, count);
                    edited.RemoveRange(at, count);
                    edited.InsertRange(random.Next(edited.Count + 1), moved);
                    break;
                default:
                    if (at < edited.Count)
                    {
                        edited[at] = edited[at].Insert(random.Next(edited[at].Length + 1), AnyLine(random));
                    }

                    break;
            }
        }

        return [.. edited];
    }

    private static string Replace(string[] first, string[] second, IEnumerable<LineChange> changes)
    {
        // With nothing in one of them there is no line to say where.
        if (first.Length == 0 || second.Length == 0) { return string.Join('\n', second); }

        string text = string.Join('\n', first);
        string other = string.Join('\n', second);
        foreach (TextChange part in changes.SelectMany(change => change.Parts).Reverse())
        {
            text = string.Concat(
                text.AsSpan(0, Offset(first, part.First.Start)),
                other.AsSpan(Offset(second, part.Second.Start)..Offset(second, part.Second.End)),
                text.AsSpan(Offset(first, part.First.End)));
        }

        return text;

        static int Offset(string[] lines, TextPosition position) => lines.Take(position.Line).Sum(line => line.Length + 1) + position.Column;
    }

    private static void IsTheSameBetween(TextComparison comparison, string[] first, string[] second, Func<string, string> key)
    {
        List<DiffPair> changes = [.. comparison.Changes.Select(change => new DiffPair(change.First, change.Second))];
        foreach (DiffPair run in DiffPair.Between(changes, first.Length, second.Length))
        {
            first[run.First.Start..run.First.End].Select(key).Should().Equal(second[run.Second.Start..run.Second.End].Select(key));
        }

        foreach (LineMove move in comparison.Moves)
        {
            changes.Should().Contain(change => change.First.Intersect(move.First).Length > 0);
            changes.Should().Contain(change => change.Second.Intersect(move.Second).Length > 0);
        }
    }

    private static int LongestInBoth(string first, string second)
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
