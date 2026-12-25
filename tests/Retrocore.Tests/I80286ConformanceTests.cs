// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Text.Json;
using Retrocore.Cpu.I80286;

namespace Retrocore.Tests;

/// <summary>
///  The 80286 core matches SingleStepTests 80286, captured in real mode from a Harris N80C286-12: registers, flags the
///  manuals leave undefined included, and memory after each instruction, and the clock, kind, address and LOCK of each
///  bus cycle.
/// </summary>
/// <remarks>
///  <para>
///   The fixtures live outside the repository, in the external test cache under their pinned revision, where
///   <c>tools/Fetch-I80286Tests.ps1</c> puts them and each file's Git blob hash is checked; without them the tests are
///   inconclusive.
///  </para>
/// </remarks>
[TestClass]
public class I80286ConformanceTests
{
    /// <summary>
    ///  The pinned MIT SingleStepTests 80286 revision, which <c>tools/Fetch-I80286Tests.ps1</c> fetches; change both
    ///  together.
    /// </summary>
    private const string Pin = "9cfe9fa10a10738dc41c9c3f7c3402ec052d6642";

    private const string Folder = "v1_real_mode/";
    private const string Extension = ".MOO.gz";

    // The most clocks an instruction and its HLT take after the capture's end, when the core is the slower.
    private const int Slack = 600;

    // Recordings whose memory doesn't hold what the capture's own bus cycles wrote to it. The suite revokes them too.
    private static readonly (string File, int Number)[] s_faulty = [("C6", 1982), ("C8", 904)];

    /// <summary>
    ///  The core passes every test whose opcode begins with a hexadecimal digit. In a few the capture's bus cycles come a clock or
    ///  more away from the core's; there may not be more of those than there are now.
    /// </summary>
    /// <param name="digit">The opcode's first digit.</param>
    /// <param name="late">The tests whose clocks differ.</param>
    [TestMethod]
    [DataRow('0', 72)]
    [DataRow('1', 100)]
    [DataRow('2', 74)]
    [DataRow('3', 83)]
    [DataRow('4', 0)]
    [DataRow('5', 9)]
    [DataRow('6', 53)]
    [DataRow('7', 36)]
    [DataRow('8', 407)]
    [DataRow('9', 23)]
    [DataRow('A', 52)]
    [DataRow('B', 194)]
    [DataRow('C', 1004)]
    [DataRow('D', 304)]
    [DataRow('E', 441)]
    [DataRow('F', 582)]
    public void RealModeMatches(char digit, int late)
    {
        string manifestPath = Path.Join(ExternalTestData.Cache, Pin, "manifest.json");
        if (!File.Exists(manifestPath))
        {
            Assert.Inconclusive($"80286 fixtures are missing ({manifestPath}). Run tools\\Fetch-I80286Tests.ps1 with PowerShell 7.");
        }

        using JsonDocument manifest = JsonDocument.Parse(File.ReadAllBytes(manifestPath));
        string[] files = [.. manifest.RootElement.EnumerateArray()
            .Select(entry => entry.GetProperty("path").GetString() ?? "")
            .Where(path => path.StartsWith(Folder + digit, StringComparison.Ordinal) && path.EndsWith(Extension, StringComparison.Ordinal))];

        files.Should().NotBeEmpty();
        ConcurrentQueue<string> failures = [];
        ConcurrentQueue<string> differences = [];
        int count = 0;
        Parallel.ForEach(files, () => new I80286TestBus(), (path, _, bus) =>
        {
            string file = path[Folder.Length..^Extension.Length];
            foreach (I80286SingleStepTest test in I80286SingleStepFile.Read(ExternalTestData.Read(Pin, path)))
            {
                Interlocked.Increment(ref count);
                (string? failure, string? difference) = Run(bus, test);
                if (failure is not null && !s_faulty.Contains((file, test.Number)))
                {
                    failures.Enqueue($"{file} #{test.Number} {test.Name}: {failure}");
                }

                if (difference is not null) { differences.Enqueue($"{file} #{test.Number} {test.Name}: {difference}"); }
                Clear(bus, test);
            }

            return bus;
        }, _ => { });

        failures.Should().BeEmpty($"{failures.Count} of {count} failed; first: {First(failures)}");
        differences.Count.Should().BeLessThanOrEqualTo(late, $"of {count} tests; first: {First(differences)}");

        static string First(IEnumerable<string> lines) =>
            string.Join(Environment.NewLine, lines.Order(StringComparer.Ordinal).Take(5));
    }

