// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  Directed PCM clock, integration, stereo and allocation checks; no playback fixture is used.
/// </summary>
[TestClass]
public class Apple2AudioTests
{
    /// <summary>
    ///  Checks that the speaker's clocks held back give the samples of a clock at a time, in blocks sent on the same
    ///  clock, whenever it moves and across flushes and changes of the sink and the mix.
    /// </summary>
    /// <param name="spacing">The clocks between the speaker's moves, on average.</param>
    [TestMethod]
    [DataRow(5)]
    [DataRow(700)]
    [DataRow(50_000)]
    public void HeldClocksSoundAsEachClock(int spacing)
    {
        Random random = new(spacing);
        AudioBlockRecorder held = new();
        AudioBlockRecorder each = new();
        Apple2Audio audio = new() { Sink = held };
        PcmIntegrator pcm = new(48000, Apple2Audio.ClockRate, seconds: 1) { Sink = each };
        bool speaker = false;
        for (int clock = 0; clock < 400_000; clock++)
        {
            held.Clock = each.Clock = clock;
            if (random.Next(spacing) == 0) { speaker = !speaker; }
            switch (random.Next(40_000))
            {
                case 0:
                    audio.Flush();
                    pcm.Flush();
                    break;
                case 1:
                    audio.Sink = audio.Sink is null ? held : null;
                    pcm.Sink = pcm.Sink is null ? each : null;
                    break;
                case 2:
                    audio.MixMockingboard = !audio.MixMockingboard;
                    break;
                case 3:
                    audio.Reset();
                    pcm.Reset();
                    break;
            }

            audio.Tick(speaker, mockingboard: null);
            float level = speaker ? 0.5f : -0.5f;
            pcm.Tick(level, level);
        }

        audio.Flush();
        pcm.Flush();
        held.Blocks.Count.Should().BeGreaterThan(10);
        held.Blocks.Should().Equal(each.Blocks);
    }

    /// <summary>
    ///  Verifies every fractional boundary over five minutes using the production sample clock.
    /// </summary>
    /// <param name="rate">The output rate.</param>
    [TestMethod]
    [DataRow(48000)]
    [DataRow(44100)]
    [Timeout(30000)]
    public void FiveMinutesHaveExactFractionalSampleAccounting(int rate)
    {
        AudioSampleClock clock = new(rate, Apple2Audio.ClockRate);
        int cycles = Apple2Audio.ClockRate * 300;
        long frames = 0;
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            if (clock.Tick())
            {
                frames++;
            }
        }

