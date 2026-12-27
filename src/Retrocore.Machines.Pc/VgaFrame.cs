// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A frame of the VGA's: what the adapter doesn't blank, a pixel to a dot and a row to a line, in the colors of its
///  converters.
/// </summary>
/// <remarks>
///  <para>
///   Dots and lines count from the retraces, and the part of them that shows is measured as they are drawn. It becomes
///   the frame's size once two frames in a row agree on it, so that the one in which a program sets a mode, half of it
///   in the old mode and half in the new one, isn't a size of its own.
///  </para>
/// </remarks>
internal sealed class VgaFrame
{
    /// <summary>
    ///  The most dots of a line that show, from the horizontal retrace on.
    /// </summary>
    public const int MaximumWidth = 1024;

    /// <summary>
    ///  The most lines that show, from the vertical retrace on.
    /// </summary>
    public const int MaximumHeight = 640;

    // The part that shows, and what the last frame and the one being drawn say it is.
    private (int X, int Y, int Width, int Height) _shown = (0, 0, 738, 414);
    private (int X, int Y, int Width, int Height) _last;
    private int _left = int.MaxValue;
    private int _top = int.MaxValue;
    private int _right;
    private int _bottom;

    /// <summary>
    ///  Gets the width in pixels.
    /// </summary>
    public int Width => _shown.Width;

    /// <summary>
    ///  Gets the height in pixels.
    /// </summary>
    public int Height => _shown.Height;

    /// <summary>
    ///  Gets the first dot that shows, counted from the horizontal retrace.
    /// </summary>
    public int X => _shown.X;

    /// <summary>
    ///  Gets the first line that shows, counted from the vertical retrace.
    /// </summary>
    public int Y => _shown.Y;

    /// <summary>
    ///  Gets the dots of all lines, <see cref="MaximumWidth"/> to a line: red in bits 16 to 21, green in 8 to 13 and
    ///  blue in 0 to 5.
    /// </summary>
    public int[] Pixels { get; } = new int[MaximumWidth * MaximumHeight];

    /// <summary>
    ///  Gets the place of a character's dots.
    /// </summary>
    /// <param name="beam">The beam, at the first of them.</param>
    /// <param name="count">The dots.</param>
    /// <returns>The place, or nothing when they don't show.</returns>
    public Span<int> At(in VgaBeam beam, int count) =>
        (uint)beam.Line < MaximumHeight && (uint)beam.Dot <= (uint)(MaximumWidth - count)
            ? Pixels.AsSpan((beam.Line * MaximumWidth) + beam.Dot, count)
            : default;

    /// <summary>
    ///  Counts a character that isn't blanked in the size.
    /// </summary>
    /// <param name="beam">The beam, at its first dot.</param>
    /// <param name="count">Its dots.</param>
    public void Measure(in VgaBeam beam, int count)
    {
        if (beam.Dot < _left) { _left = beam.Dot; }
        if (beam.Dot + count > _right) { _right = beam.Dot + count; }
        if (beam.Line < _top) { _top = beam.Line; }
        if (beam.Line >= _bottom) { _bottom = beam.Line + 1; }
    }

    /// <summary>
    ///  Ends a line, whose rest stays dark.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="dot">Where it ended.</param>
    public void EndLine(int line, int dot)
    {
        int end = _shown.X + _shown.Width;
        if (dot < end && (uint)line < MaximumHeight) { Pixels.AsSpan((line * MaximumWidth) + dot, end - dot).Clear(); }
    }

    /// <summary>
    ///  Ends a frame. The part that it didn't come to goes dark.
    /// </summary>
    /// <param name="lines">The lines it had.</param>
    /// <returns>Whether it was the second in a row of its size.</returns>
    public bool End(int lines)
    {
        int end = _shown.Y + _shown.Height;
        if (lines < end) { Pixels.AsSpan(lines * MaximumWidth, (end - lines) * MaximumWidth).Clear(); }
        (int X, int Y, int Width, int Height) box = default;
        if (_left < _right && _top < _bottom)
        {
            box = (_left, _top, _right - _left, _bottom - _top);
        }

        _left = _top = int.MaxValue;
        _right = _bottom = 0;
        bool isSettled = box == _last && box.Width != 0;
        _last = box;
        if (isSettled) { _shown = box; }
        return isSettled;
    }
}
