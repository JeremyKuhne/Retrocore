// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68030;

namespace Retrocore.Tests;

/// <summary>
///  The 68030's clocks: the manual's own examples (MC68030UM 11.3.4 to 11.5), and loops timed on a real one.
/// </summary>
[TestClass]
public sealed class M68030TimingTests
{
    private const uint InstructionCache = 0x0001;
    private const uint BothCaches = 0x2101;

    /// <summary>
    ///  The manual's examples, with the instructions in the cache. The last one has the operands in the data cache too.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Three differ from the manual. Its first has SUBA.L, but uses the table's clocks for SUBA.W. The fifth is 116
    ///   clocks there, with the clocks of a general base for [[$0030,A4]], which has a faster line of its own in the
    ///   table. The last is 45 clocks there: it charges the three writes' waits to the instructions, where the chip
    ///   goes on while it writes (see <see cref="LoopsMeasuredOnTheChip"/>), and it leaves out the wait of the read
    ///   that TAS always does on the bus.
    ///  </para>
    /// </remarks>
    /// <param name="expected">The clocks.</param>
    /// <param name="cacheControl">The caches that are on.</param>
    /// <param name="waits">The wait clocks of each bus cycle.</param>
    /// <param name="lines">The instructions.</param>
    [TestMethod]
    [DataRow(6, InstructionCache, 0, "ADD.L A1,D1", "SUBA.W D1,A2")]
    [DataRow(
        40,
        InstructionCache,
        0,
        "ADD.L -[A1],D1",
        "AND.L D1,[[A2]]",
        "MOVE.L [A6],[$0008,A1]",
        "TAS [A3]+",
        "NEG.L D3")]
    [DataRow(12, InstructionCache, 0, "EORI.W #$0400,-[A1]", "ADDI.L #$006000FF,D1")]
    [DataRow(160, InstructionCache, 0, "MULU.L D7,D1:D2", "BFCLR [$6000].W{0:8}", "DIVS.L #$00010000,D3:D4")]
    [DataRow(
        114,
        InstructionCache,
        2,
        "MOVE.L [$0800.W,A2,D3.L],[A5,D2.L]",
        "ADD.L D1,[[$0030.W,A4]]",
        "BFCLR [$0020,A5]{1:5}",
        "BFTST [$0011.W,A3,D3.L]{31:31}",
        "MOVEM.L [[A1,D1.L]],A1-A4")]
    [DataRow(41, BothCaches, 2, "ADD.L -[A1],D1", "AND.L D1,[[A2]]", "MOVE.L [A6],[$0008,A1]", "TAS [A3]+")]
    public void ManualsExamples(int expected, uint cacheControl, int waits, params string[] lines)
    {
        var machine = new M68030TestMachine(["NOP", .. lines]);
        machine.Bus.WaitClocks = waits;
        M68030Registers registers = machine.Registers with
        {
            CacheControl = cacheControl,
            A1 = 0x4010,
            A2 = 0x4150,
            A3 = 0x4250,
            A4 = 0x4340,
            A5 = 0x4430,
            A6 = 0x4560
        };

        // The pointers that the indirect addresses go through.
        foreach (uint pointer in (uint[])[0x4150, 0x4370, 0x4010])
        {
            machine.WriteLong(pointer, 0x4680);
        }

        // The first time through fills the caches.
        machine.Registers = registers;
        machine.Step(lines.Length + 1);
        machine.Registers = registers;
        machine.Step();
        machine.Step(lines.Length).Should().Be(expected);
    }

    /// <summary>
    ///  Loops timed on an Amiga 4000's 68030. Andrew Hutchings recorded them for Copperline, and the MIT-licensed
    ///  tools/bench020030/README.md of benletchford/m68k-rs has the table.
    /// </summary>
    /// <param name="expected">The clocks measured.</param>
    /// <param name="waits">The wait clocks of its memory.</param>
    /// <param name="lines">The loop's instructions before its DBRA.</param>
    [TestMethod]
    [DataRow(6.01, 3)]
    [DataRow(8.03, 3, "MOVE.W D2,D0")]
    [DataRow(36.02, 3, "MULU #$5555,D5")]
    [DataRow(120.08, 3, "MOVEM.L D0-D6/A1-A4,-[A7]", "MOVEM.L [A7]+,D0-D6/A1-A4")]
    [DataRow(18.02, 3, "MOVE.L [A0],D0", "LEA [$0010,A0],A0")]
    [DataRow(12.00, 3, "MOVE.L D1,[A0]", "LEA [$0010,A0],A0")]
    [DataRow(14.19, 12, "MOVE.L D1,[A0]", "LEA [$0010,A0],A0")]
    public void LoopsMeasuredOnTheChip(double expected, int waits, params string[] lines)
    {
        var machine = new M68030TestMachine([.. lines.Prepend("Loop:"), "DBRA D7,Loop"]);
        machine.Bus.WaitClocks = waits;
        machine.Registers = machine.Registers with { CacheControl = BothCaches, D7 = 1000, A0 = 0x20000 };
        int instructions = lines.Length + 1;
        machine.Step(4 * instructions);
        (machine.Step(100 * instructions) / 100.0).Should().BeApproximately(expected, 0.25);
    }

    /// <summary>
    ///  The same machine's BSR to an RTS, whose return address is in the data cache as soon as it is written.
    /// </summary>
    [TestMethod]
    public void SubroutineMeasuredOnTheChip()
    {
        var machine = new M68030TestMachine("Loop: BSR Sub", "DBRA D7,Loop", "NOP", "Sub: RTS");
        machine.Bus.WaitClocks = 12;
        machine.Registers = machine.Registers with { CacheControl = BothCaches, D7 = 1000 };
        machine.Step(12);
        (machine.Step(300) / 100.0).Should().BeApproximately(21.08, 0.25);
    }

    /// <summary>
    ///  Without the instruction cache the processor waits for instructions. Two clocks are all that a register move
    ///  takes, and a longword holds two of them.
    /// </summary>
    /// <param name="waits">The wait clocks of each bus cycle.</param>
    /// <param name="expected">The clocks of a pair of moves.</param>
    [TestMethod]
    [DataRow(0, 4)]
    [DataRow(2, 4)]
    [DataRow(6, 8)]
    public void InstructionsFromMemory(int waits, int expected)
    {
        var machine = new M68030TestMachine([.. Enumerable.Repeat("MOVE.L D0,D1", 64)]);
        machine.Bus.WaitClocks = waits;
        machine.Step(8);
        machine.Step(40).Should().Be(20 * expected);
    }
}