        frames.Should().Be(rate * 300L);
        clock.Phase.Should().Be(0);
        for (int cycle = 0; cycle < 113; cycle++)
        {
            if (clock.Tick())
            {
                frames++;
            }

            frames.Should().Be((long)(cycles + cycle + 1) * rate / Apple2Audio.ClockRate);
            clock.Phase.Should().Be((int)((long)(cycles + cycle + 1) * rate % Apple2Audio.ClockRate));
        }
    }

    /// <summary>
    ///  Verifies an input clock that is not a whole number of hertz, the Apple III's 14.318 MHz / 14, keeps exact
    ///  frame counts and phase over its whole period and at every tick past it, so it never drifts.
    /// </summary>
    /// <param name="rate">The output rate.</param>
    [TestMethod]
    [DataRow(48000)]
    [DataRow(44100)]
    public void RationalInputClockHasExactFractionalSampleAccounting(int rate)
    {
        const int Clocks = 11_250_000;
        const int Seconds = 11;
        AudioSampleClock clock = new(rate, Clocks, Seconds);
        long frames = 0;
        for (int tick = 0; tick < Clocks; tick++)
        {
            if (clock.Tick())
            {
                frames++;
            }
        }

        frames.Should().Be((long)rate * Seconds);
        clock.Phase.Should().Be(0);
        for (int tick = 1; tick <= 113; tick++)
        {
            if (clock.Tick())
            {
                frames++;
            }

            long step = (long)rate * Seconds;
            frames.Should().Be(((Clocks + tick) * step) / Clocks);
            clock.Phase.Should().Be((int)((Clocks + tick) * step % Clocks));
        }

        clock.Advance(Clocks - 113);
        clock.Phase.Should().Be(0);
    }

    /// <summary>
    ///  Verifies real mixer delivery, complete fixed blocks and flush's unchanged phase.
    /// </summary>
    /// <param name="rate">The output rate.</param>
    [TestMethod]
    [DataRow(48000)]
    [DataRow(44100)]
    [DataRow(1020500)]
    public void MixerProducesExactCountsAndFlushesPartialBlocks(int rate)
    {
        RecordingAudioTests sink = new();
        Apple2Audio audio = new(rate) { Sink = sink };
        const int Cycles = 131071;
        for (int cycle = 0; cycle < Cycles; cycle++)
        {
            audio.Tick(speaker: false, left: 0, right: 0);
        }

        long frames = (long)Cycles * rate / Apple2Audio.ClockRate;
        sink.Frames.Should().Be(frames / 256 * 256);
        audio.Flush();
        sink.Frames.Should().Be(frames);
        sink.LastBlockLength.Should().Be((int)(frames % 256 * 2));
        sink.ValidBlocks.Should().BeTrue();
        int writes = sink.Writes;
        audio.Flush();
        sink.Writes.Should().Be(writes);
        for (int cycle = 0; cycle < 197; cycle++)
        {
            audio.Tick(speaker: false, left: 0, right: 0);
            audio.Flush();
        }

        sink.Frames.Should().Be((long)(Cycles + 197) * rate / Apple2Audio.ClockRate);
    }

    /// <summary>
    ///  Verifies an edge crossing a fractional sample boundary is integrated, not point sampled.
    /// </summary>
    [TestMethod]
    public void FractionalIntegrationAndSpeakerTransitionsAreStereo()
    {
        RecordingAudioTests sink = new();
        Apple2Audio audio = new(48000) { Sink = sink };
        for (int cycle = 0; cycle < 21; cycle++)
        {
            audio.Tick(speaker: false, left: 0, right: 0);
        }

        audio.Tick(speaker: true, left: 0, right: 0);
        audio.Flush();
        sink.Frames.Should().Be(1);
        float expected = (float)(((-0.5 * 21 * 48000) + (0.5 * 12500)) / 1020500);
        float highPass = MathF.Exp(-2 * MathF.PI * 20 / 48000);
        sink.Samples[0].Should().BeApproximately(expected * highPass, 0.000001f);
        sink.Samples[1].Should().Be(sink.Samples[0]);
        for (int cycle = 0; cycle < 22; cycle++)
        {
            audio.Tick(speaker: true, left: 0, right: 0);
        }

        audio.Flush();
        sink.Samples[2].Should().BeGreaterThan(0.49f);
        sink.Samples[3].Should().Be(sink.Samples[2]);
    }

    /// <summary>
    ///  Verifies channel isolation, normalized PCM, and high-pass decay for a constant level.
    /// </summary>
    [TestMethod]
    public void StereoInputRemainsSeparatedAndDcDecays()
    {
        RecordingAudioTests sink = new();
        Apple2Audio audio = new(48000) { Sink = sink };
        for (int cycle = 0; cycle < 150000; cycle++)
        {
            audio.Tick(speaker: false, left: 1, right: 0);
        }

        audio.Flush();
        sink.Samples[0].Should().Be(0);
        sink.Samples[1].Should().BeLessThan(-0.49f);
        sink.Samples[^1].Should().BeApproximately(0, 0.000001f);
        foreach (float sample in sink.Samples)
        {
            sample.Should().BeInRange(-1, 1);
        }
    }

    /// <summary>
    ///  Verifies absent sinks never queue audio; changes discard old blocks and reset is explicit.
    /// </summary>
    [TestMethod]
    public void SinkAbsenceAndReplacementNeverRetainUndrainedAudio()
    {
        Apple2Audio audio = new();
        for (int cycle = 0; cycle < 100000; cycle++)
        {
            audio.Tick(speaker: true, left: 1, right: 1);
        }

        RecordingAudioTests first = new();
        audio.Sink = first;
        audio.Flush();
        first.Frames.Should().Be(0);
        for (int cycle = 0; cycle < 100; cycle++)
        {
            audio.Tick(speaker: false, left: 0, right: 0);
        }

        RecordingAudioTests second = new();
        audio.Sink = second;
        audio.Flush();
        first.Frames.Should().Be(0);
        second.Frames.Should().Be(0);
        audio.Reset();
        audio.SampleRate.Should().Be(48000);
        for (int cycle = 0; cycle < 1020500; cycle++)
        {
            audio.Tick(speaker: false, left: 0, right: 0);
        }

        audio.Flush();
        second.Frames.Should().Be(48000);
        audio.Sink = null;
        audio.Reset();
        audio.Flush();
        second.Frames.Should().Be(48000);
    }

    /// <summary>
    ///  Verifies muted cycles, including a complete clock period, preserve exact PCM after sink attachment.
    /// </summary>
    /// <param name="rate">The output sample rate.</param>
    /// <param name="clocks">The input ticks every <paramref name="seconds"/> seconds.</param>
    /// <param name="seconds">The seconds those ticks take.</param>
    [TestMethod]
    [DataRow(44100, 1_020_500, 1)]
    [DataRow(48000, 1_020_500, 1)]
    [DataRow(1020500, 1_020_500, 1)]
    [DataRow(48000, 11_250_000, 11)]
    public void MutedClockPreservesPcmPhaseWhenAttachingASink(int rate, int clocks, int seconds)
    {
        Apple2Audio audio = new(rate, clocks, seconds);
        Apple2Audio reference = new(rate, clocks, seconds) { Sink = new RecordingAudioTests() };
        Mockingboard board = new();
        for (int cycle = 0; cycle < clocks + 113; cycle++)
        {
            if ((cycle & 1) == 0) { audio.Tick(speaker: false, board); }
            else { audio.Tick(speaker: false, left: 0, right: 0); }
            reference.Tick(speaker: false, left: 0, right: 0);
        }

        RecordingAudioTests sink = new();
        RecordingAudioTests expected = new();
        audio.Sink = sink;
        reference.Sink = expected;
        for (int cycle = 0; cycle < 1500; cycle++)
        {
            bool speaker = (cycle & 16) != 0;
            audio.Tick(speaker, left: 0.3f, right: 0.7f);
            reference.Tick(speaker, left: 0.3f, right: 0.7f);
        }

        audio.Flush();
        reference.Flush();
        sink.Frames.Should().BeGreaterThan(0);
        sink.Samples.ToArray().Should().Equal(expected.Samples.ToArray());
    }

    /// <summary>
    ///  Verifies rate bounds protect the accumulator and reject invalid clocks.
    /// </summary>
    /// <param name="rate">The invalid rate.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(-1)]
    [DataRow(1020501)]
    public void InvalidSampleRatesAreRejected(int rate)
    {
        Action create = () => _ = new Apple2Audio(rate);
        create.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Verifies a rational input clock rejects more than one frame per tick and degenerate clocks.
    /// </summary>
    /// <param name="rate">The output rate.</param>
    /// <param name="clocks">The input ticks.</param>
    /// <param name="seconds">The seconds they take.</param>
    [TestMethod]
    [DataRow(1_022_728, 11_250_000, 11)]
    [DataRow(48000, 0, 1)]
    [DataRow(48000, 11_250_000, 0)]
    [DataRow(1, int.MaxValue, 1)]
    public void InvalidRationalClocksAreRejected(int rate, int clocks, int seconds)
    {
        Action create = () => _ = new Apple2Audio(rate, clocks, seconds);
        create.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Verifies the complete warm card/output/mixer/sink path allocates no managed memory.
    /// </summary>
    [TestMethod]
    public void WarmDeviceLoopsAllocateNothingPerTick()
    {
        Mockingboard board = new();
        RecordingAudioTests sink = new();
        Apple2Audio audio = new() { Sink = sink };
        board.Write(2, 255);
        board.Write(0, 4);
        board.Write(0x82, 255);
        board.Write(0x80, 4);
        for (int cycle = 0; cycle < 50000; cycle++)
        {
            board.Tick();
            audio.Tick((cycle & 16) != 0, board.Left, board.Right);
        }

        Allocations.During(() =>
        {
            for (int cycle = 0; cycle < 250000; cycle++)
            {
                board.Tick();
                audio.Tick((cycle & 16) != 0, board.Left, board.Right);
                if ((cycle & 255) == 0)
                {
                    board.Write(4, (byte)cycle);
                    board.Write(5, 0);
                    _ = board.Peek(13);
                    _ = board.Read(4);
                }
            }

            audio.Flush();
        }).Should().Be(0);

        sink.ValidBlocks.Should().BeTrue();
    }
}
