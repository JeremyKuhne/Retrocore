// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;

namespace Retrocore.Perf;

/// <summary>
///  Measures the Apple II's mixer a CPU cycle at a time, as the bus calls it: with no sink, with the speaker alone,
///  and with a Mockingboard's two AYs mixed in, reported per cycle.
/// </summary>
/// <remarks>
///  <para>
///   The speaker toggles every 37 cycles and the AY levels, read from a fixed board, are steady, so the timed path is
///   the mixer and its integration, not the chips.
///  </para>
/// </remarks>
[MemoryDiagnoser]
public class Apple2AudioBenchmarks
{
    private const int Cycles = 1 << 16;

    private readonly Apple2Audio _muted = new();
    private readonly Apple2Audio _speaker = new() { MixMockingboard = false };
    private readonly Apple2Audio _mixed = new();
    private readonly Mockingboard _board = new();

    /// <summary>
    ///  Attaches the sinks.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        _speaker.Sink = new NullAudioSink();
        _mixed.Sink = new NullAudioSink();
    }

    /// <summary>
    ///  Runs the mixer with no sink.
    /// </summary>
    [Benchmark(OperationsPerInvoke = Cycles)]
    public void Muted() => Run(_muted);

    /// <summary>
    ///  Runs the mixer with the speaker alone.
    /// </summary>
    [Benchmark(OperationsPerInvoke = Cycles)]
    public void Speaker() => Run(_speaker);

    /// <summary>
    ///  Runs the mixer with the Mockingboard mixed in.
    /// </summary>
    [Benchmark(OperationsPerInvoke = Cycles)]
    public void WithMockingboard() => Run(_mixed);

    private void Run(Apple2Audio audio)
    {
        Mockingboard board = _board;
        for (int cycle = 0; cycle < Cycles; cycle++) { audio.Tick(cycle % 74 < 37, board); }
    }
}
