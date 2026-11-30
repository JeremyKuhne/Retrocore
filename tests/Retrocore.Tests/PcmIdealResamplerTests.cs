// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Coco;

namespace Retrocore.Tests;

/// <summary>
///  The shared integrator's PCM against an ideal resampler, at each machine's clock: the same box filter, its sums
///  exact in decimal arithmetic at exact rational sample boundaries, each average rounded to single precision, then
///  the same single-precision high-pass and clamp.
/// </summary>
/// <remarks>
///  <para>
///   The integrator sums a sample's levels in double precision. Here a sample spans at most 53 ticks (the
///   Model 100's 51.2 a sample) of levels in 256ths, so the sums are exact and only the average's rounding can differ, which leaves
///   the two averages equal or, rarely, a float's last place apart (at most 6e-8 for levels within ±1). Such a
///   difference passes through the high-pass with a gain of at most 2 and then decays, so the outputs agree almost
///   always exactly and always to 1e-6. A drifting sample clock would miss by far more: a boundary a tick out moves
///   a sample of a ±0.5 square wave by up to 1/(ticks to a sample), 0.019 or more.
///  </para>
/// </remarks>
[TestClass]
public sealed class PcmIdealResamplerTests
{
    private const float Tolerance = 1e-6f;

    /// <summary>
    ///  Each machine's clock, ticked with a square wave whose half-period and level change pseudo-randomly, gives the
    ///  ideal resampler's samples, and as many of them.
    /// </summary>
    /// <param name="machine">The machine whose clock it is.</param>
    /// <param name="clocks">The clock's ticks every <paramref name="seconds"/> seconds.</param>
    /// <param name="seconds">The seconds those ticks take.</param>
    [TestMethod]
    [DataRow("pet", 1_000_000, 1)]
    [DataRow("atari800-ntsc", 1_789_773, 1)]
    [DataRow("atari800-pal", 1_773_447, 1)]
    [DataRow("bbc", 2_000_000, 1)]
    [DataRow("trs80-model100", 2_457_600, 1)]
    [DataRow("vic20-ntsc", 1_022_727, 1)]
    [DataRow("vic20-pal", 1_108_404, 1)]
    [DataRow("coco", 143_181_818, 80)]
    [DataRow("apple3", 11_250_000, 11)]
    public void MatchesTheIdealResampler(string machine, int clocks, int seconds)
    {
        _ = machine;
        const int Rate = 48000;
        PcmIntegrator pcm = new(Rate, clocks, seconds);
        CollectingAudioSink sink = new();
        pcm.Sink = sink;

        // A third of a second of ticks, at clocks / seconds ticks a second.
        int ticks = clocks / seconds / 3;
        float[] levels = new float[ticks];
        uint random = 0x9E37_79B9;
        float level = 0.5f;
        for (int tick = 0, next = 0; tick < ticks; tick++)
        {
            if (tick == next)
            {
                uint value = Next(ref random);
                // Levels in 256ths, which decimal holds exactly.
                level = (level > 0 ? -1 : 1) * (value & 0xFF) / 256f;
                next = tick + 1 + (int)(value >> 8 & 0x7FF);
            }

            levels[tick] = level;
            pcm.Tick(level, -level);
        }

        pcm.Flush();
        float[] ideal = Ideal(levels, Rate, clocks, seconds);
        ReadOnlySpan<float> samples = sink.Samples;
        (samples.Length / 2).Should().Be(ideal.Length);
        for (int frame = 0; frame < ideal.Length; frame++)
        {
            samples[frame * 2].Should().BeApproximately(ideal[frame], Tolerance, $"frame {frame} of {ideal.Length}");
            samples[(frame * 2) + 1].Should().BeApproximately(-ideal[frame], Tolerance, $"frame {frame}, right");
        }
    }

    /// <summary>
    ///  The integrator at the Color Computer's time-unit rate, given runs of one or two units at a level as its bus
    ///  gives them through <see cref="PcmIntegrator.Advance(int, float)"/>, matches the ideal resampler too.
    /// </summary>
    [TestMethod]
    public void CocoRunsMatchTheIdealResampler()
    {
        const int Rate = 48000;
        PcmIntegrator pcm = new(Rate, CocoTiming.TimeRate);
        CollectingAudioSink sink = new();
        pcm.Sink = sink;
        int ticks = 600_000;
        float[] levels = new float[ticks];
        uint random = 0x7F4A_7C15;
        for (int tick = 0; tick < ticks;)
        {
            uint value = Next(ref random);
            int run = Math.Min(1 + (int)(value & 1), ticks - tick);
            float level = ((int)(value >> 8 & 0xFF) - 128) / 256f;
            for (int index = 0; index < run; index++) { levels[tick + index] = level; }
            pcm.Advance(run, level);
            tick += run;
        }

        pcm.Flush();
        float[] ideal = Ideal(levels, Rate, (int)CocoTiming.TimeRate.Numerator, (int)CocoTiming.TimeRate.Denominator);
        ReadOnlySpan<float> samples = sink.Samples;
        (samples.Length / 2).Should().Be(ideal.Length);
        for (int frame = 0; frame < ideal.Length; frame++)
        {
            samples[frame * 2].Should().BeApproximately(ideal[frame], Tolerance, $"frame {frame} of {ideal.Length}");
            samples[(frame * 2) + 1].Should().BeApproximately(ideal[frame], Tolerance, $"frame {frame}, right");
        }
    }

    // The box filter in exact decimal arithmetic. In units of 1 / (rate x seconds) of a tick, tick t covers
    // [t x rate x seconds, (t + 1) x rate x seconds) and sample k covers [k x clocks, (k + 1) x clocks); a sample is
    // the levels weighted by their overlaps, over clocks. Then the integrator's high-pass and clamp, in single
    // precision as it has them.
    private static float[] Ideal(float[] levels, int rate, int clocks, int seconds)
    {
        long step = (long)rate * seconds;
        long frames = levels.Length * step / clocks;
        float[] output = new float[frames];
        float highPass = MathF.Exp(-2 * MathF.PI * 20 / rate);
        float previous = 0;
        float filtered = 0;
        int tick = 0;
        for (long frame = 0; frame < frames; frame++)
        {
            long start = frame * clocks;
            long end = start + clocks;
            decimal sum = 0;
            for (; ; tick++)
            {
                long tickStart = tick * step;
                long tickEnd = tickStart + step;
                long overlap = Math.Min(end, tickEnd) - Math.Max(start, tickStart);
                if (overlap > 0) { sum += (decimal)(double)levels[tick] * overlap; }
                if (tickEnd >= end) { break; }
            }

            // The tick that ends the sample starts the next one too, unless it ends exactly on the boundary.
            if ((tick + 1) * step == end) { tick++; }
            float sample = (float)(sum / clocks);
            filtered = highPass * (filtered + (sample - previous));
            previous = sample;
            output[frame] = Math.Clamp(filtered, -1, 1);
        }

        return output;
    }

    private static uint Next(ref uint state)
    {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        return state;
    }
}
