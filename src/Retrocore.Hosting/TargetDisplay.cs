// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A target's one display, forwarding to the video members the target overrides on <see cref="DebugTargetBase"/>.
/// </summary>
/// <param name="target">The machine.</param>
internal sealed class TargetDisplay(DebugTargetBase target) : IDisplay
{
    /// <inheritdoc/>
    public string Id => "main";

    /// <inheritdoc/>
    public string Name => target.DisplayName;

    /// <inheritdoc/>
    public DisplayKind Kind => target.DisplayKind;

    /// <inheritdoc/>
    public (int Width, int Height) Size => target.VideoSize;

    /// <inheritdoc/>
    public int ScanLines => target.ScanLines;

    /// <inheritdoc/>
    public JsonObject State() => target.ScreenState();

    /// <inheritdoc/>
    public ReadOnlySpan<byte> Render() => target.RenderVideo();

    /// <inheritdoc/>
    public JsonObject? Video() => target.VideoState();

    /// <inheritdoc/>
    public IReadOnlyList<string> Monitors => target.Screens;

    /// <inheritdoc/>
    public string Monitor
    {
        get => target.Screen;
        set => target.Screen = value;
    }

    /// <inheritdoc/>
    public DebugTextSurface? ReadTextSurface(string surface) => target.ReadTextSurface(surface);

    /// <inheritdoc/>
    public bool HasBeam => target.HasBeam;

    /// <inheritdoc/>
    public int BeamLines => target.BeamLines;

    /// <inheritdoc/>
    public double FramesPerSecond => target.FramesPerSecond;
}
