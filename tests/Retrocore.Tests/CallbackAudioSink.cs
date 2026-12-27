// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Tests;

/// <summary>
///  Runs a callback each time the source delivers a block.
/// </summary>
/// <param name="write">The callback.</param>
internal sealed class CallbackAudioSink(Action write) : IAudioSink
{
    /// <inheritdoc/>
    public void WriteSamples(ReadOnlySpan<float> interleavedStereo) => write();
}
