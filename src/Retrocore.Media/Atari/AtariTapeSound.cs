// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Atari;

/// <summary>
///  The sound track of an Atari tape, which the 410 plays through the computer beside the data: speech or music, on a
///  stereo recording's left channel.
/// </summary>
public sealed class AtariTapeSound
{
    // Samples are averaged together down to no less than this rate, which still holds what a cassette does.
    private const int LowestRate = 20_000;

    private readonly ReadOnlyMemory<short> _samples;

    /// <summary>
    ///  Constructs a sound track.
    /// </summary>
    /// <param name="samples">The samples, from the tape's start.</param>
    /// <param name="sampleRate">Samples a second.</param>
    /// <exception cref="ArgumentOutOfRangeException">The rate isn't positive.</exception>
    public AtariTapeSound(ReadOnlyMemory<short> samples, int sampleRate)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(sampleRate);
        _samples = samples;
        SampleRate = sampleRate;
    }

    /// <summary>
    ///  Gets the samples a second.
    /// </summary>
    public int SampleRate { get; }

    /// <summary>
    ///  Gets the track's length in seconds.
    /// </summary>
    public double Duration => (double)_samples.Length / SampleRate;

    /// <summary>
    ///  Gets the level at a time on the tape.
    /// </summary>
    /// <param name="seconds">The time from the tape's start.</param>
    /// <returns>The level, -1 to 1; 0 off the track's ends.</returns>
    public float LevelAt(double seconds)
    {
        double sample = seconds * SampleRate;
        return sample >= 0 && sample < _samples.Length ? _samples.Span[(int)sample] / 32768f : 0;
    }

    /// <summary>
    ///  Gets the track's start, as recording over the rest leaves it.
    /// </summary>
    /// <param name="seconds">The time to keep it to.</param>
    /// <returns>The track's start, or null when nothing is left.</returns>
    public AtariTapeSound? Until(double seconds)
    {
        int samples = (int)Math.Clamp(seconds * SampleRate, 0, _samples.Length);
        return samples == 0 ? null : new(_samples[..samples], SampleRate);
    }

    /// <summary>
    ///  Reads a recording's channel.
    /// </summary>
    /// <param name="file">The recording.</param>
    /// <param name="channel">The channel.</param>
    /// <returns>The track.</returns>
    internal static AtariTapeSound Read(WaveFile file, int channel)
    {
        int together = Math.Max(1, file.SampleRate / LowestRate);
        short[] samples = new short[file.Frames / together];
        for (int i = 0; i < samples.Length; i++)
        {
            int sum = 0;
            for (int frame = i * together; frame < (i + 1) * together; frame++) { sum += file.Sample(frame, channel); }
            samples[i] = (short)(sum / together);
        }

        // A rate that doesn't divide evenly loses less than a hertz.
        return new(samples, file.SampleRate / together);
    }
}
