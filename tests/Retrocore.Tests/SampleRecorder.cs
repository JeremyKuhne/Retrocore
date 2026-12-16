// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Tests;

/// <summary>
///  An audio sink that keeps the left channel's samples, for tests of a chip's sound.
/// </summary>
internal sealed class SampleRecorder : IAudioSink
{
    private readonly List<float> _values = [];

    /// <summary>
    ///  Gets the difference between the highest and lowest sample kept, or 0 with none.
    /// </summary>
    public float Spread => _values.Count == 0 ? 0 : _values.Max() - _values.Min();

    /// <summary>
    ///  Gets the samples' mean, or 0 with none.
    /// </summary>
    public float Mean => _values.Count == 0 ? 0 : _values.Average();

    /// <summary>
    ///  Gets the samples kept.
    /// </summary>
    public IReadOnlyList<float> Values => _values;

    /// <summary>
    ///  Forgets the samples kept.
    /// </summary>
    public void Clear() => _values.Clear();

    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo)
    {
        for (int index = 0; index < interleavedStereo.Length; index += 2)
        {
            _values.Add(interleavedStereo[index]);
        }
    }
}
