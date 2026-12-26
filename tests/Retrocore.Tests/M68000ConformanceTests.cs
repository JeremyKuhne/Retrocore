// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  The 68000 core matches SingleStepTests m68000, generated from MAME's microcoded 68000: registers, prefetch and
///  memory after each instruction, and every bus cycle and idle clock in order.
/// </summary>
/// <remarks>
///  <para>
///   The fixtures live outside the repository, in the external test cache under their pinned revision, where
///   <c>tools/Fetch-M68000Tests.ps1</c> puts them and each file's Git blob hash is checked; without them the tests
///   are inconclusive.
///  </para>
/// </remarks>
[TestClass]
public class M68000ConformanceTests
{
    /// <summary>
    ///  The pinned MIT SingleStepTests m68000 revision, which <c>tools/Fetch-M68000Tests.ps1</c> fetches; change both
    ///  together.
    /// </summary>
    private const string Pin = "64b253116a3de04aaac4346c43680960dc9b67e5";

    /// <summary>
    ///  Every test of an instruction file passes.
    /// </summary>
    /// <param name="file">The file's name without <c>.json.bin</c>.</param>
    [TestMethod]
    [DataRow("NOP")]
    [DataRow("MOVE.q")]
    [DataRow("MOVE.b")]
    [DataRow("MOVE.w")]
    [DataRow("MOVE.l")]
    [DataRow("MOVEA.w")]
    [DataRow("MOVEA.l")]
    [DataRow("LEA")]
    [DataRow("Bcc")]
    [DataRow("BSR")]
    [DataRow("DBcc")]
    [DataRow("JMP")]
    [DataRow("JSR")]
    [DataRow("RTS")]
    [DataRow("ADD.b")]
    [DataRow("ADD.w")]
    [DataRow("ADD.l")]
    [DataRow("SUB.b")]
    [DataRow("SUB.w")]
    [DataRow("SUB.l")]
    [DataRow("AND.b")]
    [DataRow("AND.w")]
    [DataRow("AND.l")]
    [DataRow("OR.b")]
    [DataRow("OR.w")]
    [DataRow("OR.l")]
    [DataRow("EOR.b")]
    [DataRow("EOR.w")]
    [DataRow("EOR.l")]
    [DataRow("CMP.b")]
    [DataRow("CMP.w")]
    [DataRow("CMP.l")]
    [DataRow("ADDX.b")]
    [DataRow("ADDX.w")]
    [DataRow("ADDX.l")]
    [DataRow("SUBX.b")]
    [DataRow("SUBX.w")]
    [DataRow("SUBX.l")]
    [DataRow("CLR.b")]
    [DataRow("CLR.w")]
    [DataRow("CLR.l")]
    [DataRow("NEG.b")]
    [DataRow("NEG.w")]
    [DataRow("NEG.l")]
    [DataRow("NEGX.b")]
    [DataRow("NEGX.w")]
    [DataRow("NEGX.l")]
    [DataRow("NOT.b")]
    [DataRow("NOT.w")]
    [DataRow("NOT.l")]
    [DataRow("TST.b")]
    [DataRow("TST.w")]
    [DataRow("TST.l")]
    [DataRow("ADDA.w")]
    [DataRow("ADDA.l")]
    [DataRow("SUBA.w")]
    [DataRow("SUBA.l")]
    [DataRow("CMPA.w")]
    [DataRow("CMPA.l")]
    [DataRow("EXT.w")]
    [DataRow("EXT.l")]
    [DataRow("SWAP")]
    [DataRow("EXG")]
    [DataRow("Scc")]
    [DataRow("PEA")]
    [DataRow("ASL.b")]
    [DataRow("ASL.w")]
    [DataRow("ASL.l")]
    [DataRow("ASR.b")]
    [DataRow("ASR.w")]
    [DataRow("ASR.l")]
    [DataRow("LSL.b")]
    [DataRow("LSL.w")]
    [DataRow("LSL.l")]
    [DataRow("LSR.b")]
    [DataRow("LSR.w")]
    [DataRow("LSR.l")]
    [DataRow("ROL.b")]
    [DataRow("ROL.w")]
    [DataRow("ROL.l")]
    [DataRow("ROR.b")]
    [DataRow("ROR.w")]
    [DataRow("ROR.l")]
    [DataRow("ROXL.b")]
    [DataRow("ROXL.w")]
    [DataRow("ROXL.l")]
    [DataRow("ROXR.b")]
    [DataRow("ROXR.w")]
    [DataRow("ROXR.l")]
    [DataRow("BTST")]
    [DataRow("BCHG")]
    [DataRow("BCLR")]
    [DataRow("BSET")]
    [DataRow("MOVEM.w")]
    [DataRow("MOVEM.l")]
    [DataRow("MULU")]
    [DataRow("MULS")]
    [DataRow("DIVU")]
    [DataRow("DIVS")]
    [DataRow("ABCD")]
    [DataRow("SBCD")]
    [DataRow("NBCD")]
    [DataRow("MOVEP.w")]
    [DataRow("MOVEP.l")]
    [DataRow("LINK")]
    [DataRow("UNLINK")]
    [DataRow("CHK")]
    [DataRow("ANDItoCCR")]
    [DataRow("ANDItoSR")]
    [DataRow("EORItoCCR")]
    [DataRow("EORItoSR")]
    [DataRow("ORItoCCR")]
    [DataRow("ORItoSR")]
    [DataRow("ILLEGAL_LINEA")]
    [DataRow("ILLEGAL_LINEF")]
    [DataRow("MOVEfromSR")]
    [DataRow("MOVEfromUSP")]
    [DataRow("MOVEtoCCR")]
    [DataRow("MOVEtoSR")]
    [DataRow("MOVEtoUSP")]
    [DataRow("RESET")]
    [DataRow("RTE")]
    [DataRow("RTR")]
    [DataRow("STOP")]
    [DataRow("TAS")]
    [DataRow("TRAP")]
    [DataRow("TRAPV")]
    public void InstructionsMatch(string file)
    {
        string root = Path.Join(ExternalTestData.Cache, Pin);
        if (!File.Exists(Path.Join(root, "manifest.json")))
        {
            Assert.Inconclusive($"68000 fixtures are missing from {root}. Run tools\\Fetch-M68000Tests.ps1 with PowerShell 7.");
        }

        List<M68000SingleStepTest> tests = M68000SingleStepFile.Read(ExternalTestData.Read(Pin, $"v1/{file}.json.bin"));
        List<string> failures = [];
        List<string> plain = [];
        M68000RecordingBus bus = new();
        M68000Processor<M68000RecordingBus> processor = new(bus);
        foreach (M68000SingleStepTest test in tests)
        {
            if (Run(test, processor) is { } failure)
            {
                failures.Add($"{test.Name}: {failure}");
                if (!test.Transactions.Any(IsAddressError))
                {
                    plain.Add($"{test.Name}: {failure}");
                }
            }
        }

        // Failures without an address error come first: they are usually the simpler mistakes.
        failures.Should().BeEmpty(
            $"{failures.Count} of {tests.Count} failed, {plain.Count} without an address error; first: {string.Join(Environment.NewLine, plain.Concat(failures.Except(plain)).Take(5))}");
    }

