// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  A frame of the color/graphics adapter's, the PCjr's or the Tandy 1000's as its signals, which <see cref="Render"/> makes pixels of.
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

    /// <summary>
    ///  Makes pixels of the frame, two rows of each line.
    /// </summary>
    /// <param name="pixels">The picture.</param>
    /// <param name="colors">The RGB monitor's 16 colors, <c>0xAABBGGRR</c>.</param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="composite">The composite output, or <see langword="null"/> with an RGB monitor.</param>
    public void Render(Span<byte> pixels, ReadOnlySpan<uint> colors, CgaMonitor monitor, CgaComposite? composite)
    {
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        for (int line = 0; line < Lines; line++)
        {
            ReadOnlySpan<byte> from = Dots.AsSpan(line * Cga.FrameWidth, Cga.FrameWidth);
            Span<uint> row = output.Slice(line * 2 * Cga.FrameWidth, Cga.FrameWidth);
            if (composite is null)
            {
                for (int x = 0; x < row.Length; x++) { row[x] = colors[from[x] & 0x0F]; }
            }
            else
            {
                composite.Show(from, Bursts[line], monitor, row);
            }

            row.CopyTo(output[(((line * 2) + 1) * Cga.FrameWidth)..]);
        }
    }
}
