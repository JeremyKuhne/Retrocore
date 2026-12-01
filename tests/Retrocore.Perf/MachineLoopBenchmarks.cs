// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;

namespace Retrocore.Perf;

/// <summary>
///  Measures each machine's loop idling at its prompt, or for the cases named <c>-active</c> running a program that
///  keeps its drive busy: booted from power-on, as a launch builds it, and run without the debugger's tracking,
///  reported per emulated cycle.
/// </summary>
/// <remarks>
///  <para>
///   The ROMs are assembled from the SDK's sources, which are byte-identical to the originals, unless a launch's ROM
///   variable (such as <c>RETROCORE_PET_ROMS</c>) names dumps, which the launch then uses. The Model 100, the
///   64 and the PET's 4040 need dumps, and the Altair and the machines measured with their drives booted (the Atari
///   with an 810, the Model I, III and II, the Kaypro and the Apple III) their DOS disks, from the places the tests
///   read them; a machine whose files are missing is left out of the run, with the reason written to the console.
///  </para>
///  <para>
///   Setup checks that running ends exactly where stepping as the debugger does ends (the cycle count, all 64K and the
///   picture), that the prompt shows within about five emulated seconds more, and for an active case that a drive
///   reports itself busy. Cleanup checks every cycle asked for ran and the prompt still shows, so a loop that broke
///   cannot look fast.
///  </para>
/// </remarks>
[MemoryDiagnoser]
public class MachineLoopBenchmarks
{
    /// <summary>
    ///  The cycles each call runs.
    /// </summary>
    internal const int CyclesPerInvoke = 200_000;

    private static readonly Lazy<string[]> s_available = new(Available);
    private MachineLoopCase? _case;
    private MachineLoop? _loop;
    private ulong _settled;
    private ulong _invocations;

    /// <summary>
    ///  Gets the machines whose ROMs and media are present.
    /// </summary>
    public static IEnumerable<string> Machines => s_available.Value;

    /// <summary>
    ///  Gets or sets the machine.
    /// </summary>
    [ParamsSource(nameof(Machines))]
    public string Machine { get; set; } = "";

    /// <summary>
    ///  Boots the machine to its prompt and checks it against a stepped one.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        _case = MachineLoopCase.All.Single(machine => machine.Name == Machine);
        _loop = _case.Build();
        string run;
        try
        {
            _loop.Boot(_case, stepped: false);
            run = _loop.Fingerprint();
            using (MachineLoop stepped = _case.Build())
            {
                stepped.Boot(_case, stepped: true);
                string expected = stepped.Fingerprint();
                if (run != expected)
                {
                    throw new InvalidOperationException($"{Machine} runs to {run}, but steps to {expected}.");
                }
            }

            // Once run and step agree, the loop runs on until its prompt shows, and a busy drive is seen busy.
            if (!_loop.ShowsWithin(_case.Prompt))
            {
                string rows = string.Join(Environment.NewLine, _loop.Rows());
                throw new InvalidOperationException(
                    $"{Machine} does not show {_case.Prompt} after booting:{Environment.NewLine}{rows}");
            }

            if (_case.Active && !_loop.DiskBusyWithin())
            {
                throw new InvalidOperationException($"{Machine}'s program does not keep a drive busy.");
            }
        }
        catch
        {
            // Cleanup does not run after a setup that fails, so the loop and any disk made for it go now.
            _loop.Dispose();
            _loop = null;
            throw;
        }

        _settled = _loop.CycleCount;
        _invocations = 0;
        Console.WriteLine(FormattableString.Invariant($"{Machine}: clock {_loop.ClockHertz} Hz; at {_case.Prompt}; {run}"));

        // A launch that reads one of these takes its dumps in place of the SDK's sources, so a run says which are set.
        foreach (string variable in Environment.GetEnvironmentVariables().Keys.Cast<string>()
            .Where(name => name.StartsWith("RETROCORE_", StringComparison.OrdinalIgnoreCase)
                && name.EndsWith("_ROMS", StringComparison.OrdinalIgnoreCase))
            .Order(StringComparer.Ordinal))
        {
            Console.WriteLine($"{variable} is set: a launch that reads it uses its dumps.");
        }
    }

    /// <summary>
    ///  Runs the machine's loop untracked, reported per cycle.
    /// </summary>
    /// <returns>The cycle count.</returns>
    [Benchmark(OperationsPerInvoke = CyclesPerInvoke)]
    public ulong RunCycles()
    {
        MachineLoop loop = _loop ?? throw new InvalidOperationException("Benchmark setup was not run.");
        loop.Run(CyclesPerInvoke);
        _invocations++;
        return loop.CycleCount;
    }

    /// <summary>
    ///  Checks every cycle asked for ran and the machine is still at its prompt.
    /// </summary>
    [GlobalCleanup]
    public void Validate()
    {
        MachineLoop loop = _loop ?? throw new InvalidOperationException("Benchmark setup was not run.");
        MachineLoopCase machine = _case ?? throw new InvalidOperationException("Benchmark setup was not run.");
        try
        {
            ulong asked = _invocations * CyclesPerInvoke;
            ulong ran = loop.CycleCount - _settled;

            // A step can count more than one cycle, as the BBC's does when the CPU is stretched for a 1 MHz device,
            // so a machine may run a little past each call's end; the ratio says how much the per-cycle time
            // overstates.
            if (ran < asked || ran > asked + (asked / 100))
            {
                throw new InvalidOperationException(FormattableString.Invariant($"{Machine} ran {ran} cycles of {asked}."));
            }

            Console.WriteLine(FormattableString.Invariant($"{Machine}: ran {ran} cycles of {asked} ({(double)ran / asked:0.0000}x)."));
            if (!loop.ShowsWithin(machine.Prompt))
            {
                string rows = string.Join(Environment.NewLine, loop.Rows());
                throw new InvalidOperationException(
                    $"{Machine} no longer shows {machine.Prompt}:{Environment.NewLine}{rows}");
            }
        }
        finally
        {
            loop.Dispose();
            _loop = null;
        }
    }

    // The machines whose files are present, of those RETROCORE_MACHINE_LOOPS names (a comma-separated list) when it is
    // set, writing why each other one is left out.
    private static string[] Available()
    {
        string? names = Environment.GetEnvironmentVariable("RETROCORE_MACHINE_LOOPS");
        string[]? chosen = names?.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);

        List<string> available = [];
        foreach (MachineLoopCase machine in MachineLoopCase.All)
        {
            if (chosen is not null && !chosen.Contains(machine.Name)) { continue; }
            if (machine.Missing() is { } missing)
            {
                Console.WriteLine($"MachineLoopBenchmarks skips {machine.Name}: {missing}");
            }
            else
            {
                available.Add(machine.Name);
            }
        }

        return [.. available];
    }
}
