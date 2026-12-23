// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A recording's sound as a picture has it: how far it goes to each side in each of as many equal parts of its time.
/// </summary>
/// <param name="Seconds">How long the recording is.</param>
/// <param name="Parts">
///  The lowest and the highest sample of each part, on the scale of a signed 16-bit sample, from the channel that carries
///  the most signal. A recording with fewer samples than parts has a part for each.
/// </param>
public sealed record WaveSignal(double Seconds, IReadOnlyList<(short Low, short High)> Parts)
{
    /// <summary>
    ///  Reads a recording.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <param name="parts">How many parts to give.</param>
    /// <returns>The signal, or null for what is no WAV file that is read, or one without samples.</returns>
    /// <exception cref="ArgumentOutOfRangeException">There are to be no parts.</exception>
    public static WaveSignal? Read(ReadOnlySpan<byte> wave, int parts)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(parts);
        if (!WaveFile.IsWave(wave)) { return null; }
        WaveFile file;
        try
        {
            file = WaveFile.Read(wave);
        }
        catch (InvalidDataException)
        {
            return null;
        }

        if (file.Frames == 0) { return null; }
        int channel = file.LoudestChannel();
        (short Low, short High)[] found = new (short Low, short High)[Math.Min(parts, file.Frames)];
        for (int part = 0; part < found.Length; part++)
        {
            int lowest = short.MaxValue;
            int highest = short.MinValue;
            int end = (int)((part + 1L) * file.Frames / found.Length);
            for (int frame = (int)((long)part * file.Frames / found.Length); frame < end; frame++)
            {
                int sample = file.Sample(frame, channel);
                lowest = Math.Min(lowest, sample);
                highest = Math.Max(highest, sample);
            }

            found[part] = ((short)lowest, (short)highest);
        }

        return new((double)file.Frames / file.SampleRate, found);
    }
}
