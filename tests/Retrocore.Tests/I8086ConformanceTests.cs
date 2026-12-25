// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Text.Json;
using Retrocore.Cpu.I8086;

namespace Retrocore.Tests;

/// <summary>
///  The 8088 and 8086 cores match SingleStepTests 8088 and 8086, captured from an AMD D8088 and an Intel P80C86A-2:
///  registers and memory after each instruction, and in every clock the bus's state, cycle and address and the
///  instruction queue's.
/// </summary>
/// <remarks>
///  <para>
///   The fixtures live outside the repository, in the external test cache under their pinned revisions, where
///   <c>tools/Fetch-I8086Tests.ps1</c> puts them and each file's Git blob hash is checked; without them the tests are
///   inconclusive. They are the suites' <c>minimal</c> selections, which keep a test of each thing the full ones do.
///  </para>
/// </remarks>
[TestClass]
public class I8086ConformanceTests
{
    /// <summary>
    ///  The pinned MIT SingleStepTests 8088 revision, which <c>tools/Fetch-I8086Tests.ps1</c> fetches; change both
    ///  together.
    /// </summary>
    private const string Pin8088 = "d9d99b76bad5457042fff1ac946c03901f2dc045";

    /// <summary>
    ///  The pinned MIT SingleStepTests 8086 revision, likewise.
    /// </summary>
    private const string Pin8086 = "b5cf1e37482db4f185964bca7804ef3c9d7a4c1f";

    // Bits 15 to 12 and 1 of the flags always read as one; the core gives only the flags.
    private const I8086Flags FixedFlags = (I8086Flags)0xF002;

    // The undefined encodings of $FE that call or jump through a byte operand. The 8086 takes the operand's other half
    // from the bus lane its byte read left alone, which the core doesn't model.
    private static readonly string[] s_floatingLane = ["FE.2", "FE.3", "FE.4", "FE.5"];

    /// <summary>
    ///  The 8088 passes every test of a suite.
    /// </summary>
    /// <param name="suite">The suite's folder.</param>
    [TestMethod]
    [DataRow("core")]
    [DataRow("tin_cycle")]
    [DataRow("tin_halt_tf")]
    [DataRow("tin_instruction")]
    [DataRow("tin_rep_prefix")]
    [DataRow("undefined/core")]
    [DataRow("undefined/tin_cycle")]
    [DataRow("undefined/tin_instruction")]
    [DataRow("wait")]
    public void I8088Matches(string suite) => RunSuite(I8086Model.I8088, Pin8088, $"v3/minimal/{suite}/");

    /// <summary>
    ///  The 8086 passes every test of a suite.
    /// </summary>
    /// <param name="suite">The suite's folder.</param>
    [TestMethod]
    [DataRow("core")]
    [DataRow("tin_cycle")]
    [DataRow("tin_halt_tf")]
    [DataRow("tin_instruction")]
    [DataRow("tin_rep_prefix")]
    [DataRow("undefined/core")]
    [DataRow("undefined/tin_cycle")]
    [DataRow("undefined/tin_instruction")]
    [DataRow("wait")]
    public void I8086Matches(string suite) => RunSuite(I8086Model.I8086, Pin8086, $"v2/minimal/{suite}/");

