// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Tests;

/// <summary>
///  An audio sink that counts the samples it is given.
/// </summary>
internal sealed class CountingAudioSink : IAudioSink
{
    /// <summary>
    ///  Gets the samples given so far, each channel's counted.
    /// </summary>
    public int Samples { get; private set; }

    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo) => Samples += interleavedStereo.Length;
}
