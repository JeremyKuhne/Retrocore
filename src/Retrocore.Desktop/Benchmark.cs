// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Diagnostics;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  Measures how fast a machine runs without the window: stepped as a debugger steps it, run without the
///  debugger's tracking, then the host's run thread at its fastest, so the differences show what each costs.
/// </summary>
internal static class Benchmark
{
    // Cycles run before each timing, past the boot's own work, the same for every path.
    private const ulong SettleCycles = 500_000;

    /// <summary>
    ///  Checks that running without tracking ends where stepping does, then times each path over the same cycles
    ///  from the same state, and writes it all to the console.
    /// </summary>
    /// <param name="configuration">The machine's launch configuration.</param>
    /// <param name="seconds">
    ///  The work each timing runs: twenty times this many seconds of the machine's clock, about this long at 20x.
    /// </param>
    /// <returns>0, or 1 when running without tracking does not end where stepping does.</returns>
    internal static int Run(JsonObject configuration, double seconds)
    {
        Console.Out.WriteLine($"machine: {configuration["machine"]}");
        string? difference = Difference(configuration);
        Console.Out.WriteLine($"RunCycles ends where stepping does: {difference ?? "yes"}");
        if (difference is not null) { return 1; }

        // Each timing starts from a machine of its own, settled the same way, and runs the same cycles.
        IDebugTarget probe = OffMachine.Build(configuration);
        int clock = probe.ClockHertz;
        (probe as IDisposable)?.Dispose();
        // A whole number of the raw paths' 256-cycle batches, at least one, so all three run the same cycles.
        ulong work = Math.Max(1, (ulong)(clock * seconds * 20 / 256)) * 256;
        Console.Out.WriteLine(FormattableString.Invariant($"clock {clock} Hz; each timing runs {work:N0} cycles after {SettleCycles:N0}"));

        Report("debug target StepCycle", Time(configuration, work, target =>
        {
            for (int count = 0; count < 256; count++)
            {
                target.Processor.StepCycle();
            }
        }), clock);

        Report("debug target RunCycles", Time(configuration, work, target => target.RunCycles(256)), clock);

        // The host's run thread stops at the settled cycle and again at the end of the work, so its timing covers
        // the same cycles as the others, from the same state.
        using MachineHost host = new(configuration) { Speed = 0, SoundOn = false };
        host.HoldAt(SettleCycles);
        host.Start();
        host.WaitHeld();
        ulong from = host.CycleCount;
        long started = Stopwatch.GetTimestamp();
        host.HoldAt(from + work);
        host.WaitHeld();
        Report("host at max speed", (host.CycleCount - from) / Stopwatch.GetElapsedTime(started).TotalSeconds, clock);
        return 0;
    }

    // Builds the machine, settles it, and times one path over the given cycles: cycles a second.
    private static double Time(JsonObject configuration, ulong work, Action<IDebugTarget> run)
    {
        IDebugTarget target = OffMachine.Build(configuration);
        try
        {
            // Some targets can advance more than one reported cycle in a CPU step.
            while (target.CycleCount < SettleCycles)
            {
                target.RunCycles((int)Math.Min(256, SettleCycles - target.CycleCount));
            }

            ulong from = target.CycleCount;
            long started = Stopwatch.GetTimestamp();
            while (target.CycleCount < from + work) { run(target); }
            return (target.CycleCount - from) / Stopwatch.GetElapsedTime(started).TotalSeconds;
        }
        finally
        {
            (target as IDisposable)?.Dispose();
        }
    }

    // Runs three of the machine the same cycles, two stepped and one without tracking, and compares where they end:
    // the cycle count, program counter, memory and picture. An address that changes while it is read, or that the
    // two stepped ones disagree on, such as the Apple III's clock, which reads the host's time as it is read, is left
    // out. Returns the first difference, or null.
    private static string? Difference(JsonObject configuration)
    {
        const int Cycles = 300_000;
        const int MostIdleSteps = 16;
        IDebugTarget stepped = OffMachine.Build(configuration);
        IDebugTarget again = OffMachine.Build(configuration);
        IDebugTarget run = OffMachine.Build(configuration);
        try
        {
            while (run.CycleCount < Cycles)
            {
                ulong before = run.CycleCount;

                // An accelerated processor's step can take less than one of the machine's cycles, so a few steps may take none.
                int batch = Math.Max(MostIdleSteps, (int)Math.Min(1000, Cycles - before));
                run.RunCycles(batch);
                ulong end = run.CycleCount;
                if (end <= before) { return "NO, RunCycles did not advance the clock"; }

                // Targets can interpret a batch as CPU steps or machine cycles. Follow its actual endpoint.
                int idle = 0;
                while (stepped.CycleCount < end)
                {
                    ulong previous = stepped.CycleCount;
                    stepped.Processor.StepCycle();
                    again.Processor.StepCycle();
                    idle = stepped.CycleCount == previous ? idle + 1 : 0;
                    if (stepped.CycleCount < previous || idle == MostIdleSteps)
                    {
                        return "NO, stepping did not advance the clock";
                    }
                }

                if (end != stepped.CycleCount)
                {
                    return $"NO, cycles {end} against {stepped.CycleCount}";
                }
            }

            // Steps that take no cycle may have come after the one that reached the count, so go on to the next that does.
            if (run.HasOwnMachineClock)
            {
                foreach (IDebugTarget target in (IDebugTarget[])[run, stepped, again])
                {
                    ulong end = target.CycleCount;
                    while (target.CycleCount == end) { target.Processor.StepCycle(); }
                }
            }

            if (run.Processor.ProgramCounter != stepped.Processor.ProgramCounter)
            {
                return $"NO, PC ${run.Processor.ProgramCounter:X4} against ${stepped.Processor.ProgramCounter:X4}";
            }

            for (int address = 0; address <= 0xFFFF; address++)
            {
                byte expected = stepped.Processor.Peek((ushort)address);
                byte got = run.Processor.Peek((ushort)address);
                if (stepped.Processor.Peek((ushort)address) != expected
                    || again.Processor.Peek((ushort)address) != expected)
                {
                    continue;
                }

                if (got != expected) { return $"NO, ${address:X4} holds ${got:X2} against ${expected:X2}"; }
            }

            return run.MainDisplay.Render().SequenceEqual(stepped.MainDisplay.Render()) ? null : "NO, the picture differs";
        }
        finally
        {
            (stepped as IDisposable)?.Dispose();
            (again as IDisposable)?.Dispose();
            (run as IDisposable)?.Dispose();
        }
    }

    private static void Report(string name, double hertz, int clock) =>
        Console.Out.WriteLine(FormattableString.Invariant($"{name}: {hertz / 1e6:0.00} MHz, {hertz / clock:0.0}x"));
}