// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Tests;

/// <summary>
///  A machine's sound that holds samples until it is flushed, for testing a sink.
/// </summary>
internal sealed class HeldAudioSource : IAudioSource
{
    /// <summary>
    ///  Gets or sets the sink flushed samples go to.
    /// </summary>
    public IAudioSink? Sink { get; set; }

    /// <summary>
    ///  Gets or sets the interleaved stereo samples the next flush sends.
    /// </summary>
    public float[] Held { get; set; } = [];

    /// <summary>
    ///  Gets the number of flushes.
    /// </summary>
    public int Flushes { get; private set; }

    /// <inheritdoc/>
    public int Channels => 1;

    /// <inheritdoc/>
    public int SampleRate => 100;

    /// <inheritdoc/>
    public void Attach(IAudioSink? sink) => Sink = sink;

    /// <inheritdoc/>
    public void Flush()
    {
        Flushes++;
        Sink?.WriteSamples(Held);
        Held = [];
    }
}
