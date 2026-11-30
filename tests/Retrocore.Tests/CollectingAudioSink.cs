// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Tests;

/// <summary>
///  A sink that keeps every sample it is given, however many.
/// </summary>
internal sealed class CollectingAudioSink : IAudioSink
{
    private readonly List<float> _samples = [];

    /// <summary>
    ///  Gets the samples given so far, left and right interleaved.
    /// </summary>
    internal ReadOnlySpan<float> Samples => System.Runtime.InteropServices.CollectionsMarshal.AsSpan(_samples);

    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo) => _samples.AddRange(interleavedStereo);
}
