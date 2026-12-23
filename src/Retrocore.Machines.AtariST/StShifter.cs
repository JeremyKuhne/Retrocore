// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Atari ST's Shifter: it turns the words the memory controller gives it into pixels, 4, 2 or 1 planes deep,
///  through 16 palette registers of 3 bits for each of red, green and blue.
/// </summary>
/// <remarks>
///  <para>
///   Words come in fours, a word a slot of four clocks while the display is enabled, and the planes are interleaved a
///   word at a time [1, section 3.1]. In low resolution four words are 16 pixels of 4 planes; in medium, 32 of 2; in
///   monochrome, 64 of 1. A pixel's planes, the first the low bit, choose a palette register. Outside the display it is
///   register 0, the border, but in monochrome the border is black, and the palette's part is only register 0's bit 0:
///   set, a pixel of 1 is black, and clear, it is white [1, section 3.2].
///  </para>
///  <para>
///   The Shifter shows the four words it has once it has all of them, so a pixel is taken to come out 16 clocks after
///   its first word is read. Every slot is drawn with the registers as they are when it comes, so a program that
///   changes them in the middle of a line changes the rest of it. That a register changed within a slot takes effect
///   from the next is the model's step.
///  </para>
///  <para>
///   A color monitor's picture here is 416 by 276 low-resolution pixels, of which a 60 Hz frame fills only the lines
///   the monitor's chart [2] leaves unblanked, drawn twice as wide and high so that medium resolution fits; a
///   monochrome monitor's is the display, 640 by 400.
///  </para>
///  <para>
///   References: [1] <em>Engineering Hardware Specification of the Atari ST Computer System</em> (Atari, 7 January
///   1986); [2] <em>Monitor Summary Specifications</em> (Atari, 14 May 1986), the SC1224's and SM124's timing charts.
///  </para>
/// </remarks>
public sealed class StShifter : IVideoSource
{
    // The addresses, less $FF8000, of the palette's first register and of the resolution.
    private const int Palette = 0x240;
    private const int Mode = 0x260;

    private const int ColorBits = 0x777;
    private const int Planes = 4;
    private const int DisplayLines = 200;
    private const int SideBorder = 48;
    private const int TopBorder = 38;
    private const int ColorColumns = 2 * (320 + (2 * SideBorder));
    private const int ColorLines = DisplayLines + (2 * TopBorder);
    private const int MonochromeWidth = 640;
    private const int MonochromeHeight = 400;

    // The clocks from a slot that reads the first of four words to the slot that shows its first pixels.
    private const int Delay = Planes * StGlue.SlotClocks;

    // The lines from the vertical sync that a 60 Hz or 50 Hz frame is still blank, and those before the end of the
    // frame that it is blank again, the sync's included.
    private const int BlankAtStart = 16;
    private const int BlankAtEnd = 6;

    private static readonly uint s_black = Rgba(0, 0, 0);
    private static readonly uint s_white = Rgba(7, 7, 7);

    private readonly StMemoryController _memory;
    private readonly StGlue _glue;
    private readonly bool _isMonochrome;
    private readonly int _columns;
    private readonly int _lines;
    private readonly ushort[] _palette = new ushort[16];
    private readonly uint[] _colors = new uint[16];
    private readonly ushort[] _loading = new ushort[Planes];
    private readonly ushort[] _showing = new ushort[Planes];
    private uint[] _drawing;
    private uint[] _scanned;
    private int _loaded;

    // Which of the four slots of the words that show is next, or 4 when none do.
    private int _shown = Planes;

    /// <summary>
    ///  Creates the Shifter for a monitor.
    /// </summary>
    /// <param name="memory">The memory controller, which gives it the display's words.</param>
    /// <param name="glue">The video's timing.</param>
    /// <param name="monitor">The monitor.</param>
    internal StShifter(StMemoryController memory, StGlue glue, StMonitor monitor)
    {
        _memory = memory;
        _glue = glue;
        _isMonochrome = monitor == StMonitor.Monochrome;
        _columns = _isMonochrome ? MonochromeWidth : ColorColumns;
        _lines = _isMonochrome ? MonochromeHeight : ColorLines;
        _drawing = NewPicture();
        _scanned = NewPicture();
        for (int i = 0; i < _palette.Length; i++) { SetColor(i, 0); }
    }

