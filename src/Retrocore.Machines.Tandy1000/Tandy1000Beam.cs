// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  Where the Tandy 1000's beam is, and the part of the frame it draws: <see cref="Tandy1000Video.FrameWidth"/> by
///  <see cref="CgaFrame.Lines"/>.
/// </summary>
internal struct Tandy1000Beam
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
    ///  Gets whether the beam is on a line of the frame.
    /// </summary>
    public readonly bool IsInFrame => Line is >= 0 and < CgaFrame.Lines;

    /// <summary>
    ///  Whether the beam has seen the controller's current syncs, so that only dots advance.
    /// </summary>
    /// <param name="horizontal">The horizontal sync.</param>
    /// <param name="vertical">The vertical sync.</param>
    /// <returns>Whether a run can start.</returns>
    public readonly bool CanRun(bool horizontal, bool vertical) =>
        HorizontalSync == horizontal && VerticalSync == vertical;

    /// <summary>
    ///  Goes on by characters in which no sync changes.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <param name="width">A character's width in dots.</param>
    /// <param name="count">The characters.</param>
    /// <param name="hidden">The characters before the first one that is in the frame.</param>
    /// <returns>The dots of those in the frame, whole characters only.</returns>
    public Span<byte> Run(CgaFrame frame, int width, int count, out int hidden)
    {
        const int FrameWidth = Tandy1000Video.FrameWidth;
        int x = Dot + width - FirstDot;
        Dot += count * width;
        hidden = x < 0 ? (width - 1 - x) / width : 0;
        int end = Math.Min(count, (FrameWidth - x) / width);
        return !IsInFrame || hidden >= end
            ? []
            : frame.Dots.AsSpan((Line * FrameWidth) + x + (hidden * width), (end - hidden) * width);
    }

    /// <summary>
    ///  Gets the dots a character covers.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <param name="width">The character's width in dots.</param>
    /// <returns>The dots, or none when the character is outside the frame.</returns>
    public readonly Span<byte> Dots(CgaFrame frame, int width)
    {
        int x = Dot - FirstDot;
        return !IsInFrame || x < 0 || x + width > Tandy1000Video.FrameWidth
            ? []
            : frame.Dots.AsSpan((Line * Tandy1000Video.FrameWidth) + x, width);
    }
}
