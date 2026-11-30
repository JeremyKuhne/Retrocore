// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Chips;

namespace Retrocore.Perf;

/// <summary>
///  Measures the VIC chip a bus cycle at a time with its four voices playing, with no sink and with one, reported per
///  cycle: the cost of its sound, muted and heard.
/// </summary>
[MemoryDiagnoser]
public class Vic6560SoundBenchmarks
{
    private const int Cycles = 1 << 16;

    private readonly Vic6560 _muted = Playing();
    private readonly Vic6560 _heard = Playing();

    /// <summary>
    ///  Attaches the heard chip's sink.
    /// </summary>
    [GlobalSetup]
    public void Setup() => _heard.AudioSink = new NullAudioSink();

    /// <summary>
    ///  Runs the chip with no sink.
    /// </summary>
    [Benchmark(OperationsPerInvoke = Cycles)]
    public void Muted() => Run(_muted);

    /// <summary>
    ///  Runs the chip with a sink.
    /// </summary>
    [Benchmark(OperationsPerInvoke = Cycles)]
    public void Heard() => Run(_heard);

    private static void Run(Vic6560 chip)
    {
        for (int cycle = 0; cycle < Cycles; cycle++) { chip.Tick(); }
    }

    // A chip with every voice on at full volume.
    private static Vic6560 Playing()
    {
        Vic6560 chip = new(new EmptyVicMemory(), VicVideoStandard.Ntsc);
        chip.Write(10, 0xC1);
        chip.Write(11, 0xD3);
        chip.Write(12, 0xE7);
        chip.Write(13, 0xF5);
        chip.Write(14, 0x0F);
        return chip;
    }
}
