// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Tests;

/// <summary>
///  A sink that keeps only an FNV-style hash of the bits of every sample it is given, a 32-bit word at a time, to pin
///  a long run's PCM.
/// </summary>
internal sealed class HashingAudioSink : IAudioSink
{
    /// <summary>
    ///  The hash of no samples.
    /// </summary>
    internal const ulong Offset = 0xCBF2_9CE4_8422_2325;

    private float _previous;

    /// <summary>
    ///  Gets the hash of the samples given so far.
    /// </summary>
    internal ulong Hash { get; private set; } = Offset;

    /// <summary>
    ///  Gets how many samples, left and right in turn, differed from the one given before.
    /// </summary>
    internal int Changes { get; private set; }

    /// <summary>
    ///  Adds a level's bits to a hash.
    /// </summary>
    /// <param name="hash">The hash so far.</param>
    /// <param name="level">The level.</param>
    /// <returns>The hash with the level.</returns>
    internal static ulong Mix(ulong hash, float level) =>
        (hash ^ (uint)BitConverter.SingleToInt32Bits(level)) * 0x0000_0100_0000_01B3;

    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo)
    {
        foreach (float sample in interleavedStereo)
        {
            if (sample != _previous) { Changes++; }
            _previous = sample;
            Hash = Mix(Hash, sample);
        }
    }
}
