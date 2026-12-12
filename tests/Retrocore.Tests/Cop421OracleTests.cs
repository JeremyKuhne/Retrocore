// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Cop400;

namespace Retrocore.Tests;

/// <summary>
///  The COP421 against MAME: from power-on, the Lisa 2's I/O board COP (341-0064A) must run the same instructions.
/// </summary>
/// <remarks>
///  <para>
///   MAME traces the COP as <see cref="LisaMameTraces"/> describes. The test is inconclusive without MAME or the ROM
///   set. <see cref="LisaCopsOracleTests"/> runs the firmware further, on the Lisa's wiring.
///  </para>
///  <para>
///   Our COP runs alone, its inputs held: G at 4, L at $FF and SI high, which is what MAME's Lisa shows it through
///   start-up. Loops that wait on the timer run as many times as the clocks say, and MAME's timer phase depends on its
///   scheduler, so a run of up to 8 addresses repeated back to back counts once. The firmware tests the power switch on
///   G3 with <c>SKGBZ 3</c> at $25E, $262 and, in a loop, $276; the comparison stops where MAME's switch first reads 1,
///   the first time the test at $276 doesn't skip. Ours, its G3 held at 0, skips at every visit, so it stops at the
///   same visit by counting them.
///  </para>
/// </remarks>
[TestClass]
public class Cop421OracleTests
{
    // SKGBZ 3, and the RET it skips while the power switch reads 0.
    private const ushort PowerSwitchTest = 0x276;
    private const ushort PowerSwitchOn = 0x278;

    /// <summary>
    ///  Start-up, until MAME's power switch first reads 1: RAM clearing, the timer waits and the serial handshake.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void StartUpMatchesMame()
    {
        byte[] rom = LisaMameTraces.LoadRomOrSkip();
        List<ushort> mame = LisaMameTraces.CutBefore(LisaMameTraces.RunMame(seconds: 1).Io, PowerSwitchTest, PowerSwitchOn);
        int tests = mame.Count(address => address == PowerSwitchTest);
        tests.Should().BeGreaterThan(1, "the switch reads 0 at first");
        List<ushort> expected = LisaMameTraces.Collapse(mame);
        expected.Count.Should().BeGreaterThan(400, "MAME reached the power switch test");
        LisaMameTraces.ShouldMatch(expected, LisaMameTraces.Collapse(RunCop(rom, tests)));
    }

    // The address of each instruction run, skipped ones left out as in MAME's trace, through the given number of
    // power switch tests.
    private static List<ushort> RunCop(byte[] rom, int tests)
    {
        Cop421TestPins pins = new() { GInput = 4, LInput = 0xFF, SerialInput = true };
        Cop421Processor<Cop421TestPins> cop = new(rom, pins);
        List<ushort> addresses = [];
        while (addresses.Count < 1_000_000)
        {
            if (cop.IsInstructionBoundary && !cop.Skipping)
            {
                addresses.Add((ushort)cop.ProgramCounter);
                if (cop.ProgramCounter == PowerSwitchTest && --tests == 0) { break; }
            }

            cop.Step();
        }

        return addresses;
    }
}
