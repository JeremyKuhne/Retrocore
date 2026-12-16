// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Lisa;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa 2's floppy disk controller against MAME: from power-up, its 6504 must run the same instructions.
/// </summary>
/// <remarks>
///  <para>
///   MAME traces the 6504 as <see cref="LisaMameTraces"/> describes. The test is inconclusive without MAME or the ROM
///   set.
///  </para>
///  <para>
///   Both run 3 seconds from power-up, ours with nothing on the 68000: the program sets up its latches, probes the
///   drives through the state machine's data latch, and settles into its wait. MAME's controller has no state machine,
///   and its data latch reads 0; ours runs a state PROM that only clears the latch, so it reads 0 too. Loops that wait
///   run as many times as the clocks say, so a run of up to 8 addresses repeated back to back counts once, and the two
///   traces may stop a few instructions apart in the last loop.
///  </para>
/// </remarks>
[TestClass]
public class LisaFloppyOracleTests
{
    private const ulong ThreeSeconds = 15_281_280;

    /// <summary>
    ///  Three seconds from power-up.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void StartUpMatchesMame()
    {
        byte[] rom = LisaMameTraces.LoadFloppyRomOrSkip();
        List<ushort> expected = LisaMameTraces.Collapse(LisaMameTraces.RunMame(seconds: 3).Floppy);
        expected.Count.Should().BeGreaterThan(1_000, "MAME's 6504 ran");

        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, rom, LisaVideoProms.IdleFloppyState);
        List<ushort> addresses = [];
        for (ulong clock = 1; clock <= ThreeSeconds; clock++)
        {
            ulong cycles = bus.Floppy.Cycles;
            bus.RunTo(clock);
            if (bus.Floppy.Cycles != cycles && bus.Floppy.Processor.FetchedOpcode)
            {
                addresses.Add((ushort)bus.Floppy.Processor.LastCycle.Address);
            }
        }

        List<ushort> actual = LisaMameTraces.Collapse(addresses);
        int count = Math.Min(expected.Count, actual.Count);
        count.Should().BeGreaterThan(expected.Count - 8, "ours ran as far");
        LisaMameTraces.ShouldMatch(expected[..count], actual[..count]);
    }
}
