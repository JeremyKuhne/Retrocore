// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Atari;

/// <summary>
///  Finds a turbo tape's pulses in a recording, among the 410's two tones.
/// </summary>
/// <remarks>
///  <para>
///   A turbo recorder's signal is pulses, each half of which is as long as the other, and their lengths carry the data. The
///   tones' halves are 94 and 125 µs, and turbo systems' pilot tones and 1 bits are longer, so a stretch of sound
///   between silences and the mark tone of a gap is turbo when enough of it is longer halves in pairs. Each half goes on
///   the tape as a state of its length: what the bits and bytes are depends on the turbo system, and its loader knows.
///  </para>
///  <para>
///   Some systems' 0 bits are as short as the mark tone's halves, so a run of them looks like a gap. One with turbo on
///   both sides, or a short one between turbo and silence, is the block's. One between turbo and a real gap can't be told
///   from the gap, and all of it is lost.
///  </para>
/// </remarks>
internal static class AtariTurboWave
{
    // Longer halves than this, in seconds, aren't a tone's: a third over the space tone's, for a slow recorder and noise.
    private const double LongHalf = 1.35 / (2 * AtariTapeWave.SpaceHertz);

    // Halves longer than this, in seconds, are hum's or a noise's, not a turbo tape's.
    private const double LongestHalf = 0.003;

    // The mark tone's half, how far one may be from it, and how much of it, in seconds, is a gap.
    private const double MarkHalf = 1 / (2 * AtariTapeWave.MarkHertz);
    private const double MarkTolerance = 0.12;
    private const double Gap = 0.030;

    // The longest run like mark tone, in seconds, that is the end of a block when silence follows.
    private const double LongestEnd = 0.25;

    // The halves on either side whose mean is told from a mark tone's, against noise.
    private const int Around = 8;

    // Sound that stays below this much of the recording's mean strength for this long, in seconds, is silence.
    private const double SilenceSeconds = 0.002;
    private const double SilenceShare = 0.15;
    private const double LeastSound = 256;

    // A block has this many long halves at least. Between its gaps they are this much of the time, and this much of them
    // are in pairs.
    private const int FewestLong = 32;
    private const double LongShare = 0.15;
    private const double PairedShare = 0.7;

    /// <summary>
    ///  Finds the turbo blocks.
    /// </summary>
    /// <param name="file">The recording.</param>
    /// <param name="channel">The channel with the data.</param>
    /// <returns>Each block's first and last frames, and its pulses.</returns>
    internal static List<(double Start, double End, AtariTurboSignal Signal)> Read(WaveFile file, int channel)
    {
        List<(double Start, double End, AtariTurboSignal Signal)> blocks = [];
        List<double> edges = [];
        long total = 0;
        for (int frame = 0; frame < file.Frames; frame++) { total += file.Sample(frame, channel); }
        double mean = file.Frames == 0 ? 0 : (double)total / file.Frames;
        double strength = 0;
        for (int frame = 0; frame < file.Frames; frame++) { strength += Math.Abs(file.Sample(frame, channel) - mean); }
        double silence = Math.Max(LeastSound, SilenceShare * strength / Math.Max(1, file.Frames));

        // The signal turns over when it passes a fifth of its recent peak on the other side, at the time it passed 0.
        double decay = Math.Exp(-1 / (0.010 * file.SampleRate));
        int quiet = Math.Max(1, (int)(SilenceSeconds * file.SampleRate));
        double peak = 0;
        double last = 0;
        double crossed = 0;
        int loud = -1;
        bool high = false;
        bool firstHigh = false;
        for (int frame = 0; frame < file.Frames; frame++)
        {
            double sample = file.Sample(frame, channel) - mean;
            double size = Math.Abs(sample);
            peak = Math.Max(size, peak * decay);
            if (frame != 0 && (sample >= 0) != (last >= 0)) { crossed = frame - 1 + (last / (last - sample)); }
            last = sample;
            if (size >= silence)
            {
                if (edges.Count == 0)
                {
                    high = firstHigh = sample >= 0;
                    edges.Add(frame - 0.5);
                }
                else if ((sample >= 0) != high && size >= peak * 0.2)
                {
                    high = !high;
                    edges.Add(Math.Max(crossed, edges[^1]));
                }

                loud = frame;
            }
            else if (edges.Count != 0 && frame - loud > quiet)
            {
                EndSound(edges, loud + 0.5, firstHigh, file.SampleRate, blocks);
            }
        }

        if (edges.Count != 0) { EndSound(edges, loud + 0.5, firstHigh, file.SampleRate, blocks); }
        return blocks;
    }