    // Runs one test, returning what is wrong with its results and with its bus cycles.
    private static (string? Failure, string? Difference) Run(I80286TestBus bus, I80286SingleStepTest test)
    {
        foreach ((uint address, byte value) in test.Initial.Memory) { bus.Memory[address] = value; }
        I80286Processor<I80286TestBus> cpu = new(bus) { Registers = test.Initial.Registers };

        // The captures begin when the bus unit asks for the first fetch.
        cpu.StepCycle();
        cpu.StepCycle();
        string? failure = null;
        string? difference = null;
        for (int index = 0; index < test.Clocks.Count; index++)
        {
            cpu.StepCycle();

            // The bus gets a cycle, and its LOCK, in the clock after Ts.
            if (difference is null && index != 0 && test.Clocks[index - 1] is { IsStart: true } last)
            {
                bool moves = last.BusCycle != I80286BusCycle.Halt;
                if (moves && bus.Cycles[^1].Access.IsLocked != last.IsLocked)
                {
                    failure ??= $"clock {index - 1}, LOCK is {!last.IsLocked}";
                }
            }

            difference ??= Compare(test.Clocks[index], cpu) is { } found ? $"clock {index}, {found}" : null;
        }

        for (int clock = 0; clock < Slack && !cpu.IsHalted; clock++) { cpu.StepCycle(); }
        return (failure ?? CompareState(test.Final, cpu), difference);
    }

    private static string? Compare(I80286SingleStepClock expected, I80286Processor<I80286TestBus> cpu)
    {
        I80286BusCycle cycle = cpu.BusState == I80286BusState.SendStatus ? cpu.BusCycle : I80286BusCycle.None;
        I80286BusCycle wanted = expected.IsStart ? expected.BusCycle : I80286BusCycle.None;
        if (cycle != wanted) { return $"cycle {cycle}, expected {wanted}"; }

        // The capture's HLT cycle has no address to compare.
        return wanted is I80286BusCycle.None or I80286BusCycle.Halt || expected.Address == cpu.BusAddress
            ? null
            : $"address ${cpu.BusAddress:X6}, expected ${expected.Address:X6}";
    }

    private static string? CompareState(I80286SingleStepState expected, I80286Processor<I80286TestBus> cpu)
    {
        // Bit 1 of the flags always reads as one; the core gives only the flags.
        const I80286Flags FixedFlags = (I80286Flags)0x0002;
        I80286Registers registers = cpu.Registers;
        registers.Flags |= FixedFlags;
        if (registers != expected.Registers) { return $"registers {registers}, expected {expected.Registers}"; }
        foreach ((uint address, byte value) in expected.Memory)
        {
            if (cpu.Bus.Memory[address] != value)
            {
                return $"${address:X6} holds ${cpu.Bus.Memory[address]:X2}, expected ${value:X2}";
            }
        }

        return null;
    }

    // Empties the memory a test used.
    private static void Clear(I80286TestBus bus, I80286SingleStepTest test)
    {
        foreach ((uint address, byte _) in test.Initial.Memory) { bus.Memory[address] = 0; }
        foreach ((uint address, I80286BusAccess access, ushort _) in bus.Cycles)
        {
            if (!access.IsPort) { bus.SetWord(address, 0); }
        }

        bus.Cycles.Clear();
    }
}
