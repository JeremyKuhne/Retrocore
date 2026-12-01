// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C64;
// An instruction's address with the registers before it; the B flag is left out, since MAME shows it set.
using Row = (ushort Pc, byte A, byte X, byte Y, byte P, byte S);

namespace Retrocore.Tests;

/// <summary>
///  The 64 against MAME: from power-on to <c>READY.</c> and on, the ROMs must run the same instructions with the same
///  registers.
/// </summary>
/// <remarks>
///  <para>
///   MAME (<c>RETROCORE_MAME</c>, or <c>%USERPROFILE%\Retrocore\mame\mame.exe</c>) runs <c>tools\PetOracle.lua</c>,
///   which traces the 64's 6510 (tag <c>u7</c>); the serial bus's drive slot is left empty. The jiffy interrupt is
///   CIA 1's timer A on both, so the interrupts come at the same instructions; the comparison still leaves them out,
///   as the PET's and VIC-20's do, since MAME logs the instruction it takes one at twice.
///  </para>
///  <para>
///   MAME's VIC-II takes no cycles from the processor on bad lines, so the traces check the instructions and their
///   registers, not the bad lines' timing; the VICE VIC-II test programs check that (phase C1e).
///  </para>
/// </remarks>
[TestClass]
public class C64OracleTests
{
    // MAME's frame at three seconds falls a hair before them on its clock, so the script is asked for that frame by a
    // time just before it.
    private const double MameEnd = 2.999;

    /// <summary>
    ///  From power-on through the RAM test, the banner and <c>READY.</c> to the wait for a key.
    /// </summary>
    /// <param name="model">The VIC-II.</param>
    /// <param name="mameMachine">MAME's machine.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(VicIIModel.Mos6567R8, "c64")]
    [DataRow(VicIIModel.Mos6569, "c64p")]
    public void BootMatchesMame(VicIIModel model, string mameMachine)
    {
        string mame = Environment.GetEnvironmentVariable("RETROCORE_MAME")
            ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

        string roms = Path.Join(Path.GetDirectoryName(C64MachineTests.RomRoot), "mame");
        if (!File.Exists(mame) || !File.Exists(Path.Join(roms, mameMachine + ".zip")))
        {
            Assert.Inconclusive("MAME or the 64's ROM sets are missing.");
        }

        C64Machine machine = C64MachineTests.Machine(model);
        Compare(mame, machine, [mameMachine, "-iec8", ""], roms);
        machine.ReadTextScreen().Should().Contain(line => line.StartsWith("READY.", StringComparison.Ordinal));
    }

    // Traces MAME and the machine for three emulated seconds and compares them instruction by instruction.
    private static void Compare(C64Machine machine, List<Row> expected)
    {
        ushort irq = (ushort)(machine.Bus.Peek(0xFFFE) | (machine.Bus.Peek(0xFFFF) << 8));
        List<Row> actual = PetOracleTests.Collapse(
            WithoutRasterWait(PetOracleTests.WithoutInterrupts(RunMachine(machine, seconds: 3), irq, machine.Bus.Peek)));

        expected.Count.Should().BeGreaterThan(5_000, "MAME ran");
        int count = Math.Min(expected.Count, actual.Count);
        for (int i = 0; i < count; i++)
        {
            if (expected[i] != actual[i])
            {
                string context = string.Join(
                    '\n',
                    Enumerable.Range(Math.Max(0, i - 8), Math.Min(12, count - Math.Max(0, i - 8)))
                        .Select(j => $"{PetOracleTests.Show(expected[j])}    {PetOracleTests.Show(actual[j])}"));

                Assert.Fail($"Instruction {i} of {count} differs (MAME, then ours):\n{context}");
            }
        }

        // Both end in the same loop, each counted once.
        Math.Abs(expected.Count - actual.Count).Should().BeLessThan(16);
    }

    private static void Compare(string mame, C64Machine machine, List<string> arguments, string roms)
    {
        ushort irq = (ushort)(machine.Bus.Peek(0xFFFE) | (machine.Bus.Peek(0xFFFF) << 8));
        Dictionary<string, string> environment = [];
        environment["RETRO_CPU"] = "u7";
        List<Row> expected = PetOracleTests.Collapse(WithoutOneShotStart(WithoutRasterWait(
            PetOracleTests.WithoutInterrupts(
                PetOracleTests.RunMame(mame, arguments, roms, seconds: MameEnd, "PetOracle.lua", environment),
                irq,
                machine.Bus.Peek))));

        Compare(machine, expected);
    }

    // MAME's VIC-II does not take the bus on bad lines: across every instruction of its trace the beam moves as many
    // cycles as the processor runs. Ours does, as the chip does, so once CINT turns the screen on our raster runs
    // ahead of MAME's, and the kernal's wait for line 0 before it tells PAL from NTSC ($FF5E-$FF61) loops a different
    // number of times; its rows are left out, and its answer, $02A6, is checked by C64MachineTests.
    private static IEnumerable<Row> WithoutRasterWait(IEnumerable<Row> rows) =>
        rows.Where(row => row.Pc is not (0xFF5E or 0xFF61));

    // MAME's 6526 starts a stopped one-shot timer when its high byte is written; the 6526 does not (VICE's
    // irqdelay-cia1-4-old program, run on one, sees no underflow from it). So the kernal's first read of CRA at $FF73,
    // after IOINIT wrote timer A's latch with CRA one-shot and stopped, shows START in MAME's A at $FF76. The next
    // instruction masks START off; only that bit of MAME's first $FF76 row is left out, and ours is compared whole.
    private static IEnumerable<Row> WithoutOneShotStart(IEnumerable<Row> rows)
    {
        bool first = true;
        foreach (Row row in rows)
        {
            if (first && row.Pc == 0xFF76)
            {
                first = false;
                yield return row with { A = (byte)(row.A & 0xFE) };
                continue;
            }

            yield return row;
        }
    }

    private static List<Row> RunMachine(C64Machine machine, int seconds)
    {
        // The registers' power-on contents are happenstance; take MAME's once the reset sequence is done.
        for (int i = 0; i < 7; i++)
        {
            machine.StepCycle();
        }

        ProcessorRegisters start = machine.Processor.Registers;
        start.Accumulator = 0;
        start.X = 0x80;
        start.Y = 0;
        start.StackPointer = 0xFD;
        start.Status |= StatusRegister.Zero;
        machine.Processor.Registers = start;

        List<Row> rows = [];
        ulong end = (ulong)(seconds * machine.CpuHertz);
        while (machine.Processor.CycleCount < end)
        {
            ProcessorRegisters r = machine.Processor.Registers;
            rows.Add((r.ProgramCounter, r.Accumulator, r.X, r.Y, (byte)((byte)r.Status & 0xEF), r.StackPointer));
            machine.StepInstruction();
        }

        return rows;
    }
}
