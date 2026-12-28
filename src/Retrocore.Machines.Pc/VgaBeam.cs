// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  Where the VGA's beam is.
/// </summary>
internal struct VgaBeam
{
    /// <summary>
    ///  The dots since the horizontal retrace started.
    /// </summary>
    public int Dot;

    /// <summary>
    ///  The lines since the vertical retrace started.
    /// </summary>
    public int Line;

    /// <summary>
    ///  The horizontal retrace, as last seen.
    /// </summary>
    public bool HorizontalSync;

    /// <summary>
    ///  The vertical retrace, as last seen.
    /// </summary>
    public bool VerticalSync;

    /// <summary>
    ///  Goes on by a character.
    /// </summary>
    /// <param name="width">The dots of the character before this one.</param>
    /// <param name="crtc">The CRT controller.</param>
    /// <param name="frame">The frame, which learns where lines end.</param>
    /// <returns>Whether a vertical retrace starts here, with <see cref="Line"/> still the last frame's.</returns>
    public bool Advance(int width, VgaCrtc crtc, VgaFrame frame)
    {
        Dot += width;
        bool horizontal = crtc.IsHorizontalSync;
        if (horizontal && !HorizontalSync)
        {
            frame.EndLine(Line, Dot);
            Dot = 0;
            Line++;
        }

        HorizontalSync = horizontal;
        bool wasVertical = VerticalSync;
        VerticalSync = crtc.IsVerticalSync;
        return VerticalSync && !wasVertical;
    }
}
