// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The names of a BCPL program's load map in the debugger.
/// </summary>
[TestClass]
public class BcplMapModuleTests
{
    // What BLDR 2.7 wrote for two sources, one with a label, an inner procedure and a static in page 0.
    private const string Map = "names.RUN\r   COMMON\t\t\t    50\t   277\r   STATICS\t\t\t  1000\t  1377\r"
        + "   names.BR\t\t\t  1400\r"
        + "\tMain\t\t  1001\t  1401\tP     X\r\tAgain\t\t  1003\t  1411\tL      \r"
        + "\tTwice\t\t  1002\t  1434\tP      \r\tInner\t\t  1006\t  1441\tP      \r"
        + "\t\t\t\t  1463\t\t    64 (52)\r"
        + "   other.BR\t\t\t  1464\r\tOther\t\t  1004\t  1465\tP     X\r\t\t\t\t  1476\t\t    13 (11)\r"
        + "   SYS.BK\r\tWs\t\t  1005\t     4\tP     X\r\r"
        + "COMMON \t    50\t    51\rSTATICS\t  1000\t  1010\r\r"
        + "\fnames.BR\r\tCount\t\t  1000\t     5\tV      \r\tLow\t\t    50\t     7\tV     X\r"
        + "other.BR\r\tMine\t\t  1007\t     1\tV      \rSYS.BK\r";

    /// <summary>
    ///  A procedure's name covers the code up to the next procedure or the end of its file, and a label's only its own
    ///  word. A variable's name is its static's, and so is a procedure's of the operating system.
    /// </summary>
    [TestMethod]
    public void NamesTheCodeAndTheVariables()
    {
        BcplMapModule module = new(Map);
        string?[] names = [.. Words(0x300, 0x301, 0x309, 0x30A, 0x31B, 0x31C, 0x321, 0x333, 0x334, 0x335, 0x33E, 0x33F)];
        names.Should().Equal(null, "Main", "Again", "Main", "Main", "Twice", "Inner", "Inner", null, "Other", "Other", null);
        Words(0x200, 0x201, 0x205, 0x207, 0x208, 0x28, 0x29).Should().Equal("Count", null, "Ws", "Mine", null, "Low", null);
        module.Label((0x301 * 2) + 1).Should().Be("Main");

        Value("Main").Should().Be(0x301 * 2);
        Value("Count").Should().Be(0x200 * 2);
        Value("Ws").Should().Be(0x205 * 2);
        Value("again").Should().Be(0x309 * 2);
        module.Spells("again").Should().BeFalse();
        module.TryResolve("Nothing", out _).Should().BeFalse();
        module.Labels.Should().HaveCount(9);

        ((Action)(() => _ = new BcplMapModule("al C:7000 .START"))).Should().Throw<InvalidDataException>();

        IEnumerable<string?> Words(params uint[] words) => words.Select(word => module.Label(word * 2));

        long Value(string name) => module.TryResolve(name, out long value) ? value : -1;
    }

    /// <summary>
    ///  Two files, and the labels in two procedures of one file, can have the same name when it isn't external.
    /// </summary>
    [TestMethod]
    public void TellsNamesApart()
    {
        BcplMapModule module = new(
            "   a.BR\t\t\t  1400\r\tMain\t\t  1001\t  1401\tP     X\r\tNext\t\t  1002\t  1403\tL      \r"
                + "\tNext\t\t  1003\t  1405\tL      \r\t\t\t\t  1410\t\t    11 (9)\r"
                + "   1-b.BR\t\t\t  1411\r\tNext\t\t  1004\t  1412\tP      \r"
                + "\tMain\t\t  1001\t  1401\tP     X\r\t\t\t\t  1413\t\t     3 (3)\r"
                + "   SYS.BK\r\tWs\t\t  1005\t     4\tP     X\r   MINE.BK\r\tMyWs\t\t  1006\t     5\tP     X\r"
                + "a.BR\r\tN\t\t  1007\t     5\tV      \r1-b.BR\r\tN\t\t  1010\t     5\tV      \r\tN\t\t  1011\t     5\tV      \r");

        module.Labels.Should().BeEquivalentTo(
        [
            ("Main", 0x301 * 2L),
            ("Next", 0x303 * 2L),
            ("a::Next", 0x305 * 2L),
            ("_1_b::Next", 0x30A * 2L),
            ("Ws", 0x205 * 2L),
            ("MyWs", 0x206 * 2L),
            ("N", 0x207 * 2L),
            ("_1_b::N", 0x208 * 2L),
            ("_1_b::N2", 0x209 * 2L)
        ]);

        module.Labels.Should().OnlyContain(label => module.Label((uint)label.Value) == label.Name);
    }