    private static bool IsAddressError(M68000Transaction transaction) =>
        transaction.Kind is M68000TransactionKind.ReadAddressError or M68000TransactionKind.WriteAddressError;

    /// <summary>
    ///  Reusing an opcode's decode must give the same steps as its first decode, even when operands or flags change.
    /// </summary>
    [TestMethod]
    public void ReusingDecodesKeepsEveryCycle()
    {
        M68000Processor<M68000RecordingBus> warm = new(new());
        M68000Processor<M68000RecordingBus> cold = new(new());
        M68000Registers first = new()
        {
            ProgramCounter = 0x1004,
            SupervisorStackPointer = 0x2000,
            UserStackPointer = 0x3000,
            StatusRegister = 0x2000
        };

        M68000Registers changed = first;
        changed.D0 = changed.D1 = changed.D2 = changed.D3 = changed.D4 = changed.D5 = changed.D6 = changed.D7 = 31;
        List<M68000Transaction> warmCycles = [];
        List<M68000Transaction> coldCycles = [];
        for (int opcode = 0; opcode <= ushort.MaxValue; opcode++)
        {
            RunInstruction(warm, first, (ushort)opcode, 0, warmCycles);

            // GE/LT need N and V to differ; the other conditions, including TRAPV, are covered with all four set.
            changed.StatusRegister = (opcode & 0xFF00) is 0x5C00 or 0x5D00 ? (ushort)0x0D : (ushort)0x0F;
            RunInstruction(warm, changed, (ushort)opcode, 0xFFFF, warmCycles);
            RunInstruction(cold, changed, (ushort)opcode, 0xFFFF, coldCycles);

            if (!warmCycles.SequenceEqual(coldCycles)
                || warm.SaveState(out ushort warmIr, out ushort warmIrc) != cold.SaveState(out ushort coldIr, out ushort coldIrc)
                || warmIr != coldIr
                || warmIrc != coldIrc)
            {
                Assert.Fail($"Reusing the decode of ${opcode:X4} changed the instruction's execution.");
            }
        }
    }