    // Splits the sound since a silence at its gaps of mark tone, and adds what is turbo.
    private static void EndSound(
        List<double> edges,
        double end,
        bool firstHigh,
        int rate,
        List<(double Start, double End, AtariTurboSignal Signal)> blocks)
    {
        edges.Add(end);
        int halves = edges.Count - 1;

        // The turbo so far, and how many long halves it has.
        int blockStart = -1;
        int blockEnd = 0;
        int longHalves = 0;
        int start = 0;
        for (int half = 0; half < halves;)
        {
            int mark = half;
            while (mark < halves && NearMark(mark)) { mark++; }
            if (mark == half)
            {
                half++;
                continue;
            }

            if ((edges[mark] - edges[half]) / rate >= Gap)
            {
                Section(start, half);
                start = mark;
            }

            half = mark;
        }

        Section(start, halves);
        if (blockStart >= 0 && (edges[halves] - edges[blockEnd]) / rate <= LongestEnd) { blockEnd = halves; }
        EndBlock();
        edges.Clear();

        bool NearMark(int half)
        {
            int from = Math.Max(0, half - Around);
            int to = Math.Min(halves, half + Around);
            return Math.Abs(((edges[to] - edges[from]) / (to - from) / rate / MarkHalf) - 1) <= MarkTolerance;
        }

        double Length(int half) => (edges[half + 1] - edges[half]) / rate;

        // Adds what is between two gaps to the block, or ends the block when it isn't turbo.
        void Section(int from, int to)
        {
            // The means blur the ends of a gap, and a half may be cut short before the block. After it, one
            // shorter than the tone's is the block's.
            const double Shortest = MarkHalf * (1 - MarkTolerance);
            const double Longest = MarkHalf * (1 + MarkTolerance);
            while (from != 0 && from < to && Length(from) <= Longest) { from++; }
            while (to != halves && from < to && Length(to - 1) is >= Shortest and <= Longest) { to--; }
            if (from == to) { return; }
            int count = 0;
            int paired = 0;
            double time = 0;
            for (int half = from; half < to; half++)
            {
                double length = Length(half);
                if (length is <= LongHalf or > LongestHalf) { continue; }
                count++;
                time += length;
                bool before = half > from && IsPair(length, Length(half - 1));
                bool after = half + 1 < to && IsPair(length, Length(half + 1));
                if (before || after) { paired++; }
            }

            bool turbo = count != 0
                && time >= (edges[to] - edges[from]) / rate * LongShare
                && paired >= count * PairedShare;

            if (!turbo)
            {
                EndBlock();
                return;
            }

            if (blockStart < 0) { blockStart = from; }
            blockEnd = to;
            longHalves += count;
        }

        void EndBlock()
        {
            if (blockStart >= 0 && longHalves >= FewestLong)
            {
                blocks.Add((edges[blockStart], edges[blockEnd], Signal(blockStart, blockEnd)));
            }

            blockStart = -1;
            longHalves = 0;
        }

        // Each state's length counts from where the last, rounded, ended, so the rounding doesn't add up.
        AtariTurboSignal Signal(int from, int to)
        {
            // The recording's rate, or a multiple of it or part that a chunk's 16 bits hold well.
            double scale = 1;
            while (rate * scale > ushort.MaxValue) { scale /= 2; }
            while (rate * scale * 2 <= ushort.MaxValue) { scale *= 2; }
            List<byte> data = [];
            Span<byte> word = stackalloc byte[2];
            long at = 0;
            for (int half = from; half < to; half++)
            {
                long length = Math.Max(0, (long)Math.Round((edges[half + 1] - edges[from]) * scale) - at);
                at += length;
                for (; length > ushort.MaxValue; length -= ushort.MaxValue) { data.AddRange([0xFF, 0xFF, 0, 0]); }
                BinaryPrimitives.WriteUInt16LittleEndian(word, (ushort)length);
                data.AddRange(word);
            }

            bool high = firstHigh == ((from & 1) == 0);
            return new(AtariTurboKind.States, new((int)(rate * scale), FallsFirst: !high, HighBitFirst: false), [.. data]);
        }
    }

    private static bool IsPair(double one, double other) => Math.Abs(one - other) <= Math.Max(one, other) * 0.25;
}