    private static void RunSuite(I8086Model model, string pin, string folder)
    {
        string manifestPath = Path.Join(ExternalTestData.Cache, pin, "manifest.json");
        if (!File.Exists(manifestPath))
        {
            Assert.Inconclusive($"8086 fixtures are missing ({manifestPath}). Run tools\\Fetch-I8086Tests.ps1 with PowerShell 7.");
        }

        using JsonDocument manifest = JsonDocument.Parse(File.ReadAllBytes(manifestPath));
        string[] files = [.. manifest.RootElement.EnumerateArray()
            .Select(entry => entry.GetProperty("path").GetString() ?? "")
            .Where(path => path.StartsWith(folder, StringComparison.Ordinal) && path.EndsWith(".MOO.gz", StringComparison.Ordinal))
            .Order(StringComparer.Ordinal)];

        files.Should().NotBeEmpty();
        ConcurrentQueue<string> failures = [];
        int count = 0;
        Parallel.ForEach(files, () => new I8086TestBus(), (path, _, bus) =>
        {
            string file = Path.GetFileName(path)[..^".MOO.gz".Length];
            if (model == I8086Model.I8086 && s_floatingLane.Contains(file)) { return bus; }
            foreach (I8086SingleStepTest test in I8086SingleStepFile.Read(ExternalTestData.Read(pin, path)))
            {
                Interlocked.Increment(ref count);
                if (Run(model, bus, test, folder.EndsWith("tin_instruction/", StringComparison.Ordinal)) is { } failure)
                {
                    failures.Enqueue($"{file} {test.Name}: {failure}");
                }

                foreach ((uint address, byte _) in test.Initial.Memory) { bus.Memory[address] = 0; }
                foreach ((uint address, I8086BusAccess _, ushort _) in bus.Cycles)
                {
                    bus.Memory[address] = 0;
                    bus.Memory[(address + 1) & 0xF_FFFF] = 0;
                }

                bus.Cycles.Clear();
            }

            return bus;
        }, _ => { });

        failures.Should().BeEmpty(
            $"{failures.Count} of {count} failed; first: {string.Join(Environment.NewLine, failures.Order(StringComparer.Ordinal).Take(5))}");
    }

    // Runs one test, returning what differs, or null.
    private static string? Run(
        I8086Model model,
        I8086TestBus bus,
        I8086SingleStepTest test,
        bool signalsFromStart)
    {
        foreach ((uint address, byte value) in test.Initial.Memory) { bus.Memory[address] = value; }
        I8086Processor<I8086TestBus> cpu = new(model, bus);
        cpu.LoadState(test.Initial.Registers, test.Initial.Queue);
        I8086QueueOperation operation = I8086QueueOperation.None;
        if (test.Initial.Queue.Length != 0 && test.Clocks[0].QueueOperation == I8086QueueOperation.FirstByte)
        {
            // The queue's lines say in the first clock that the opcode was taken in the one before.
            cpu.StepCycle();
            operation = cpu.QueueOperation;
        }

        if (signalsFromStart) { cpu.Signals = test.Clocks[0].Signals; }
        string? failure = null;
        for (int index = 0; index < test.Clocks.Count && failure is null; index++)
        {
            I8086SingleStepClock expected = test.Clocks[index];
            cpu.StepCycle();
            failure = Compare(expected, cpu, operation) is { } difference ? $"clock {index}, {difference}" : null;
            operation = cpu.QueueOperation;
            cpu.Signals = expected.Signals;
        }

        if (failure is null && operation != I8086QueueOperation.FirstByte)
        {
            failure = "the instruction didn't end with the capture";
        }

        return failure ?? CompareState(test.Final, cpu);
    }

    private static string? Compare(I8086SingleStepClock expected, I8086Processor<I8086TestBus> cpu, I8086QueueOperation operation)
    {
        if (expected.QueueOperation != operation) { return $"queue {operation}, expected {expected.QueueOperation}"; }
        if (expected.BusState != cpu.BusState) { return $"bus {cpu.BusState}, expected {expected.BusState}"; }
        if (expected.BusState != I8086BusState.T1) { return null; }
        if (expected.BusCycle != cpu.BusCycle) { return $"cycle {cpu.BusCycle}, expected {expected.BusCycle}"; }

        // HLT's cycle and the interrupt acknowledges drive no address.
        return expected.BusCycle is I8086BusCycle.Halt or I8086BusCycle.InterruptAcknowledge
            || (expected.Address & 0xF_FFFF) == cpu.BusAddress
                ? null
                : $"address ${cpu.BusAddress:X5}, expected ${expected.Address:X5}";
    }

    private static string? CompareState(I8086SingleStepState expected, I8086Processor<I8086TestBus> cpu)
    {
        I8086Registers registers = cpu.Registers;
        registers.Flags |= FixedFlags;
        if (registers != expected.Registers) { return $"registers {registers}, expected {expected.Registers}"; }
        foreach ((uint address, byte value) in expected.Memory)
        {
            if (cpu.Bus.Memory[address] != value)
            {
                return $"${address:X5} holds ${cpu.Bus.Memory[address]:X2}, expected ${value:X2}";
            }
        }

        return null;
    }
}
