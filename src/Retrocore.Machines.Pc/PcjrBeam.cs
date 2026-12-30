// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  Where the PCjr's beam is, and the part of the frame it draws: <see cref="PcjrVideo.FrameWidth"/> by
///  <see cref="CgaFrame.Lines"/>.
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
    ///  Goes on by a character. The horizontal sync ends a line, and the next one has the burst that comes with it.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <param name="width">The character's width in dots.</param>
    /// <param name="horizontal">The 6845's horizontal sync.</param>
    /// <param name="vertical">The 6845's vertical sync.</param>
    /// <param name="burst">The color of the burst now, 6, or 0 for none.</param>
    /// <returns>The character's dots, or none when it is outside the frame.</returns>
    public Span<byte> Advance(CgaFrame frame, int width, bool horizontal, bool vertical, byte burst)
    {
        const int FrameWidth = PcjrVideo.FrameWidth;
        _dot += width;
        if (horizontal && !_horizontalSync)
        {
            _dot = 0;
            _line++;
        }

        if (vertical && !_verticalSync) { _line = -FirstLine; }
        _horizontalSync = horizontal;
        _verticalSync = vertical;

        if (_dot == 0 && IsInFrame) { frame.Bursts[_line] = burst; }
        int x = _dot - FirstDot;
        return !IsInFrame || x < 0 || x + width > FrameWidth
            ? []
            : frame.Dots.AsSpan((_line * FrameWidth) + x, width);
    }

    /// <summary>
    ///  Whether the beam has seen the controller's current syncs, so that only dots advance.
    /// </summary>
    /// <param name="horizontal">The horizontal sync.</param>
    /// <param name="vertical">The vertical sync.</param>
    /// <returns>Whether a run can start.</returns>
    public readonly bool CanRun(bool horizontal, bool vertical) =>
        _horizontalSync == horizontal && _verticalSync == vertical;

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
        const int FrameWidth = PcjrVideo.FrameWidth;
        int x = _dot + width - FirstDot;
        _dot += count * width;
        hidden = x < 0 ? (width - 1 - x) / width : 0;
        int end = Math.Min(count, (FrameWidth - x) / width);
        return !IsInFrame || hidden >= end
            ? []
            : frame.Dots.AsSpan((_line * FrameWidth) + x + (hidden * width), (end - hidden) * width);
    }

    private readonly bool IsInFrame => _line is >= 0 and < CgaFrame.Lines;
}
