// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  One of a machine's video outputs: its identity, the frame it renders, the monitors it can be shown on, and its
///  text.
/// </summary>
internal interface IDisplay
{
    /// <summary>
    ///  Gets the display's id, unique within its machine, such as <c>main</c>.
    /// </summary>
    string Id { get; }

    /// <summary>
    ///  Gets the display's name, for people.
    /// </summary>
    string Name { get; }

    /// <summary>
    ///  Gets what kind of output the display is.
    /// </summary>
    DisplayKind Kind { get; }

    /// <summary>
    ///  Gets the size of the frame <see cref="Render"/> renders, which <see cref="Video"/>, when there is one, gives
    ///  as its <c>width</c> and <c>height</c>.
    /// </summary>
    (int Width, int Height) Size { get; }

    /// <summary>
    ///  Gets the scan lines in that frame, whose rows can be two to a line, or 0 when that follows from the machine and
    ///  the frame's height alone.
    /// </summary>
    int ScanLines { get; }

    /// <summary>
    ///  Gets the display's part of the frame the panel draws, without its pixels: its text <c>columns</c> and
    ///  <c>rows</c>, any <c>cursor</c> or beam position, its <c>video</c> object, and its <c>screen</c> (the monitor)
    ///  and <c>screens</c>.
    /// </summary>
    /// <returns>A new object.</returns>
    JsonObject State();

    /// <summary>
    ///  Renders the video as the display shows it, into a buffer the target keeps.
    /// </summary>
    /// <returns>The RGBA pixels, valid until the next call.</returns>
    ReadOnlySpan<byte> Render();

    /// <summary>
    ///  Gets the standalone video metadata without rendering its pixels.
    /// </summary>
    /// <returns>The owned video object, or null if no pixel display is available.</returns>
    JsonObject? Video();

    /// <summary>
    ///  Gets the monitors the video can be shown on, usually from <see cref="DebugScreens"/>, the default first.
    /// </summary>
    IReadOnlyList<string> Monitors { get; }

    /// <summary>
    ///  Gets or sets the monitor the video is shown on, one of <see cref="Monitors"/>.
    /// </summary>
    /// <exception cref="ArgumentException">The machine has no such monitor.</exception>
    string Monitor { get; set; }

    /// <summary>
    ///  Reads a named text surface without making a frame.
    /// </summary>
    /// <param name="surface">The requested text surface.</param>
    /// <returns>Its state, or null if the display does not expose it.</returns>
    DebugTextSurface? ReadTextSurface(string surface);

    /// <summary>
    ///  Gets whether the display is drawn by a video beam that scanline breakpoints can stop on.
    /// </summary>
    bool HasBeam { get; }

    /// <summary>
    ///  Gets the lines of the beam's frame, which scanline breakpoints count from 0, or 0 without a beam.
    /// </summary>
    int BeamLines { get; }

    /// <summary>
    ///  Gets how many frames a second the display draws at the machine's own speed, each field of an interlaced
    ///  picture counted as one, or 0 when it isn't known.
    /// </summary>
    double FramesPerSecond { get; }
}