    private static void RunInstruction(
        M68000Processor<M68000RecordingBus> processor, M68000Registers registers, ushort ir, ushort irc,
        List<M68000Transaction> actual)
    {
        processor.Bus.Memory.Clear();
        processor.Bus.Cycles.Clear();
        processor.LoadState(registers, ir, irc);
        actual.Clear();
        RecordCycles(processor, actual);
    }

    // Runs one test, returning what differs, or null.
    private static string? Run(M68000SingleStepTest test, M68000Processor<M68000RecordingBus> processor)
    {
        M68000RecordingBus bus = processor.Bus;
        bus.Memory.Clear();
        bus.Cycles.Clear();
        foreach ((uint address, ushort value) in test.Initial.Memory)
        {
            bus.Memory[address] = (byte)(value >> 8);
            bus.Memory[address | 1] = (byte)value;
        }

        processor.LoadState(test.Initial.Registers, test.Initial.Ir, test.Initial.Irc);
        List<M68000Transaction> actual = [];
        RecordCycles(processor, actual);

        List<M68000Transaction> expected = Merge(test.Transactions.Select(transaction =>
            transaction.Kind is M68000TransactionKind.ReadAddressError or M68000TransactionKind.WriteAddressError
                ? new M68000Transaction(M68000TransactionKind.Idle, transaction.Clocks, 0, 0, 0, M68000DataStrobes.None)
                : transaction));

        List<M68000Transaction> got = Merge(actual);
        for (int index = 0; index < Math.Max(expected.Count, got.Count); index++)
        {
            M68000Transaction? want = index < expected.Count ? expected[index] : null;
            M68000Transaction? have = index < got.Count ? got[index] : null;
            if (want != have)
            {
                return $"transaction {index}: expected {want}, got {have}"
                    + $"{Environment.NewLine}  expected: {string.Join("; ", expected)}{Environment.NewLine}  got:      {string.Join("; ", got)}";
            }
        }

        M68000Registers registers = processor.SaveState(out ushort ir, out ushort irc);
        if (registers != test.Final.Registers)
        {
            return $"registers: expected {test.Final.Registers}, got {registers}";
        }

        if (ir != test.Final.Ir || irc != test.Final.Irc)
        {
            return $"prefetch: expected ${test.Final.Ir:X4} ${test.Final.Irc:X4}, got ${ir:X4} ${irc:X4}";
        }

        foreach ((uint address, ushort value) in test.Final.Memory)
        {
            ushort have = (ushort)((bus.Memory.GetValueOrDefault(address) << 8) | bus.Memory.GetValueOrDefault(address | 1));
            if (have != value)
            {
                return $"memory ${address:X6}: expected ${value:X4}, got ${have:X4}";
            }
        }

        return null;
    }

    private static void RecordCycles(M68000Processor<M68000RecordingBus> processor, List<M68000Transaction> actual)
    {
        M68000RecordingBus bus = processor.Bus;
        do
        {
            ulong before = processor.Clocks;
            int cycles = bus.Cycles.Count;
            processor.Step();
            int clocks = (int)(processor.Clocks - before);
            actual.Add(bus.Cycles.Count > cycles
                ? bus.Cycles[^1] with { Clocks = clocks }
                : new(M68000TransactionKind.Idle, clocks, 0, 0, 0, M68000DataStrobes.None));
        }
        while (!processor.IsInstructionBoundary && actual.Count < 200);
    }

    // Joins adjacent idle clocks, as the two sides split them differently.
    private static List<M68000Transaction> Merge(IEnumerable<M68000Transaction> transactions)
    {
        List<M68000Transaction> merged = [];
        foreach (M68000Transaction transaction in transactions)
        {
            if (transaction.Kind == M68000TransactionKind.Idle && merged.Count > 0 && merged[^1].Kind == M68000TransactionKind.Idle)
            {
                merged[^1] = merged[^1] with { Clocks = merged[^1].Clocks + transaction.Clocks };
            }
            else if (transaction.Kind != M68000TransactionKind.Idle || transaction.Clocks != 0)
            {
                merged.Add(transaction);
            }
        }

        return merged;
    }
}
