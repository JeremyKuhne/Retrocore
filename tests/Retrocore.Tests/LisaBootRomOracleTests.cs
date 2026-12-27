// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Lisa;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa 2's boot ROM against MAME: from reset, the 68000 must run the same instructions until the boot ROM first
///  waits on the I/O board's COP, and in the same clocks until it first accesses a VIA.
/// </summary>
/// <remarks>
///  <para>
///   MAME traces the 68000 as <see cref="LisaMameTraces"/> describes, with the 68000's clocks at each instruction,
///   on its 2 MB of memory. The test is inconclusive without MAME or the ROM sets.
///  </para>
///  <para>
///   The boot ROM checks the ROM, the MMU, sizes and tests memory, sets up the SCC and tests the parallel port VIA, and
///   then sends the COP its first command, at <c>$FE0956</c>, waiting at <c>$FE097C</c> for the COP to take it. Up
///   to there the two must agree on every instruction, and up to the first access of a VIA on the clocks between them,
///   which checks the 68000's timing and the 4-clock memory cycles. MAME's 68000 doesn't wait for the E clock in a VIA's
///   cycle, as the chip does and ours, so the clocks part there. MAME counts 4 clocks fewer for the reset exception (36, where the 68000's manual
///   gives 40), so its clocks are compared from its first instruction. How long the COP takes then depends on how
///   MAME interleaves the processors, so the comparison stops there.
///  </para>
///  <para>
///   MAME runs the 68000 from power-up, as the reset that follows its <c>lisa.cpp</c>'s <c>machine_start</c> resumes
///   the 68000 that suspended (its trace starts at clock 36); ours waits for the COP to turn the power on, as the Lisa
///   does. The boot ROM doesn't see the difference until it talks to the COP.
///  </para>
/// </remarks>
[TestClass]
public class LisaBootRomOracleTests
{
    private const uint FirstCopWait = 0xFE_097C;

    /// <summary>
    ///  From reset to the first wait on the COP.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void StartUpMatchesMame()
    {
        LisaMachine machine = LisaRoms.CreateMachine(ramSize: LisaBus.MaximumRamSize);
        LisaMameTraces.LoadRomOrSkip();
        List<(uint Address, ulong Clocks)> expected = LisaMameTraces.RunMameMain(seconds: 1);
        int end = expected.FindIndex(instruction => instruction.Address == FirstCopWait);
        end.Should().BeGreaterThan(100_000, "MAME's 68000 reached the COP");
        expected = expected[..(end + 1)];

        List<(uint Address, ulong Clocks)> actual = [];
        int firstVia = int.MaxValue;
        ulong limit = LisaMachine.ClocksPerSecond;
        while (actual.Count < expected.Count && machine.Clock < limit)
        {
            machine.Step();
            if (firstVia == int.MaxValue
                && machine.Bus.LastOperation != BusOperation.None
                && (machine.Bus.LastAddress & 0xFF_F800) == 0xFC_D800)
            {
                firstVia = actual.Count;
            }

            if (machine.IsRunning && machine.Processor.IsInstructionBoundary && !machine.Processor.IsHalted)
            {
                actual.Add((machine.Processor.Registers.ProgramCounter, machine.Processor.Clocks));
            }
        }

        actual.Count.Should().Be(expected.Count, "ours ran as far");
        firstVia.Should().BeInRange(80_000, expected.Count, "the memory test comes before the VIAs");
        for (int i = 0; i < expected.Count; i++)
        {
            ulong expectedClocks = expected[i].Clocks - expected[0].Clocks;
            ulong actualClocks = actual[i].Clocks - actual[0].Clocks;
            if (actual[i].Address != expected[i].Address || (i < firstVia && actualClocks != expectedClocks))
            {
                int first = Math.Max(0, i - 8);
                string context = string.Join(
                    '\n',
                    Enumerable.Range(first, Math.Min(12, expected.Count - first)).Select(j => Line(j)));

                Assert.Fail($"Instruction {i} differs (MAME, then ours):\n{context}");
            }
        }

        string Line(int j)
        {
            ulong mame = expected[j].Clocks - expected[0].Clocks;
            ulong ours = actual[j].Clocks - actual[0].Clocks;
            return $"{expected[j].Address:X6} {mame,9}    {actual[j].Address:X6} {ours,9}";
        }
    }
}
