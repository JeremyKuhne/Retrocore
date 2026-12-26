// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Texas Instruments TMS9918, TMS9918A, TMS9928A or TMS9929A video display processor (VDP): 16 KB of its own video
///  memory, four screen modes (three in the TMS9918), 32 sprites and a frame interrupt.
/// </summary>
/// <remarks>
///  <para>
///   The processor reaches the chip through two ports. The data port reads and writes video memory at the chip's
///   address, which steps on after each access; a read returns the byte the chip read ahead and reads the next. The
///   control port takes two bytes: the address's low byte, then a byte whose bit 7 set writes the first byte to the
///   register in its bits 0-2, and whose bit 7 clear sets the address's high six bits, bit 6 clear also reading ahead
///   for a read. A read of the control port returns the status (bit 7 the frame flag, bit 6 a fifth sprite on a line,
///   bit 5 two sprites touching, bits 0-4 the fifth sprite's number); the read clears bits 5-7 and sets bits 0-4 to the
///   last sprite number the drawing left there, as MAME does. Any data access or status read makes the next control
///   byte a first byte again. Writing data also sets the read-ahead byte, as on the chip.
///  </para>
///  <para>
///   The registers. 0: bit 1 M3 (Graphics II), bit 0 external video. 1: bit 7 4K or 16K memory, bit 6 the screen on,
///   bit 5 the frame interrupt on, bit 4 M1 (text), bit 3 M2 (multicolor), bit 1 16 × 16 sprites, bit 0 sprites
///   doubled. 2: the name table at × $400. 3: the colour table at × $40. 4: the pattern table at × $800. 5: the sprite
///   attributes at × $80. 6: the sprite patterns at × $800. 7: bits 4-7 the text colour, bits 0-3 the backdrop.
///   In Graphics II, bit 7 of register 3 and bit 2 of register 4 place the tables at $0000 or $2000, and their low
///   bits mask the character's table index, as the 99xx chips do. The first of them, the TMS9918, has no Graphics II
///   (Editor/Assembler manual, page 325), and this model takes its M3 to do nothing.
///  </para>
///  <para>
///   The chip counts its master clock, 10.738635 MHz on the ColecoVision (three to each of the Z80's clocks), two to
///   a dot: 342 dots a line, 262 lines a frame (313 on the 9929A), 256 × 192 shown. Like MAME's, it draws a whole line
///   at once, as the beam reaches the line's first shown dot, with the registers and memory as they are then, and
///   sets the frame flag as the beam reaches that dot on the second line after the last shown one. The frame here is
///   MAME's visible area: the 256 × 192 picture with 12 dots of border around it.
///  </para>
///  <para>
///   Not modeled, as MAME doesn't model them either: the processor's accesses being lost when they come faster than the
///   chip's free memory slots allow (TI's manual gives 2 µs to 8 µs between them in the Graphics modes' active
///   picture), the 4K memory mode's address scrambling, external video, and register writes within a line. The colours
///   are MAME's, from TI's Y, R-Y and B-Y levels.
///  </para>
///  <para>
///   The chip follows MAME 0.289's <c>tms9928a.cpp</c> and <c>tms9928a.h</c> (BSD-3-Clause, copyright holders Sean
///   Young, Nathan Woods, Aaron Giles, Wilbert Pol and hap), whose license THIRD-PARTY-NOTICES carries.
///  </para>
/// </remarks>
public sealed class Tms9918 : IVideoSource
{
    /// <summary>
    ///  The ColecoVision's master clock, in Hz.
    /// </summary>
    public const double ColecoClockHertz = 10_738_635.0;

    /// <summary>
    ///  The master clocks in a dot.
    /// </summary>
    public const int ClocksPerDot = 2;

    /// <summary>
    ///  The dots in a line.
    /// </summary>
    public const int DotsPerLine = 342;

    /// <summary>
    ///  The master clocks in a line.
    /// </summary>
    public const int ClocksPerLine = DotsPerLine * ClocksPerDot;

