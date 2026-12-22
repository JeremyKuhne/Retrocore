// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Atari;

/// <summary>
///  Reads and writes an <see cref="AtariTape"/> as the sound on the tape: the 410's frequency shift keying, mark at
///  5,327 Hz and space at 3,995 Hz (Technical Reference Notes, OS appendix K).
/// </summary>
/// <remarks>
///  <para>
///   Reading, the two tones' strengths are measured over a window of three cycles of space, which four of mark fit too,
///   so that each is silent to the other's measure; the stronger is the level. 30 ms of mark, twice what a byte
///   at 600 baud can hold, ends a record. A record that starts with the two <c>$55</c> bytes the OS times its rate by is read as bytes, for
///   as long as its level changes fall between bits; what isn't bytes, such as noise after a record, is kept as its
///   tones' lengths.
///  </para>
///  <para>
///   A turbo recorder's pulses aren't the two tones, and are read as their lengths (<see cref="AtariTurboWave"/>).
///  </para>
///  <para>
///   An Atari tape is stereo, with its sound on the left and the data on the right, so a stereo recording's right
///   channel is read, unless it is all but silent, and its left kept as the tape's <see cref="AtariTape.Sound"/>
///   unless it is the data too.
///  </para>
/// </remarks>
public static class AtariTapeWave
{
    /// <summary>
    ///  The mark (1) tone in hertz.
    /// </summary>
    public const double MarkHertz = 5327;

    /// <summary>
    ///  The space (0) tone in hertz.
    /// </summary>
    public const double SpaceHertz = 3995;

    /// <summary>
    ///  The lowest sample rate a recording can hold the mark tone at.
    /// </summary>
    public const int MinimumRate = 16_000;

    /// <summary>
    ///  The highest sample rate read.
    /// </summary>
    public const int MaximumRate = 1_000_000;

    /// <summary>
    ///  The shortest run of a tone, in tenths of a millisecond, that reads back from a
    ///  recording at any sample rate read.
    /// </summary>
    public const int ShortestTone = 4;

    // Mark for longer than this, in seconds, is a gap between records: a byte's bits and stop bit are 15 ms at 600 baud.
    private const double GapSeconds = 0.030;

    // The mark tone written after the last block, in seconds.
    private const double Tail = 0.5;

    // The silence written after a turbo block, in seconds, which tells its last pulses from the mark tone after them.
    private const double TurboEnd = 0.005;

    // How far apart, in seconds, a playback head's tilt may put the two channels, and where they are compared.
    private const double Tilt = 0.0001;
    private const int Places = 200;
    private const int PlaceFrames = 4096;

    // Below this mean strength, on the scale of a 16-bit sample, there is no tone, which the 410 reads as mark.
    private const double Silence = 64;

    /// <summary>
    ///  Reads a recording of a tape.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <returns>The tape, blank when the recording has no data on it.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file isn't a PCM or float WAV file, is cut short or has too low or high a sample rate.
    /// </exception>
    public static AtariTape Read(ReadOnlySpan<byte> wave)
    {
        WaveFile file = WaveFile.Read(wave);
        if (file.Truncation is { } truncation) { throw new InvalidDataException(truncation); }
        if (!file.HasData) { throw new InvalidDataException("The WAV file has no data chunk: it holds no samples."); }
        if (file.SampleRate < MinimumRate)
        {
            throw new InvalidDataException(
                $"The recording's {file.SampleRate:N0} samples a second can't hold the tape's tones; it takes {MinimumRate:N0}.");
        }

        if (file.SampleRate > MaximumRate)
        {
            throw new InvalidDataException($"The WAV file gives {file.SampleRate:N0} samples a second, more than the {MaximumRate:N0} it reads.");
        }

        int channel = Channel(file);
        int rate = file.SampleRate;
        List<(double Start, double End, AtariTurboSignal Signal)> pulses = AtariTurboWave.Read(file, channel);
        List<double> changes = Changes(file, channel, pulses);
        List<AtariTapeBlock> blocks = [];
        int turbo = 0;
        double position = 0;

        // The changes alternate, to space first; a record runs from one to space to the last to mark before a gap.
        for (int first = 0; first < changes.Count;)
        {
            int end = first + 2;
            while (end < changes.Count && changes[end] - changes[end - 1] <= GapSeconds) { end += 2; }
            Turbo(changes[first], ref position);
            Record([.. changes[first..Math.Min(end, changes.Count)]], blocks, ref position);
            first = end;
        }

        Turbo(double.PositiveInfinity, ref position);

        // The tape after the last record, but for what Write adds.
        double rest = ((double)file.Frames / file.SampleRate) - position - Tail;
        if (rest > 0.1) { blocks.Add(new((int)Math.Round(rest * 1000), AtariTape.StandardBaud, [], Durations: null)); }
        AtariTape tape = new(blocks);
        if (file.Channels == 2 && channel == 1 && !Alike(file)) { tape.Sound = AtariTapeSound.Read(file, channel: 0); }
        return tape;

        // Adds the turbo blocks before a time.
        void Turbo(double until, ref double position)
        {
            for (; turbo < pulses.Count && pulses[turbo].Start / rate < until; turbo++)
            {
                int gap = (int)Math.Max(0, Math.Round(((pulses[turbo].Start / rate) - position) * 1000));
                blocks.Add(new(gap, AtariTape.StandardBaud, [], Durations: null, pulses[turbo].Signal));
                position += blocks[^1].Duration;
            }
        }
    }

