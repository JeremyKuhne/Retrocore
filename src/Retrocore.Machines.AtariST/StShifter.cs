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
///   Troed's ST STE Scanlines (see <see cref="StGlue"/>) describes the ST's MMU LOAD eight clocks after the PAL
///   GLUE comparison and the first pixel eighteen clocks after LOAD. Spectrum 512 viewers time their palette writes
///   by the counter: the columns in Steve Belczyk's description of the format constrain the relative pixel and write
///   phase on all five models. More Or Less Zero's alternating palette writes exercise it on the STE as well.
///   Retrocore infers a first pixel 28 clocks after its modeled fetch, with color writes showing from the second
///   low-resolution pixel (third medium-resolution pixel) of the next slot. The origin includes the delay so a
///   fixed-palette picture stays put. Monochrome palette writes still affect the whole next slot.
///  </para>
///  <para>
///   The STE's has a fourth bit for each color, which counts the least but is above its other three in the register, so
///   that the ST's colors keep their places [3]. Its register at <c>$FF8265</c> starts each line that many pixels into
///   its first words, for which a line reads one more word of each plane. The even byte also sets the displacement
///   without changing the fetch request. A word write followed by an even-byte clear leaves that request set and
///   exposes the early group in low resolution, as used in Shifter Inside.
///  </para>
///  <para>
///   On the ST, the four words move to the shift registers at a 16-pixel boundary of a counter that starts with a
///   line's first word, and a line that doesn't end with a fourth word leaves the rest for the next one. So also
///   does medium resolution start four dots after low. See StShifter.Reload.cs, which follows this on the lines where
///   it matters.
///  </para>
///  <para>
///   A color monitor's picture here is 416 by 276 low-resolution pixels, of which a 60 Hz frame fills only the lines
///   the monitor's chart [2] leaves unblanked, drawn twice as wide and high so that medium resolution fits; a
///   monochrome monitor's is the display, 640 by 400.
///  </para>
///  <para>
///   References: [1] <em>Engineering Hardware Specification of the Atari ST Computer System</em> (Atari, 7 January
///   1986); [2] <em>Monitor Summary Specifications</em> (Atari, 14 May 1986), the SC1224's and SM124's timing charts;
///   [3] <em>STE Developer Addendum</em> (Atari, 25 May 1989), "Video Modifications" and "How to Implement Fine
///   Scrolling on the STE".
///  </para>
/// </remarks>
public sealed partial class StShifter : IVideoSource
{
    // The addresses, less $FF8000, of the palette's first register, the resolution, the STE's scroll and the LCD's
    // control.
    private const int Palette = 0x240;
    private const int Mode = 0x260;
    private const int ScrollOffset = 0x264;
    private const int LcdOffset = 0x27E;

    private const int ColorBits = 0x777;
    private const int EnhancedColorBits = 0xFFF;
    private const int WordPixels = 16;
    private const int Planes = 4;
    private const int DisplayLines = 200;
    private const int SideBorder = 48;
    private const int TopBorder = 38;
    private const int ColorColumns = 2 * (320 + (2 * SideBorder));
    private const int ColorLines = DisplayLines + (2 * TopBorder);
    private const int MonochromeWidth = 640;
    private const int MonochromeHeight = 400;

    // The slots from the fetch of a group's first word to its first output pixels. See docs/AtariSTTiming.md.
    private const int DelaySlots = 7;
    private const int Delay = DelaySlots * StGlue.SlotClocks;

    // The lines from the vertical sync that a 60 Hz or 50 Hz frame is still blank, and those before the end of the
    // frame that it is blank again, the sync's included.
    private const int BlankAtStart = 16;
    private const int BlankAtEnd = 6;

    // More words than a line has slots.
    private const int LineWords = 160;

    private static readonly uint s_black = Rgba(0, 0, 0);
    private static readonly uint s_white = Rgba(0xFF, 0xFF, 0xFF);
    private static readonly ulong[] s_planeBits = MakePlaneBits();
    private static readonly uint[] s_stColors = MakeColors(ColorBits, enhanced: false);
    private static readonly uint[] s_steColors = MakeColors(EnhancedColorBits, enhanced: true);

