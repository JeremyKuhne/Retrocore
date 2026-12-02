// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  The 64's VIC-II (6567R8, 6567R56A or 6569): 40 × 25 characters or a 320 × 200 bitmap from 16K of memory, in 16
///  colours, eight sprites, raster and collision interrupts and a light pen, taking the bus from the processor on bad
///  lines and for the sprites' data.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="Tick"/> is one cycle, numbered from 1 as in Christian Bauer's VIC-II article, whose description
///   of the chip's counters this follows: VC, VCBASE, RC and VMLI, the display and idle states, and the bad line
///   condition (a line from <c>$30</c> to <c>$F7</c> whose low three bits are YSCROLL's, in a frame whose line
///   <c>$30</c> had DEN set). On a bad line BA falls for cycles 12-54, holding the processor at its next read, and
///   three cycles after BA falls the chip takes the bus for both halves of the cycle, to cycle 54, to read the
///   characters and their colours into the line buffer at VMLI from VC (the c-accesses); a c-access before then, when
///   the condition comes late in a line, reads <c>$FF</c> and light grey. In the first half of cycles 16-55 it reads
///   the graphics (the g-accesses); in display state they read the line buffer at VMLI and step VC and VMLI, and in
///   idle state they read <c>$3FFF</c> (<c>$39FF</c> with ECM). So the first g-access of a bad line that comes late
///   reads a slot no c-access has filled yet, which keeps what the last bad line left there, as on the chip. Cycles
///   11-15 refresh the DRAM, and the others read <c>$3FFF</c>.
///  </para>
///  <para>
///   Each sprite has a p-access, its pointer from the video matrix's last eight bytes, in the first half of its cycle
///   (cycle 58 for sprite 0, then every second cycle, wrapping into the next line for sprites 3-7), and while its DMA
///   is on three s-accesses of its data, in the second half of that cycle and both halves of the next; BA falls three
///   cycles before the p-access, and the chip has the bus for the s-accesses' second halves. DMA turns on in cycle 55
///   or 56 of a line whose low eight bits are the sprite's Y, with MCBASE cleared; in cycle 58 MC takes MCBASE and the
///   sprite shows from the next line; MCBASE advances by three in cycles 15 and 16 while the Y expansion flip-flop is
///   set (it toggles in cycle 55 while Y expansion is on), and at 63 the sprite's DMA stops. Bauer stops its display
///   there too, but that would cut the 21st line, fetched in the line before; here the display stops in cycle 58 of a
///   line without DMA, so a sprite shows on the 21 lines after its Y. The p-access cycles of the 6567s follow the
///   6569's, each wrapping at the line's end; that is provisional until the VICE test programs check it (phase C1e).
///  </para>
///  <para>
///   The raster counter reads the line, and in the first cycle of line 0 still the frame's last line. A raster
///   interrupt is raised when the line becomes the compare value, which is checked from cycle 1 (cycle 2 on line 0),
///   and also when the compare value is written to the line being drawn.
///  </para>
///  <para>
///   Each cycle draws its eight dots, at the chip's X coordinates: X is the frame's column less 8, and cycle c draws X
///   8 × c - 116 on, so the 40-column window starts at X <c>$18</c>, the fifth dot of cycle 17, where cycle 16's
///   g-access is drawn, moved right by XSCROLL. That is Bauer's X counter of the cycle before, as the processor's
///   writes reach the chip a cycle late: a write of CSEL in cycle 56, as demos make it, misses both right edges. Each
///   dot takes the registers as they are in its cycle. The 6569's line has 504 X coordinates and the 6567s' 512 (the
///   6567R8's 65 cycles repeat some), at which the sprites and the light pen wrap; that is provisional with the 6567s'
///   p-accesses. The main and vertical border flip-flops are compared at each dot as Bauer gives them: the right edge
///   (X 344, or 335 with 38 columns) sets the main one; at the left edge (24, or 31) the bottom line (251, or 247 with
///   24 rows) sets the vertical one, the top line (51, or 55) with DEN set clears it, and the main one clears unless
///   the vertical one is set; and in cycle 63 the bottom and top lines set and clear the vertical one again. So a CSEL
///   or RSEL written at the right time keeps a border open. Where the vertical one is set the graphics show the
///   background colour.
///  </para>
///  <para>
///   The graphics are standard, multicolour and extended colour text, and standard and multicolour bitmap; the invalid
///   modes draw black, though their dots still count as foreground for collisions. A sprite's 24 dots start at the X
///   its registers give (doubled with X expansion), in pairs in multicolour; a lower-numbered sprite shows over a
///   higher one, and a sprite whose priority bit is set shows only over the background (graphics dots that are 0, or 00
///   or 01 in pairs). A sprite's dots run on across the line's wrap. A sprite is drawn from the bytes it last fetched,
///   not a copy taken as its X comes, so on its Y line, from cycle 58 on (X 348, in the right border), it shows its new
///   bytes as its s-accesses come (sprite 0's from cycle 58, 1's from 60, 2's from 62), and older ones before them or,
///   for a sprite that fetches in the next line, all along; and the right part of its last line is cut; what the chip
///   shows there waits for the VICE programs (phase C1e). Two sprites' dots on one dot set both bits of <c>$D01E</c>,
///   also past the frame's columns, and a sprite's dot on a foreground dot sets its bit of <c>$D01F</c>; a read clears
///   either, and each raises its interrupt when a bit is set while it reads 0. A read sees the collisions of its
///   cycle's first four dots, and the read that clears a register loses the collisions of the last four and of the next
///   cycle, with their interrupts, as VICE's spritevssprite and spritecollisions programs measure.
///  </para>
///  <para>
///   A falling edge on the light pen's pin latches X / 2 and the line into <c>$D013</c> and <c>$D014</c> and raises
///   its interrupt, once a frame. The edge takes X at the start of its cycle.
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
    private readonly byte[] _characters = new byte[64];
    private readonly byte[] _colours = new byte[64];
    private readonly byte[] _graphics = new byte[40];
    private readonly byte[] _lineCharacters = new byte[40];
    private readonly byte[] _lineColours = new byte[40];
    private readonly int _firstLine;

    // The sprites, and for each cycle (from 1) the sprite whose p-access or second s-access it has, or -1, and the
    // sprites whose DMA holds BA low in it and whose s-accesses take its second half.
    private readonly VicIISprite[] _sprites = [new(), new(), new(), new(), new(), new(), new(), new()];
    private readonly int[] _pointerCycle;
    private readonly int[] _dataCycle;
    private readonly byte[] _spriteBusMask;
    private readonly byte[] _spriteDataMask;

    // The X coordinates in a line, at which they wrap: a sprite whose X is at or past it never shows.
    private readonly int _lineDots;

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
    private bool _mainBorder = true;
    private int _frameRow = -1;
    private int _busUnavailableCycles;
    private byte _lastFetch;
    private byte _spriteDma;
    private byte _spriteDisplay;
    private byte _spriteCollisions;
    private byte _dataCollisions;

    // The collision registers as a read sees them: as they stood after the first four of the cycle's eight dots, with
    // the collision interrupts' flags as they stood then.
    private byte _spriteCollisionsRead;
    private byte _dataCollisionsRead;
    private byte _collisionFlagsRead;

    // A read clears its register, losing the collisions of its cycle's last four dots and of the next cycle's, and
    // their interrupts.
    private bool _spriteCollisionsCleared;
    private bool _dataCollisionsCleared;
    private bool _lightPen = true;
    private bool _lightPenLatched;
    private byte _lightPenX;
    private byte _lightPenY;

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
            VicIIModel.Mos6567R8 => (65, 263, NtscCpuHertz, 41, 235),
            VicIIModel.Mos6567R56A => (64, 262, NtscCpuHertz, 41, 234),
            _ => (63, 312, PalCpuHertz, 16, 272)
        };

        _frame = new byte[Width * Height];
        _lineDots = model == VicIIModel.Mos6569 ? 504 : 512;
        _pointerCycle = new int[CyclesPerLine + 1];
        _dataCycle = new int[CyclesPerLine + 1];
        _spriteBusMask = new byte[CyclesPerLine + 1];
        _spriteDataMask = new byte[CyclesPerLine + 1];
        Array.Fill(_pointerCycle, -1);
        Array.Fill(_dataCycle, -1);
        for (int sprite = 0; sprite < 8; sprite++)
        {
            int pointer = ((57 + (2 * sprite)) % CyclesPerLine) + 1;
            _pointerCycle[pointer] = sprite;
            _dataCycle[LineCycle(pointer + 1)] = sprite;
            for (int offset = -3; offset <= 1; offset++)
            {
                _spriteBusMask[LineCycle(pointer + offset)] |= (byte)(1 << sprite);
            }

            _spriteDataMask[pointer] |= (byte)(1 << sprite);
            _spriteDataMask[LineCycle(pointer + 1)] |= (byte)(1 << sprite);
        }

        // The first tick runs line 0's first cycle.
        _line = LinesPerFrame - 1;
        _cycle = CyclesPerLine - 1;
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
    ///   Lines 16-287 of the PAL frame, and of the NTSC one line 41 to the last and lines 0-12, past the vertical
    ///   blank of lines 13-40.
    ///  </para>
    /// </remarks>
    public int Height { get; }

    /// <inheritdoc/>
    public int CyclesPerFrame => CyclesPerLine * LinesPerFrame;

    /// <summary>
    ///  Gets the times the beam has returned to the top since the chip was made, counting one on its first cycle, which
    ///  starts the first frame.
    /// </summary>
    public ulong Frames { get; private set; }

    /// <summary>
    ///  Gets the line of the cycle the chip last ran, which the processor's access in that cycle sees.
    /// </summary>
    public int Line => _line;

    /// <summary>
    ///  Gets the cycle the chip last ran, from 1.
    /// </summary>
    public int Cycle => _cycle + 1;

    /// <summary>
    ///  Gets whether BA is low in the cycle the chip last ran, so the processor stops at its next read.
    /// </summary>
    public bool BusUnavailable { get; private set; }

    /// <summary>
    ///  Gets whether the chip has the bus in both halves of the cycle it last ran, which it takes three cycles after BA
    ///  falls, so the processor's accesses do not reach memory.
    /// </summary>
    public bool ProcessorOffBus { get; private set; }

    /// <summary>
    ///  Gets whether an enabled interrupt's flag is set.
    /// </summary>
    public bool InterruptRequested => (_irqFlags & _irqMask) != 0;

    /// <summary>
    ///  Gets or sets the light pen's pin, high (true) unless a pen or the 64's keyboard pulls it low; a falling edge
    ///  latches the beam's position once a frame.
    /// </summary>
    public bool LightPen
    {
        get => _lightPen;
        set
        {
            if (_lightPen && !value && !_lightPenLatched)
            {
                _lightPenLatched = true;
                int x = ((8 * (_cycle + 1)) - 116 + _lineDots) % _lineDots;
                _lightPenX = (byte)(x >> 1);
                _lightPenY = (byte)_line;
                _irqFlags |= 8;
            }

            _lightPen = value;
        }
    }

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
    ///  Reads a register, clearing the collision registers as a read of them does.
    /// </summary>
    /// <param name="register">The register; the low six bits are decoded.</param>
    /// <returns>Its value.</returns>
    public byte Read(int register)
    {
        byte value = Peek(register);
        switch (register & 0x3F)
        {
            case 0x1E:
                _spriteCollisions = _spriteCollisionsRead = 0;
                _spriteCollisionsCleared = true;
                _irqFlags = (byte)((_irqFlags & ~4) | (_collisionFlagsRead & 4));
                break;
            case 0x1F:
                _dataCollisions = _dataCollisionsRead = 0;
                _dataCollisionsCleared = true;
                _irqFlags = (byte)((_irqFlags & ~2) | (_collisionFlagsRead & 2));
                break;
        }

        return value;
    }

    /// <summary>
    ///  Reads a register without side effects; the collision registers read as a read in this cycle would see them,
    ///  as they stood after its first four dots.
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
            0x13 => _lightPenX,
            0x14 => _lightPenY,
            0x1E => _spriteCollisionsRead,
            0x1F => _dataCollisionsRead,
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
            case 0x17:
                _registers[0x17] = value;

                // The Y expansion flip-flop is set while Y expansion is off.
                for (int sprite = 0; sprite < 8; sprite++)
                {
                    if ((value & (1 << sprite)) == 0)
                    {
                        _sprites[sprite].Expansion = true;
                    }
                }

                break;
            case 0x13 or 0x14 or 0x1E or 0x1F or >= 0x2F:
                break;
            default:
                _registers[register] = value;
                break;
        }
    }

    /// <summary>
    ///  Runs the next cycle: its BA and AEC, the chip's reads in both halves, its counters, and the drawing of its
    ///  eight dots. The machine runs it before the processor's half of the cycle, which sees its BA, its first half's
    ///  fetch on an open bus, and its registers; the processor's writes reach the chip from the next cycle.
    /// </summary>
    public void Tick()
    {
        if (++_cycle == CyclesPerLine)
        {
            _cycle = 0;
            if (++_line == LinesPerFrame)
            {
                _line = 0;
                Frames++;
            }
        }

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

        UpdateSprites(cycle);

        // BA falls for the processor at once; the chip takes the bus three cycles later on a bad line, and for a
        // sprite's s-accesses, which BA has been low for three cycles before.
        bool spriteBus = (_spriteDma & _spriteBusMask[cycle]) != 0;
        BusUnavailable = (badLine && cycle is >= 12 and <= 54) || spriteBus;
        _busUnavailableCycles = BusUnavailable ? _busUnavailableCycles + 1 : 0;
        ProcessorOffBus = (badLine && cycle is >= 15 and <= 54 && _busUnavailableCycles > 3)
            || (_spriteDma & _spriteDataMask[cycle]) != 0;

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

        // The first half: a g-access, a sprite's p-access or s-access, a refresh, or an idle read.
        if (cycle is >= 16 and <= 55)
        {
            ReadGraphics(cycle - 16);
        }
        else if (_pointerCycle[cycle] is int pointer and >= 0)
        {
            VicIISprite sprite = _sprites[pointer];
            sprite.Pointer = _lastFetch = _memory.Fetch(ScreenAddress | 0x3F8 | pointer);
        }
        else if (_dataCycle[cycle] is int data and >= 0 && (_spriteDma & (1 << data)) != 0)
        {
            _lastFetch = ReadSprite(_sprites[data], 8);
        }
        else if (cycle is >= 11 and <= 15)
        {
            _lastFetch = _memory.Fetch(0x3F00 | _refresh--);
        }
        else
        {
            _lastFetch = _memory.Fetch(0x3FFF);
        }

        // The second half: on a bad line, a c-access into the line buffer at VMLI, from VC. Until the chip has the bus
        // it reads $FF, and light grey from colour RAM's lines. A sprite's s-accesses take the second halves of its
        // p-access's cycle and the next.
        if (badLine && cycle is >= 15 and <= 54)
        {
            _characters[_vmli] = ProcessorOffBus ? _memory.Fetch(ScreenAddress | _vc) : (byte)0xFF;
            _colours[_vmli] = ProcessorOffBus ? (byte)(_memory.FetchColour(_vc) & 0x0F) : (byte)0x0F;
        }
        else if (_pointerCycle[cycle] is int first and >= 0 && (_spriteDma & (1 << first)) != 0)
        {
            ReadSprite(_sprites[first], 16);
        }
        else if (_dataCycle[cycle] is int last and >= 0 && (_spriteDma & (1 << last)) != 0)
        {
            ReadSprite(_sprites[last], 0);
        }

        DrawCycle(cycle);
        _spriteCollisionsCleared = _dataCollisionsCleared = false;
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
            CompareVerticalBorder();
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A scanned frame is the dots as the chip drew them. Otherwise the frame is drawn from memory and the
    ///   registers as they are now, as the chip would draw an undisturbed frame, without the sprites.
    ///  </para>
    /// </remarks>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);

        if (!scanned)
        {
            DrawFromMemory(pixels);
            return;
        }

        ExpandRow(_frame, pixels);
    }

    private static void ExpandRow(ReadOnlySpan<byte> frame, Span<byte> pixels)
    {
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

    private int LineCycle(int cycle) => ((cycle - 1 + CyclesPerLine) % CyclesPerLine) + 1;

    private void StartLine()
    {
        if (_line == 0)
        {
            _vcBase = 0;
            _refresh = 0xFF;
            _lightPenLatched = false;
        }

        int row = (_line - _firstLine + LinesPerFrame) % LinesPerFrame;
        _frameRow = row < Height ? row * Width : -1;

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

    // In cycle 63, the bottom line sets the vertical border flip-flop and the top one with DEN set clears it.
    private void CompareVerticalBorder()
    {
        bool rows25 = (_registers[0x11] & 8) != 0;
        if (_line == (rows25 ? 251 : 247))
        {
            _verticalBorder = true;
        }
        else if (_line == (rows25 ? 51 : 55) && DisplayEnabled)
        {
            _verticalBorder = false;
        }
    }

    // The sprites' rules for the cycles that have them: in 55 the Y expansion flip-flops toggle, in 55 and 56 a sprite
    // whose Y matches turns its DMA on, in 58 MC takes MCBASE and a sprite with DMA whose Y matches shows from the next
    // line while one without DMA stops showing, and in 15 and 16 MCBASE advances, stopping the DMA at 63.
    private void UpdateSprites(int cycle)
    {
        if (cycle is not (15 or 16 or 55 or 56 or 58))
        {
            return;
        }

        byte enabled = _registers[0x15];
        byte expanded = _registers[0x17];
        for (int index = 0; index < 8; index++)
        {
            VicIISprite sprite = _sprites[index];
            int bit = 1 << index;
            bool matches = _registers[1 + (2 * index)] == (byte)_line;
            switch (cycle)
            {
                case 15:
                    if ((_spriteDma & bit) != 0 && sprite.Expansion)
                    {
                        sprite.CounterBase = (sprite.CounterBase + 2) & 63;
                    }

                    break;
                case 16:
                    if ((_spriteDma & bit) != 0)
                    {
                        if (sprite.Expansion)
                        {
                            sprite.CounterBase = (sprite.CounterBase + 1) & 63;
                        }

                        if (sprite.CounterBase == 63)
                        {
                            _spriteDma &= (byte)~bit;
                        }
                    }

                    break;
                case 55 or 56:
                    if (cycle == 55 && (expanded & bit) != 0)
                    {
                        sprite.Expansion = !sprite.Expansion;
                    }

                    if ((enabled & bit) != 0 && matches && (_spriteDma & bit) == 0)
                    {
                        _spriteDma |= (byte)bit;
                        sprite.CounterBase = 0;
                        if ((expanded & bit) != 0)
                        {
                            sprite.Expansion = false;
                        }
                    }

                    break;
                default:
                    sprite.Counter = sprite.CounterBase;
                    if ((_spriteDma & bit) == 0)
                    {
                        _spriteDisplay &= (byte)~bit;
                    }
                    else if (matches)
                    {
                        _spriteDisplay |= (byte)bit;
                    }

                    break;
            }
        }
    }

    // An s-access: the byte at MC of the sprite's 63, into the dots at the shift given, stepping MC.
    private byte ReadSprite(VicIISprite sprite, int shift)
    {
        byte value = _memory.Fetch((sprite.Pointer << 6) | sprite.Counter);
        sprite.Data = (sprite.Data & ~(0xFF << shift)) | (value << shift);
        sprite.Counter = (sprite.Counter + 1) & 63;
        return value;
    }

    // A g-access, whose byte the sequencer draws at this cycle's column whatever VMLI is; in display state it reads
    // the line buffer at VMLI and steps VC and VMLI.
    private void ReadGraphics(int column)
    {
        byte mode = _registers[0x11];
        bool extended = (mode & 0x40) != 0;
        if (!_display)
        {
            _lineCharacters[column] = 0;
            _lineColours[column] = 0;
            _graphics[column] = _lastFetch = _memory.Fetch(extended ? 0x39FF : 0x3FFF);
        }
        else
        {
            byte character = _characters[_vmli];
            int address = (mode & 0x20) != 0
                ? ((_registers[0x18] & 0x08) << 10) | ((_vc & 0x3FF) << 3) | _rc
                : CharacterAddress | (character << 3) | _rc;

            if (extended)
            {
                address &= 0x39FF;
            }

            _lineCharacters[column] = character;
            _lineColours[column] = _colours[_vmli];
            _graphics[column] = _lastFetch = _memory.Fetch(address);
            _vc = (_vc + 1) & 0x3FF;
            _vmli = (_vmli + 1) & 63;
        }
    }

    // Draws the cycle's eight dots, frame columns 8 × cycle - 108 on, X 8 × cycle - 116 on; a dot whose column is
    // outside the frame's runs only the sprites' collisions.
    private void DrawCycle(int cycle)
    {
        _spriteCollisionsRead = _spriteCollisions;
        _dataCollisionsRead = _dataCollisions;
        _collisionFlagsRead = (byte)(_irqFlags & 6);
        int start = (8 * cycle) - 108;
        bool inFrame = start > -8 && start < Width;
        if (!inFrame && _spriteDisplay == 0)
        {
            return;
        }

        bool rows25 = (_registers[0x11] & 8) != 0;
        int top = rows25 ? 51 : 55;
        int bottom = rows25 ? 251 : 247;
        bool columns40 = (_registers[0x16] & 8) != 0;
        int left = columns40 ? 24 : 31;
        int right = columns40 ? 344 : 335;
        byte borderColour = (byte)(_registers[0x20] & 15);
        byte background = (byte)(_registers[0x21] & 15);
        int scroll = _registers[0x16] & 7;
        int mode = ((_registers[0x11] >> 4) & 6) | ((_registers[0x16] >> 4) & 1);
        int near = SpritesNear((8 * cycle) - 116);
        for (int dot = 0; dot < 8; dot++)
        {
            // A read in this cycle sees the collisions of its first four dots, not the last four, and their
            // interrupts' flags as they stood then, as VICE's spritevssprite program measures.
            if (dot == 4)
            {
                _spriteCollisionsRead = _spriteCollisions;
                _dataCollisionsRead = _dataCollisions;
                _collisionFlagsRead = (byte)(_irqFlags & 6);
            }

            int x = start + dot;
            int dotX = x - 8;

            // Outside the frame's columns no dot is drawn and no border edge falls, but the sprites still collide.
            if (x < 0 || x >= Width)
            {
                if (near != 0)
                {
                    SpriteDot(Wrap(dotX), foreground: false, near);
                }

                continue;
            }

            if (dotX == right)
            {
                _mainBorder = true;
            }

            if (dotX == left)
            {
                if (_line == bottom)
                {
                    _verticalBorder = true;
                }
                else if (_line == top && DisplayEnabled)
                {
                    _verticalBorder = false;
                }

                if (!_verticalBorder)
                {
                    _mainBorder = false;
                }
            }

            (byte colour, bool foreground) = _verticalBorder
                ? (background, false)
                : GraphicsDot(dotX - 24 - scroll, mode, background);

            if (near != 0)
            {
                (int spriteColour, int behind) = SpriteDot(Wrap(dotX), foreground, near);
                if (spriteColour >= 0 && (behind == 0 || !foreground))
                {
                    colour = (byte)spriteColour;
                }
            }

            if (_frameRow >= 0)
            {
                _frame[_frameRow + x] = _mainBorder ? borderColour : colour;
            }
        }
    }

    // An X from the cycle's arithmetic, which runs from -108 to 411, onto the line.
    private int Wrap(int x) => x < 0 ? x + _lineDots : x >= _lineDots ? x - _lineDots : x;

    // The sprites shown on this line whose dots reach any of the eight from X: a sprite's offset from its X, taken
    // round the line's wrap, is below its width at one of them. Only these need looking at, dot by dot.
    private int SpritesNear(int x)
    {
        int near = 0;
        int shown = _spriteDisplay;
        while (shown != 0)
        {
            int index = BitOperations.TrailingZeroCount(shown);
            int bit = 1 << index;
            shown &= shown - 1;
            int spriteX = _registers[2 * index] | ((_registers[0x10] & bit) != 0 ? 0x100 : 0);
            if (spriteX >= _lineDots)
            {
                continue;
            }

            int width = (_registers[0x1D] & bit) != 0 ? 48 : 24;
            int offset = ((x - spriteX) % _lineDots + _lineDots) % _lineDots;
            if (offset < width || offset > _lineDots - 8)
            {
                near |= bit;
            }
        }

        return near;
    }

    // The graphics' dot at a column of the window, and whether it is foreground, which sprites behind the graphics
    // hide behind and which collides with sprites.
    private (byte Colour, bool Foreground) GraphicsDot(int dot, int mode, byte background)
    {
        if (dot is < 0 or >= 320)
        {
            return (mode > 4 ? (byte)0 : background, false);
        }

        int column = dot >> 3;
        int shift = 7 - (dot & 7);
        byte data = _graphics[column];
        byte character = _lineCharacters[column];
        byte colour = _lineColours[column];
        bool bit = ((data >> shift) & 1) != 0;
        int pair = (data >> (shift & 6)) & 3;
        bool multicolourText = (mode & 1) != 0 && (mode & 2) == 0 && (colour & 8) != 0;
        bool pairs = multicolourText || (mode & 3) == 3;
        bool foreground = pairs ? pair >= 2 : bit;
        byte shown = mode switch
        {
            0 => bit ? colour : background,
            1 => !multicolourText
                ? bit ? (byte)(colour & 7) : background
                : pair switch
                {
                    0 => background,
                    1 => (byte)(_registers[0x22] & 15),
                    2 => (byte)(_registers[0x23] & 15),
                    _ => (byte)(colour & 7)
                },
            2 => bit ? (byte)(character >> 4) : (byte)(character & 15),
            3 => pair switch
            {
                0 => background,
                1 => (byte)(character >> 4),
                2 => (byte)(character & 15),
                _ => colour
            },
            4 => bit ? colour : (byte)(_registers[0x21 + (character >> 6)] & 15),
            _ => 0
        };

        return (shown, foreground);
    }

    // The highest-priority sprite's colour at X, or -1, and its priority bit; records the collisions there.
    private (int Colour, int Behind) SpriteDot(int x, bool foreground, int near)
    {
        int colour = -1;
        int behind = 0;
        int hits = 0;
        for (int index = 7; index >= 0; index--)
        {
            int bit = 1 << index;
            if ((near & bit) == 0)
            {
                continue;
            }

            int spriteX = _registers[2 * index] | ((_registers[0x10] & bit) != 0 ? 0x100 : 0);
            // The sprite's dots run on across the line's wrap, as the chip's shift register does.
            int offset = x - spriteX;
            if (offset < 0)
            {
                offset += _lineDots;
            }

            if (spriteX >= _lineDots)
            {
                continue;
            }

            if ((_registers[0x1D] & bit) != 0)
            {
                offset >>= 1;
            }

            if (offset >= 24)
            {
                continue;
            }

            int data = _sprites[index].Data;
            int dotColour;
            if ((_registers[0x1C] & bit) != 0)
            {
                dotColour = ((data >> (22 - (offset & ~1))) & 3) switch
                {
                    0 => -1,
                    1 => _registers[0x25] & 15,
                    2 => _registers[0x27 + index] & 15,
                    _ => _registers[0x26] & 15
                };
            }
            else
            {
                dotColour = ((data >> (23 - offset)) & 1) != 0 ? _registers[0x27 + index] & 15 : -1;
            }

            if (dotColour < 0)
            {
                continue;
            }

            hits |= bit;
            colour = dotColour;
            behind = _registers[0x1B] & bit;
        }

        if ((hits & (hits - 1)) != 0 && !_spriteCollisionsCleared)
        {
            if (_spriteCollisions == 0)
            {
                _irqFlags |= 4;
            }

            _spriteCollisions |= (byte)hits;
        }

        if (hits != 0 && foreground && !_dataCollisionsCleared)
        {
            if (_dataCollisions == 0)
            {
                _irqFlags |= 2;
            }

            _dataCollisions |= (byte)hits;
        }

        return (colour, behind);
    }

    private void DrawRow(
        Span<byte> pixels,
        bool border,
        ReadOnlySpan<byte> graphics,
        ReadOnlySpan<byte> characters,
        ReadOnlySpan<byte> colours)
    {
        byte borderColour = (byte)(_registers[0x20] & 15);
        if (border)
        {
            pixels.Fill(borderColour);
            return;
        }

        byte background = (byte)(_registers[0x21] & 15);
        int scroll = _registers[0x16] & 7;
        int mode = ((_registers[0x11] >> 4) & 6) | ((_registers[0x16] >> 4) & 1);
        pixels.Slice(WindowLeft, scroll).Fill(mode > 4 ? (byte)0 : background);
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

    private void DrawFromMemory(Span<byte> pixels)
    {
        Span<byte> frameRow = stackalloc byte[Width];
        Span<byte> graphics = stackalloc byte[40];
        Span<byte> characters = stackalloc byte[40];
        Span<byte> colours = stackalloc byte[40];
        bool rows25 = (_registers[0x11] & 8) != 0;
        int top = rows25 ? 51 : 55;
        int bottom = rows25 ? 251 : 247;
        bool bitmap = (_registers[0x11] & 0x20) != 0;
        bool extended = (_registers[0x11] & 0x40) != 0;
        for (int row = 0; row < Height; row++)
        {
            int line = (row + _firstLine) % LinesPerFrame;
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

            DrawRow(frameRow, border, graphics, characters, colours);
            ExpandRow(frameRow, pixels.Slice(row * Width * 4, Width * 4));
        }
    }
}