    // The right channel of two, where the data is, unless it hardly moves beside the left.
    private static int Channel(WaveFile file)
    {
        if (file.Channels != 2) { return file.LoudestChannel(); }
        Span<long> moves = stackalloc long[2];
        for (int channel = 0; channel < 2; channel++)
        {
            for (int frame = 1; frame < file.Frames; frame++)
            {
                moves[channel] += Math.Abs(file.Sample(frame, channel) - file.Sample(frame - 1, channel));
            }
        }

        return moves[1] * 16 < moves[0] ? 0 : 1;
    }

    // Whether both channels are the data, however strong each is, as in a mono tape recorded in stereo: whether their
    // steps from sample to sample correlate, with one a little later than the other at most.
    private static bool Alike(WaveFile file)
    {
        int farthest = (int)Math.Ceiling(Tilt * file.SampleRate);
        int frames = file.Frames - (2 * farthest) - 1;
        if (frames <= 0) { return false; }

        // The whole of a short recording, or places spread over a long one.
        int length = Math.Min(frames, PlaceFrames);
        int places = (int)Math.Min(Places, ((long)frames + length - 1) / length);
        for (int later = -farthest; later <= farthest; later++)
        {
            double left = 0;
            double right = 0;
            double both = 0;
            for (int place = 0; place < places; place++)
            {
                int start = farthest + 1 + (places == 1 ? 0 : (int)((long)(frames - length) * place / (places - 1)));
                for (int frame = start; frame < start + length; frame++)
                {
                    double leftStep = Step(file, frame + later, channel: 0);
                    double rightStep = Step(file, frame, channel: 1);
                    left += leftStep * leftStep;
                    right += rightStep * rightStep;
                    both += leftStep * rightStep;
                }
            }

            if (both * both > 0.7 * left * right) { return true; }
        }

        return false;

        static int Step(WaveFile file, int frame, int channel) => file.Sample(frame, channel) - file.Sample(frame - 1, channel);
    }

    // The times, in seconds, at which the tone changes, the first to space. The list has an even count: the recording's
    // end ends a last run of space. A turbo block's pulses count as silence.
    private static List<double> Changes(WaveFile file, int channel, List<(double Start, double End, AtariTurboSignal Signal)> turbo)
    {
        int window = (int)Math.Round(3 * file.SampleRate / SpaceHertz);
        double markStep = 2 * Math.PI * MarkHertz / file.SampleRate;
        double spaceStep = 2 * Math.PI * SpaceHertz / file.SampleRate;

        // Each tone's sine and cosine for a second of samples, after which they repeat: the tones are whole hertz.
        double[] tones = new double[file.SampleRate * 4];
        for (int sample = 0; sample < file.SampleRate; sample++)
        {
            (tones[sample * 4], tones[(sample * 4) + 1]) = Math.SinCos(markStep * sample);
            (tones[(sample * 4) + 2], tones[(sample * 4) + 3]) = Math.SinCos(spaceStep * sample);
        }

        // The products of the last window's samples with each tone's sine and cosine, and their sums.
        double[] products = new double[window * 4];
        Span<double> sums = stackalloc double[4];
        List<double> changes = [];
        bool mark = true;
        int next = 0;
        for (int frame = 0; frame < file.Frames; frame++)
        {
            while (next < turbo.Count && turbo[next].End < frame) { next++; }
            double sample = next < turbo.Count && turbo[next].Start <= frame ? 0 : file.Sample(frame, channel);
            Span<double> slot = products.AsSpan(frame % window * 4, 4);
            ReadOnlySpan<double> tone = tones.AsSpan(frame % file.SampleRate * 4, 4);
            for (int i = 0; i < 4; i++)
            {
                double product = sample * tone[i];
                sums[i] += product - slot[i];
                slot[i] = product;
            }

            double markStrength = Math.Sqrt((sums[0] * sums[0]) + (sums[1] * sums[1]));
            double spaceStrength = Math.Sqrt((sums[2] * sums[2]) + (sums[3] * sums[3]));
            double strength = markStrength + spaceStrength;
            double lead = markStrength - spaceStrength;

            // The level changes a little past even, against noise.
            bool now = strength < Silence * window || lead > strength * (mark ? -0.1 : 0.1);
            if (now == mark) { continue; }
            mark = now;
            changes.Add(Math.Max(0, frame - (window / 2.0)) / file.SampleRate);
        }

        if (!mark) { changes.Add((double)file.Frames / file.SampleRate); }
        return changes;
    }

