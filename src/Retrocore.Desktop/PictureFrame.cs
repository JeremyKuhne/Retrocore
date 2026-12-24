// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Platform;
using SkiaSharp;

namespace Retrocore.Desktop;

/// <summary>
///  A copy of one of the machine's frames for the render thread to draw, let go once nothing draws it.
/// </summary>
/// <remarks>
///  <para>
///   The screen holds the frame it shows, and each <see cref="PictureDrawing"/> the one it draws. One image drawn many
///   times goes to the GPU once.
///  </para>
/// </remarks>
internal sealed class PictureFrame
{
    private int _holders = 1;

    /// <summary>
    ///  Copies a frame, held once.
    /// </summary>
    /// <param name="buffer">The frame's pixels, four bytes each with alpha last.</param>
    internal PictureFrame(ILockedFramebuffer buffer)
    {
        SKImageInfo info = new(buffer.Size.Width, buffer.Size.Height, SKColorType.Rgba8888, SKAlphaType.Opaque);
        Image = SKImage.FromPixelCopy(info, buffer.Address, buffer.RowBytes);
    }

    /// <summary>
    ///  Gets the frame.
    /// </summary>
    internal SKImage Image { get; }

    /// <summary>
    ///  Holds the frame once more. The caller must know it is held now.
    /// </summary>
    /// <returns>This frame.</returns>
    internal PictureFrame Hold()
    {
        Interlocked.Increment(ref _holders);
        return this;
    }

    /// <summary>
    ///  Lets go of the frame.
    /// </summary>
    internal void Release()
    {
        if (Interlocked.Decrement(ref _holders) == 0) { Image.Dispose(); }
    }
}
