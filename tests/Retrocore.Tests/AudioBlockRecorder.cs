// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Tests;

/// <summary>
///  Keeps the clock that each block of samples came on, its length and a hash of its samples.
/// </summary>
internal sealed class AudioBlockRecorder : IAudioSink
{
    /// <summary>
    ///  Gets or sets the clock that the test is at.
    /// </summary>
    internal int Clock { get; set; }

    /// <summary>
    ///  Gets the blocks.
    /// </summary>
    internal List<(int Clock, int Length, int Hash)> Blocks { get; } = [];

    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo)
    {
        HashCode hash = new();
        foreach (float sample in interleavedStereo) { hash.Add(BitConverter.SingleToInt32Bits(sample)); }
        Blocks.Add((Clock, interleavedStereo.Length, hash.ToHashCode()));
    }
}