    /// <inheritdoc/>
    public int Width => _columns;

    /// <inheritdoc/>
    public int Height => _isMonochrome ? MonochromeHeight : 2 * ColorLines;

    /// <inheritdoc/>
    public int CyclesPerFrame => _glue.FrameClocks;

    /// <summary>
    ///  Gets the resolution's two bits, <c>$FF8260</c>: 0 low, 1 medium, 2 monochrome.
    /// </summary>
    public byte Resolution { get; private set; }

    /// <summary>
    ///  Gets a palette register, 3 bits each of red, green and blue at bits 8, 4 and 0.
    /// </summary>
    /// <param name="index">The register, 0 to 15.</param>
    /// <returns>The color.</returns>
    public ushort Color(int index) => _palette[index];

    /// <summary>
    ///  Sets the resolution to low, as the reset line does. The palette keeps its colors.
    /// </summary>
    internal void Reset() => Resolution = 0;

    /// <summary>
    ///  Reads a register's word.
    /// </summary>
    /// <param name="offset">Its address, less <c>$FF8000</c>.</param>
    /// <returns>The value, its unused bits 0.</returns>
    internal ushort Read(int offset)
    {
        if (offset < Mode) { return _palette[(offset - Palette) >> 1]; }
        return offset < Mode + 2 ? (ushort)(Resolution << 8) : (ushort)0xFFFF;
    }

    /// <summary>
    ///  Writes a register's word. The Shifter has no data strobes, so a byte the 68000 writes, which is on both halves
    ///  of the bus, sets both.
    /// </summary>
    /// <param name="offset">Its address, less <c>$FF8000</c>.</param>
    /// <param name="value">The word.</param>
    internal void Write(int offset, ushort value)
    {
        if (offset < Mode) { SetColor((offset - Palette) >> 1, value); }
        else if (offset < Mode + 2) { Resolution = (byte)((value >> 8) & 3); }
    }

    /// <summary>
    ///  Starts a frame, black until the beam draws it: the one drawn is the one the beam scanned last.
    /// </summary>
    internal void StartFrame()
    {
        (_drawing, _scanned) = (_scanned, _drawing);
        Array.Fill(_drawing, s_black);
    }

    /// <summary>
    ///  Runs a slot: shows four clocks of pixels, and reads the display's next word.
    /// </summary>
    internal void Slot()
    {
        DrawSlot();
        if (!_glue.DisplayEnabled)
        {
            _loaded = 0;
            return;
        }

        _loading[_loaded++] = _memory.FetchVideo();
        if (_loaded < Planes) { return; }
        _loaded = 0;
        _shown = 0;
        _loading.CopyTo(_showing, 0);
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        uint[] source = _scanned;
        if (!scanned)
        {
            source = NewPicture();
            DrawMemory(source);
        }

        if (_isMonochrome)
        {
            source.CopyTo(output);
            return;
        }

        for (int line = 0; line < ColorLines; line++)
        {
            ReadOnlySpan<uint> row = source.AsSpan(line * _columns, _columns);
            row.CopyTo(output[(2 * line * _columns)..]);
            row.CopyTo(output[(((2 * line) + 1) * _columns)..]);
        }
    }

    private uint[] NewPicture()
    {
        uint[] picture = new uint[_columns * _lines];
        Array.Fill(picture, s_black);
        return picture;
    }

    private void SetColor(int index, ushort value)
    {
        _palette[index] = (ushort)(value & ColorBits);
        _colors[index] = Rgba((value >> 8) & 7, (value >> 4) & 7, value & 7);
    }

