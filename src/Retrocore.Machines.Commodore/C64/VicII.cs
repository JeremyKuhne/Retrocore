// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  The 64's VIC-II (6567R8, 6567R56A or 6569): 40 × 25 characters or a 320 × 200 bitmap from 16K of memory, in 16
///  colours, with raster interrupts, taking the bus from the processor on bad lines.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="Tick"/> is one cycle, numbered from 1 as in Christian Bauer's VIC-II article, whose description
///   of the chip's counters this follows: VC, VCBASE, RC and VMLI, the display and idle states, and the bad line
///   condition (a line from <c>$30</c> to <c>$F7</c> whose low three bits are YSCROLL's, in a frame whose line
///   <c>$30</c> had DEN set). On a bad line BA falls for cycles 12-54, holding the processor at its next read, and
///   the chip takes the bus for both halves of cycles 15-54 to read the 40 characters and their colours (the
///   c-accesses); in the first half of cycles 16-55 it reads the 40 bytes of graphics (the g-accesses), in idle state
///   from <c>$3FFF</c> (<c>$39FF</c> with ECM). Cycles 11-15 refresh the DRAM, and the rest read <c>$3FFF</c>.
///  </para>
///  <para>
///   The raster counter reads the line, and in the first cycle of line 0 still the frame's last line. A raster
///   interrupt is raised when the line becomes the compare value, which is checked from cycle 1 (cycle 2 on line 0),
///   and also when the compare value is written to the line being drawn. The vertical border flip-flop is set at the
///   bottom line and cleared at the top line with DEN set, each checked at the left edge (cycle 17) and in cycle 63;
///   the side borders follow CSEL.
///  </para>
///  <para>
///   A line is drawn at its end, from the bytes its g- and c-accesses read and the registers as they are then, in
///   standard, multicolour and extended colour text, and standard and multicolour bitmap; the invalid modes draw
///   black. The sprites, their fetches and collisions, the light pen and opening the side borders are phase C1c.
///   The sprites' pointer fetches are left out, so those cycles read <c>$3FFF</c>.
///  </para>
/// </remarks>
public sealed class VicII : IVideoSource
{
    /// <summary>
    ///  The NTSC 64's clock in hertz: the 14.318 MHz crystal divided by 14.
    /// </summary>
    public const double NtscCpuHertz = 14_318_181.0 / 14;

    /// <summary>
    ///  The PAL 64's clock in hertz: the 17.734 MHz crystal divided by 18.
    /// </summary>
    public const double PalCpuHertz = 17_734_472.0 / 18;

    // The window's 40 columns start at frame column 32, so the side borders are 32 pixels wide.
    private const int WindowLeft = 32;

    // Philip "Pepto" Timmermann's measured colours.
    private static readonly uint[] s_palette =
    [
        0x000000, 0xFFFFFF, 0x68372B, 0x70A4B2, 0x6F3D86, 0x588D43, 0x352879, 0xB8C76F,
        0x6F4F25, 0x433900, 0x9A6759, 0x444444, 0x6C6C6C, 0x9AD284, 0x6C5EB5, 0x959595
    ];

    private readonly IVicIIMemory _memory;
    private readonly byte[] _registers = new byte[0x40];
    private readonly byte[] _frame;
    private readonly byte[] _characters = new byte[40];
    private readonly byte[] _colours = new byte[40];
    private readonly byte[] _graphics = new byte[40];
    private readonly byte[] _lineCharacters = new byte[40];
    private readonly byte[] _lineColours = new byte[40];
    private readonly int _firstLine;

    private int _line;
    private int _cycle;
    private int _rasterCompare;
    private bool _rasterMatched;
    private byte _irqFlags;
    private byte _irqMask;
    private bool _badLinesEnabled;
    private bool _display;
    private int _vc;
    private int _vcBase;
    private int _rc;
    private int _vmli;
    private byte _refresh = 0xFF;
    private bool _verticalBorder = true;
    private bool _lineBorder = true;
    private byte _lastFetch;

