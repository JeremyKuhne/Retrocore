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
}
