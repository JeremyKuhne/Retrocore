// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Numerics;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  The 64's VIC-II (6567R8, 6567R56A or 6569): 40 × 25 characters or a 320 × 200 bitmap from 16K of memory, in 16
///  colours, eight sprites, raster and collision interrupts and a light pen, taking the bus from the processor on bad
///  lines and for the sprites' data.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="Tick"/> is one cycle, numbered from 1 as in Christian Bauer's VIC-II article, whose description of
///   the chip's counters this follows: VC, VCBASE, RC and VMLI, the display and idle states, and the bad line condition
///   (a line from <c>$30</c> to <c>$F7</c> whose low three bits are YSCROLL's, in a frame whose line <c>$30</c>, or the
///   first cycle of line <c>$31</c>, had DEN set). On a bad line BA falls for cycles 12-54, holding the processor at
///   its next read, and three cycles after BA falls the chip takes the bus for both halves of the cycle, to cycle 54,
///   to read the characters and their colours into the line buffer at VMLI from VC (the c-accesses); a c-access before
///   then, when the condition comes late in a line, reads <c>$FF</c>, and its colour from the processor's side of the
///   bus, the low four bits of the byte of RAM at the processor's program counter, as VICE's colorfetchbug, flibug and
///   fldscroll programs measure. In the first half of cycles 16-55 it reads the graphics (the g-accesses); in display
///   state they read the line buffer at VMLI and step VC and VMLI, and in idle state they read <c>$3FFF</c>
///   (<c>$39FF</c> with ECM). The condition turns display state on after its cycle's g-access, so in idle state a bad
///   line that comes late leaves its first cycle's g-access idle, as VICE's dmadelay programs measure, and that
///   g-access reads <c>$38FF</c>, as its vsp-tester measures on the 6569 and 6567R8; in display state, as FLI makes it,
///   that g-access reads a slot no c-access has filled yet, which keeps what the last bad line left there, as on the
///   chip. Cycles 11-15 refresh the DRAM, and the others read <c>$3FFF</c>.
///  </para>
///  <para>
///   Each sprite has a p-access, its pointer from the video matrix's last eight bytes, in the first half of its cycle
///   (cycle 58 for sprite 0, then every second cycle, wrapping into the next line for sprites 3-7), and while its DMA
///   is on three s-accesses of its data, in the second half of that cycle and both halves of the next; BA falls three
///   cycles before the p-access, and the chip has the bus for the s-accesses' second halves once BA has been low for
///   three cycles. Before then, and without DMA, a second half latches the chip's data bus, <c>$FF</c> unless the
///   processor reads or writes a register in that cycle, and without DMA the first half reads <c>$3FFF</c>; so a sprite
///   started before its first fetch shows <c>$FF</c>, the idle byte and <c>$FF</c>, and one whose DMA turns on late
///   shows <c>$FF</c> first, as VICE's spritegap, spriteenable and fuxxortest programs show. DMA turns on in cycle 55
///   or 56 of a line whose low eight bits are the sprite's Y (and the sprite enabled), with MCBASE cleared and the Y
///   expansion flip-flop set; the flip-flop toggles in cycle 56 while DMA and Y expansion are on; in cycle 58 MC takes
///   MCBASE and the sprite shows from the next line; and in cycle 16 MCBASE takes MC while the flip-flop is set, the
///   DMA stopping at 63. Clearing Y expansion in cycle 15 crunches the sprite (see <c>Write</c>). Bauer stops the
///   display at 63 too, but that would cut the 21st line, fetched in the line before; here the display stops in cycle
///   58 of a line without DMA, so a sprite shows on the 21 lines after its Y. Those are the 6569's cycles: the 6567s'
///   p- and s-accesses, their BA and the DMA check come a cycle later, each wrapping at the line's end, and the
///   6567R8's display check too, in cycle 59, as VICE's spritesteal and spritex programs measure.
///  </para>
///  <para>
///   The raster counter reads the line, and in the first cycle of line 0 still the frame's last line. It is compared
///   with the compare value once a cycle, before the processor's access, and a raster interrupt is raised as they start
///   to match: in the compare line's first cycle (the second of line 0), or in the cycle after the line being drawn is
///   written as the compare value, while that line lasts. So a compare value written as the next line in a line's last
///   cycle never stops matching and raises none, as VICE's rasterirq_hold measures.
///  </para>
///  <para>
///   Each cycle draws its eight dots, at the chip's X coordinates: X is the frame's column less 8, and cycle c draws X
///   8 × c - 116 on, so the 40-column window starts at X <c>$18</c>, the fifth dot of cycle 17, where cycle 16's
///   g-access is drawn, moved right by XSCROLL. That is Bauer's X counter of the cycle before, as the processor's
///   writes reach the chip a cycle late: a write of CSEL in cycle 56, as demos make it, misses both right edges. Each
///   dot takes the registers as they are in its cycle, but for the graphics and sprite sequencers', below, and the
///   colour registers (<c>$D020-$D02E</c>), which a cycle's last three dots take as the processor's write in that cycle
///   leaves them, so a colour written shows three dots before the cycle that sees it, as VICE's colorsplit, screenpos
///   and rmwtest programs measure. The 6569's line has 504 X coordinates and the 6567s' 512 (the 6567R8's 65 cycles
///   repeat some), at which the sprites and the light pen wrap. The main border flip-flop is compared at each dot as
///   Bauer gives it: the right edge (X 344, or 335 with 38 columns) sets it, and the left edge (24, or 31) clears it
///   unless the vertical one is set. The vertical one is compared in every cycle, after its dots, as VICE has it: the
///   top line (51, or 55) with DEN set clears it at once, while the bottom line (251, or 247 with 24 rows) sets it only
///   at the end of a line's first cycle, or at the left edge, where the bottom line is compared again. So a CSEL or
///   RSEL written at the right time keeps a border open, and a DEN set in any cycle of the top line opens it. Where the
///   vertical one is set the graphics sequencer takes 0s, below.
///  </para>
///  <para>
///   The graphics are standard, multicolour and extended colour text, and standard and multicolour bitmap; the invalid
///   modes draw black, though their dots still count as foreground for collisions. A sequencer draws them, a shift
///   register that loads each g-access at the dot XSCROLL gives and takes the mode bits in steps, so a mode written
///   mid-line changes over a few dots, as VICE's videomode programs measure (<c>GraphicsDot</c> gives the dots);
///   outside the window and under the vertical border it takes 0s with the matrix and colour bytes it last took. A
///   sprite is a shift register, which its s-access cycle loads with the three bytes it fetched: on a line it shows,
///   the beam reaching its X starts it, and it shows its top bit (a pair in multicolour, doubled with X expansion) at
///   each dot, moving on, until it is empty, whatever X becomes, across the line's wrap too. So a sprite moved after
///   its dots went out shows nothing more until its next fetch, and shows the next line's bytes if started after it.
///   Its fetch halts it from its p-access to its s-access cycle, as the chip counts cycles, from four dots into ours
///   (<c>SpriteEvents</c> gives the dots), still showing its dot, unmoved, until it stops showing in the s-access
///   cycle: a sprite whose X falls there does not start. A sprite starts only on the line its display is on, which the
///   sprite sequencer takes from the fifth dot of the chip's display check cycle. A lower-numbered sprite shows over a
///   higher one, and a sprite whose priority bit is set shows only over the background (graphics dots that are 0, or 00
///   or 01 in pairs). The sprite sequencer takes the processor's writes in the next cycle, and the 6567s fetch the
///   sprites a cycle later than the 6569, as VICE's spritex, spritegap, spritesteal and spritesplit programs measure
///   (<c>SpriteEvents</c> gives the dots). Two sprites' dots on one dot set both bits of <c>$D01E</c>, also past the
///   frame's columns, and a sprite's dot on a foreground dot sets its bit of <c>$D01F</c>; a read clears either, and
///   each raises its interrupt when a bit is set while it reads 0. A read sees the collisions of its cycle's first four
///   dots, and the read that clears a register loses the collisions of the last four and of the next cycle, with their
///   interrupts, as VICE's spritevssprite and spritecollisions programs measure. The last four's interrupts come in the
///   next cycle, as its irq-ack-vicii program has it.
///  </para>
///  <para>
///   A falling edge on the light pen's pin latches X / 2 and the line into <c>$D013</c> and <c>$D014</c> and raises
///   its interrupt, once a frame, in the cycle after the edge (see <c>UpdateLightPen</c>); a pin held low latches
///   again at the frame's start.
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

    // A dot's colour as the drawing gives it: 0-15 a colour, or from here a colour register's address, which the dot
    // shows as it is when the dot's colour is taken.
    private const byte BorderColour = 0x20;
    private const byte Background = 0x21;

    // Philip "Pepto" Timmermann's measured colours.
    private static readonly uint[] s_palette =
    [
        0x000000, 0xFFFFFF, 0x68372B, 0x70A4B2, 0x6F3D86, 0x588D43, 0x352879, 0xB8C76F,
        0x6F4F25, 0x433900, 0x9A6759, 0x444444, 0x6C6C6C, 0x9AD284, 0x6C5EB5, 0x959595
    ];

    // The same as RGBA, each colour's four bytes one value in the order they are in memory.
    private static readonly uint[] s_rgbaPalette = [.. s_palette.Select(static rgb =>
    {
        uint rgba = (rgb << 8) | 0xFF;
        return BitConverter.IsLittleEndian ? BinaryPrimitives.ReverseEndianness(rgba) : rgba;
    })];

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
    private readonly int _spriteShift;
    private readonly int _displayCycle;
    private readonly int[] _dataCycle;
    private readonly byte[] _spriteBusMask;
    private readonly byte[] _spriteDataMask;

    // The X coordinates in a line, at which they wrap: a sprite whose X is at or past it never shows.
    private readonly int _lineDots;

    private int _line;
    private int _cycle;

    // Whether the next cycles can be run by TickSteady: up to LastSteadyCycle, a register's access, the light pen or a setting.
    private bool _steady;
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

    // What the vertical border flip-flop takes at the end of each line's first cycle and at its left edge: set by the
    // bottom line.
    private bool _verticalBorderNext = true;
    private bool _mainBorder = true;
    private int _frameRow = -1;
    private int _busUnavailableCycles;

    // The cycle and the line in which a sprite's DMA was last turned on.
    private int _spriteStartCycle = -1;
    private int _spriteStartLine;
    private int _spritesStarted;
    private byte _lastFetch;
    private byte _spriteDma;
    private byte _spriteDisplay;
    private byte _spriteCollisions;
    private byte _dataCollisions;

    // The sprite sequencer: the sprites whose dots are going out, those halted by their fetches, those waiting for
    // their X, the X expansion and multicolour flip-flops, and the priority, X expansion and multicolour bits as it
    // has taken them.
    private byte _spriteActive;
    private byte _spriteHalt;
    private byte _spritePending;
    private byte _spriteExpandFlops;
    private byte _spriteMulticolourFlops;
    private byte _spritePriority;
    private byte _spriteExpand;
    private byte _spriteMulticolour;

    // The sprite (times 32) and shift of an s-access in the last cycle's second half that latched the bus, or -1, and
    // the chip's data bus in the processor's half of the cycle: $FF, or the byte of a register access.
    private int _spriteLatch = -1;
    private byte _registerBus = 0xFF;

    // Whether the last cycle began as one of a bad line, whatever the processor has written since.
    private bool _badLine;

    // Whether a sprite's X was written since the sequencer last took them.
    private bool _spriteXWritten = true;

    // The collision registers as a read sees them: as they stood after the first four of the cycle's eight dots.
    private byte _spriteCollisionsRead;
    private byte _dataCollisionsRead;

    // The collision interrupts waiting to be raised: those of a cycle's first four dots are raised after the fourth,
    // and those of its last four in the next cycle, as VICE's irq-ack-vicii program has it.
    private byte _collisionFlagsLate;

    // A read clears its register, losing the collisions of its cycle's last four dots and of the next cycle's, and
    // their interrupts.
    private bool _spriteCollisionsCleared;
    private bool _dataCollisionsCleared;
    private bool _lightPen = true;
    private bool _lightPenLatched;
    private bool _lightPenEdge;
    private byte _lightPenX;
    private byte _lightPenY;

    // The graphics sequencer: its shift register and the matrix and colour bytes it was loaded with, the multicolour
    // flip-flop and the pixel it holds; the next load and where it falls; and the mode bits as it has taken them (ECM
    // 4, BMM 2), and MCM as the colours and as the pixels take it.
    private byte _shifter;
    private byte _shifterCharacter;
    private byte _shifterColour;
    private bool _pairFlop;
    private int _pixel;
    private byte _nextGraphics;
    private byte _nextCharacter;
    private byte _nextColour;
    private int _nextScroll;
    private int _loadCycle = -1;
    private int _loadDot;
    private int _graphicsMode;
    private bool _multicolourColours;
    private bool _multicolourPixels;

    // The colours of the four pixel values, a byte each, for the mode, matrix byte and colour byte in the key, which
    // change at most a few times a cycle where the pixel changes every dot.
    private uint _pixelColours;
    private int _pixelColoursKey = -1;

    // The same with the colour registers' colours, which a write to one makes them take again.
    private uint _shownColours;

    // $D011 as the last cycle had it: a g-access takes BMM set at once and cleared a cycle late, and ECM's clearing a
    // cycle late too in the cycle BMM sets.
    private byte _lastMode;

    // The frame's indexes of the last cycle's last three dots, or -1, and their colours as the drawing gave them: a
    // processor's write to a colour register in that cycle takes their registers again, until the next cycle's drawing
    // forgets them.
    private readonly int[] _lateDots = [-1, -1, -1];
    private readonly byte[] _lateColours = new byte[3];
    private bool _hasLateDots;

    // For a cycle drawn as a span instead, the frame's index of its first dot, or -1, its dots' pixel values, a byte
    // each, and the colours of the four values from the last load on and before it.
    private int _lateSpan = -1;
    private ulong _latePixels;
    private int _lateFrom;
    private uint _lateCodes;
    private uint _lateCodesBefore;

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
        // The 6567s fetch the sprites a cycle later than the 6569, and check their DMA a cycle later; the 6567R8 also
        // checks their display a cycle later, the 6567R56A not, as VICE's chip tables give them.
        _spriteShift = model == VicIIModel.Mos6569 ? 0 : 1;
        _displayCycle = model == VicIIModel.Mos6567R8 ? 59 : 58;
        _pointerCycle = new int[CyclesPerLine + 1];
        _dataCycle = new int[CyclesPerLine + 1];
        _spriteBusMask = new byte[CyclesPerLine + 1];
        _spriteDataMask = new byte[CyclesPerLine + 1];
        Array.Fill(_pointerCycle, -1);
        Array.Fill(_dataCycle, -1);
        for (int sprite = 0; sprite < 8; sprite++)
        {
            int pointer = ((57 + _spriteShift + (2 * sprite)) % CyclesPerLine) + 1;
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
    ///  Gets the line the raster interrupt compares against, which writes to <c>$D012</c> and bit 7 of <c>$D011</c>
    ///  set, and which reading them does not show.
    /// </summary>
    public int RasterCompare => _rasterCompare;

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
    ///  Gets the cycles BA has been low for as another DMA device in the expansion port sees it, the one the chip last
    ///  ran included: BA falls too late in a cycle to be seen there when it falls for a sprite whose DMA the chip
    ///  turned on in that cycle, as VICE's <c>reutiming2</c> programs measured with a RAM expansion unit.
    /// </summary>
    public int BusRequestCycles
    {
        get
        {
            bool starting = _busUnavailableCycles == 1 && _spriteStartCycle == _cycle && _spriteStartLine == _line;
            int others = _spriteDma & ~_spritesStarted & _spriteBusMask[_cycle + 1];
            return starting && others == 0 ? 0 : _busUnavailableCycles;
        }
    }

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
            if (_lightPen && !value)
            {
                _lightPenEdge = true;
                _steady = false;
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
        byte value = _registerBus = Peek(register);
        _steady = false;
        switch (register & 0x3F)
        {
            case 0x1E:
                _spriteCollisions = _spriteCollisionsRead = 0;
                _spriteCollisionsCleared = true;
                _collisionFlagsLate &= 2;
                break;
            case 0x1F:
                _dataCollisions = _dataCollisionsRead = 0;
                _dataCollisionsCleared = true;
                _collisionFlagsLate &= 4;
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
        _registerBus = value;
        _steady = false;
        register &= 0x3F;
        switch (register)
        {
            case 0x11:
                _registers[0x11] = value;
                _rasterCompare = (_rasterCompare & 0xFF) | ((value & 0x80) << 1);
                break;
            case 0x12:
                _rasterCompare = (_rasterCompare & 0x100) | value;
                break;
            case 0x19:
                _irqFlags &= (byte)(~value & 0x0F);
                break;
            case 0x1A:
                _irqMask = (byte)(value & 0x0F);
                break;
            case 0x17:
                _registers[0x17] = value;

                // The Y expansion flip-flop is set while Y expansion is off. Clearing it in cycle 15, between the line's
                // s-accesses and MCBASE taking MC in cycle 16, crunches the sprite: MC becomes a mix of MC and MCBASE,
                // their AND in bits 1, 3 and 5 and their OR in bits 0, 2 and 4, as VICE's spritecrunch programs show.
                for (int index = 0; index < 8; index++)
                {
                    VicIISprite sprite = _sprites[index];
                    if ((value & (1 << index)) == 0 && !sprite.Expansion)
                    {
                        if (_cycle == 14)
                        {
                            sprite.Counter = (0x2A & sprite.CounterBase & sprite.Counter)
                                | (0x15 & (sprite.CounterBase | sprite.Counter));
                        }

                        sprite.Expansion = true;
                    }
                }

                break;
            case 0x13 or 0x14 or 0x1E or 0x1F or >= 0x2F:
                break;
            default:
                _registers[register] = value;
                _spriteXWritten |= register == 0x10 || (register < 0x10 && (register & 1) == 0);
                if (register >= BorderColour)
                {
                    _pixelColoursKey = -1;
                    ColourLateDots();
                }

                break;
        }
    }

    /// <summary>
    ///  Gets or sets whether a cycle with no sprite active, waiting or about to start, all its dots inside the frame, no
    ///  border edge among them and a settled mode is drawn as a span of the graphics sequencer's dots alone, rather
    ///  than by the dot loop, and the window's steady cycles take their short path; tests turn it off to compare.
    /// </summary>
    internal bool DrawsSpans
    {
        get;
        set
        {
            field = value;
            _steady = false;
        }
    } = true;

    /// <summary>
    ///  Gets or sets whether the chip leaves the bus to the processor, as the 128's VIC-IIe does in 2 MHz mode (the
    ///  guide's chapter 16, "2 MHz operation": the VIC is disabled as a video processor and only refreshes the DRAM):
    ///  BA stays high and the chip never takes the bus, so its g-accesses and its c-accesses' colours are what the
    ///  processor has on it (<see cref="TakeFirstHalf"/> and <see cref="TakeSecondHalf"/>). The screen "becomes a
    ///  colorful pattern of rapidly flashing squares" (<em>Mapping</em>'s <c>$D030</c>), so programs blank it first,
    ///  but one that times its accesses draws with them, as the photographs of real 128s that come with VICE's 2mhztest
    ///  program show.
    /// </summary>
    internal bool ReleasesBus
    {
        get;
        set
        {
            field = value;
            _steady = false;
        }
    }

    /// <summary>
    ///  Gives the chip, in 2 MHz mode, the byte the processor had on the bus in the cycle's first half, which its
    ///  g-access reads in place of memory.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void TakeFirstHalf(byte value)
    {
        int column = _cycle + 1 - 16;
        if (column is >= 0 and < 40)
        {
            _graphics[column] = _lastFetch = value;
        }
    }

    /// <summary>
    ///  Gives the chip, in 2 MHz mode, the byte the processor had on the bus in the cycle's second half, whose low
    ///  four bits a bad line's c-access reads as the colour. The character is the chip's own data bus: <c>$FF</c>, or
    ///  the byte the processor read from or wrote to one of its registers in the cycle.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void TakeSecondHalf(byte value)
    {
        if (_badLine && _cycle + 1 is >= 15 and <= 54)
        {
            _characters[_vmli] = _registerBus;
            _colours[_vmli] = (byte)(value & 0x0F);
        }
    }

    /// <summary>
    ///  Notes a byte read from or written to one of the VIC-IIe's own registers, <c>$D02F</c> and <c>$D030</c>, which
    ///  the chip's data bus carries.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void TakeRegisterBus(byte value) => _registerBus = value;

    /// <summary>
    ///  Runs the next cycle: its BA and AEC, the chip's reads in both halves, its counters, and the drawing of its
    ///  eight dots. The machine runs it before the processor's half of the cycle, which sees its BA, its first half's
    ///  fetch on an open bus, and its registers; the processor's writes reach the chip from the next cycle, but for the
    ///  colour registers, which reach this cycle's last three dots.
    /// </summary>
    public void Tick()
    {
        // In the window, a line's cycles do the same until something is written, read or set.
        if (_steady)
        {
            if (_cycle < LastSteadyCycle - 1)
            {
                TickSteady(++_cycle + 1);
                return;
            }

            _steady = false;
        }

        TickAny();
    }

    // Whether the last cycle left the chip so that the rest of the line's, to LastSteadyCycle, are TickSteady's.
    private bool IsSteady()
    {
        return _cycle + 1 is >= FirstSteadyCycle - 1 and < LastSteadyCycle
            && DrawsSpans
            && (_spriteDma | _spriteDisplay | _spriteActive | _spritePending) == 0
            && !_spriteXWritten
            && _spriteLatch < 0
            && _spritePriority == _registers[0x1B]
            && _spriteExpand == _registers[0x1D]
            && _spriteMulticolour == _registers[0x1C]
            && !_spriteCollisionsCleared
            && !_dataCollisionsCleared
            && _collisionFlagsLate == 0
            && _lastMode == _registers[0x11]
            && ModeSettled()
            && _line is not (0 or 0x30 or 0x31 or 51 or 55 or 247 or 251);
    }

    // The window's cycles, past the left border's edge and up to the last of a bad line's c-accesses.
    private const int FirstSteadyCycle = 19;
    private const int LastSteadyCycle = 54;

    // A cycle as TickAny runs it, but for what can't happen while no sprite is on, nothing was written or read since the
    // last cycle, and the line is none that DEN or the vertical border looks at.
    private void TickSteady(int cycle)
    {
        _registerBus = 0xFF;
        bool badLine = _badLine = IsBadLine(_line);
        if (badLine)
        {
            BusUnavailable = !ReleasesBus;
            _busUnavailableCycles = BusUnavailable ? _busUnavailableCycles + 1 : 0;
            ProcessorOffBus = _busUnavailableCycles > 3;
        }

        ReadGraphics(cycle - 16, badLine);
        if (badLine)
        {
            _display = true;
            ReadCharacter();
        }

        ForgetLateDots();
        DrawWithoutSprites(cycle, (8 * cycle) - 108);
    }

    private void TickAny()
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

        // A sprite's s-access in the last cycle's second half, without DMA or the bus, latched the chip's data bus: $FF,
        // or the byte the processor read from or wrote to a register in that cycle.
        if (_spriteLatch >= 0)
        {
            LatchSprite(_sprites[_spriteLatch >> 5], _spriteLatch & 31, _registerBus);
            _spriteLatch = -1;
        }

        _registerBus = 0xFF;

        int cycle = _cycle + 1;
        if (cycle == 1)
        {
            StartLine();
        }

        // DEN enables the frame's bad lines in any cycle of line $30, and in the first of line $31, as the chip
        // still checks line $30's DEN at the next line's start, as VICE's dentest programs measure.
        if ((_line == 0x30 || (_line == 0x31 && cycle == 1)) && DisplayEnabled)
        {
            _badLinesEnabled = true;
        }

        bool badLine = _badLine = IsBadLine(_line);
        UpdateSprites(cycle);

        // BA falls for the processor at once; the chip takes the bus once BA has been low for three cycles, on a bad
        // line and for a sprite's s-accesses.
        bool spriteBus = (_spriteDma & _spriteBusMask[cycle]) != 0;
        BusUnavailable = !ReleasesBus && ((badLine && cycle is >= 12 and <= 54) || spriteBus);
        _busUnavailableCycles = BusUnavailable ? _busUnavailableCycles + 1 : 0;
        ProcessorOffBus = _busUnavailableCycles > 3
            && ((badLine && cycle is >= 15 and <= 54) || (_spriteDma & _spriteDataMask[cycle]) != 0);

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
            ReadGraphics(cycle - 16, badLine);
        }
        else if (_pointerCycle[cycle] is int pointer and >= 0)
        {
            VicIISprite sprite = _sprites[pointer];
            sprite.Pointer = _lastFetch = _memory.Fetch(ScreenAddress | 0x3F8 | pointer);
        }
        else if (_dataCycle[cycle] is int data and >= 0)
        {
            // Without DMA the sprite takes the idle read.
            _lastFetch = (_spriteDma & (1 << data)) != 0
                ? ReadSprite(_sprites[data], 8)
                : LatchSprite(_sprites[data], 8, _memory.Fetch(0x3FFF));
        }
        else if (cycle is >= 11 and <= 15)
        {
            _lastFetch = _memory.Fetch(0x3F00 | _refresh--);
        }
        else
        {
            _lastFetch = _memory.Fetch(0x3FFF);
        }

        // The bad line condition switches the chip to display state after the cycle's first half, so a bad line that
        // starts in idle state after cycle 15 leaves its own cycle's g-access idle, as VICE's dmadelay programs
        // measure.
        if (badLine)
        {
            _display = true;
        }

        // The second half: on a bad line, a c-access into the line buffer at VMLI, from VC. Until the chip has the bus
        // it reads $FF, and its colour from the byte of RAM at the processor's program counter. A sprite's s-accesses
        // take the second halves of its p-access's cycle and the next.
        if (badLine && cycle is >= 15 and <= 54)
        {
            ReadCharacter();
        }
        else if (_pointerCycle[cycle] is int first and >= 0)
        {
            SecondHalfSprite(first, 16);
        }
        else if (_dataCycle[cycle] is int last and >= 0)
        {
            SecondHalfSprite(last, 0);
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

        CompareVerticalBorder(cycle);
        _lastMode = _registers[0x11];

        UpdateLightPen(cycle);
        _steady = IsSteady();
    }

    // A c-access.
    private void ReadCharacter()
    {
        _characters[_vmli] = ProcessorOffBus ? _memory.Fetch(ScreenAddress | _vc) : (byte)0xFF;
        _colours[_vmli] = (byte)((ProcessorOffBus ? _memory.FetchColour(_vc) : _memory.ProcessorByte()) & 0x0F);
    }

    // The light pen latches in the cycle after its pin falls, once a frame: X is the chip's cycle's first X (four dots
    // into our cycle, but on the 6567R8 four dots before our cycle's first in cycles 63-65, which repeat X) plus four,
    // halved, and Y the raster counter. A latch while the raster counter reads the frame's last line is lost unless it
    // is in a line's first cycle (line 0's included, whose counter still reads the last line). In the frame's second
    // cycle the latch is freed, and a pin still held low latches X $D1 ($D5 on the 6567R8) and line 0 again. Each
    // latch raises the interrupt. VICE's lp-trigger, lplatency and split-tests lightpen programs measure these.
    private void UpdateLightPen(int cycle)
    {
        if (_line == 0 && cycle == 2)
        {
            _lightPenLatched = false;
            if (!_lightPen)
            {
                LatchLightPen(CyclesPerLine == 65 ? 0xD5 : 0xD1);
            }
        }

        if (!_lightPenEdge)
        {
            return;
        }

        _lightPenEdge = false;
        if (_lightPenLatched)
        {
            return;
        }

        _lightPenLatched = true;
        if (Raster == LinesPerFrame - 1 && cycle != 1)
        {
            return;
        }

        int x = (8 * cycle) - 112;
        if (Model == VicIIModel.Mos6567R8 && cycle >= 63)
        {
            x -= 8;
        }

        LatchLightPen((Wrap(x) >> 1) + 2);
    }

    private void LatchLightPen(int x)
    {
        _lightPenLatched = true;
        _lightPenX = (byte)x;
        _lightPenY = (byte)Raster;
        _irqFlags |= 8;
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
        uint[] palette = s_rgbaPalette;
        Span<uint> dots = MemoryMarshal.Cast<byte, uint>(pixels)[..frame.Length];
        for (int index = 0; index < frame.Length; index++) { dots[index] = palette[frame[index] & 15]; }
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
        }

        int row = (_line - _firstLine + LinesPerFrame) % LinesPerFrame;
        _frameRow = row < Height ? row * Width : -1;

        if (_line == 0x30)
        {
            _badLinesEnabled = false;
        }
    }

    private void CompareRaster()
    {
        bool match = Raster == _rasterCompare;
        if (match && !_rasterMatched)
        {
            _irqFlags |= 1;
        }

        _rasterMatched = match;
    }

    // In every cycle, after its dots, the top line with DEN set clears the vertical border flip-flop and what it
    // takes next, and the bottom line sets what it takes next, which it takes at the end of each line's first cycle,
    // the bottom line's own included; so a DEN set in any cycle of the top line opens the border, as VICE's dentest
    // programs measure.
    private void CompareVerticalBorder(int cycle)
    {
        bool rows25 = (_registers[0x11] & 8) != 0;
        if (_line == (rows25 ? 51 : 55) && DisplayEnabled)
        {
            _verticalBorder = _verticalBorderNext = false;
        }

        if (_line == (rows25 ? 251 : 247))
        {
            _verticalBorderNext = true;
        }

        if (cycle == 1)
        {
            _verticalBorder = _verticalBorderNext;
        }
    }

    // The sprites' rules for the cycles that have them, the 6569's (the 6567s check DMA a cycle later, and the 6567R8
    // checks the display a cycle later): in 16 MCBASE takes MC while the Y expansion flip-flop is set, stopping the DMA
    // at 63; in 55 and 56 a sprite whose Y matches turns its DMA on, with MCBASE cleared and the flip-flop set; in 56
    // the flip-flops of sprites with DMA and Y expansion toggle; and in 58 MC takes MCBASE and a sprite with DMA whose Y
    // matches shows from the next line while one without DMA stops showing.
    private void UpdateSprites(int cycle)
    {
        int dmaCheck = cycle - _spriteShift;
        if (cycle != 16 && dmaCheck is not (55 or 56) && cycle != 56 && cycle != _displayCycle)
        {
            return;
        }

        byte enabled = _registers[0x15];
        if ((enabled | _spriteDma) == 0 && cycle != 16 && cycle != _displayCycle)
        {
            return;
        }

        byte expanded = _registers[0x17];
        for (int index = 0; index < 8; index++)
        {
            VicIISprite sprite = _sprites[index];
            int bit = 1 << index;
            bool matches = _registers[1 + (2 * index)] == (byte)_line;
            if (cycle == 16 && sprite.Expansion)
            {
                sprite.CounterBase = sprite.Counter;
                if (sprite.CounterBase == 63)
                {
                    _spriteDma &= (byte)~bit;
                }
            }

            if (dmaCheck is 55 or 56 && (enabled & bit) != 0 && matches && (_spriteDma & bit) == 0)
            {
                _spriteDma |= (byte)bit;
                _spritesStarted = _spriteStartCycle == _cycle && _spriteStartLine == _line ? _spritesStarted | bit : bit;
                _spriteStartCycle = _cycle;
                _spriteStartLine = _line;
                sprite.CounterBase = 0;
                sprite.Expansion = true;
            }

            if (cycle == 56 && (_spriteDma & expanded & bit) != 0)
            {
                sprite.Expansion = !sprite.Expansion;
            }

            if (cycle == _displayCycle)
            {
                sprite.Counter = sprite.CounterBase;
                if ((_spriteDma & bit) == 0)
                {
                    _spriteDisplay &= (byte)~bit;
                }
                else if (matches && (enabled & bit) != 0)
                {
                    _spriteDisplay |= (byte)bit;
                }
            }
        }
    }

    // A sprite's s-access in a cycle's second half: with DMA, a read; without, the chip latches its data bus, known
    // once the processor's access in the cycle is done, so at the next cycle's start.
    private void SecondHalfSprite(int index, int shift)
    {
        VicIISprite sprite = _sprites[index];
        if ((_spriteDma & (1 << index)) == 0)
        {
            _spriteLatch = (index << 5) | shift;
        }
        else if (ProcessorOffBus)
        {
            ReadSprite(sprite, shift);
        }
        else
        {
            // Until BA has been low for three cycles the chip does not have the bus: it latches its data bus as without
            // DMA, but steps MC as for a read, as VICE's spriteenable2 shows.
            _spriteLatch = (index << 5) | shift;
            sprite.Counter = (sprite.Counter + 1) & 63;
        }
    }

    // Puts a byte into a sprite's fetched dots at the shift given.
    private static byte LatchSprite(VicIISprite sprite, int shift, byte value)
    {
        sprite.Fetched = (sprite.Fetched & ~(0xFF << shift)) | (value << shift);
        return value;
    }

    // An s-access: the byte at MC of the sprite's 63, into the dots at the shift given, stepping MC.
    private byte ReadSprite(VicIISprite sprite, int shift)
    {
        byte value = _memory.Fetch((sprite.Pointer << 6) | sprite.Counter);
        sprite.Fetched = (sprite.Fetched & ~(0xFF << shift)) | (value << shift);
        sprite.Counter = (sprite.Counter + 1) & 63;
        return value;
    }

    // A g-access, whose byte the sequencer draws at this cycle's column whatever VMLI is; in display state it reads
    // the line buffer at VMLI and steps VC and VMLI. In idle state it reads $3FFF ($39FF with ECM), but $38FF in the
    // cycle a bad line starts, before the chip turns display state on, as VICE's vsp-tester measures on the 6569 and
    // 6567R8.
    private void ReadGraphics(int column, bool badLine)
    {
        byte mode = _registers[0x11];
        bool extended = (mode & 0x40) != 0;
        if (!_display)
        {
            _lineCharacters[column] = 0;
            _lineColours[column] = 0;
            int address = badLine ? 0x38FF : extended ? 0x39FF : 0x3FFF;
            _graphics[column] = _lastFetch = _memory.Fetch(address);
        }
        else
        {
            byte character = _characters[_vmli];
            // In the cycle BMM sets, the bitmap's address still takes the last cycle's ECM, clearing bits 9 and 10,
            // as videomode-v's and modesplit's references have it (videomode-z's has ECM clearing on time with BMM
            // already set).
            int lateExtended = (mode & ~_lastMode & 0x20) != 0 ? _lastMode & 0x40 : 0;
            int address = GraphicsAddress(mode | (_lastMode & 0x20) | lateExtended, character);
            if (((mode ^ _lastMode) & 0x20) != 0)
            {
                // Switching BMM from a RAM address to one the character ROM answers, the address's low byte comes from
                // the last cycle's mode and the rest from this one's, as VICE has it, with ECM's mask as above.
                int from = GraphicsAddress(_lastMode, character);
                int to = GraphicsAddress(mode | lateExtended, character);
                if (!_memory.IsCharacterRom(from) && _memory.IsCharacterRom(to))
                {
                    address = (from & 0xFF) | (to & 0x3F00);
                }
            }

            _lineCharacters[column] = character;
            _lineColours[column] = _colours[_vmli];
            _graphics[column] = _lastFetch = _memory.Fetch(address);
            _vc = (_vc + 1) & 0x3FF;
            _vmli = (_vmli + 1) & 63;
        }
    }

    // A g-access's address in display state, in a mode: the bitmap's with BMM, the character's without, ECM clearing
    // bits 9 and 10.
    private int GraphicsAddress(int mode, byte character)
    {
        int address = (mode & 0x20) != 0
            ? ((_registers[0x18] & 0x08) << 10) | ((_vc & 0x3FF) << 3) | _rc
            : CharacterAddress | (character << 3) | _rc;

        return (mode & 0x40) != 0 ? address & 0x39FF : address;
    }

    // Draws the cycle's eight dots, frame columns 8 × cycle - 108 on, X 8 × cycle - 116 on; a dot whose column is
    // outside the frame's runs only the sprites' collisions.
    private void DrawCycle(int cycle)
    {
        _spriteCollisionsRead = _spriteCollisions;
        _dataCollisionsRead = _dataCollisions;
        if (_collisionFlagsLate != 0)
        {
            _irqFlags |= _collisionFlagsLate;
            _collisionFlagsLate = 0;
        }

        ForgetLateDots();
        int start = (8 * cycle) - 108;
        bool inFrame = start > -8 && start < Width;
        int previous = cycle == 1 ? CyclesPerLine : cycle - 1;

        // With no sprite going out or waiting for its X, none can start this cycle, and the sequencer's events can be
        // taken at once.
        bool sequencer = _spriteActive != 0 || _spritePending != 0;
        sequencer |= previous == _displayCycle && _spriteDisplay != 0;
        if (!sequencer)
        {
            SpriteEventsAtOnce(cycle, previous);
            if (!inFrame)
            {
                return;
            }

            if (DrawsSpans && start >= 0 && start + 8 <= Width && ModeSettled() && !BorderEdgeIn(start))
            {
                DrawWithoutSprites(cycle, start);
                return;
            }

            // Under both borders, which neither edge changes within the cycle, every dot shows the border's colour,
            // and with an empty shift register and nothing for it to load, the graphics sequencer's whole cycle can
            // be taken at once: what it leaves differently, the multicolour flip-flop, no dot can show, as the next
            // load sets it.
            if (DrawsSpans && _mainBorder && _verticalBorder && _shifter == 0 && (_loadCycle != cycle || _nextGraphics == 0))
            {
                GraphicsAtOnce(cycle);
                DrawBorder(start);
                return;
            }
        }

        bool rows25 = (_registers[0x11] & 8) != 0;
        int bottom = rows25 ? 251 : 247;
        bool columns40 = (_registers[0x16] & 8) != 0;
        int left = columns40 ? 24 : 31;
        int right = columns40 ? 344 : 335;
        int waiting = 0;
        for (int dot = 0; dot < 8; dot++)
        {
            // A read in this cycle sees the collisions of its first four dots, not the last four, as VICE's
            // spritevssprite program measures.
            if (dot == 4)
            {
                _spriteCollisionsRead = _spriteCollisions;
                _dataCollisionsRead = _dataCollisions;
                if (_collisionFlagsLate != 0)
                {
                    _irqFlags |= _collisionFlagsLate;
                    _collisionFlagsLate = 0;
                }
            }

            // The sequencer has no events at the second and sixth dots.
            if (sequencer && (dot & 3) != 1)
            {
                SpriteEvents(cycle, previous, dot);
                SpritePending(previous, dot);
            }

            // Which sprites may start: again once X is taken at the fifth dot.
            if (sequencer && (dot == 0 || dot == 4))
            {
                waiting = SpritesStarting(Wrap((8 * cycle) - 116 + dot), 8 - dot);
            }

            int sprites = _spriteActive | waiting;

            int x = start + dot;
            int dotX = x - 8;

            // Outside the frame's columns no dot is drawn and no border edge falls, but the sprites still collide.
            if (x < 0 || x >= Width)
            {
                if (sprites != 0)
                {
                    SpriteDot(Wrap(dotX), foreground: false, sprites);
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
                    _verticalBorderNext = true;
                }

                _verticalBorder = _verticalBorderNext;
                if (!_verticalBorder)
                {
                    _mainBorder = false;
                }
            }

            (byte colour, bool foreground) = GraphicsDot(cycle, dot);

            if (sprites != 0)
            {
                (int spriteColour, int behind) = SpriteDot(Wrap(dotX), foreground, sprites);
                if (spriteColour >= 0 && (behind == 0 || !foreground))
                {
                    colour = (byte)spriteColour;
                }
            }

            if (_frameRow >= 0)
            {
                byte shown = _mainBorder ? (byte)BorderColour : colour;
                int index = _frameRow + x;
                _frame[index] = shown >= BorderColour ? (byte)(_registers[shown] & 15) : shown;
                if (dot >= 5)
                {
                    KeepLateDot(dot - 5, index, shown);
                }
            }
        }
    }

    // Draws a cycle inside the frame with no sprite, no border edge among its dots and the mode as the last cycle left
    // it, in which only the graphics sequencer's shift, loads and pixels change from dot to dot.
    private void DrawWithoutSprites(int cycle, int start)
    {
        if (_mainBorder && _verticalBorder && _shifter == 0 && (_loadCycle != cycle || _nextGraphics == 0))
        {
            GraphicsAtOnce(cycle);
            DrawBorder(start);
            return;
        }

        DrawSpan(cycle, start);
    }

    private void KeepLateDot(int late, int index, byte colour)
    {
        if (!_hasLateDots)
        {
            _hasLateDots = true;
            _lateDots.AsSpan().Fill(-1);
        }

        _lateDots[late] = index;
        _lateColours[late] = colour;
    }

    private void ForgetLateDots()
    {
        _hasLateDots = false;
        _lateSpan = -1;
    }

    // The last cycle's last three dots take their colour registers as the processor's write in that cycle leaves them,
    // as VICE's colorsplit, screenpos and rmwtest programs measure.
    private void ColourLateDots()
    {
        if (_lateSpan >= 0)
        {
            for (int dot = 5; dot < 8; dot++)
            {
                int pixel = (int)(_latePixels >> (8 * dot)) & 3;
                byte code = (byte)((dot < _lateFrom ? _lateCodesBefore : _lateCodes) >> (8 * pixel));
                if (code >= BorderColour)
                {
                    _frame[_lateSpan + dot] = (byte)(_registers[code] & 15);
                }
            }

            return;
        }

        if (!_hasLateDots)
        {
            return;
        }

        for (int index = 0; index < 3; index++)
        {
            byte colour = _lateColours[index];
            if (_lateDots[index] >= 0 && colour >= BorderColour)
            {
                _frame[_lateDots[index]] = (byte)(_registers[colour] & 15);
            }
        }
    }

    // An X from the cycle's arithmetic, which runs from -108 to 411, onto the line.
    private int Wrap(int x) => x < 0 ? x + _lineDots : x >= _lineDots ? x - _lineDots : x;

    // The sprite sequencer's events at a dot. The chip's cycle for them begins at a cycle's fifth dot here, so the
    // first four dots are the last four of its previous cycle. Counting the chip's cycle's dots: in a sprite's p-access
    // cycle it halts from the fourth; in its s-access cycle it stops showing from the third, its shift register takes
    // the bytes fetched at the fifth, and it starts again from the eighth. The priority and X expansion bits reach the
    // sequencer at the seventh dot, multicolour at the eighth, and X at the cycle's end: so a processor's write reaches
    // them in the next cycle. VICE's spritegap programs, Krestage's ninth sprite in its spritex testsuite and its
    // spritex X tests measure these.
    private void SpriteEvents(int cycle, int previous, int dot)
    {
        switch (dot)
        {
            case 0:
                if (_dataCycle[previous] is int loaded and >= 0)
                {
                    VicIISprite sprite = _sprites[loaded];
                    sprite.Data = sprite.Fetched;
                }

                break;
            case 2:
                _spritePriority = _registers[0x1B];
                _spriteExpand = _registers[0x1D];
                break;
            case 3:
                TakeMulticolour();
                if (_dataCycle[previous] is int released and >= 0)
                {
                    _spriteHalt &= (byte)~(1 << released);
                }

                break;
            case 4:
                if (_spriteXWritten)
                {
                    _spriteXWritten = false;
                    byte high = _registers[0x10];
                    for (int index = 0; index < 8; index++)
                    {
                        _sprites[index].X = _registers[2 * index] | ((high & (1 << index)) != 0 ? 0x100 : 0);
                    }
                }

                break;
            case 6:
                if (_dataCycle[cycle] is int stopped and >= 0)
                {
                    _spriteActive &= (byte)~(1 << stopped);
                }

                break;
            case 7:
                if (_pointerCycle[cycle] is int halted and >= 0)
                {
                    _spriteHalt |= (byte)(1 << halted);
                }

                break;
        }
    }

    // The multicolour bits reach the sequencer; a sprite whose bit changes has its multicolour flip-flop cleared, so on
    // a switch from hires to multicolour its first pair comes a shift later (two dots with X expansion), as VICE's
    // spritesplit ss-hires-mc programs show on the 6569.
    private void TakeMulticolour()
    {
        byte multicolour = _registers[0x1C];
        _spriteMulticolourFlops &= (byte)~(multicolour ^ _spriteMulticolour);
        _spriteMulticolour = multicolour;
    }

    // A cycle's sequencer events, for one in which no sprite is going out or can start.
    private void SpriteEventsAtOnce(int cycle, int previous)
    {
        if (_dataCycle[previous] is int loaded and >= 0)
        {
            VicIISprite sprite = _sprites[loaded];
            sprite.Data = sprite.Fetched;
            _spriteHalt &= (byte)~(1 << loaded);
        }

        _spritePriority = _registers[0x1B];
        _spriteExpand = _registers[0x1D];
        TakeMulticolour();
        if (_spriteXWritten)
        {
            SpriteEvents(cycle, previous, 4);
        }

        if (_pointerCycle[cycle] is int halted and >= 0)
        {
            _spriteHalt |= (byte)(1 << halted);
        }

        SpritePending(previous, 0);
    }

    // The sprites waiting for their X that may start at one of the dots from X on: those whose X is among them.
    private int SpritesStarting(int x, int dots)
    {
        int starting = 0;
        int waiting = _spritePending & ~_spriteActive;
        while (waiting != 0)
        {
            int index = BitOperations.TrailingZeroCount(waiting);
            waiting &= waiting - 1;
            int offset = _sprites[index].X - x;
            if (offset < 0)
            {
                offset += _lineDots;
            }

            if (offset < dots)
            {
                starting |= 1 << index;
            }
        }

        return starting;
    }

    // The sprites waiting for their X take the display switches at the first dot, before that dot's comparison, in the
    // cycle after the switches are set for the line: so on a sprite's last line it still starts at X $163, not $164,
    // as VICE's spritegap3 measures.
    private void SpritePending(int previous, int dot)
    {
        if (dot == 0 && previous == _displayCycle)
        {
            _spritePending = _spriteDisplay;
        }
    }

    // Whether the mode bits the graphics sequencer takes at a cycle's dots are the ones it holds, so that taking them
    // changes nothing: the processor's writes reach the registers only between cycles.
    private bool ModeSettled()
    {
        bool multicolour = (_registers[0x16] & 0x10) != 0;
        return _graphicsMode == ((_registers[0x11] >> 4) & 6)
            && _multicolourColours == multicolour
            && _multicolourPixels == multicolour;
    }

    // Whether the left or right border edge falls on one of the cycle's dots, X 8 × cycle - 116 on.
    private bool BorderEdgeIn(int start)
    {
        bool columns40 = (_registers[0x16] & 8) != 0;
        int first = start - 8;
        return (uint)((columns40 ? 24 : 31) - first) < 8 || (uint)((columns40 ? 344 : 335) - first) < 8;
    }

    // Draws a cycle of the graphics sequencer's dots alone, the main border's colour over them where it is closed, as
    // DrawCycle's loop does for a cycle with no sprite, no border edge and the mode as the last cycle left it. The dots
    // between two loads of the shift register are drawn at once, a byte each, the first dot's the lowest.
    private void DrawSpan(int cycle, int start)
    {
        // The load of the g-access before falls at one of the first four dots, and this cycle's at one of the last.
        ulong colours = 0;
        _latePixels = 0;
        _lateFrom = 0;
        int from = 0;
        if (_loadCycle == cycle && _loadDot < 4)
        {
            ShiftDots(0, _loadDot, ref colours);
            LoadShifter();
            from = _loadDot;
        }

        NextGraphics(cycle);
        if (_loadCycle == cycle)
        {
            ShiftDots(from, _loadDot, ref colours);
            LoadShifter();
            from = _loadDot;
        }

        ShiftDots(from, 8, ref colours);
        if (_frameRow < 0)
        {
            return;
        }

        if (_mainBorder)
        {
            colours = (_registers[BorderColour] & 15UL) * EachDot;
            _lateCodesBefore = _lateCodes = BorderColour * 0x01010101u;
        }

        _lateSpan = _frameRow + start;
        BinaryPrimitives.WriteUInt64LittleEndian(_frame.AsSpan(_lateSpan), colours);
    }

    private const ulong EachDot = 0x0101010101010101;

    // Each byte's bits as eight dots of 0 or 1, and its four pairs as eight dots of 0-3, a byte each, the first lowest.
    private static readonly ulong[] s_bitDots = CreateDots(pairs: false);
    private static readonly ulong[] s_pairDots = CreateDots(pairs: true);

    private static ulong[] CreateDots(bool pairs)
    {
        ulong[] dots = new ulong[256];
        for (int value = 0; value < 256; value++)
        {
            for (int dot = 0; dot < 8; dot++)
            {
                int pixel = pairs ? (value >> (6 - (dot & 6))) & 3 : (value >> (7 - dot)) & 1;
                dots[value] |= (ulong)pixel << (8 * dot);
            }
        }

        return dots;
    }

    private void LoadShifter()
    {
        _shifter = _nextGraphics;
        _shifterCharacter = _nextCharacter;
        _shifterColour = _nextColour;
        _pairFlop = true;
    }

    // Shifts out the dots from one to before another, as GraphicsPixel does for each, and puts in their colours.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void ShiftDots(int from, int to, ref ulong colours)
    {
        int count = to - from;
        if (count == 0)
        {
            return;
        }

        bool pairs = (_graphicsMode & 2) != 0 || (_shifterColour & 8) != 0;
        ulong pixels;
        if (!_multicolourPixels)
        {
            pixels = s_bitDots[_shifter] * (pairs ? 2UL : 3UL);
        }
        else if (!pairs)
        {
            pixels = s_bitDots[_shifter] * 3;
        }
        else if (_pairFlop)
        {
            pixels = s_pairDots[_shifter];
        }
        else
        {
            // The second dot of a pair, then whole pairs.
            pixels = (uint)_pixel | (s_pairDots[(byte)(_shifter << 1)] << 8);
        }

        _pixel = (int)(pixels >> (8 * (count - 1))) & 3;
        _shifter = (byte)(_shifter << count);
        _pairFlop ^= (count & 1) != 0;
        TakePixelColours();

        // The colour of each dot from its pixel value's two bits: a byte of 0s and 1s times a colour is that colour in
        // each dot whose bit is set.
        uint shown = _shownColours;
        uint first = shown & 0xFF;
        uint low = first ^ ((shown >> 8) & 0xFF);
        uint high = first ^ ((shown >> 16) & 0xFF);
        uint both = low ^ high ^ first ^ (shown >> 24);
        ulong lows = pixels & EachDot;
        ulong highs = (pixels >> 1) & EachDot;
        ulong drawn = (first * EachDot) ^ (lows * low) ^ (highs * high) ^ ((lows & highs) * both);
        ulong before = (1UL << (8 * from)) - 1;
        colours = (colours & before) | (drawn << (8 * from));

        // What a write to a colour register takes again, by ColourLateDots.
        _latePixels = (_latePixels & before) | (pixels << (8 * from));
        _lateCodesBefore = _lateCodes;
        _lateCodes = _pixelColours;
        _lateFrom = from;
    }

    // Has the colours of the four pixel values follow the mode and the shift register's matrix and colour bytes.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void TakePixelColours()
    {
        int mode = _graphicsMode | (_multicolourColours ? 1 : 0);

        // The matrix byte gives no colour in the text modes without ECM.
        int key = mode | (mode < 2 ? 0 : _shifterCharacter << 3) | (_shifterColour << 11);
        if (key != _pixelColoursKey)
        {
            ChangePixelColours(key, mode);
        }
    }

    private void ChangePixelColours(int key, int mode)
    {
        _pixelColoursKey = key;
        uint codes = _pixelColours = PixelColours(mode, _shifterCharacter, _shifterColour);
        _shownColours = Shown((byte)codes)
            | (Shown((byte)(codes >> 8)) << 8)
            | (Shown((byte)(codes >> 16)) << 16)
            | (Shown((byte)(codes >> 24)) << 24);
    }

    private uint Shown(byte code) => code >= BorderColour ? _registers[code] & 15u : code;

    // The graphics sequencer's dot, as a colour or the colour register it comes from, and whether it is foreground,
    // which sprites behind the graphics hide behind and which collides with sprites. The chip's cycle for it begins at
    // a cycle's fifth dot here, as the sprite sequencer's does. Counting the chip's cycle's dots: at the first the
    // sequencer takes the g-access of our cycle before, with XSCROLL, and its shift register loads it at the dot
    // XSCROLL gives; at the fifth it takes MCM for the colours, and ECM and BMM where they are set; at the seventh ECM
    // and BMM where they are clear, but at the sixth, each where clear, when BMM clears from the invalid ECM and BMM
    // mode, as modesplit's (to ECM text) and vicii_reg_timing's (to text) references have it; and at the eighth MCM for
    // the pixels, a rising one clearing the multicolour flip-flop. So a mode written mid-line changes in steps, as
    // VICE's videomode programs measure. Outside the window, and under the vertical border, the sequencer takes 0s with
    // the matrix and colour bytes it took last.
    private (byte Colour, bool Foreground) GraphicsDot(int cycle, int dot)
    {
        switch (dot)
        {
            case 0:
                _multicolourColours = (_registers[0x16] & 0x10) != 0;
                _graphicsMode |= (_registers[0x11] >> 4) & 6;
                break;
            case 1 when _graphicsMode == 6 && (_registers[0x11] & 0x20) == 0:
                _graphicsMode &= (_registers[0x11] >> 4) & 6;
                break;
            case 2:
                _graphicsMode &= (_registers[0x11] >> 4) & 6;
                break;
            case 3:
                if (_multicolourColours && !_multicolourPixels)
                {
                    _pairFlop = false;
                }

                _multicolourPixels = _multicolourColours;
                break;
            case 4:
                NextGraphics(cycle);
                break;
        }

        byte shown = GraphicsPixel(cycle, dot);
        return (shown, (_pixel & 2) != 0);
    }

    // The graphics sequencer's dot after its mode events: the load the dot may bring, the pixel shifted out, and its
    // colour, or the colour register it comes from.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private byte GraphicsPixel(int cycle, int dot)
    {
        if (dot == _loadDot && cycle == _loadCycle)
        {
            LoadShifter();
        }

        bool pairs = (_graphicsMode & 2) != 0 || (_shifterColour & 8) != 0;
        if (_multicolourPixels)
        {
            if (!pairs)
            {
                _pixel = (_shifter & 0x80) != 0 ? 3 : 0;
            }
            else if (_pairFlop)
            {
                _pixel = _shifter >> 6;
            }
        }
        else
        {
            _pixel = (_shifter & 0x80) == 0 ? 0 : pairs ? 2 : 3;
        }

        _shifter = (byte)(_shifter << 1);
        _pairFlop = !_pairFlop;
        TakePixelColours();
        return (byte)(_pixelColours >> (_pixel << 3));
    }

    // The colour, or the colour register it comes from, of each pixel value 0-3 in a mode (ECM 4, BMM 2, MCM 1), a
    // byte each from the lowest.
    private static uint PixelColours(int mode, byte character, byte colour)
    {
        uint background = Background;
        uint own = colour;
        uint high = (uint)character >> 4;
        uint low = character & 15u;
        return mode switch
        {
            0 => (background * 0x0101) | (own * 0x01010000),
            1 => background | 0x00232200 | ((own & 7) << 24),
            2 => (low * 0x0101) | (high * 0x01010000),
            3 => background | (high << 8) | (low << 16) | (own << 24),
            4 => ((background + ((uint)character >> 6)) * 0x0101) | (own * 0x01010000),
            _ => 0
        };
    }

    // A cycle of the graphics sequencer's, for one under the vertical border with its shift register empty and
    // nothing to load: it takes the mode bits, its next load of 0s and the matrix and colour bytes of its loads.
    private void GraphicsAtOnce(int cycle)
    {
        _multicolourColours = (_registers[0x16] & 0x10) != 0;
        _multicolourPixels = _multicolourColours;
        _graphicsMode = (_registers[0x11] >> 4) & 6;
        bool loaded = _loadCycle == cycle;
        NextGraphics(cycle);
        if (loaded || _loadCycle == cycle)
        {
            _shifterCharacter = _nextCharacter;
            _shifterColour = _nextColour;
        }

        _pixel = 0;
    }

    // Draws a cycle's eight dots in the border's colour, frame columns from start, and keeps the last three's.
    private void DrawBorder(int start)
    {
        if (_frameRow < 0)
        {
            return;
        }

        byte colour = (byte)(_registers[BorderColour] & 15);
        if (start >= 0 && start + 8 <= Width)
        {
            _lateSpan = _frameRow + start;
            _lateFrom = 0;
            _lateCodes = BorderColour * 0x01010101u;
            BinaryPrimitives.WriteUInt64LittleEndian(_frame.AsSpan(_lateSpan), colour * EachDot);
            return;
        }

        for (int dot = 0; dot < 8; dot++)
        {
            int x = start + dot;
            if (x >= 0 && x < Width)
            {
                _frame[_frameRow + x] = colour;
                if (dot >= 5)
                {
                    KeepLateDot(dot - 5, _frameRow + x, BorderColour);
                }
            }
        }
    }

    // The graphics sequencer's next load, at the start of the chip's cycle: the g-access of the cycle before, which it
    // loads at the dot XSCROLL gives, or outside the window and under the vertical border 0s.
    private void NextGraphics(int cycle)
    {
        int column = cycle - 17;
        if (column is >= 0 and < 40 && !_verticalBorder)
        {
            _nextGraphics = _graphics[column];
            _nextCharacter = _lineCharacters[column];
            _nextColour = _lineColours[column];
            _nextScroll = _registers[0x16] & 7;
        }
        else
        {
            _nextGraphics = 0;
        }

        _loadDot = (4 + _nextScroll) & 7;
        _loadCycle = _nextScroll < 4 ? cycle : cycle % CyclesPerLine + 1;
    }

    // The highest-priority sprite's colour register at X, or -1, and its priority bit; records the collisions there.
    // A sprite waiting for its X starts at it unless halted, and one started shows its shift register's top bit, or
    // pair in multicolour, moving it on every dot (every other with X expansion) unless halted, until it is empty.
    private (int Colour, int Behind) SpriteDot(int x, bool foreground, int sprites)
    {
        int colour = -1;
        int behind = 0;
        int hits = 0;
        while (sprites != 0)
        {
            int index = 31 - BitOperations.LeadingZeroCount((uint)sprites);
            int bit = 1 << index;
            sprites &= ~bit;
            VicIISprite sprite = _sprites[index];
            if ((_spriteActive & bit) == 0)
            {
                if ((_spritePending & bit) == 0 || (_spriteHalt & bit) != 0 || x != sprite.X)
                {
                    continue;
                }

                _spriteActive |= (byte)bit;
                _spriteExpandFlops |= (byte)bit;
                _spriteMulticolourFlops |= (byte)bit;
            }

            if (sprite.Data == 0 && sprite.Pixel == 0)
            {
                _spriteActive &= (byte)~bit;
                continue;
            }

            if ((_spriteHalt & bit) == 0)
            {
                if ((_spriteExpandFlops & bit) != 0)
                {
                    if ((_spriteMulticolour & bit) != 0)
                    {
                        if ((_spriteMulticolourFlops & bit) != 0)
                        {
                            sprite.Pixel = (sprite.Data >> 22) & 3;
                        }

                        _spriteMulticolourFlops ^= (byte)bit;
                    }
                    else
                    {
                        sprite.Pixel = ((sprite.Data >> 23) & 1) << 1;
                    }

                    sprite.Data = (sprite.Data << 1) & 0xFFFFFF;
                }

                if ((_spriteExpand & bit) != 0)
                {
                    _spriteExpandFlops ^= (byte)bit;
                }
                else
                {
                    _spriteExpandFlops |= (byte)bit;
                }
            }

            int dotColour = sprite.Pixel switch
            {
                0 => -1,
                1 => 0x25,
                2 => 0x27 + index,
                _ => 0x26
            };

            if (dotColour < 0)
            {
                continue;
            }

            hits |= bit;
            colour = dotColour;
            behind = _spritePriority & bit;
        }

        if ((hits & (hits - 1)) != 0 && !_spriteCollisionsCleared)
        {
            if (_spriteCollisions == 0)
            {
                _collisionFlagsLate |= 4;
            }

            _spriteCollisions |= (byte)hits;
        }

        if (hits != 0 && foreground && !_dataCollisionsCleared)
        {
            if (_dataCollisions == 0)
            {
                _collisionFlagsLate |= 2;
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
