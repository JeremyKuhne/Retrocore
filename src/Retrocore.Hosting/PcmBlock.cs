// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The 16-bit PCM a machine made since its sound was last taken.
/// </summary>
/// <param name="rate">The sample frames a second.</param>
/// <param name="channels">The channels each sample frame holds: 1 for mono, 2 for stereo.</param>
/// <param name="samples">
///  The samples, interleaved when stereo, valid until the machine makes or takes more sound.
/// </param>
internal readonly ref struct PcmBlock(int rate, int channels, ReadOnlySpan<short> samples)
{
    /// <summary>
    ///  Gets the sample frames a second.
    /// </summary>
    public int Rate { get; } = rate;

    /// <summary>
    ///  Gets the channels each sample frame holds: 1 for mono, 2 for stereo.
    /// </summary>
    public int Channels { get; } = channels;

    /// <summary>
    ///  Gets the samples, interleaved when stereo, valid until the machine makes or takes more sound.
    /// </summary>
    public ReadOnlySpan<short> Samples { get; } = samples;

    /// <summary>
    ///  Gets the block as the debug adapter sends it.
    /// </summary>
    /// <returns>The <c>rate</c>, <c>channels</c> and base64 little-endian 16-bit PCM <c>samples</c>.</returns>
    public JsonObject ToJson() => new()
    {
        ["rate"] = Rate,
        ["channels"] = Channels,
        ["samples"] = Convert.ToBase64String(MemoryMarshal.AsBytes(Samples))
    };
}