    private readonly StMemoryController _memory;
    private readonly StGlue _glue;
    private readonly StLcdController? _lcd;
    private readonly bool _isMonochrome;
    private readonly bool _isEnhanced;
    private readonly uint[] _rgbValues;
    private readonly ushort _paletteMask;
    private readonly int _columns;
    private readonly int _lines;
    private readonly ushort[] _palette = new ushort[16];
    private readonly uint[] _colors = new uint[16];

    // Entries written since the last slot keep their old color for the next slot's first two output dots.
    private readonly uint[] _oldColors = new uint[16];
    private uint _pendingColors;
    private readonly ushort[] _line = new ushort[LineWords];
    private readonly ushort[] _showing = new ushort[Planes];
    private uint[] _drawing;
    private uint[] _scanned;
    private int _drawnThrough;

    // The words of the line that are read, those among them that were read ahead for scrolling, and whether the last
    // slot read one.
    private int _loaded;
    private int _lead;
    private bool _isLoading;

    // Which of the line's slots of pixels is next, below 0 before the first, and whether its four words are there.
    private int _next = -1;
    private bool _isShowing;

    /// <summary>
    ///  Creates the Shifter for a monitor.
    /// </summary>
    /// <param name="memory">The memory controller, which gives it the display's words.</param>
    /// <param name="glue">The video's timing.</param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="isEnhanced">Whether it is the STE's.</param>
    /// <param name="lcd">The LCD controller beside it, whose panel is the monitor, or null.</param>
    internal StShifter(
        StMemoryController memory,
        StGlue glue,
        StMonitor monitor,
        bool isEnhanced = false,
        StLcdController? lcd = null)
    {
        _lcd = lcd;
        _isEnhanced = isEnhanced;
        _memory = memory;
        _glue = glue;
        _isMonochrome = monitor == StMonitor.Monochrome;
        _rgbValues = isEnhanced ? s_steColors : s_stColors;
        _paletteMask = isEnhanced ? (ushort)EnhancedColorBits : (ushort)ColorBits;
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

    /// <summary>
    ///  Gets where in the frame the screen's first dot is, past the color picture's border.
    /// </summary>
    public (int X, int Y) Origin => _isMonochrome ? (0, 0) : (2 * SideBorder, 2 * TopBorder);

    /// <inheritdoc/>
    public int CyclesPerFrame => _glue.FrameClocks;

    /// <summary>
    ///  Gets the resolution's two bits, <c>$FF8260</c>: 0 low, 1 medium, 2 monochrome.
    /// </summary>
    public byte Resolution { get; private set; }

    /// <summary>
    ///  Gets the pixels of its first words that the STE leaves out at the left of each line, <c>$FF8264/5</c>.
    /// </summary>
    public byte Scroll { get; private set; }

    /// <summary>
    ///  Gets a palette register, 3 bits each of red, green and blue at bits 8, 4 and 0. On the STE each has a fourth
    ///  bit above them, which is its lowest.
    /// </summary>
    /// <param name="index">The register, 0 to 15.</param>
    /// <returns>The color.</returns>
    public ushort Color(int index) => _palette[index];

    /// <summary>
    ///  Sets the resolution to low and ends scrolling, as the reset line does. The palette keeps its colors.
    /// </summary>
    internal void Reset()
    {
        SetResolution(0);
        ResetReload();
        WriteScroll(0, prefetch: true);
    }

    /// <summary>
    ///  Reads a register's word.
    /// </summary>
    /// <param name="offset">Its address, less <c>$FF8000</c>.</param>
    /// <returns>The value, its unused bits 0.</returns>
    internal ushort Read(int offset)
    {
        if (offset < Mode) { return _palette[(offset - Palette) >> 1]; }
        if (offset < Mode + 2) { return (ushort)(Resolution << 8); }
        if (offset == LcdOffset && _lcd is { } lcd) { return (ushort)(lcd.Control * 0x101); }
        return _isEnhanced && offset == ScrollOffset ? Scroll : (ushort)0xFFFF;
    }

    /// <summary>
    ///  Writes a register's word. The Shifter has no data strobes, so a byte the 68000 writes, which is on both halves
    ///  of the bus, sets both.
    /// </summary>
    /// <param name="offset">Its address, less <c>$FF8000</c>.</param>
    /// <param name="value">The word.</param>
    internal void Write(int offset, ushort value)
    {
        if (offset < Mode)
        {
            int index = (offset - Palette) >> 1;
            uint bit = 1u << index;
            if (!_isMonochrome && (_pendingColors & bit) == 0)
            {
                _oldColors[index] = _colors[index];
                _pendingColors |= bit;
            }

            SetColor(index, value);
        }
        else if (offset < Mode + 2) { SetResolution((byte)((value >> 8) & 3)); }
        else if (offset == LcdOffset && _lcd is { } lcd) { lcd.Control = (byte)value; }
    }

    /// <summary>
    ///  Sets the STE's pixel displacement and the early fetch requested by the selected byte lane.
    /// </summary>
    /// <param name="value">The value on the selected byte lane.</param>
    /// <param name="prefetch">Whether the lower lane was selected.</param>
    internal void WriteScroll(byte value, bool prefetch)
    {
        // Shifter Inside's upper-lane clear keeps the lower-lane fetch request; see docs/AtariSTTiming.md.
        Scroll = (byte)(value & 0xF);
        _glue.ShiftsPixels = Scroll != 0;
        if (prefetch) { _glue.FetchesAhead = Scroll != 0; }
    }

    /// <summary>
    ///  Completes the picture the beam scanned and starts the next frame.
    /// </summary>
    internal void StartFrame()
    {
        _drawing.AsSpan(_drawnThrough).Fill(s_black);
        (_drawing, _scanned) = (_scanned, _drawing);
        _drawnThrough = 0;
    }

    /// <summary>
    ///  Runs a slot: shows four clocks of pixels, and reads the display's next word.
    /// </summary>
    internal void Slot()
    {
        bool enabled = _glue.DisplayEnabled;
        bool restarts = !enabled || _glue.Position == 0;
        if (_isLoading && restarts && (_loaded & (Planes - 1)) != 0) { TrackReloads(); }
        if (_tracksReloads)
        {
            _isLoading = enabled;
            Slots(1);
            return;
        }

        // A mode change can keep a line's display on to its end, and the next's can start in its first slot.
        if (enabled && (!_isLoading || _glue.Position == 0))
        {
            _loaded = 0;
            _lead = _glue.LeadSlots;
            _next = -DelaySlots - _lead;
            _isShowing = false;

            // An ST's line in medium resolution is followed from its start, since Slots would draw it four dots too early,
            // and so is one with both of the resolution's bits set, which Slots would draw as medium.
            if (Resolution is 1 or 3)
            {
                _idleSlots = 0;
                TrackReloads();
            }
        }

        _isLoading = enabled;
        Slots(1);
    }

    /// <summary>
    ///  Reads and draws consecutive slots with the same GLUE state and registers.
    /// </summary>
    /// <param name="count">The slots.</param>
    internal void Slots(int count)
    {
        if (_tracksReloads)
        {
            TrackedSlots(count);
            return;
        }

        int loaded = _loaded;
        if (!_isLoading) { _idleSlots += count; }
        else
        {
            _idleSlots = 0;
            _memory.FetchVideo(_line.AsSpan(loaded, count));
            _loaded += count;
        }

        uint pendingColors = _pendingColors;
        _pendingColors = 0;
        int row = Row();
        Span<uint> line = (uint)row < (uint)_lines && _isMonochrome == (Resolution == StGlue.MonochromeMode)
            ? _drawing.AsSpan(row * _columns, _columns) : default;

        bool isBlank = !_isMonochrome && IsBlank;
        uint border = _isMonochrome || isBlank ? s_black : _colors[0];
        int width = _isMonochrome ? 16 : 8;
        int column = Column();
        int end = column + (count * width);
        int left = Math.Max(0, column);
        int right = Math.Min(line.Length, end);
        if (left < right) { MarkDrawn((row * _columns) + left, right - left); }
        int scroll = _lead != 0 ? Scroll : 0;
        while (column < end)
        {
            int run = (end - column) / width;
            int part = _next & (Planes - 1);
            bool showing = false;
            if (_next < 0)
            {
                run = Math.Min(run, -_next);
                _next += run;
            }
            else
            {
                if (part == 0)
                {
                    // This slot draws before its fetch; the words beyond it are for later slots.
                    _isShowing = _next + Planes <= loaded - _lead;
                    if (_isShowing) { Take(_line.AsSpan(0, loaded), _next, scroll, _showing); }
                }

                if (_isShowing)
                {
                    run = Math.Min(run, Planes - part);
                    _next += run;
                    showing = !isBlank;
                }
                else if (_isLoading)
                {
                    run = Math.Min(run, Math.Max(1, _next + Planes + _lead - loaded));
                }
            }

            if (showing)
            {
                DrawRun(line, column, width, part, run);
            }
            else
            {
                int from = Math.Max(0, column);
                int to = Math.Min(line.Length, column + (run * width));
                if (from < to) { line[from..to].Fill(border); }
            }

            if (pendingColors != 0)
            {
                if (!isBlank && (uint)column < (uint)line.Length)
                {
                    for (int dot = 0; dot < 2; dot++)
                    {
                        int index = showing ? ColorIndex(_showing, part, dot) : 0;
                        if ((pendingColors & (1u << index)) != 0) { line[column + dot] = _oldColors[index]; }
                    }
                }

                pendingColors = 0;
            }

            column += run * width;
            if (_isLoading) { loaded += run; }
        }
    }

    private void DrawRun(Span<uint> line, int column, int width, int part, int count)
    {
        if (count == Planes && Resolution == 0 && !_isMonochrome && column >= 0 && column <= line.Length - 32)
        {
            DrawLow(MemoryMarshal.Cast<uint, ulong>(line.Slice(column, 32)));
            return;
        }

        for (int i = 0; i < count; i++, column += width)
        {
            if ((uint)column >= (uint)line.Length) { continue; }
            if (_isMonochrome) { DrawMonochrome(_showing[part + i], line[column..]); }
            else { DrawColor(_showing, part + i, line[column..]); }
        }
    }

    // The eight bits of a plane byte, in display order, one per output byte.
    private static ulong[] MakePlaneBits()
    {
        ulong[] bits = new ulong[256];
        for (int value = 0; value < bits.Length; value++)
        {
            for (int i = 0; i < 8; i++) { bits[value] |= (ulong)((value >> (7 - i)) & 1) << (8 * i); }
        }

        return bits;
    }

    private void DrawLow(Span<ulong> pairs)
    {
        ushort a = _showing[0], b = _showing[1], c = _showing[2], d = _showing[3];
        ulong first = s_planeBits[a >> 8] | (s_planeBits[b >> 8] << 1) | (s_planeBits[c >> 8] << 2) | (s_planeBits[d >> 8] << 3);
        ulong second = s_planeBits[(byte)a] | (s_planeBits[(byte)b] << 1) | (s_planeBits[(byte)c] << 2) | (s_planeBits[(byte)d] << 3);
        for (int i = 0; i < 8; i++)
        {
            pairs[i] = _colors[(int)(first >> (8 * i)) & 15] * 0x1_0000_0001UL;
            pairs[i + 8] = _colors[(int)(second >> (8 * i)) & 15] * 0x1_0000_0001UL;
        }
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        if (_lcd is { IsShowing: false })
        {
            output.Fill(s_black);
            return;
        }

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
        value &= _paletteMask;
        _palette[index] = value;
        _colors[index] = _rgbValues[value];
    }

    private void MarkDrawn(int start, int count)
    {
        // The beam moves forward through this picture. Clear only gaps that it did not draw.
        if (start > _drawnThrough) { _drawing.AsSpan(_drawnThrough, start - _drawnThrough).Fill(s_black); }
        _drawnThrough = start + count;
    }

    // Takes four of a line's words as they show, with the pixels that scrolling leaves out taken from the next of each
    // plane, or as 0 past the line's end.
    private void Take(ReadOnlySpan<ushort> line, int first, int scroll, Span<ushort> words)
    {
        line.Slice(first, Planes).CopyTo(words);
        if (scroll == 0) { return; }
        int planes = PlanesNow;
        for (int i = 0; i < Planes; i++)
        {
            int next = first + i + planes;
            int following = next < line.Length ? line[next] : 0;
            words[i] = (ushort)((words[i] << scroll) | (following >> (WordPixels - scroll)));
        }
    }

    private int PlanesNow => Resolution switch
    {
        0 => 4,
        1 => 2,
        _ => 1
    };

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
    // 4 in monochrome. Use one horizontal origin per color frame: a transient frequency at the start of a line
    // does not move that line's clocks relative to its neighbors.
    private int Column() => _isMonochrome
        ? (_glue.Position - 4 - Delay) * 4
        : (_glue.Position - (_glue.FrameIs50Hertz ? 56 : 52) + SideBorder - Delay) * 2;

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

    // The palette register of one of a slot's eight dots, of which a low-resolution pixel is two.
    private int ColorIndex(ReadOnlySpan<ushort> words, int part, int dot)
    {
        if (Resolution == 0)
        {
            int bit = 15 - (4 * part) - (dot >> 1);
            return ((words[0] >> bit) & 1)
                | (((words[1] >> bit) & 1) << 1)
                | (((words[2] >> bit) & 1) << 2)
                | (((words[3] >> bit) & 1) << 3);
        }

        int first = part & 2;
        int place = 15 - (8 * (part & 1)) - dot;
        return ((words[first] >> place) & 1) | (((words[first + 1] >> place) & 1) << 1);
    }

    // Draws the display from memory as it is now, with the registers as they are now.
    private void DrawMemory(uint[] picture)
    {
        if (_isMonochrome != (Resolution == StGlue.MonochromeMode)) { return; }
        if (!_isMonochrome) { Array.Fill(picture, _colors[0]); }
        if (Resolution == 3 && !_isEnhanced) { return; }
        uint address = _memory.VideoBase;
        int lines = _isMonochrome ? MonochromeHeight : DisplayLines;
        bool extends = Resolution == 0 && _glue.FetchesAhead && Scroll == 0;
        int lead = _glue.FetchesAhead && Scroll != 0 ? PlanesNow : 0;
        int extra = extends ? Planes : lead;
        Span<ushort> read = stackalloc ushort[((_isMonochrome ? 80 : 160) / 2) + extra];
        Span<ushort> words = stackalloc ushort[Planes];
        for (int line = 0; line < lines; line++)
        {
            Span<uint> row = picture.AsSpan((line + (_isMonochrome ? 0 : TopBorder)) * _columns, _columns);
            if (!_isMonochrome) { row = row[(2 * (SideBorder - (extends ? WordPixels : 0)))..]; }
            foreach (ref ushort word in read)
            {
                word = _memory.Read(address);
                address += 2;
            }

            address += 2u * _memory.LineOffset;
            int column = MediumDots;
            for (int first = 0; first < read.Length - lead; first += Planes)
            {
                Take(read, first, lead != 0 ? Scroll : 0, words);
                for (int part = 0; part < Planes; part++)
                {
                    if (_isMonochrome) { DrawMonochrome(words[part], row[column..]); }
                    else { DrawColor(words, part, row[column..]); }
                    column += _isMonochrome ? 16 : 8;
                }
            }
        }
    }

    private static uint Rgba(uint red, uint green, uint blue) => red | (green << 8) | (blue << 16) | 0xFF00_0000;

    private static uint[] MakeColors(int mask, bool enhanced)
    {
        uint[] values = new uint[mask + 1];
        for (int color = 0; color < values.Length; color++)
        {
            values[color] = Rgba(Brightness(color >> 8), Brightness(color >> 4), Brightness(color));
        }

        return values;

        uint Brightness(int bits)
        {
            uint high = (uint)bits & 7;
            return enhanced ? ((high << 1) | (((uint)bits >> 3) & 1)) * 255 / 15 : high * 255 / 7;
        }
    }
}
