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
