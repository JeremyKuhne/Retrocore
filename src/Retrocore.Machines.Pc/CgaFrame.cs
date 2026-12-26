// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  A frame of the color/graphics adapter's, the PCjr's or the Tandy 1000's as its signals, which <see cref="Render"/> makes pixels of.
/// </summary>
internal sealed class CgaFrame
{
    private static readonly ulong[] s_textMasks = MakeTextMasks(8);
    private static readonly ulong[] s_wideTextMasks = MakeTextMasks(4);

    /// <summary>
    ///  Writes a glyph row, most significant bit first, doubling the dots at the low clock.
    /// </summary>
    /// <param name="dots">The eight or sixteen dots to draw.</param>
    /// <param name="shape">The eight bits of the glyph row.</param>
    /// <param name="on">The foreground dot.</param>
    /// <param name="off">The background dot.</param>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal static void DrawTextDots(Span<byte> dots, int shape, byte on, byte off)
    {
        const ulong repeat = 0x0101010101010101UL;
        ulong background = off * repeat;
        ulong change = (uint)(on ^ off) * repeat;
        if (dots.Length == 8)
        {
            BinaryPrimitives.WriteUInt64LittleEndian(dots, background ^ (change & s_textMasks[shape]));
        }
        else
        {
            BinaryPrimitives.WriteUInt64LittleEndian(dots, background ^ (change & s_wideTextMasks[shape >> 4]));
            BinaryPrimitives.WriteUInt64LittleEndian(dots[8..], background ^ (change & s_wideTextMasks[shape & 0x0F]));
        }
    }

    private static ulong[] MakeTextMasks(int bits)
    {
        ulong[] masks = new ulong[1 << bits];
        int width = 64 / bits;
        ulong selected = (1UL << width) - 1;
        for (int shape = 0; shape < masks.Length; shape++)
        {
            for (int bit = 0; bit < bits; bit++)
            {
                if ((shape & (1 << (bits - 1 - bit))) != 0) { masks[shape] |= selected << (bit * width); }
            }
        }

        return masks;
    }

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
