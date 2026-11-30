// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Apple2;

namespace Retrocore.Perf;

/// <summary>
///  Measures the Apple II's mixer a CPU cycle at a time, as the bus calls it: with no sink, with the speaker alone,
///  and with a Mockingboard's two AYs mixed in, reported per cycle; and a Mockingboard playing, ticked and mixed each
///  cycle as the bus does.
/// </summary>
/// <remarks>
///  <para>
///   The speaker toggles every 37 cycles. In the first three the AY levels, read from a fixed board, are steady, so the
///   timed path is the mixer and its integration, not the chips; the last adds the card's cycle and its two AYs
///   playing three tones each.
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
    private readonly Apple2Audio _playingMix = new();
    private readonly Mockingboard _playing = new();

    /// <summary>
    ///  Attaches the sinks.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        _speaker.Sink = new NullAudioSink();
        _mixed.Sink = new NullAudioSink();
        _playingMix.Sink = new NullAudioSink();

        // Each AY: tones with half-periods of 800 to 1,600 clocks on all three channels at full volume, through its VIA
        // as a program drives it.
        foreach (byte side in (byte[])[0, 128])
        {
            _playing.Write((byte)(side | 3), 255);
            _playing.Write((byte)(side | 2), 7);
            _playing.Write(side, 4);
            byte[][] registers =
            [
                [0, 200], [1, 0], [2, 151], [3, 0], [4, 101], [5, 0], [7, 0x38], [8, 15], [9, 15], [10, 15]
            ];

            foreach (byte[] register in registers)
            {
                _playing.Write((byte)(side | 1), register[0]);
                _playing.Write(side, 7);
                _playing.Write(side, 4);
                _playing.Write((byte)(side | 1), register[1]);
                _playing.Write(side, 6);
                _playing.Write(side, 4);
            }
        }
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

    /// <summary>
    ///  Runs a playing Mockingboard and the mixer with it, as the bus does each cycle.
    /// </summary>
    [Benchmark(OperationsPerInvoke = Cycles)]
    public void PlayingMockingboard()
    {
        Mockingboard board = _playing;
        Apple2Audio audio = _playingMix;
        for (int cycle = 0; cycle < Cycles; cycle++)
        {
            board.Tick();
            audio.Tick(cycle % 74 < 37, board);
        }
    }

    private void Run(Apple2Audio audio)
    {
        Mockingboard board = _board;
        for (int cycle = 0; cycle < Cycles; cycle++) { audio.Tick(cycle % 74 < 37, board); }
    }
}
