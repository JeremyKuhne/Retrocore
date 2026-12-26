// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A target's one sound output, forwarding to the audio members the target overrides on
///  <see cref="DebugTargetBase"/>.
/// </summary>
/// <param name="target">The machine.</param>
internal sealed class TargetAudio(DebugTargetBase target) : IAudioOutput
{
    /// <inheritdoc/>
    public string Id => "main";

    /// <inheritdoc/>
    public string Name => "Sound";

    /// <inheritdoc/>
    public string? Mode => target.SoundState is JsonValue mode && mode.TryGetValue(out string? text) ? text : null;

    /// <inheritdoc/>
    public (int Rate, int Channels)? Format => target.AudioFormat;

    /// <inheritdoc/>
    public JsonObject? Take() => target.TakeAudio();

    /// <inheritdoc/>
    public bool Take(out PcmBlock block) => target.TakeAudio(out block);
}