    /// <summary>
    ///  The names are there only while the statics say that the program is in memory.
    /// </summary>
    [TestMethod]
    public void NamesOnlyAProgramInMemory()
    {
        BcplMapModule module = new(Map);
        AltoDebugTarget target = new(new AltoMachine());
        module.LabelApplies(target, 0x301 * 2).Should().BeFalse();
        module.LabelApplies(target, 0x200 * 2).Should().BeFalse();

        Put(0x201, 0x301);
        module.LabelApplies(target, 0x30A * 2).Should().BeTrue();
        module.LabelApplies(target, 0x200 * 2).Should().BeTrue("the first procedure is there");
        module.LabelApplies(target, 0x335 * 2).Should().BeFalse("that procedure's own static says otherwise");
        module.InMemory(target).Should().BeTrue();

        Put(0x204, 0x335);
        module.LabelApplies(target, 0x336 * 2).Should().BeTrue();

        void Put(int word, int value) => target.Load(word * 2, [(byte)(value >> 8), (byte)value]);
    }

    /// <summary>
    ///  A build's lines are at the place the loader gave their file, each up to the next, while the program is in memory.
    /// </summary>
    [TestMethod]
    public void PutsTheSourcesLinesInTheCode()
    {
        SourceLine first = new("/work/a.bcpl", 3);
        SourceLine second = new("/work/a.bcpl", 5);
        SourceLine other = new("/work/b.bcpl", 5);
        BcplMapModule module = new(
            "   a.BR\t\t\t  1400\r\tMain\t\t  1001\t  1401\tP     X\r\t\t\t\t  1410\t\t    11 (9)\r"
                + "   b.BR\t\t\t  1411\r\tNext\t\t  1004\t  1412\tP     X\r\t\t\t\t  1413\t\t     3 (3)\r",
            new Dictionary<string, BcplCode>(StringComparer.OrdinalIgnoreCase)
            {
                ["A.br"] = new(
                    [new(1, first, Begins: true), new(5, second, Begins: true), new(7, first, Begins: false)],
                    []),
                ["b.BR"] = new([new(1, other, Begins: true)], []),
            });

        module.Entries("/work/a.bcpl", 3).Should().Equal(0x301 * 2);
        module.Entries("/work/a.bcpl", 5).Should().Equal(0x305 * 2);
        module.Entries("/work/b.bcpl", 5).Should().Equal(0x30A * 2);
        module.Entries("/work/a.bcpl", 4).Should().BeEmpty();

        AltoDebugTarget target = new(new AltoMachine());
        module.Position(target, 0x305 * 2).Should().BeNull("the program isn't in memory");
        target.Load(0x201 * 2, [0x03, 0x01]);
        target.Load(0x204 * 2, [0x03, 0x0A]);
        Line(0x301).Should().Be(first);
        Line(0x304).Should().Be(first);
        Line(0x306).Should().Be(second);
        Line(0x308).Should().Be(first, "its loop's test is there");
        Line(0x309).Should().BeNull("nothing is known of a file's first word");
        Line(0x30B).Should().Be(other);
        Line(0x30C).Should().BeNull();

        SourceLine? Line(uint word) => module.Position(target, word * 2)?.Chain[0];
    }

    /// <summary>
    ///  A file from an assembly source has labels alone, and each names the code after it, up to the next.
    /// </summary>
    [TestMethod]
    public void AnAssemblyFilesLabelsNameWhatFollows()
    {
        BcplMapModule module = new(
            "   main.BR\t\t\t  1400\r\tMain\t\t  1000\t  1401\tP     X\r\t\t\t\t  1434\t\t    35 (29)\r"
                + "   add.BR\t\t\t  1435\r\tAdd\t\t  1004\t  1435\tL     X\r\tSub\t\t  1005\t  1440\tL     X\r"
                + "\t\t\t\t  1442\t\t     6 (6)\r");

        module.Label(0x31E * 2).Should().Be("Add");
        module.Label(0x320 * 2).Should().Be("Sub");
        module.Label(0x322 * 2).Should().Be("Sub");
        module.Label(0x323 * 2).Should().BeNull();
        module.Start.Should().Be(0x301 * 2);

        // The loader starts a program at the second word, where a file from the assembler can have any name or none.
        module = new(
            "   a.BR\t\t\t  1400\r\tAid\t\t  1000\t  1400\tL     X\r\tStart\t\t  1001\t  1401\tL     X\r"
                + "\t\t\t\t  1401\t\t     2 (2)\r");

        module.Start.Should().Be(0x301 * 2);
    }
}