    /// <summary>
    ///  The size of the video memory, 16 KB.
    /// </summary>
    public const int VideoMemorySize = 0x4000;

    // The dot of a line where the picture starts, which is when the chip draws the line: MAME's HORZ_DISPLAY_START.
    private const int PictureStartDot = 2 + 14 + 8 + 13;
    private const int DrawClock = PictureStartDot * ClocksPerDot;

    private const int Border = 12;
    private const int PictureWidth = 256;
    private const int PictureHeight = 192;
    private const int FrameWidth = PictureWidth + (2 * Border);
    private const int FrameHeight = PictureHeight + (2 * Border);
    private const ulong RepeatByte = 0x0101010101010101UL;

    // MAME's palette, from TI's data manual's Y, R-Y and B-Y levels; colour 0 is transparent and shows the backdrop.
    private static readonly uint[] s_palette =
    [
        0x000000, 0x000000, 0x21C842, 0x5EDC78, 0x5455ED, 0x7D76FC, 0xD4524D, 0x42EBF5,
        0xFC5554, 0xFF7978, 0xD4C154, 0xE6CE80, 0x21B03B, 0xC95BBA, 0xCCCCCC, 0xFFFFFF
    ];

    private static readonly uint[] s_rgbaPalette = CreateRgbaPalette();
    private static readonly ulong[] s_patternMasks = CreatePatternMasks();

    // Bits each register keeps.
    private static readonly byte[] s_registerMasks = [0x03, 0xFB, 0x0F, 0xFF, 0x07, 0x7F, 0x07, 0xFF];

    private readonly byte[] _memory = new byte[VideoMemorySize];
    private readonly byte[] _registers = new byte[8];
    private readonly byte[] _frame;
    private readonly int _pictureTop;

    private ushort _address;
    private byte _readAhead;
    private bool _secondByte;
    private byte _status;
    private byte _fifthSprite = 31;
    private int _line;
    private int _clock;
    private int _nextStop = DrawClock;

