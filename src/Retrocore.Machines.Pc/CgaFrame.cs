// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A frame of the color/graphics adapter's as its signals, which <see cref="Cga.Render"/> makes pixels of.
/// </summary>
internal sealed class CgaFrame
{
    /// <summary>
    ///  The lines, each two pixel rows of the picture.
    /// </summary>
    public const int Lines = Cga.FrameHeight / 2;

    /// <summary>
    ///  The dots' colors, 0 to 15, with <see cref="CgaComposite.Monochrome"/> and <see cref="CgaComposite.Text"/>.
    /// </summary>
    public byte[] Dots { get; } = new byte[Cga.FrameWidth * Lines];

    /// <summary>
    ///  The color that each line has at the time of the burst, 1 to 6, or 0 for none.
    /// </summary>
    public byte[] Bursts { get; } = new byte[Lines];

    /// <summary>
    ///  Makes the frame black.
    /// </summary>
    public void Clear()
    {
        Dots.AsSpan().Clear();
        Bursts.AsSpan().Clear();
    }
}
