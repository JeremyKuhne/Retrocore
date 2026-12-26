// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using static Retrocore.Desktop.SmokeSamples;

namespace Retrocore.Desktop;

/// <summary>
///  Bounded observations of the window and run thread, collected only for a smoke report.
/// </summary>
internal sealed class SmokeMetrics
{
    private (int Gen0, int Gen1, int Gen2, TimeSpan Pause, long Allocated) _startGc;
    private (int Gen0, int Gen1, int Gen2, TimeSpan Pause, long Allocated) _endGc;
    private long _workingSet;

    /// <summary>
    ///  Gets the milliseconds taken to acquire the window's gate.
    /// </summary>
    internal SmokeSamples GateWait { get; } = new();

    /// <summary>
    ///  Gets the milliseconds from publishing a frame to taking it.
    /// </summary>
    internal SmokeSamples FrameAge { get; } = new();

    /// <summary>
    ///  Gets the milliseconds of sound queued just before each block is submitted.
    /// </summary>
    internal SmokeSamples SoundQueue { get; } = new(131072);

    /// <summary>
    ///  Starts the measured interval after the smoke run settles.
    /// </summary>
    internal void Restart()
    {
        GateWait.Restart();
        FrameAge.Restart();
        SoundQueue.Restart();
        _startGc = ReadGc();
    }

    /// <summary>
    ///  Samples process counters at the end of the interval, before reporting.
    /// </summary>
    internal void Finish()
    {
        _endGc = ReadGc();
        using Process process = Process.GetCurrentProcess();
        _workingSet = process.WorkingSet64;
    }

    /// <summary>
    ///  Writes the additional smoke results after collection has stopped.
    /// </summary>
    internal void Report()
    {
        double[] gate = GateWait.Sorted();
        double[] age = FrameAge.Sorted();
        double[] sound = SoundQueue.Sorted();
        Console.Out.WriteLine(FormattableString.Invariant(
            $"gate wait ms: count {GateWait.Count}, p99 {Percentile(gate, 99):0.000}, max {GateWait.Maximum:0.000}"));

        Console.Out.WriteLine(FormattableString.Invariant(
            $"frame age ms: count {FrameAge.Count}, median {Percentile(age, 50):0.00}, p99 {Percentile(age, 99):0.00}"));

        Console.Out.WriteLine(sound.Length == 0 ? "queued sound ms: no samples" : FormattableString.Invariant(
            $"queued sound ms: min {SoundQueue.Minimum:0.00}, median {Percentile(sound, 50):0.00}, max {SoundQueue.Maximum:0.00}"));

        if (sound.Length != 0)
        {
            Console.Out.WriteLine(FormattableString.Invariant(
                $"queued sound percentiles ms: samples {sound.Length} of {SoundQueue.Count}, p1 {Percentile(sound, 1):0.00}, p99 {Percentile(sound, 99):0.00}"));
        }

        Console.Out.WriteLine(FormattableString.Invariant(
            $"GC: gen0 {_endGc.Gen0 - _startGc.Gen0}, gen1 {_endGc.Gen1 - _startGc.Gen1}, gen2 {_endGc.Gen2 - _startGc.Gen2}, pause {(_endGc.Pause - _startGc.Pause).TotalMilliseconds:0.00} ms, allocated {_endGc.Allocated - _startGc.Allocated} bytes, working set {_workingSet} bytes"));

        Console.Out.Flush();
    }

    private static (int Gen0, int Gen1, int Gen2, TimeSpan Pause, long Allocated) ReadGc() => (
        GC.CollectionCount(0), GC.CollectionCount(1), GC.CollectionCount(2),
        GC.GetTotalPauseDuration(), GC.GetTotalAllocatedBytes());
}