    private void DrawSlot()
    {
        int part = _shown;
        if (part < Planes) { _shown++; }
        int row = Row();
        if ((uint)row >= (uint)_lines) { return; }
        int column = Column();
        if ((uint)column >= (uint)_columns) { return; }

        // A monitor shows what its own mode's timing gives; the other's picture doesn't hold still on it.
        if (_isMonochrome != (_glue.Resolution == StGlue.MonochromeMode)) { return; }
        Span<uint> output = _drawing.AsSpan((row * _columns) + column);
        if (_isMonochrome)
        {
            if (part < Planes) { DrawMonochrome(_showing[part], output); }
            else { output[..16].Fill(s_black); }
            return;
        }

        if (part >= Planes || IsBlank) { output[..8].Fill(IsBlank ? s_black : _colors[0]); }
        else { DrawColor(_showing, part, output); }
    }

    private bool IsBlank
    {
        get
        {
            int end = (_glue.FrameIs50Hertz ? 313 : 263) - BlankAtEnd;
            return _glue.Line < BlankAtStart || _glue.Line >= end;
        }
    }

    // The picture's line that the beam is on, whose display starts at line 63 at 50 Hz and 34 otherwise.
    private int Row() => _isMonochrome
        ? _glue.Line - 34
        : _glue.Line - (_glue.FrameIs50Hertz ? 63 : 34) + TopBorder;

    // The picture's column that the slot's first pixel is in: the display starts at clock 56 at 50 Hz, 52 at 60 Hz and
    // 4 in monochrome.
    private int Column() => _isMonochrome
        ? (_glue.Position - 4 - Delay) * 4
        : (_glue.Position - (_glue.LineIs50Hertz ? 56 : 52) + SideBorder - Delay) * 2;

    // Draws the four clocks of a word in monochrome.
    private void DrawMonochrome(ushort word, Span<uint> output)
    {
        (uint zero, uint one) = (_palette[0] & 1) != 0 ? (s_white, s_black) : (s_black, s_white);
        for (int i = 0; i < 16; i++) { output[i] = (word & (0x8000 >> i)) != 0 ? one : zero; }
    }

    // Draws four clocks, a quarter, of four words in color.
    private void DrawColor(ReadOnlySpan<ushort> words, int part, Span<uint> output)
    {
        if (Resolution == 0)
        {
            for (int i = 0; i < 4; i++)
            {
                int bit = 15 - (4 * part) - i;
                int color = ((words[0] >> bit) & 1)
                    | (((words[1] >> bit) & 1) << 1)
                    | (((words[2] >> bit) & 1) << 2)
                    | (((words[3] >> bit) & 1) << 3);

                output[2 * i] = output[(2 * i) + 1] = _colors[color];
            }

            return;
        }

        int first = part & 2;
        for (int i = 0; i < 8; i++)
        {
            int bit = 15 - (8 * (part & 1)) - i;
            int color = ((words[first] >> bit) & 1) | (((words[first + 1] >> bit) & 1) << 1);
            output[i] = _colors[color];
        }
    }

    // Draws the display from memory as it is now, with the registers as they are now.
    private void DrawMemory(uint[] picture)
    {
        if (_isMonochrome != (Resolution == StGlue.MonochromeMode)) { return; }
        if (!_isMonochrome) { Array.Fill(picture, _colors[0]); }
        uint address = _memory.VideoBase;
        int lines = _isMonochrome ? MonochromeHeight : DisplayLines;
        Span<ushort> words = stackalloc ushort[Planes];
        for (int line = 0; line < lines; line++)
        {
            Span<uint> row = picture.AsSpan((line + (_isMonochrome ? 0 : TopBorder)) * _columns, _columns);
            if (!_isMonochrome) { row = row[(2 * SideBorder)..]; }
            for (int column = 0; column < MonochromeWidth;)
            {
                if (_isMonochrome)
                {
                    DrawMonochrome(_memory.Read(address), row[column..]);
                    address += 2;
                    column += 16;
                    continue;
                }

                for (int i = 0; i < Planes; i++)
                {
                    words[i] = _memory.Read(address);
                    address += 2;
                }

                for (int part = 0; part < Planes; part++)
                {
                    DrawColor(words, part, row[column..]);
                    column += 8;
                }
            }
        }
    }

    private static uint Rgba(int red, int green, int blue) =>
        Level(red) | (Level(green) << 8) | (Level(blue) << 16) | 0xFF00_0000;

    private static uint Level(int bits) => (uint)(bits * 255 / 7);
}
