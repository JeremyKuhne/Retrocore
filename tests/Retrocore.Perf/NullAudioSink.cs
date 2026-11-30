// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Perf;

/// <summary>
///  A sink that takes the samples and keeps nothing, so a benchmark times making them.
/// </summary>
internal sealed class NullAudioSink : IAudioSink
{
    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo)
    {
    }
}
