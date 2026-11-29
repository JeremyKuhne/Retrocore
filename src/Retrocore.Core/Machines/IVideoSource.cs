// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  A machine's display, rendered as RGBA frames.
/// </summary>
public interface IVideoSource
{
    /// <summary>
    ///  Gets the frame width in pixels.
    /// </summary>
    int Width { get; }

    /// <summary>
    ///  Gets the frame height in pixels.
    /// </summary>
    int Height { get; }

    /// <summary>
    ///  Gets the number of CPU cycles in one frame.
    /// </summary>
    int CyclesPerFrame { get; }

    /// <summary>
    ///  Renders a frame into caller-owned storage.
    /// </summary>
    /// <param name="pixels">Exactly <see cref="Width"/> * <see cref="Height"/> * 4 bytes of opaque RGBA.</param>
    /// <param name="scanned">
    ///  Whether to render what the beam captured during the frame, rather than current video memory.
    /// </param>
    /// <exception cref="ArgumentException">
    ///  <paramref name="pixels"/> is not exactly <see cref="Width"/> * <see cref="Height"/> * 4 bytes.
    /// </exception>
    void Render(Span<byte> pixels, bool scanned);

    /// <summary>
    ///  Throws the exception <see cref="Render"/> throws unless <paramref name="pixels"/> is exactly one frame.
    /// </summary>
    /// <param name="pixels">The destination <see cref="Render"/> was given.</param>
    /// <param name="width">The frame width in pixels.</param>
    /// <param name="height">The frame height in pixels.</param>
    /// <param name="parameterName">The destination's parameter name, which the compiler fills in.</param>
    /// <exception cref="ArgumentException">
    ///  <paramref name="pixels"/> is not exactly <paramref name="width"/> * <paramref name="height"/> * 4 bytes.
    /// </exception>
    public static void ThrowIfNotFrame(
        Span<byte> pixels,
        int width,
        int height,
        [CallerArgumentExpression(nameof(pixels))] string? parameterName = null)
    {
        if (pixels.Length != width * height * 4)
        {
            throw new ArgumentException(
                $"The frame is {width}x{height} RGBA, {width * height * 4} bytes, not {pixels.Length}.",
                parameterName);
        }
    }
}
