// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  Reads a Commodore tape from a WAV recording, and writes one as a square wave.
/// </summary>
/// <remarks>
///  <para>
///   The Datasette's read line is high while the signal is above its middle, and a pulse runs from one fall to the
///   next, as MAME and the PET's tape routines see it. A written pulse is low for its first half and high for its
///   second; the file starts with a sample of high and ends with one of low, so the first and last pulses have falls
///   at both ends and read back with the rest.
///  </para>
/// </remarks>
public static class CommodoreWave
{
    private const int Microsecond = 1_000_000;

    /// <summary>
    ///  Gets whether bytes start as a WAV file does.
    /// </summary>
    /// <param name="image">The bytes.</param>
    /// <returns>Whether they start <c>RIFF</c>, then <c>WAVE</c>.</returns>
    public static bool IsWave(ReadOnlySpan<byte> image) => WaveFile.IsWave(image);

    /// <summary>
    ///  Reads a recording: PCM of 8, 16, 24 or 32 bits or 32-bit float (<see cref="WaveFile"/>), the first channel of
    ///  any number.
    /// </summary>
    /// <param name="wave">The file's bytes.</param>
    /// <returns>The tape.</returns>
    /// <exception cref="InvalidDataException">The file is not a PCM or float WAV file, or is cut short.</exception>
    public static CommodoreTape Read(ReadOnlySpan<byte> wave)
    {
        WaveFile file = WaveFile.Read(wave);

        // A cut-short format or sample chunk would read as a shorter tape, and a file cut short before its samples
        // as an empty one.
        if (file.Truncation is { } truncation) { throw new InvalidDataException(truncation); }
        if (!file.HasData) { throw new InvalidDataException("The WAV file has no data chunk: it holds no samples."); }

        int count = file.Frames;
        List<int> pulses = [];
        if (count == 0) { return new(pulses); }

        // The level changes where the signal crosses its middle, with a little hysteresis against noise.
        const int Hysteresis = 256;
        bool high = file.Sample(0) > 0;
        long lastFall = -1;
        for (int index = 1; index < count; index++)
        {
            int value = file.Sample(index);
            if (high ? value > -Hysteresis : value <= Hysteresis) { continue; }
            high = !high;
            if (high) { continue; }

            long time = (long)index * Microsecond / file.SampleRate;
            if (lastFall >= 0) { pulses.Add((int)Math.Max(1, time - lastFall)); }
            lastFall = time;
        }

        return new(pulses);
    }

    /// <summary>
    ///  Writes a tape as a 16-bit mono WAV file of a square wave.
    /// </summary>
    /// <param name="pulses">The pulses, in microseconds.</param>
    /// <param name="rate">The sample rate.</param>
    /// <returns>The file's bytes.</returns>
    public static byte[] Write(IReadOnlyList<int> pulses, int rate = 44100)
    {
        ArgumentNullException.ThrowIfNull(pulses);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(rate);
        const short Amplitude = 16000;
        long total = 0;
        foreach (int pulse in pulses) { total += pulse; }

        // A sample of high before the first fall, and one of low after the last, so each pulse lies between two falls.
        long count = Position(total) + 2;
        byte[] wave = WaveFile.Create(count, rate);
        Span<byte> span = wave;

        // Each change lands on the sample its time falls in, so lengths do not drift. The level starts high, so the
        // first pulse begins with a fall, and ends low, so the last one ends with one.
        long sample = 0;
        long time = 0;
        Fill(span, ref sample, Position(0), Amplitude);
        foreach (int pulse in pulses)
        {
            Fill(span, ref sample, Position(time + (pulse / 2)), -Amplitude);
            time += pulse;
            Fill(span, ref sample, Position(time), Amplitude);
        }

        Fill(span, ref sample, count, -Amplitude);
        return wave;

        // The sample a time in microseconds lands on, after the first sample's high.
        long Position(long microseconds) => 1 + (microseconds * rate / Microsecond);

        static void Fill(Span<byte> span, ref long sample, long end, short level)
        {
            for (; sample < end; sample++)
            {
                WaveFile.Put(span, sample, level);
            }
        }
    }
}
