// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  Where the Enhanced Graphics Adapter's beam is, and the part of the frame that it draws.
/// </summary>
/// <remarks>
///  <para>
///   The frame keeps its size, as the monitor's glass does. A color monitor's is 704 by 480: a line of 200 is two
///   pixels high, and one of 350 is one, which leaves the picture 65 pixels from the top. The monochrome monitor's is
///   752 by 382. The BIOS's pictures start at slightly different times after their retraces, and so do they here.
///  </para>
/// </remarks>
internal struct EgaBeam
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
    /// <param name="frame">The frame, which learns where lines and frames end.</param>
    /// <param name="isTall">Whether a frame that starts now has a negative vertical retrace.</param>
    public void Advance(int width, EgaCrtc crtc, EgaFrame frame, bool isTall) =>
        Advance(width, crtc.HorizontalSync, crtc.VerticalSync, frame, isTall);

    /// <summary>
    ///  Goes on by a character.
    /// </summary>
    /// <param name="width">The dots of the character before this one.</param>
    /// <param name="horizontal">Whether the horizontal retrace is on.</param>
    /// <param name="vertical">Whether the vertical retrace is on.</param>
    /// <param name="frame">The frame, which learns where lines and frames end.</param>
    /// <param name="isTall">Whether a frame that starts now has a negative vertical retrace.</param>
    public void Advance(int width, bool horizontal, bool vertical, EgaFrame frame, bool isTall)
    {
        Dot += width;
        if (horizontal && !HorizontalSync)
        {
            frame.EndLine(Line, Dot);
            Dot = 0;
            Line++;
        }

        if (vertical && !VerticalSync)
        {
            frame.Start(Line, isTall);
            Line = 0;
        }

        HorizontalSync = horizontal;
        VerticalSync = vertical;
    }
}
