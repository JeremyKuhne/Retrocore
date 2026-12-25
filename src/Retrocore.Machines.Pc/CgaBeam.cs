// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  Where the color/graphics adapter's beam is, and the part of the frame it draws: <see cref="Cga.FrameWidth"/> by
///  <see cref="Cga.FrameHeight"/>, two pixel rows to a line.
/// </summary>
internal struct CgaBeam
{
    /// <summary>
    ///  The frame's first line, counted from the vertical sync's start.
    /// </summary>
    public const int FirstLine = 20;

    private const int FirstDot = 160;

    /// <summary>
    ///  The dots since the horizontal sync started.
    /// </summary>
    public int Dot;

    /// <summary>
    ///  The frame's line, counted from 0 at the first one drawn; negative above the frame.
    /// </summary>
    public int Line;

    /// <summary>
    ///  The 6845's horizontal sync, as last seen.
    /// </summary>
    public bool HorizontalSync;

    /// <summary>
    ///  The 6845's vertical sync, as last seen.
    /// </summary>
    public bool VerticalSync;

    /// <summary>
    ///  Goes on by a character.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <param name="width">The character's width in dots.</param>
    /// <param name="horizontal">The 6845's horizontal sync.</param>
    /// <param name="vertical">The 6845's vertical sync.</param>
    /// <returns>The character's dots, or none when it is outside the frame.</returns>
    public Span<uint> Advance(Span<uint> frame, int width, bool horizontal, bool vertical)
    {
        Dot += width;
        if (horizontal && !HorizontalSync)
        {
            EndLine(frame);
            Dot = 0;
            Line++;
        }

        if (vertical && !VerticalSync) { Line = -FirstLine; }
        HorizontalSync = horizontal;
        VerticalSync = vertical;

        int x = Dot - FirstDot;
        return Line is < 0 or >= Cga.FrameHeight / 2 || x < 0 || x + width > Cga.FrameWidth
            ? []
            : frame.Slice((Line * 2 * Cga.FrameWidth) + x, width);
    }

    // Repeats a line on the pixel row under it.
    private readonly void EndLine(Span<uint> frame)
    {
        if (Line is < 0 or >= Cga.FrameHeight / 2) { return; }
        Span<uint> rows = frame.Slice(Line * 2 * Cga.FrameWidth, Cga.FrameWidth * 2);
        rows[..Cga.FrameWidth].CopyTo(rows[Cga.FrameWidth..]);
    }
}
