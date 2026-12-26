// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  Where the PCjr's beam is, and the part of the frame it draws: <see cref="PcjrVideo.FrameWidth"/> by
///  <see cref="PcjrVideo.FrameHeight"/>, two pixel rows to a line.
/// </summary>
internal struct PcjrBeam
{
    // The frame's first line and dot, counted from the start of the syncs.
    private const int FirstLine = 20;
    private const int FirstDot = 176;

    private int _dot;
    private int _line;
    private bool _horizontalSync;
    private bool _verticalSync;

    /// <summary>
    ///  Goes on by a character, and ends a line at the horizontal sync, repeating it on the pixel row under it.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <param name="width">The character's width in dots.</param>
    /// <param name="horizontal">The 6845's horizontal sync.</param>
    /// <param name="vertical">The 6845's vertical sync.</param>
    /// <returns>The character's dots, or none when it is outside the frame.</returns>
    public Span<uint> Advance(Span<uint> frame, int width, bool horizontal, bool vertical)
    {
        const int FrameWidth = PcjrVideo.FrameWidth;
        _dot += width;
        if (horizontal && !_horizontalSync)
        {
            if (IsInFrame)
            {
                Span<uint> rows = frame.Slice(_line * 2 * FrameWidth, FrameWidth * 2);
                rows[..FrameWidth].CopyTo(rows[FrameWidth..]);
            }

            _dot = 0;
            _line++;
        }

        if (vertical && !_verticalSync) { _line = -FirstLine; }
        _horizontalSync = horizontal;
        _verticalSync = vertical;

        int x = _dot - FirstDot;
        return !IsInFrame || x < 0 || x + width > FrameWidth
            ? []
            : frame.Slice((_line * 2 * FrameWidth) + x, width);
    }

    private readonly bool IsInFrame => _line is >= 0 and < PcjrVideo.FrameHeight / 2;
}
