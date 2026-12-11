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
    public void InstructionsMatch(string file)
    {
        string root = Path.Join(ExternalTestData.Cache, Pin);
        if (!File.Exists(Path.Join(root, "manifest.json")))
        {
            Assert.Inconclusive($"68000 fixtures are missing from {root}. Run tools\\Fetch-M68000Tests.ps1 with PowerShell 7.");
        }

        List<M68000SingleStepTest> tests = M68000SingleStepFile.Read(ExternalTestData.Read(Pin, $"v1/{file}.json.bin"));
        List<string> failures = [];
        foreach (M68000SingleStepTest test in tests)
        {
            if (Run(test) is { } failure)
            {
                failures.Add($"{test.Name}: {failure}");
            }
        }

        failures.Should().BeEmpty($"{failures.Count} of {tests.Count} failed; first: {string.Join(Environment.NewLine, failures.Take(5))}");
    }

    // Runs one test, returning what differs, or null.
    private static string? Run(M68000SingleStepTest test)
    {
        M68000RecordingBus bus = new();
        foreach ((uint address, ushort value) in test.Initial.Memory)
        {
            bus.Memory[address] = (byte)(value >> 8);
            bus.Memory[address | 1] = (byte)value;
        }

        M68000Processor<M68000RecordingBus> processor = new(bus);
        processor.LoadState(test.Initial.Registers, test.Initial.Ir, test.Initial.Irc);
        List<M68000Transaction> actual = [];
        try
        {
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
        catch (NotSupportedException exception)
        {
            return exception.Message;
        }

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
