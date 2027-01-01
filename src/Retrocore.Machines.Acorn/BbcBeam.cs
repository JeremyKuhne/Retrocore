// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Acorn;

/// <summary>
///  Where the BBC Micro's beam is, and the frame it draws into: <see cref="BbcVideo.FrameWidth"/> by
///  <see cref="BbcVideo.FrameHeight"/> RGBA, two pixel rows to a line.
/// </summary>
internal struct BbcBeam
{
    /// <summary>
    ///  The 2 MHz cycles since the horizontal sync started.
    /// </summary>
    public int Cycle;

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
    ///  The 6845's display enable, as last seen.
    /// </summary>
    public bool Display;

    /// <summary>
    ///  Whether this is an interlaced picture's odd field, drawn on the odd pixel rows: the field after a vertical sync
    ///  in the middle of a line.
    /// </summary>
    public bool OddField;

    /// <summary>
    ///  Whether the picture is interlaced, each field drawing alternate pixel rows.
    /// </summary>
    public bool Interlaced;

    /// <summary>
    ///  The cursor's characters still to come, four from the 6845's cursor output, each shown as the control register says.
    /// </summary>
    public int CursorLeft;

    /// <summary>
    ///  The control register's bit that shows the cursor in the current character, or 0 when it has none.
    /// </summary>
    public int CursorSegment;

    /// <summary>
    ///  The current character's dots from the teletext chip, when it is shown.
    /// </summary>
    public ushort Dots;

    private const uint CursorBit = 1 << 20;

    // Each entry stores the cursor in bit 20, the address in bits 6-19, the raster line in bits 1-5, and display enable
    // in bit 0.
    private BbcCharacterPipeline _pipeline;
    private int _newest;

    /// <summary>
    ///  Takes in a character's address, raster line, display enable and cursor, before any skew.
    /// </summary>
    /// <param name="address">The 6845's address.</param>
    /// <param name="line">The raster line.</param>
    /// <param name="display">The display enable, as the character ends.</param>
    /// <param name="cursor">Whether the cursor is at the character.</param>
    public void Push(int address, int line, bool display, bool cursor)
    {
        int index = _newest = (_newest + 1) & 3;
        _pipeline[index] = Entry(address, line, display) | (cursor ? CursorBit : 0);
    }

    /// <summary>
    ///  Sets the newest character's display enable, which a write to the 6845 can still change.
    /// </summary>
    /// <param name="display">The display enable, as the character ends.</param>
    public void EndCharacter(bool display)
    {
        ref uint entry = ref _pipeline[_newest];
        entry = (entry & ~1u) | (display ? 1u : 0);
    }

    /// <summary>
    ///  Gets a character's address, raster line and display enable from some characters back.
    /// </summary>
    /// <param name="characters">How far back, 0-3.</param>
    /// <returns>The character.</returns>
    public readonly (int Address, int Line, bool Display) Delayed(int characters)
    {
        uint entry = _pipeline[(_newest - characters) & 3];
        return ((int)(entry >> 6) & 0x3FFF, (int)(entry >> 1) & 0x1F, (entry & 1) != 0);
    }

    /// <summary>
    ///  Gets whether a displayed character from some characters back has the cursor.
    /// </summary>
    /// <param name="characters">How far back, 0-3.</param>
    /// <returns><see langword="true"/> if it does.</returns>
    public readonly bool HasCursor(int characters)
    {
        const uint Shown = CursorBit | 1;
        return (_pipeline[(_newest - characters) & 3] & Shown) == Shown;
    }

    /// <summary>
    ///  Gets whether the characters that are still to come through a skew go on to the current one, so that a run of
    ///  characters shows a run of addresses.
    /// </summary>
    /// <param name="characters">The skew, 0-3.</param>
    /// <param name="address">The current character's address.</param>
    /// <param name="line">Its raster line.</param>
    /// <param name="display">Its display enable, without which the rest shows nowhere.</param>
    /// <returns><see langword="true"/> if they do.</returns>
    public readonly bool LeadsTo(int characters, int address, int line, bool display)
    {
        uint entry = Entry(address, line, display);
        uint shown = display ? uint.MaxValue : 1;
        for (int back = 0; back < characters; back++, entry -= 1 << 6)
        {
            if (((_pipeline[(_newest - back) & 3] ^ entry) & shown) != 0) { return false; }
        }

        return true;
    }

    /// <summary>
    ///  Gets the pixels a character covers on this line's pixel row.
    /// </summary>
    /// <param name="frame">The target RGBA pixel buffer.</param>
    /// <param name="x">The character's first pixel.</param>
    /// <param name="width">Its width in pixels.</param>
    /// <returns>The pixels, or empty when the character is off the frame.</returns>
    public readonly Span<uint> Row(Span<uint> frame, int x, int width)
    {
        int y = PixelRow;
        if (y < 0 || x < 0 || x + width > BbcVideo.FrameWidth) { return []; }
        return frame.Slice((y * BbcVideo.FrameWidth) + x, width);
    }

    /// <summary>
    ///  Starts a line: the line before is copied down a pixel row unless the picture is interlaced, and the new line's
    ///  row is cleared to black.
    /// </summary>
    /// <param name="frame">
    ///  The target RGBA pixel buffer. If it has a row more than the frame, that takes what the new line's row had.
    /// </param>
    public readonly void Clear(Span<uint> frame)
    {
        int previous = RowOf(Line - 1);
        if (!Interlaced && previous >= 0 && previous + 1 < BbcVideo.FrameHeight)
        {
            frame.Slice(previous * BbcVideo.FrameWidth, BbcVideo.FrameWidth)
                .CopyTo(frame.Slice((previous + 1) * BbcVideo.FrameWidth, BbcVideo.FrameWidth));
        }

        int y = PixelRow;
        if (y < 0) { return; }
        Span<uint> row = frame.Slice(y * BbcVideo.FrameWidth, BbcVideo.FrameWidth);
        Span<uint> last = frame[(BbcVideo.FrameHeight * BbcVideo.FrameWidth)..];
        if (!last.IsEmpty) { row.CopyTo(last); }
        row.Fill(BbcVideo.BlackRgba);
    }

    private static uint Entry(int address, int line, bool display) =>
        (uint)((address << 6) | ((line & 0x1F) << 1) | (display ? 1 : 0));

    /// <summary>
    ///  Gets the pixel row of the line, or -1 when it is off the frame.
    /// </summary>
    public readonly int PixelRow => RowOf(Line);

    private readonly int RowOf(int line) =>
        line is >= 0 and < BbcVideo.FrameHeight / 2 ? (line * 2) + (Interlaced && OddField ? 1 : 0) : -1;
}
