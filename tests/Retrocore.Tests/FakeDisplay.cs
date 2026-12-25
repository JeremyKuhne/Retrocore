// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A one-pixel display for tests, whose pixels are all one shade and whose state carries an <c>id</c> that a
///  frame's own must win over.
/// </summary>
/// <param name="id">The display's id.</param>
/// <param name="kind">Its kind.</param>
/// <param name="shade">Each byte of its pixel, also its state's <c>columns</c>.</param>
internal sealed class FakeDisplay(string id, DisplayKind kind, byte shade) : IDisplay
{
    private readonly byte[] _pixels = [shade, shade, shade, shade];

    /// <inheritdoc/>
    public string Id => id;

    /// <inheritdoc/>
    public string Name => $"{id} display";

    /// <inheritdoc/>
    public DisplayKind Kind => kind;

    /// <inheritdoc/>
    public (int Width, int Height) Size => (1, 1);

    /// <inheritdoc/>
    public JsonObject State() => new()
    {
        ["id"] = "not this",
        ["columns"] = (int)shade,
        ["video"] = new JsonObject { ["width"] = 1, ["height"] = 1 }
    };

    /// <inheritdoc/>
    public ReadOnlySpan<byte> Render() => _pixels;

    /// <inheritdoc/>
    public JsonObject? Video() => new() { ["width"] = 1, ["height"] = 1 };

    /// <inheritdoc/>
    public IReadOnlyList<string> Monitors => [DebugScreens.Color];

    /// <inheritdoc/>
    public string Monitor { get; set; } = DebugScreens.Color;

    /// <inheritdoc/>
    public DebugTextSurface? ReadTextSurface(string surface) => null;

    /// <inheritdoc/>
    public int ScanLines => 0;

    /// <inheritdoc/>
    public bool HasBeam => false;

    /// <inheritdoc/>
    public int BeamLines => 0;

    /// <inheritdoc/>
    public double FramesPerSecond => 0;
}
