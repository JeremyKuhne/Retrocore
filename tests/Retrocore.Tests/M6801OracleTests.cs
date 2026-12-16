// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  The MC6801 microcomputer against MAME's traces of the Adam's 6801s.
/// </summary>
[TestClass]
public class M6801OracleTests
{
    /// <summary>
    ///  The keyboard's 6801, with no key down and the network idle, runs as MAME's does: the same instructions,
    ///  cycles and registers up to its first read of the counter, then its output compare interrupt at the same rate
    ///  until the Adam's master resets it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The traces part at the ROM's first read of the counter (<c>LDD $09</c> at <c>$F814</c>). MAME counts the
    ///   timer from the first instruction and reads it as of the instruction's start; here the counter runs from
    ///   reset, as the manual has it, through the reset sequence's five cycles, and the high byte is read in the
    ///   instruction's third cycle, seven counts more.
    ///  </para>
    ///  <para>
    ///   <c>RETROCORE_KB_TRACE</c> names a trace file from <c>tools/AdamOracle.lua</c> to use in place of running
    ///   MAME, for runs over and over while debugging.
    ///  </para>
    ///  <para>
    ///   The ROM sets each compare 946 counts past its read of the counter, so the interrupt's period is that plus
    ///   the latency from the match to the read. MAME takes the interrupt at the instruction after the one where the
    ///   match falls; here the flag is sampled in the instruction's last cycle, which can take one instruction
    ///   more. The periods agree within two cycles.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void KeyboardMatchesMame()
    {
        byte[] rom = AdamMameTraces.LoadRomOrSkip("adam_kb", "keyboard.u2");
        List<AdamTraceRow> expected = Environment.GetEnvironmentVariable("RETROCORE_KB_TRACE") is { } file
            ? AdamMameTraces.Parse(File.ReadLines(file))
            : AdamMameTraces.Trace(":net1:kb:u2", 0.3);

        M6801TestPins pins = new();
        pins.Inputs[1] = 0xFF;
        pins.Inputs[2] = 0x0F;
        pins.Inputs[3] = 0xFF;
        pins.Inputs[4] = 0xFF;
        M6801Microcomputer<RamBus, M6801TestPins> mcu = new(new RamBus(new byte[0x10000]), pins, rom);
        mcu.Reset();
        List<AdamTraceRow> actual = AdamMameTraces.Trace(mcu, expected.Count);

        int index = 0;
        while (index < expected.Count && actual[index] == expected[index])
        {
            index++;
        }

        expected[index].PC.Should().Be(0xF816, "the first row after the counter read is where the traces part");
        expected[index - 1].PC.Should().Be(0xF814);
        (actual[index].B - expected[index].B).Should().Be(7, "the counter counts the reset and reads mid-instruction");

        // The output compare handler starts at $FC27.
        List<ulong> mame = [.. expected.Where(row => row.PC == 0xFC27).Select(row => row.Cycles)];
        List<ulong> ours = [.. actual.Where(row => row.PC == 0xFC27 && row.Cycles <= expected[^1].Cycles).Select(row => row.Cycles)];
        mame.Count.Should().BeGreaterThan(200, "MAME's trace runs long enough");
        ours.Should().HaveCount(mame.Count);
        double mamePeriod = (double)(mame[^1] - mame[0]) / (mame.Count - 1);
        double period = (double)(ours[^1] - ours[0]) / (ours.Count - 1);
        period.Should().BeApproximately(mamePeriod, 2);
    }
}
