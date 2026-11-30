// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Tests;

/// <summary>
///  The shared PCM integrator: exact frame counts for clocks given as ratios, a run at one level matching tick by
///  tick integration, and the phase kept while muted.
/// </summary>
[TestClass]
public sealed class PcmIntegratorTests
{
    /// <summary>
    ///  Each second of the clock, a whole number of hertz or not, gives exactly the sample rate's frames, ticked one
    ///  at a time or advanced in runs.
    /// </summary>
    /// <param name="numerator">The clock's ticks every <paramref name="denominator"/> seconds.</param>
    /// <param name="denominator">The seconds those ticks take.</param>
    /// <param name="runs">Whether to advance in runs rather than tick.</param>
    [TestMethod]
    [DataRow(1_000_000UL, 1UL, false)]
    [DataRow(2_457_600UL, 1UL, true)]
    [DataRow(11_250_000UL, 11UL, false)]
    [DataRow(143_181_818UL, 80UL, true)]
    public void ClockSecondsGiveExactFrames(ulong numerator, ulong denominator, bool runs)
    {
        PcmIntegrator pcm = new(48000, new ClockRate(numerator, denominator));
        CountingAudioSink sink = new();
        pcm.Sink = sink;
        long ticks = (long)numerator * 2;
        long done = 0;
        uint random = 0x1357_9BDF;
        while (done < ticks)
        {
            int run = runs ? (int)Math.Min(1 + (Next(ref random) % 300), ticks - done) : 1;
            if (runs) { pcm.Advance(run, 0.25f, -0.25f); }
            else { pcm.Tick(0.25f, -0.25f); }
            done += run;
        }

        pcm.Flush();
        sink.Samples.Should().Be(48000 * 2 * 2 * (int)denominator);
    }

    /// <summary>
    ///  A run at one level gives the samples that ticking through it does, to within rounding of the sums within a
    ///  sample, through levels that change between runs.
    /// </summary>
    [TestMethod]
    public void RunsMatchTicks()
    {
        PcmIntegrator ticked = new(48000, 143_181_818, 80);
        PcmIntegrator advanced = new(48000, 143_181_818, 80);
        RecordingAudioTests tickedSink = new();
        RecordingAudioTests advancedSink = new();
        ticked.Sink = tickedSink;
        advanced.Sink = advancedSink;
        uint random = 0x2468_ACE0;
        for (int run = 0; run < 3000; run++)
        {
            uint value = Next(ref random);
            int ticks = (int)(value % 120);
            float left = (value >> 8 & 0xFF) / 255f;
            float right = -(value >> 16 & 0xFF) / 255f;
            advanced.Advance(ticks, left, right);
            for (int tick = 0; tick < ticks; tick++) { ticked.Tick(left, right); }
        }

        ticked.Flush();
        advanced.Flush();
        tickedSink.Frames.Should().BeGreaterThan(1000);
        advancedSink.Frames.Should().Be(tickedSink.Frames);
        ReadOnlySpan<float> expected = tickedSink.Samples;
        ReadOnlySpan<float> actual = advancedSink.Samples;
        for (int index = 0; index < expected.Length; index++)
        {
            actual[index].Should().BeApproximately(expected[index], 1e-6f);
        }
    }

    /// <summary>
    ///  Ticks and runs while muted keep the phase: an integrator that was muted and one that kept integrating, each
    ///  given a new sink at the same tick (which clears both filters), send the same samples from then on.
    /// </summary>
    [TestMethod]
    public void MutedTicksKeepThePhase()
    {
        PcmIntegrator muted = new(44100, 1_789_773, 1);
        PcmIntegrator heard = new(44100, 1_789_773, 1);
        heard.Sink = new CountingAudioSink();
        for (int tick = 0; tick < 1000; tick++)
        {
            muted.Tick(0, 0);
            heard.Tick(0, 0);
        }

        muted.Advance(1_789_773 + 123, 0, 0);
        heard.Advance(1_789_773 + 123, 0, 0);
        muted.Listening.Should().BeFalse();
        RecordingAudioTests late = new();
        RecordingAudioTests along = new();
        muted.Sink = late;
        heard.Sink = along;
        for (int tick = 0; tick < 5000; tick++)
        {
            float level = (tick & 64) != 0 ? 0.5f : -0.5f;
            muted.Tick(level, level);
            heard.Tick(level, level);
        }

        muted.Flush();
        heard.Flush();
        late.Frames.Should().BeGreaterThan(0);
        late.Samples.ToArray().Should().Equal(along.Samples.ToArray());
    }

    /// <summary>
    ///  A mono source's one-level ticks and runs give exactly the samples the two-level ones give with equal levels,
    ///  through mutes, reattachment and runs of 0 to 63 ticks, which cross sample boundaries.
    /// </summary>
    [TestMethod]
    public void MonoMatchesStereoWithEqualLevels()
    {
        PcmIntegrator mono = new(44100, 1_789_773, 1);
        PcmIntegrator stereo = new(44100, 1_789_773, 1);
        RecordingAudioTests monoSink = new();
        RecordingAudioTests stereoSink = new();
        mono.Sink = monoSink;
        stereo.Sink = stereoSink;
        uint random = 0x0DDB_A11;
        for (int step = 0; step < 6000; step++)
        {
            uint value = Next(ref random);
            float level = ((int)(value & 0xFF) - 128) / 100f;
            int ticks = (int)(value >> 8 & 0x3F);
            if ((value >> 20 & 1) != 0)
            {
                mono.Advance(ticks, level);
                stereo.Advance(ticks, level, level);
            }
            else
            {
                for (int tick = 0; tick < ticks; tick++)
                {
                    mono.Tick(level);
                    stereo.Tick(level, level);
                }
            }

            if (step == 3000)
            {
                mono.Sink = null;
                stereo.Sink = null;
            }
            else if (step == 3500)
            {
                mono.Sink = monoSink;
                stereo.Sink = stereoSink;
            }
        }

        mono.Flush();
        stereo.Flush();
        monoSink.Frames.Should().BeGreaterThan(1000);
        monoSink.Samples.ToArray().Should().Equal(stereoSink.Samples.ToArray());
    }

    private static uint Next(ref uint state)
    {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        return state;
    }
}