    // Adds a record's blocks, from its changes, the first to space and the last to mark, and where the last block ended.
    private static void Record(ReadOnlySpan<double> changes, List<AtariTapeBlock> blocks, ref double position)
    {
        int gap = (int)Math.Max(0, Math.Round((changes[0] - position) * 1000));
        if (Bytes(changes) is { } record)
        {
            position += (gap / 1000.0) + (record.Data.Length * 10.0 / record.Baud);
            blocks.Add(new(gap, record.Baud, record.Data, Durations: null));
            changes = changes[record.Changes..];
            if (changes.IsEmpty) { return; }
            gap = (int)Math.Max(0, Math.Round((changes[0] - position) * 1000));
        }

        // Each length counts from where the last, rounded, ended, so the rounding doesn't add up.
        List<ushort> durations = [];
        long at = 0;
        for (int i = 1; i < changes.Length; i++)
        {
            long length = Math.Max(0, (long)Math.Round((changes[i] - changes[0]) * 10_000) - at);
            at += length;
            for (; length > ushort.MaxValue; length -= ushort.MaxValue) { durations.AddRange([ushort.MaxValue, 0]); }
            durations.Add((ushort)length);
        }

        position += (gap / 1000.0) + (at / 10_000.0);
        blocks.Add(new(gap, AtariTape.StandardBaud, [], [.. durations]));
    }

    // Reads the bytes a record starts with, one after another at one rate, and counts the changes they take; or null when
    // it doesn't start with the two that time it.
    private static (byte[] Data, int Baud, int Changes)? Bytes(ReadOnlySpan<double> changes)
    {
        // $55 twice: the level changes at each of twenty bits, start and stop bits among them.
        const int Timed = 19;
        if (changes.Length <= Timed) { return null; }
        double bit = (changes[Timed] - changes[0]) / Timed;
        for (int i = 1; i <= Timed; i++)
        {
            if (Math.Abs(changes[i] - changes[i - 1] - bit) > bit * 0.35) { return null; }
        }

        List<byte> data = [];
        double start = changes[0];
        double last = start;
        int change = 0;
        int taken = 0;
        while (true)
        {
            bool whole = true;
            // The level at the middle of each bit, 0 the start and 9 the stop: an even count of changes past is space.
            int value = 0;
            for (int index = 0; index < 10; index++)
            {
                double middle = start + ((index + 0.5) * bit);
                while (change + 1 < changes.Length && changes[change + 1] <= middle)
                {
                    change++;
                    double place = (changes[change] - start) / bit;
                    whole &= Math.Abs(place - Math.Round(place)) <= 0.35;
                }

                if ((change & 1) != 0) { value |= 1 << index; }
            }

            // The start bit is space and the stop bit mark.
            if (!whole || (value & 0x201) != 0x200) { break; }
            data.Add((byte)(value >> 1));
            last = start;
            taken = change + 1;
            if (taken >= changes.Length) { break; }

            // The next start bit, which the rate follows a little, as the tape's speed wanders.
            double next = changes[taken];
            double length = (next - start) / 10;
            if (Math.Abs(length - bit) > bit * 0.05) { break; }
            bit += (length - bit) * 0.1;
            start = next;
            change = taken;
        }

        if (data.Count < 2) { return null; }
        return ([.. data], (int)Math.Round((data.Count - 1) * 10 / (last - changes[0])), taken);
    }

    /// <summary>
    ///  Writes the tape's data as a mono 16-bit WAV file, which recorders and MAME play. A turbo block's
    ///  pulses are a square wave, with a moment's silence after them when a tone follows.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="sampleRate">Samples a second.</param>
    /// <returns>The file.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The rate is not positive or too high.</exception>
    public static byte[] Write(AtariTape tape, int sampleRate = 44_100)
    {
        ArgumentNullException.ThrowIfNull(tape);
        const double Amplitude = 16_000;
        double duration = tape.Duration + Tail;
        int samples = (int)(duration * sampleRate);
        byte[] file = WaveFile.Create(samples, sampleRate);

        // The tone's phase runs on across level changes, as the 410's oscillator's does.
        int block = 0;
        double blockStart = 0;
        double quietUntil = 0;
        double phase = 0;
        for (int sample = 0; sample < samples; sample++)
        {
            double time = (double)sample / sampleRate;
            while (block < tape.Blocks.Count && time - blockStart >= tape.Blocks[block].Duration)
            {
                blockStart += tape.Blocks[block].Duration;
                if (tape.Blocks[block].Turbo is not null) { quietUntil = blockStart + TurboEnd; }
                block++;
            }

            AtariTapeBlock? current = block < tape.Blocks.Count ? tape.Blocks[block] : null;
            if (current?.Turbo is not null)
            {
                double into = time - blockStart;
                if (into < current.Gap / 1000.0) { continue; }
                WaveFile.Put(file, sample, (short)(current.LevelAt(into) ? Amplitude : -Amplitude));
                continue;
            }

            if (time < quietUntil) { continue; }
            bool mark = current is null || current.LevelAt(time - blockStart);
            phase += (mark ? MarkHertz : SpaceHertz) / sampleRate;
            phase -= Math.Floor(phase);
            WaveFile.Put(file, sample, (short)(Math.Sin(phase * 2 * Math.PI) * Amplitude));
        }

        return file;
    }
}