    /// <summary>
    ///  Creates the chip at the start of a frame.
    /// </summary>
    /// <param name="memory">What the chip reads.</param>
    /// <param name="model">The chip.</param>
    public VicII(IVicIIMemory memory, VicIIModel model)
    {
        ArgumentNullException.ThrowIfNull(memory);
        _memory = memory;
        Model = model;
        (CyclesPerLine, LinesPerFrame, CpuHertz, _firstLine, Height) = model switch
        {
            VicIIModel.Mos6567R8 => (65, 263, NtscCpuHertz, 28, 234),
            VicIIModel.Mos6567R56A => (64, 262, NtscCpuHertz, 28, 234),
            _ => (63, 312, PalCpuHertz, 16, 272)
        };

        _frame = new byte[Width * Height];
    }

    /// <summary>
    ///  Gets the chip.
    /// </summary>
    public VicIIModel Model { get; }

    /// <summary>
    ///  Gets the machine's clock in hertz.
    /// </summary>
    public double CpuHertz { get; }

    /// <summary>
    ///  Gets the cycles in a line.
    /// </summary>
    public int CyclesPerLine { get; }

    /// <summary>
    ///  Gets the lines in a frame.
    /// </summary>
    public int LinesPerFrame { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 320 pixels of the window and 32 of border on each side.
    ///  </para>
    /// </remarks>
    public int Width => 384;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Lines 16-287 of the PAL frame, and 28-261 of the NTSC one.
    ///  </para>
    /// </remarks>
    public int Height { get; }

    /// <inheritdoc/>
    public int CyclesPerFrame => CyclesPerLine * LinesPerFrame;

    /// <summary>
    ///  Gets the line being drawn.
    /// </summary>
    public int Line => _line;

    /// <summary>
    ///  Gets the cycle of the line about to run, from 1.
    /// </summary>
    public int Cycle => _cycle + 1;

    /// <summary>
    ///  Gets whether BA is low in the cycle about to run, so the processor stops at its next read.
    /// </summary>
    public bool BusUnavailable { get; private set; }

    /// <summary>
    ///  Gets whether the chip has the bus in both halves of the cycle about to run, so the processor's accesses do not
    ///  reach memory.
    /// </summary>
    public bool ProcessorOffBus { get; private set; }

    /// <summary>
    ///  Gets whether an enabled interrupt's flag is set.
    /// </summary>
    public bool InterruptRequested => (_irqFlags & _irqMask) != 0;

    /// <summary>
    ///  Gets the byte the chip read in the first half of the last cycle, which a read nothing answers sees.
    /// </summary>
    public byte LastFetch => _lastFetch;

    /// <summary>
    ///  Gets the video matrix's address in the chip's 16K: <c>$D018</c>'s bits 4-7 times 1K.
    /// </summary>
    public int ScreenAddress => (_registers[0x18] & 0xF0) << 6;

    /// <summary>
    ///  Gets the character generator's address in the chip's 16K: <c>$D018</c>'s bits 1-3 times 2K.
    /// </summary>
    public int CharacterAddress => (_registers[0x18] & 0x0E) << 10;

    private int Raster => _line == 0 && _cycle == 0 ? LinesPerFrame - 1 : _line;

    private int YScroll => _registers[0x11] & 7;

    private bool DisplayEnabled => (_registers[0x11] & 0x10) != 0;

    /// <summary>
    ///  Reads a register. Until the sprites' collision registers, which a read clears, are modelled (phase C1c), a read
    ///  has no side effects.
    /// </summary>
    /// <param name="register">The register; the low six bits are decoded.</param>
    /// <returns>Its value.</returns>
    public byte Read(int register) => Peek(register);

    /// <summary>
    ///  Reads a register without side effects.
    /// </summary>
    /// <param name="register">The register; the low six bits are decoded.</param>
    /// <returns>Its value.</returns>
    public byte Peek(int register)
    {
        register &= 0x3F;
        return register switch
        {
            0x11 => (byte)((_registers[0x11] & 0x7F) | ((Raster & 0x100) >> 1)),
            0x12 => (byte)Raster,
            0x13 or 0x14 or 0x1E or 0x1F => 0,
            0x16 => (byte)(_registers[0x16] | 0xC0),
            0x18 => (byte)(_registers[0x18] | 0x01),
            0x19 => (byte)(_irqFlags | 0x70 | (InterruptRequested ? 0x80 : 0)),
            0x1A => (byte)(_irqMask | 0xF0),
            >= 0x20 and <= 0x2E => (byte)(_registers[register] | 0xF0),
            >= 0x2F => 0xFF,
            _ => _registers[register]
        };
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register; the low six bits are decoded.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        register &= 0x3F;
        switch (register)
        {
            case 0x11:
                _registers[0x11] = value;
                _rasterCompare = (_rasterCompare & 0xFF) | ((value & 0x80) << 1);
                CompareRaster();
                break;
            case 0x12:
                _rasterCompare = (_rasterCompare & 0x100) | value;
                CompareRaster();
                break;
            case 0x19:
                _irqFlags &= (byte)(~value & 0x0F);
                break;
            case 0x1A:
                _irqMask = (byte)(value & 0x0F);
                break;
            case 0x13 or 0x14 or 0x1E or 0x1F or >= 0x2F:
                break;
            default:
                _registers[register] = value;
                break;
        }
    }

    /// <summary>
    ///  Runs one cycle: the chip's reads in both halves, its counters, and the line's drawing at its end.
    /// </summary>
    public void Tick()
    {
        int cycle = _cycle + 1;
        if (cycle == 1)
        {
            StartLine();
        }

        if (_line == 0x30 && DisplayEnabled)
        {
            _badLinesEnabled = true;
        }

        bool badLine = IsBadLine(_line);
        if (badLine)
        {
            _display = true;
        }

        CompareRaster();
        if (cycle == 14)
        {
            _vc = _vcBase;
            _vmli = 0;
            if (badLine)
            {
                _rc = 0;
            }
        }

        // The first half: a g-access, a refresh, or an idle read.
        if (cycle is >= 16 and <= 55)
        {
            ReadGraphics();
        }
        else if (cycle is >= 11 and <= 15)
        {
            _lastFetch = _memory.Fetch(0x3F00 | _refresh--);
        }
        else
        {
            _lastFetch = _memory.Fetch(0x3FFF);
        }

        // The second half: on a bad line, a c-access.
        if (badLine && cycle is >= 15 and <= 54)
        {
            // The g-accesses step VC and VMLI together from VCBASE, so this character's is VCBASE plus its index.
            int index = cycle - 15;
            int vc = (_vcBase + index) & 0x3FF;
            _characters[index] = _memory.Fetch(ScreenAddress | vc);
            _colours[index] = (byte)(_memory.FetchColour(vc) & 0x0F);
        }

        if (cycle == 17)
        {
            CompareBorder();
            _lineBorder = _verticalBorder;
        }

        if (cycle == 58)
        {
            if (_rc == 7)
            {
                _vcBase = _vc;
                _display = badLine;
            }

            if (_display)
            {
                _rc = (_rc + 1) & 7;
            }
        }

        if (cycle == 63)
        {
            CompareBorder();
        }

        if (cycle == CyclesPerLine)
        {
            DrawLine();
            _cycle = 0;
            if (++_line == LinesPerFrame)
            {
                _line = 0;
            }
        }
        else
        {
            _cycle++;
        }

        PrepareBus();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A scanned frame is the lines as the chip drew them. Otherwise the frame is drawn from memory and the
    ///   registers as they are now, as the chip would draw an undisturbed frame.
    ///  </para>
    /// </remarks>
    public void Render(Span<byte> pixels, bool scanned)
    {
        if (pixels.Length != Width * Height * 4)
        {
            throw new ArgumentException("The pixels must be Width × Height × 4 bytes.", nameof(pixels));
        }

        byte[] frame = scanned ? _frame : DrawFromMemory();
        for (int index = 0; index < frame.Length; index++)
        {
            uint rgb = s_palette[frame[index] & 15];
            Span<byte> pixel = pixels.Slice(index * 4, 4);
            pixel[0] = (byte)(rgb >> 16);
            pixel[1] = (byte)(rgb >> 8);
            pixel[2] = (byte)rgb;
            pixel[3] = 0xFF;
        }
    }

    /// <summary>
    ///  Gets a scanned pixel's colour number.
    /// </summary>
    /// <param name="x">The column.</param>
    /// <param name="y">The row.</param>
    /// <returns>The colour, 0-15.</returns>
    public int ScannedColour(int x, int y) => _frame[(y * Width) + x];

    /// <summary>
    ///  Gets a colour number's RGB.
    /// </summary>
    /// <param name="colour">The colour, 0-15.</param>
    /// <returns>The colour as 0xRRGGBB.</returns>
    public static uint Rgb(int colour) => s_palette[colour & 15];

    private bool IsBadLine(int line) =>
        _badLinesEnabled && line is >= 0x30 and <= 0xF7 && (line & 7) == YScroll;

    private void StartLine()
    {
        if (_line == 0)
        {
            _vcBase = 0;
            _refresh = 0xFF;
        }

        if (_line == 0x30)
        {
            _badLinesEnabled = false;
        }

        _rasterMatched = false;
    }

    private void CompareRaster()
    {
        bool match = (_line != 0 || _cycle != 0) && _line == _rasterCompare;
        if (match && !_rasterMatched)
        {
            _irqFlags |= 1;
        }

        _rasterMatched = match;
    }

    private void CompareBorder()
    {
        bool rows25 = (_registers[0x11] & 8) != 0;
        int top = rows25 ? 51 : 55;
        int bottom = rows25 ? 251 : 247;
        if (_line == bottom)
        {
            _verticalBorder = true;
        }
        else if (_line == top && DisplayEnabled)
        {
            _verticalBorder = false;
        }
    }

    private void ReadGraphics()
    {
        int index = _vmli;
        byte mode = _registers[0x11];
        bool extended = (mode & 0x40) != 0;
        if (!_display)
        {
            _lineCharacters[index] = 0;
            _lineColours[index] = 0;
            _graphics[index] = _lastFetch = _memory.Fetch(extended ? 0x39FF : 0x3FFF);
        }
        else
        {
            byte character = _characters[index];
            int address = (mode & 0x20) != 0
                ? ((_registers[0x18] & 0x08) << 10) | ((_vc & 0x3FF) << 3) | _rc
                : CharacterAddress | (character << 3) | _rc;

            if (extended)
            {
                address &= 0x39FF;
            }

            _lineCharacters[index] = character;
            _lineColours[index] = _colours[index];
            _graphics[index] = _lastFetch = _memory.Fetch(address);
            _vc = (_vc + 1) & 0x3FF;
        }

        _vmli = (_vmli + 1) % 40;
    }

    private void PrepareBus()
    {
        int line = _line;
        int cycle = _cycle + 1;
        bool enabled = _badLinesEnabled || (line == 0x30 && DisplayEnabled);
        bool badLine = enabled && line is >= 0x30 and <= 0xF7 && (line & 7) == YScroll;
        BusUnavailable = badLine && cycle is >= 12 and <= 54;
        ProcessorOffBus = badLine && cycle is >= 15 and <= 54;
    }

    private void DrawLine()
    {
        int row = _line - _firstLine;
        if (row < 0 || row >= Height)
        {
            return;
        }

        DrawRow(_frame.AsSpan(row * Width, Width), _lineBorder, _graphics, _lineCharacters, _lineColours);
    }

    private void DrawRow(Span<byte> pixels, bool border, byte[] graphics, byte[] characters, byte[] colours)
    {
        byte borderColour = (byte)(_registers[0x20] & 15);
        if (border)
        {
            pixels.Fill(borderColour);
            return;
        }

        byte background = (byte)(_registers[0x21] & 15);
        int scroll = _registers[0x16] & 7;
        pixels.Slice(WindowLeft, scroll).Fill(background);
        int mode = ((_registers[0x11] >> 4) & 6) | ((_registers[0x16] >> 4) & 1);
        for (int column = 0; column < 40; column++)
        {
            byte data = graphics[column];
            byte character = characters[column];
            byte colour = colours[column];
            int left = WindowLeft + scroll + (column * 8);
            for (int dot = 0; dot < 8; dot++)
            {
                int x = left + dot;
                if (x >= Width)
                {
                    break;
                }

                int shift = 7 - dot;
                pixels[x] = mode switch
                {
                    // Standard text.
                    0 => ((data >> shift) & 1) != 0 ? colour : background,

                    // Multicolour text: a character whose colour has bit 3 set takes its dots in pairs.
                    1 => (colour & 8) == 0
                        ? ((data >> shift) & 1) != 0 ? (byte)(colour & 7) : background
                        : ((data >> (shift & 6)) & 3) switch
                        {
                            0 => background,
                            1 => (byte)(_registers[0x22] & 15),
                            2 => (byte)(_registers[0x23] & 15),
                            _ => (byte)(colour & 7)
                        },

                    // Standard bitmap: the matrix's byte gives the set dots' colour and the clear dots'.
                    2 => ((data >> shift) & 1) != 0 ? (byte)(character >> 4) : (byte)(character & 15),

                    // Multicolour bitmap.
                    3 => ((data >> (shift & 6)) & 3) switch
                    {
                        0 => background,
                        1 => (byte)(character >> 4),
                        2 => (byte)(character & 15),
                        _ => colour
                    },

                    // Extended colour text: the character's top two bits pick one of four backgrounds.
                    4 => ((data >> shift) & 1) != 0 ? colour : (byte)(_registers[0x21 + (character >> 6)] & 15),

                    // The invalid modes draw black.
                    _ => 0
                };
            }
        }

        bool columns40 = (_registers[0x16] & 8) != 0;
        int windowStart = columns40 ? WindowLeft : WindowLeft + 7;
        int windowEnd = columns40 ? WindowLeft + 320 : WindowLeft + 311;
        pixels[..windowStart].Fill(borderColour);
        pixels[windowEnd..].Fill(borderColour);
    }

    private byte[] DrawFromMemory()
    {
        byte[] frame = new byte[_frame.Length];
        byte[] graphics = new byte[40];
        byte[] characters = new byte[40];
        byte[] colours = new byte[40];
        bool rows25 = (_registers[0x11] & 8) != 0;
        int top = rows25 ? 51 : 55;
        int bottom = rows25 ? 251 : 247;
        bool bitmap = (_registers[0x11] & 0x20) != 0;
        bool extended = (_registers[0x11] & 0x40) != 0;
        for (int row = 0; row < Height; row++)
        {
            int line = row + _firstLine;
            int y = line - 0x30 - YScroll;
            bool border = !DisplayEnabled || line < top || line >= bottom;
            if (!border)
            {
                bool shown = y is >= 0 and < 200;
                for (int column = 0; column < 40; column++)
                {
                    int vc = ((y >> 3) * 40) + column;
                    characters[column] = shown ? _memory.Fetch(ScreenAddress | vc) : (byte)0;
                    colours[column] = shown ? (byte)(_memory.FetchColour(vc) & 15) : (byte)0;
                    int address = !shown
                        ? 0x3FFF
                        : bitmap
                            ? ((_registers[0x18] & 0x08) << 10) | (vc << 3) | (y & 7)
                            : CharacterAddress | (characters[column] << 3) | (y & 7);

                    graphics[column] = _memory.Fetch(extended ? address & 0x39FF : address);
                }
            }

            DrawRow(frame.AsSpan(row * Width, Width), border, graphics, characters, colours);
        }

        return frame;
    }
}