    /// <summary>
    ///  Creates a chip as <see cref="Reset"/> leaves it, every register 0 and the screen off, but with the beam at the
    ///  start of the line after the frame (the 12 lines of border below the picture), where MAME's screen starts at
    ///  power-on.
    /// </summary>
    /// <param name="model">Which chip it is.</param>
    /// <param name="clocksPerCpuCycle">
    ///  The master clocks in a cycle of the processor it serves, for <see cref="IVideoSource.CyclesPerFrame"/>: 3 on
    ///  the ColecoVision and the Adam.
    /// </param>
    public Tms9918(Tms9918Model model, int clocksPerCpuCycle = 3)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(clocksPerCpuCycle, 1);
        Model = model;
        ClocksPerCpuCycle = clocksPerCpuCycle;
        LinesPerFrame = model == Tms9918Model.Tms9929A ? 313 : 262;
        _pictureTop = model == Tms9918Model.Tms9929A ? 13 + 51 : 13 + 27;
        _frame = new byte[Width * Height];
        _line = _pictureTop + 192 + Border;
    }

    /// <summary>
    ///  Gets which chip this is.
    /// </summary>
    public Tms9918Model Model { get; }

    /// <summary>
    ///  Gets the lines in a frame: 262, or 313 on the 9929A.
    /// </summary>
    public int LinesPerFrame { get; }

    /// <summary>
    ///  Gets the master clocks in a frame.
    /// </summary>
    public int ClocksPerFrame => LinesPerFrame * ClocksPerLine;

    /// <inheritdoc/>
    public int Width => FrameWidth;

    /// <inheritdoc/>
    public int Height => FrameHeight;

    /// <summary>
    ///  Gets the master clocks in a cycle of the processor the chip serves.
    /// </summary>
    public int ClocksPerCpuCycle { get; }

    /// <summary>
    ///  Gets the processor's cycles in a frame: 59,736 on the ColecoVision, 71,364 on a PAL one.
    /// </summary>
    public int CyclesPerFrame => ClocksPerFrame / ClocksPerCpuCycle;

    /// <summary>
    ///  Gets the video memory.
    /// </summary>
    public Span<byte> Memory => _memory;

    /// <summary>
    ///  Gets the registers, as written with the bits each keeps.
    /// </summary>
    public ReadOnlySpan<byte> Registers => _registers;

    /// <summary>
    ///  Gets the status, as a read of the control port would return it, without clearing it.
    /// </summary>
    public byte Status => _status;

    /// <summary>
    ///  Gets the video memory address the next data access uses.
    /// </summary>
    public int Address => _address;

    /// <summary>
    ///  Gets the frames the beam has finished.
    /// </summary>
    public ulong Frames { get; private set; }

    /// <summary>
    ///  Gets the line the beam is on, from 0, the frame's first.
    /// </summary>
    public int Line => _line;

    /// <summary>
    ///  Gets the master clock within the line, from 0 to <see cref="ClocksPerLine"/> - 1.
    /// </summary>
    public int LineClock => _clock;

    /// <summary>
    ///  Gets whether the chip's INT output is asserted: the frame flag is set and register 1 enables the interrupt.
    /// </summary>
    public bool InterruptRequest { get; private set; }

    /// <summary>
    ///  Resets the chip: as MAME does, every register and the status 0 and the address and the control port's byte
    ///  count cleared; the beam at the frame's first line, as TI's manual sets the counters to known states. Video
    ///  memory keeps what it holds. (TI's manual has RESET clear registers 0 and 1, which blanks the screen.)
    /// </summary>
    public void Reset()
    {
        Array.Clear(_registers);
        _status = 0;
        InterruptRequest = false;
        _fifthSprite = 31;
        _address = 0;
        _readAhead = 0;
        _secondByte = false;
        _line = 0;
        _clock = 0;
        _nextStop = DrawClock;
    }

    /// <summary>
    ///  Reads the data port: the byte read ahead, then reads the next.
    /// </summary>
    /// <returns>The byte.</returns>
    public byte ReadData()
    {
        byte value = _readAhead;
        ReadAhead();
        _secondByte = false;
        return value;
    }

    /// <summary>
    ///  Writes the data port: the byte to video memory at the address, which steps on.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteData(byte value)
    {
        _memory[_address] = value;
        _readAhead = value;
        _address = (ushort)((_address + 1) & (VideoMemorySize - 1));
        _secondByte = false;
    }

    /// <summary>
    ///  Reads the control port: the status, then clears its flags.
    /// </summary>
    /// <returns>The status.</returns>
    public byte ReadStatus()
    {
        byte value = _status;
        _status = _fifthSprite;
        InterruptRequest = false;
        _secondByte = false;
        return value;
    }

    /// <summary>
    ///  Writes the control port.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteControl(byte value)
    {
        if (!_secondByte)
        {
            _address = (ushort)((_address & 0x3F00) | value);
            _secondByte = true;
            return;
        }

        _secondByte = false;
        _address = (ushort)(((value << 8) | (_address & 0xFF)) & (VideoMemorySize - 1));
        if ((value & 0x80) != 0)
        {
            int register = value & 7;
            byte data = (byte)(_address & s_registerMasks[register]);
            _registers[register] = data;
            if (register == 1) { InterruptRequest = (_status & 0x80) != 0 && (data & 0x20) != 0; }
        }
        else if ((value & 0x40) == 0)
        {
            ReadAhead();
        }
    }

    /// <summary>
    ///  Runs the chip for master clocks, drawing each line as the beam reaches its picture.
    /// </summary>
    /// <param name="clocks">The master clocks.</param>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void Run(int clocks)
    {
        if ((uint)clocks < (uint)(_nextStop - _clock))
        {
            _clock += clocks;
            return;
        }

        RunToStops(clocks);
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void RunToStops(int clocks)
    {
        // Run has always treated negative clock counts as a no-op.
        if (clocks < 0) { return; }

        int distance;
        while (clocks >= (distance = _nextStop - _clock))
        {
            clocks -= distance;
            if (_nextStop == DrawClock)
            {
                _clock = DrawClock;
                _nextStop = ClocksPerLine;
                DrawLine();
            }
            else
            {
                _clock = 0;
                _nextStop = DrawClock;
                if (++_line == LinesPerFrame)
                {
                    _line = 0;
                    Frames++;
                }
            }
        }

        _clock += clocks;
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, FrameWidth, FrameHeight);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        if (scanned)
        {
            Expand(_frame, output);
            return;
        }

        Span<byte> row = stackalloc byte[FrameWidth];
        for (int line = 0; line < FrameHeight; line++)
        {
            DrawRow(line - Border, row, updateStatus: false);
            Expand(row, output.Slice(line * FrameWidth, FrameWidth));
        }
    }

    /// <summary>
    ///  Gets the colour, 0-15, of a dot of the last scanned frame (a transparent dot already shows the backdrop).
    /// </summary>
    /// <param name="x">The dot, from the frame's left, the border's first.</param>
    /// <param name="y">The line, from the frame's top, the border's first.</param>
    /// <returns>The colour.</returns>
    public int ScannedColour(int x, int y) => _frame[(y * Width) + x];

    /// <summary>
    ///  Gets a colour's red, green and blue.
    /// </summary>
    /// <param name="colour">The colour, 0-15.</param>
    /// <returns>The colour as <c>0xRRGGBB</c>.</returns>
    public static uint Rgb(int colour) => s_palette[colour & 15];

    private void ReadAhead()
    {
        _readAhead = _memory[_address];
        _address = (ushort)((_address + 1) & (VideoMemorySize - 1));
    }

    private static void Expand(ReadOnlySpan<byte> colours, Span<uint> pixels)
    {
        if (pixels.Length < colours.Length)
        {
            return;
        }

        uint[] palette = s_rgbaPalette;
        for (int index = 0; index < colours.Length; index++)
        {
            pixels[index] = palette[colours[index] & 15];
        }
    }

    private static uint[] CreateRgbaPalette()
    {
        uint[] palette = new uint[s_palette.Length];
        for (int index = 0; index < s_palette.Length; index++)
        {
            uint rgba = (s_palette[index] << 8) | 0xFFu;
            palette[index] = BitConverter.IsLittleEndian ? BinaryPrimitives.ReverseEndianness(rgba) : rgba;
        }

        return palette;
    }

    // Draws the line the beam is on, at its picture's first dot, and sets the frame flag after the picture.
    private void DrawLine()
    {
        int y = _line - _pictureTop;
        int row = y + Border;
        if (row >= 0 && row < Height)
        {
            DrawRow(y, _frame.AsSpan(row * Width, Width), updateStatus: true);
        }

        if (y == PictureHeight + 1)
        {
            _status |= 0x80;
            InterruptRequest = (_registers[1] & 0x20) != 0;
        }
    }

    // Draws a row of the frame for picture line y, and with updateStatus sets the sprite flags.
    private void DrawRow(int y, Span<byte> row, bool updateStatus)
    {
        byte backdrop = (byte)(_registers[7] & 15);
        if (y < 0 || y >= PictureHeight || (_registers[1] & 0x40) == 0)
        {
            row.Fill(backdrop);
            return;
        }

        Span<byte> picture = row.Slice(Border, PictureWidth);
        row[..Border].Fill(backdrop);
        row[(Border + PictureWidth)..].Fill(backdrop);

        bool graphics2 = Model != Tms9918Model.Tms9918 && (_registers[0] & 2) != 0;
        int mode = (graphics2 ? 2 : 0) | ((_registers[1] & 0x10) >> 4) | ((_registers[1] & 0x08) >> 1);
        switch (mode)
        {
            case 0:
                DrawGraphics(y, picture, backdrop, graphics2: false);
                break;
            case 2:
                DrawGraphics(y, picture, backdrop, graphics2: true);
                break;
            case 1:
            case 3:
                DrawText(y, picture, backdrop, graphics2: mode == 3);
                break;
            case 4:
            case 6:
                DrawMulticolor(y, picture, backdrop, graphics2: mode == 6);
                break;
            default:
                DrawBars(picture, backdrop);
                break;
        }

        // Text modes have no sprites.
        if ((mode & 1) != 0)
        {
            if (updateStatus) { _fifthSprite = 31; }
            return;
        }

        DrawSprites(y, picture, updateStatus);
    }

    private int NameTable => (_registers[2] << 10) & (VideoMemorySize - 1);

    private int PatternTable(bool graphics2) =>
        graphics2 ? (_registers[4] & 4) << 11 : (_registers[4] << 11) & (VideoMemorySize - 1);

    private int ColourTable(bool graphics2) =>
        graphics2 ? (_registers[3] & 0x80) << 6 : (_registers[3] << 6) & (VideoMemorySize - 1);

    private int ColourMask => ((_registers[3] & 0x7F) << 3) | 7;

    // The 99xx chips mask the pattern index with the colour mask's low byte too.
    private int PatternMask => ((_registers[4] & 3) << 8) | (ColourMask & 0xFF);

    private static byte Resolve(int colour, byte backdrop) => colour == 0 ? backdrop : (byte)colour;

    private void DrawGraphics(int y, Span<byte> picture, byte backdrop, bool graphics2)
    {
        int names = NameTable + ((y >> 3) << 5);
        int patterns = PatternTable(graphics2);
        int colours = ColourTable(graphics2);
        for (int column = 0; column < 32; column++)
        {
            int name = _memory[names + column];
            byte pattern;
            byte colour;
            if (graphics2)
            {
                int character = name + ((y >> 6) << 8);
                pattern = _memory[patterns + ((character & PatternMask) << 3) + (y & 7)];
                colour = _memory[colours + ((character & ColourMask) << 3) + (y & 7)];
            }
            else
            {
                pattern = _memory[patterns + (name << 3) + (y & 7)];
                colour = _memory[colours + (name >> 3)];
            }

            byte foreground = Resolve(colour >> 4, backdrop);
            ulong background = Resolve(colour & 15, backdrop) * RepeatByte;
            BinaryPrimitives.WriteUInt64LittleEndian(picture.Slice(column * 8, 8), Spread(pattern, foreground * RepeatByte, background));
        }
    }

    private void DrawText(int y, Span<byte> picture, byte backdrop, bool graphics2)
    {
        int names = NameTable + ((y >> 3) * 40);
        int patterns = PatternTable(graphics2);
        ulong foreground = Resolve(_registers[7] >> 4, backdrop) * RepeatByte;
        ulong background = backdrop * RepeatByte;
        picture[..6].Fill(backdrop);
        picture[246..].Fill(backdrop);
        for (int column = 0; column < 40; column++)
        {
            int character = _memory[(names + column) & (VideoMemorySize - 1)];
            if (graphics2) { character = (character + ((y >> 6) << 8)) & PatternMask; }
            byte pattern = _memory[patterns + (character << 3) + (y & 7)];
            // Stores overlap by two bytes; the last character spills only backdrop into the right margin.
            BinaryPrimitives.WriteUInt64LittleEndian(picture.Slice(6 + (column * 6), 8), Spread(pattern & 0xFC, foreground, background));
        }
    }

    private void DrawMulticolor(int y, Span<byte> picture, byte backdrop, bool graphics2)
    {
        int names = NameTable + ((y >> 3) << 5);
        int patterns = PatternTable(graphics2);
        for (int column = 0; column < 32; column++)
        {
            int name = _memory[names + column];
            int index = (name << 3) + ((y >> 2) & 7);
            if (graphics2) { index = ((name + ((y >> 2) & 7) + ((y >> 6) << 8)) & PatternMask) << 3; }
            byte colour = _memory[patterns + index];
            picture.Slice(column * 8, 4).Fill(Resolve(colour >> 4, backdrop));
            picture.Slice((column * 8) + 4, 4).Fill(Resolve(colour & 15, backdrop));
        }
    }

    // M1 with M2, with or without M3: 40 columns of four dots of the text colour and two of the backdrop.
    private void DrawBars(Span<byte> picture, byte backdrop)
    {
        byte foreground = Resolve(_registers[7] >> 4, backdrop);
        picture.Fill(backdrop);
        for (int column = 0; column < 40; column++)
        {
            picture.Slice(6 + (column * 6), 4).Fill(foreground);
        }
    }

    private static ulong Spread(int pattern, ulong foreground, ulong background)
    {
        ulong mask = s_patternMasks[pattern];
        return (mask & foreground) | (~mask & background);
    }

    private static ulong[] CreatePatternMasks()
    {
        ulong[] masks = new ulong[256];
        for (int pattern = 0; pattern < masks.Length; pattern++)
        {
            for (int dot = 0; dot < 8; dot++)
            {
                if ((pattern & (0x80 >> dot)) != 0) { masks[pattern] |= 0xFFUL << (dot * 8); }
            }
        }

        return masks;
    }

    private void DrawSprites(int y, Span<byte> picture, bool updateStatus)
    {
        int size = (_registers[1] & 2) != 0 ? 16 : 8;
        int magnify = _registers[1] & 1;
        int height = size << magnify;
        int attributes = (_registers[5] << 7) & (VideoMemorySize - 1);
        int patterns = (_registers[6] << 11) & (VideoMemorySize - 1);

        // Bit 0: a sprite's dot is here (for coincidence); bit 1: a coloured dot is drawn here.
        Span<byte> drawn = stackalloc byte[32 + PictureWidth + 32];
        drawn.Clear();
        int onLine = 0;
        bool fifth = false;
        int number = 31;
        for (int sprite = 0; sprite < 32; sprite++)
        {
            int entry = attributes + (sprite << 2);
            int top = _memory[entry];
            number = sprite;
            if (top == 208) { break; }
            if (top > 0xE0) { top -= 256; }

            // A sprite at 255 shows from the picture's first line.
            top++;
            if (y < top || y >= top + height) { continue; }

            if (++onLine == 5)
            {
                fifth = true;
                break;
            }

            int x = _memory[entry + 1];
            int name = _memory[entry + 2];
            int colour = _memory[entry + 3];
            int address = patterns + ((size == 16 ? name & ~3 : name) << 3) + (((y - top) >> magnify) & 15);
            if ((colour & 0x80) != 0) { x -= 32; }
            colour &= 15;
            for (int half = 0; half < size; half += 8)
            {
                byte pattern = _memory[(address + (half << 1)) & (VideoMemorySize - 1)];
                for (int bit = 0; bit < 8; bit++, pattern <<= 1)
                {
                    if ((pattern & 0x80) == 0) { continue; }
                    for (int copy = 0; copy <= magnify; copy++)
                    {
                        int index = x + 32 + ((half + bit) << magnify) + copy;
                        if (index < 32 || index >= 32 + PictureWidth) { continue; }
                        if ((drawn[index] & 1) != 0 && updateStatus) { _status |= 0x20; }
                        drawn[index] |= 1;
                        if (colour != 0 && (drawn[index] & 2) == 0)
                        {
                            drawn[index] |= 2;
                            picture[index - 32] = (byte)colour;
                        }
                    }
                }
            }
        }

        if (!updateStatus) { return; }
        _fifthSprite = (byte)number;
        if ((_status & 0x40) == 0)
        {
            _status = (byte)((_status & 0xE0) | number);
            if (fifth && (_status & 0x80) == 0) { _status |= 0x40; }
        }
    }
}
