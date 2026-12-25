// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A recording of a tape's sound as the times between the changes of its level.
/// </summary>
internal sealed class TapeSignal
{
    private readonly List<int> _changes = [];

    /// <summary>
    ///  Reads a recording.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <exception cref="InvalidDataException">The file is of a kind that is not read.</exception>
    internal TapeSignal(byte[] wave)
    {
        WaveTape tape = new(wave);
        Rate = tape.SampleRate;
        Frames = tape.Frames;
        ulong[] levels = tape.Levels();
        bool last = false;
        for (int frame = 0; frame < tape.Frames; frame++)
        {
            // Skips 64 samples that are all at the level.
            if ((frame & 63) == 0 && levels[frame >> 6] == (last ? ulong.MaxValue : 0))
            {
                frame += 63;
                continue;
            }

            bool level = (levels[frame >> 6] & (1UL << (frame & 63))) != 0;
            if (level == last) { continue; }
            _changes.Add(frame);
            last = level;
        }
    }

    /// <summary>
    ///  Gets the samples a second.
    /// </summary>
    internal int Rate { get; }

    /// <summary>
    ///  Gets the samples.
    /// </summary>
    internal int Frames { get; }

    /// <summary>
    ///  Gets how many times the level stays the same: one fewer than it changes.
    /// </summary>
    internal int Count => Math.Max(0, _changes.Count - 1);

    /// <summary>
    ///  Gets how long the level stays the same after a change.
    /// </summary>
    /// <param name="index">The change, from 0.</param>
    /// <returns>The time in microseconds.</returns>
    internal double this[int index] => (_changes[index + 1] - _changes[index]) * 1e6 / Rate;

    /// <summary>
    ///  Gets the sample that a change is at.
    /// </summary>
    /// <param name="index">The change.</param>
    /// <returns>The sample.</returns>
    internal int FrameAt(int index) => _changes[index];

    /// <summary>
    ///  Makes the sound of a signal: a square wave, after a moment's quiet and before a second of it.
    /// </summary>
    /// <param name="times">How long the level stays the same each time, in microseconds.</param>
    /// <param name="rate">The samples a second.</param>
    /// <returns>The samples.</returns>
    /// <exception cref="InvalidDataException">The signal is too long.</exception>
    internal static short[] Write(IEnumerable<double> times, int rate)
    {
        // A tape has at most 45 minutes a side.
        const int Longest = 45 * 60;
        const short Swing = 16_000;
        List<short> samples = [.. new short[rate / 10]];
        double time = samples.Count;
        bool high = true;
        foreach (double each in times)
        {
            time += each * rate / 1e6;
            if (time > (double)Longest * rate)
            {
                throw new InvalidDataException("The file would play for more than 45 minutes.");
            }

            while (samples.Count < (long)Math.Round(time)) { samples.Add(high ? Swing : (short)-Swing); }
            high = !high;
        }

        samples.AddRange(new short[rate]);
        return [.. samples];
    }
}
