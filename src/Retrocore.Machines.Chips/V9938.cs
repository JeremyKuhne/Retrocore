// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Yamaha's V9938 (MSX-VIDEO), the MSX2's video display processor: the TMS9918A's screen modes and six more, 128 KB of
///  its own video memory, a palette of 16 colors out of 512, sprites with a color for each line, and commands that
///  move, fill, draw and search in video memory.
/// </summary>
/// <remarks>
///  <para>
///   The processor reaches the chip through four ports. Port 0 reads and writes video memory at the chip's address,
///   which steps on. Port 1 written takes two bytes: a value and then <c>$80</c> plus a register's number, or an
///   address's low byte and then its next six bits, with bit 6 set for writing; register 14 holds the address's three
///   high bits. Port 1 read gives the status register that register 15 names. Port 2 takes the two bytes of the color
///   register 16 names, and steps it on. Port 3 writes the register that register 17 names, and steps that on unless
///   its bit 7 is set.
///  </para>
///  <para>
///   A line is 1,368 of the chip's 21.47727 MHz clocks, six to each of the MSX's Z80 clocks, and a frame 262 lines, or
///   313 with register 9's bit 1 set. The line starts here with its sync. The chip draws a whole line at once, as the
///   beam reaches the picture's first dot, with the registers, colors and memory as they are then.
///  </para>
///  <para>
///   The frame it gives is what a monitor shows, the picture with its borders, 284 dots by 243 lines (294 on a PAL
///   monitor), with two pixels to a dot, for the modes with 512 dots, and two rows to a line, for interlaced
///   pictures.
///  </para>
///  <para>
///   Not modeled: the light pen and mouse inputs, digitizing and superimposing, expansion memory (it reads
///   <c>$FF</c>), 16K memory chips, the composite output's black and white mode, and the processor's accesses being
///   lost when they come too fast.
///  </para>
///  <para>
///   Written from Yamaha's V9938 MSX-VIDEO Technical Data Book (August 1985) and ASCII's MSX2 Technical Handbook,
///   chapter 4. What they leave open follows MAME 0.289's <c>v9938.cpp</c> (BSD-3-Clause, copyright holders Aaron
///   Giles and Nathan Woods), whose license THIRD-PARTY-NOTICES carries: the time the commands take, how LINE steps,
///   commands' coordinates past the bitmap's edges, GRAPHIC 7's levels of blue, the halves of the memory that GRAPHIC 6
///   and 7 take turns with, the line flag without its interrupt, the frame flag that doesn't come when the picture's
///   height changes in time, and the sprite number without a sprite too many.
///  </para>
/// </remarks>
public partial class V9938 : IVideoSource
{
    /// <summary>
    ///  The master clock, in Hz.
    /// </summary>
    public const double ClockHertz = 21_477_270.0;

    /// <summary>
    ///  The master clocks in a line.
    /// </summary>
    public const int ClocksPerLine = 1368;

    /// <summary>
    ///  The size of the video memory, 128 KB.
    /// </summary>
    public const int VideoMemorySize = 0x2_0000;

    // A line's parts, in master clocks (the data book's appendix 7): the sync, the blanking after it, the left border,
    // the picture, the right border and the blanking before the next.
    private const int SyncClocks = 100;
    private const int LeftBlankClocks = 102;
    private const int LeftBorderClocks = 56;
    private const int PictureClocks = 1024;
    private const int PictureStartClock = SyncClocks + LeftBlankClocks + LeftBorderClocks;
    private const int PictureEndClock = PictureStartClock + PictureClocks;

    // The text modes' picture is narrower: 960 clocks after a left border of 92.
    private const int TextStartClock = SyncClocks + LeftBlankClocks + 92;
    private const int TextEndClock = TextStartClock + 960;

    // The lines of a frame before the first one a monitor shows, the sync's and the blanking's, and those after the
    // last.
    private const int TopBlankLines = 3 + 13;
    private const int BottomBlankLines = 3;
    private const int NtscLines = 262;
    private const int PalLines = 313;

    // The frame's pixels, two to a dot of the 256 across.
    private const int PictureWidth = 512;
    private const int Border = LeftBorderClocks / 2;
    private const int FrameWidth = PictureWidth + (2 * Border);

    private readonly byte[] _memory = new byte[VideoMemorySize];
    private readonly byte[] _registers = new byte[64];

    // A color is nine bits here, green in 6-8, red in 3-5 and blue in 0-2. The frame can also have a
    // V9958's YJK colors, of 15 bits: see IsDeepColor.
    private readonly ushort[] _palette = new ushort[16];
    private readonly ushort[] _frame;
    private readonly ushort[] _spareRow = new ushort[FrameWidth];
    private readonly int _frameLines;

    private static readonly uint[] s_rgbaColors = CreateRgbaColors();

    // The colors after a reset (the data book's appendix 8).
    private static readonly ushort[] s_resetPalette =
    [
        Color(0, 0, 0), Color(0, 0, 0), Color(1, 6, 1), Color(3, 7, 3), Color(1, 1, 7), Color(2, 3, 7),
        Color(5, 1, 1), Color(2, 6, 7), Color(7, 1, 1), Color(7, 3, 3), Color(6, 6, 1), Color(6, 6, 4),
        Color(1, 4, 1), Color(6, 2, 5), Color(5, 5, 5), Color(7, 7, 7)
    ];

    // The address's low 14 bits; register 14 has the others.
    private int _address;
    private byte _readAhead;
    private byte _firstByte;
    private bool _secondByte;
    private byte _firstColorByte;
    private bool _secondColorByte;

    private bool _frameFlag;
    private bool _tooManySprites;
    private bool _collision;
    private int _spriteNumber;
    private bool _lineFlag;
    private int _collisionX;
    private int _collisionY;

    private int _line;
    private int _clock;
    private int _nextStop = PictureStartClock;
    private int _pictureLine;
    private bool _pictureEnded;
    private bool _secondField;

    // Whether the row being drawn is the second field's, which may show another page.
    private bool _drawsSecondField;

    private bool _alternate;
    private int _alternateFrames;

    /// <summary>
    ///  Creates a chip as <see cref="Reset"/> leaves it.
    /// </summary>
    /// <param name="palMonitor">
    ///  Whether the frame is a PAL monitor's 294 lines rather than an NTSC one's 243. The chip's own lines in a frame
    ///  come from its register 9; a frame with fewer lines than the monitor shows is in the monitor's middle.
    /// </param>
    /// <param name="clocksPerCpuCycle">The master clocks in a cycle of the processor the chip serves.</param>
    public V9938(bool palMonitor = false, int clocksPerCpuCycle = 6)
        : this(isV9958: false, palMonitor, clocksPerCpuCycle)
    {
    }

    /// <summary>
    ///  Creates a chip as <see cref="Reset"/> leaves it, with or without what the V9958 adds.
    /// </summary>
    /// <param name="isV9958">Whether it is a <see cref="V9958"/>.</param>
    /// <param name="palMonitor">Whether the frame is a PAL monitor's 294 lines rather than an NTSC one's 243.</param>
    /// <param name="clocksPerCpuCycle">The master clocks in a cycle of the processor the chip serves.</param>
    private protected V9938(bool isV9958, bool palMonitor, int clocksPerCpuCycle)
    {
        _isV9958 = isV9958;
        _pages = isV9958 ? new ushort[PictureWidth * 2] : [];
        ArgumentOutOfRangeException.ThrowIfLessThan(clocksPerCpuCycle, 1);
        ClocksPerCpuCycle = clocksPerCpuCycle;
        _frameLines = ShownLines(palMonitor ? PalLines : NtscLines);
        _frame = new ushort[Width * Height];
        Reset();
    }

    /// <inheritdoc/>
    public int Width => FrameWidth;

    /// <inheritdoc/>
    public int Height => _frameLines * 2;

    /// <summary>
    ///  Gets the master clocks in a cycle of the processor the chip serves.
    /// </summary>
    public int ClocksPerCpuCycle { get; }

    /// <summary>
    ///  Gets the lines in a frame: 262, or 313 with register 9's bit 1 set.
    /// </summary>
    public int LinesPerFrame => (_registers[9] & 0x02) != 0 ? PalLines : NtscLines;

    /// <summary>
    ///  Gets the master clocks in a frame.
    /// </summary>
    public int ClocksPerFrame => LinesPerFrame * ClocksPerLine;

    /// <inheritdoc/>
    public int CyclesPerFrame => ClocksPerFrame / ClocksPerCpuCycle;

    /// <summary>
    ///  Gets the video memory as the chip's memory chips hold it: see <see cref="MemoryIndex"/>.
    /// </summary>
    public Span<byte> Memory => _memory;

    /// <summary>
    ///  Gets the registers, 0-63, as last written, or as the chip has changed them since: the ports step 14, 16 and 17
    ///  on, and the commands change 34, 35, 38, 39 and 42-44 and clear the command in 46 when they end.
    /// </summary>
    public ReadOnlySpan<byte> Registers => _registers;

    /// <summary>
    ///  Gets the video memory address the next data access uses.
    /// </summary>
    public int Address => ((_registers[14] & 7) << 14) | _address;

    /// <summary>
    ///  Gets the screen mode registers 0 and 1 select. It may be none of <see cref="V9938Mode"/>'s.
    /// </summary>
    public V9938Mode Mode =>
        (V9938Mode)(((_registers[1] >> 4) & 1) | ((_registers[1] >> 2) & 2) | ((_registers[0] & 0x0E) << 1));

    /// <summary>
    ///  Gets the lines of the picture: 192, or 212 with register 9's bit 7 set.
    /// </summary>
    public int PictureHeight => (_registers[9] & 0x80) != 0 ? 212 : 192;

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
    ///  Gets the frame's line that the picture starts on, with register 18's adjustment.
    /// </summary>
    public int PictureTop
    {
        get
        {
            // The top border is 26 lines, or 53 in a PAL frame, and ten fewer with 212 lines of picture.
            int border = (_registers[9] & 0x02) != 0 ? 53 : 26;
            if (PictureHeight == 212) { border -= 10; }
            return TopBlankLines + border - Signed(_registers[18] >> 4);
        }
    }

    /// <summary>
    ///  Gets whether the chip's INT output is asserted: the frame flag is set and register 1 enables its interrupt, or
    ///  the line flag is and register 0 enables its.
    /// </summary>
    public bool InterruptRequest =>
        (_frameFlag && (_registers[1] & 0x20) != 0) || (_lineFlag && (_registers[0] & 0x10) != 0);

    private bool IsScreenOn => (_registers[1] & 0x40) != 0;

    private bool IsText => Mode is V9938Mode.Text1 or V9938Mode.Text2;

    // Status register 2's VR the other way round.
    private bool IsInPicture => !_pictureEnded;

    /// <summary>
    ///  Resets the chip: the registers 0 but the color burst's, the reset palette, no command, and the beam at the
    ///  frame's first line. Video memory keeps what it holds.
    /// </summary>
    public void Reset()
    {
        Array.Clear(_registers);
        _registers[21] = 0x3B;
        _registers[22] = 0x05;
        s_resetPalette.CopyTo(_palette, 0);
        _address = 0;
        _readAhead = 0;
        _secondByte = false;
        _secondColorByte = false;
        _frameFlag = false;
        _tooManySprites = false;
        _collision = false;
        _spriteNumber = 31;
        _lineFlag = false;
        _collisionX = 0;
        _collisionY = 0;
        _line = 0;
        _clock = 0;
        _nextStop = PictureStartClock;
        _pictureLine = -PictureTop;
        _pictureEnded = true;
        _secondField = false;
        _alternate = false;
        _alternateFrames = 0;
        ResetCommands();
    }

    /// <summary>
    ///  Gets a color of the palette.
    /// </summary>
    /// <param name="color">The color, 0-15.</param>
    /// <returns>Its red, green and blue levels, each 0-7.</returns>
    public (int Red, int Green, int Blue) GetPaletteColor(int color)
    {
        int value = _palette[color & 15];
        return ((value >> 3) & 7, value >> 6, value & 7);
    }

    /// <summary>
    ///  Gets where <see cref="Memory"/> holds an address of the video memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>
    ///  The address itself, or in GRAPHIC 6 and 7 half of it, in the memory's second half for an odd address: those
    ///  modes read both halves at once, two bytes at a time.
    /// </returns>
    public int MemoryIndex(int address)
    {
        address &= VideoMemorySize - 1;
        return Mode is V9938Mode.Graphic6 or V9938Mode.Graphic7 ? (address >> 1) | ((address & 1) << 16) : address;
    }

    /// <summary>
    ///  Reads port 0: the byte read ahead from video memory, then reads the next.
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
    ///  Writes port 0: the byte to video memory at the address, which steps on.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteData(byte value)
    {
        if (!IsExpansionSelected) { _memory[MemoryIndex(Address)] = value; }
        _readAhead = value;
        StepAddress();
        _secondByte = false;
    }

    /// <summary>
    ///  Reads port 1: the status register that register 15 names, with what the read clears.
    /// </summary>
    /// <returns>The status.</returns>
    public byte ReadStatus()
    {
        int register = _registers[15] & 15;
        byte value = PeekStatus(register);
        _secondByte = false;
        switch (register)
        {
            case 0:
                _frameFlag = false;
                _tooManySprites = false;
                _collision = false;
                break;
            case 1:
                _lineFlag = false;
                break;
            case 5:
                _collisionX = 0;
                _collisionY = 0;
                break;
            case 7:
                _transferReady = false;
                break;
        }

        return value;
    }

    /// <summary>
    ///  Gets a status register, without what a read clears.
    /// </summary>
    /// <param name="register">The register, 0-9.</param>
    /// <returns>The status, or <c>$FF</c> for a register the chip doesn't have.</returns>
    public byte PeekStatus(int register) => register switch
    {
        0 => (byte)(Bit(_frameFlag, 0x80) | Bit(_tooManySprites, 0x40) | Bit(_collision, 0x20) | _spriteNumber),

        // The light pen's flags are 0. Bits 1-5 are the chip's identification number, 0 or the V9958's 2.
        1 => (byte)(Bit(_isV9958, 0x04) | Bit(_lineFlag, 0x01)),
        2 => (byte)(0x0C | BeamStatus | CommandStatus),
        3 => (byte)_collisionX,
        4 => (byte)(0xFE | (_collisionX >> 8)),
        5 => (byte)_collisionY,
        6 => (byte)(0xFC | (_collisionY >> 8)),
        7 => _registers[44],
        8 => (byte)_borderX,
        9 => (byte)(0xFE | (_borderX >> 8)),
        _ => 0xFF
    };

    // Status register 2's VR, HR and EO.
    private int BeamStatus => Bit(!IsInPicture, 0x40) | Bit(!IsAcrossPicture, 0x20) | Bit(_secondField, 0x02);

    // Its TR, BD and CE.
    private int CommandStatus =>
        Bit(_transferReady, 0x80) | Bit(_borderFound, 0x10) | Bit(IsCommandRunning, 0x01);

    private static int Bit(bool flag, int bit) => flag ? bit : 0;

    private bool IsAcrossPicture => IsText
        ? _clock is >= TextStartClock and < TextEndClock
        : _clock is >= PictureStartClock and < PictureEndClock;

    /// <summary>
    ///  Writes port 1: the first or second byte of a register write or of an address.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteControl(byte value)
    {
        if (!_secondByte)
        {
            _firstByte = value;
            _secondByte = true;
            return;
        }

        _secondByte = false;
        if ((value & 0x80) != 0)
        {
            WriteRegister(value & 0x3F, _firstByte);
            return;
        }

        _address = ((value & 0x3F) << 8) | _firstByte;
        if ((value & 0x40) == 0) { ReadAhead(); }
    }

    /// <summary>
    ///  Writes port 2: the first or second byte of the color register 16 names. The first has red in bits 4-6 and blue
    ///  in bits 0-2, the second green in bits 0-2, and register 16 steps on after it.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WritePalette(byte value)
    {
        if (!_secondColorByte)
        {
            _firstColorByte = value;
            _secondColorByte = true;
            return;
        }

        _secondColorByte = false;
        int color = _registers[16] & 15;
        _palette[color] = Color(_firstColorByte >> 4, value, _firstColorByte);
        _registers[16] = (byte)((color + 1) & 15);
    }

    /// <summary>
    ///  Writes port 3: the register that register 17 names, which steps on unless its bit 7 is set. Register 17 itself
    ///  can't be written this way.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteIndirect(byte value)
    {
        int pointer = _registers[17];
        int register = pointer & 0x3F;
        if (register != 17) { WriteRegister(register, value); }
        if ((pointer & 0x80) == 0) { _registers[17] = (byte)((register + 1) & 0x3F); }
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register, 0-63; those the chip doesn't have keep the value and do nothing.</param>
    /// <param name="value">The value.</param>
    public void WriteRegister(int register, byte value)
    {
        register &= 0x3F;
        _registers[register] = value;
        switch (register)
        {
            case 13:
                StartAlternating();
                break;
            case 16:
                _secondColorByte = false;
                break;
            case 44:
                WriteTransfer();
                break;
            case 46:
                StartCommand();
                break;
        }
    }

    /// <summary>
    ///  Runs the chip for master clocks: its command, and each line drawn as the beam reaches its picture.
    /// </summary>
    /// <param name="clocks">The master clocks.</param>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void Run(int clocks)
    {
        if (_command == 0 && (uint)clocks < (uint)(_nextStop - _clock))
        {
            _clock += clocks;
            return;
        }

        RunThroughStops(clocks);
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void RunThroughStops(int clocks)
    {
        while (clocks > 0)
        {
            int step = Math.Min(clocks, _nextStop - _clock);
            RunCommand(step);
            _clock += step;
            clocks -= step;
            switch (_clock)
            {
                case PictureStartClock:
                    DrawLine();
                    _nextStop = PictureEndClock;
                    break;

                case PictureEndClock:
                    EndPictureLine();
                    _nextStop = ClocksPerLine;
                    break;
                case ClocksPerLine:
                    StartLine();
                    _nextStop = PictureStartClock;
                    break;
            }
        }
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        if (scanned)
        {
            for (int index = 0; index < _frame.Length; index++)
            {
                output[index] = GetRgba(_frame[index]);
            }

            return;
        }

        bool interlaced = (_registers[9] & 0x08) != 0;
        for (int index = 0; index < Height; index++)
        {
            // Without interlace a line's two rows are the same.
            if (interlaced || (index & 1) == 0)
            {
                _drawsSecondField = interlaced ? (index & 1) != 0 : _secondField;
                DrawCurrentRow(FirstShownLine + (index / 2));
            }

            Span<uint> destination = output.Slice(index * FrameWidth, FrameWidth);
            for (int pixel = 0; pixel < FrameWidth; pixel++)
            {
                destination[pixel] = GetRgba(_spareRow[pixel]);
            }
        }
    }

    // Draws a line of the frame, as the registers and the memory are now, into the spare row.
    private void DrawCurrentRow(int line)
    {
        if (line < TopBlankLines || line >= LinesPerFrame - BottomBlankLines)
        {
            Array.Clear(_spareRow);
            return;
        }

        int pictureLine = line - PictureTop;
        bool inPicture = pictureLine >= 0 && pictureLine < PictureHeight;
        DrawRow(pictureLine, inPicture, _spareRow, updateStatus: false);
    }

    /// <summary>
    ///  Gets the color of a pixel of the last scanned frame.
    /// </summary>
    /// <param name="x">The pixel across, two to a dot, from the left border's first.</param>
    /// <param name="y">The row, two to a line, from the frame's top.</param>
    /// <returns>Its red, green and blue levels, each 0-7, or 0-31 for a YJK dot of a <see cref="V9958"/>.</returns>
    public (int Red, int Green, int Blue) ScannedColor(int x, int y)
    {
        int value = _frame[(y * FrameWidth) + x];
        if ((value & IsDeepColor) != 0) { return ((value >> 5) & 31, (value >> 10) & 31, value & 31); }
        return ((value >> 3) & 7, value >> 6, value & 7);
    }

    // The line of the chip's frame that is the monitor's first: its own first shown line when both have as many lines.
    private int FirstShownLine => TopBlankLines - ((_frameLines - ShownLines(LinesPerFrame)) / 2);

    private static int ShownLines(int lines) => lines - TopBlankLines - BottomBlankLines;

    // Register 18's four bits: 0-7 toward the top or left, 8-15 for -8 to -1 toward the bottom or right.
    private static int Signed(int nibble) => ((nibble & 15) ^ 8) - 8;

    private static ushort Color(int red, int green, int blue) =>
        (ushort)(((green & 7) << 6) | ((red & 7) << 3) | (blue & 7));

    private static uint[] CreateRgbaColors()
    {
        uint[] colors = new uint[512];
        for (int color = 0; color < colors.Length; color++)
        {
            uint rgba = (Level(color >> 3) << 24) | (Level(color >> 6) << 16) | (Level(color) << 8) | 0xFF;
            colors[color] = BitConverter.IsLittleEndian ? BinaryPrimitives.ReverseEndianness(rgba) : rgba;
        }

        return colors;

        static uint Level(int bits) => (uint)((((bits & 7) * 255) + 3) / 7);
    }

    private byte ReadMemory(int address) => _memory[MemoryIndex(address)];

    // Register 45's bit 6 turns the processor's accesses to expansion memory, which isn't fitted.
    private bool IsExpansionSelected => (_registers[45] & 0x40) != 0;

    private void ReadAhead()
    {
        _readAhead = IsExpansionSelected ? (byte)0xFF : ReadMemory(Address);
        StepAddress();
    }

    // A carry out of the address's 14 bits steps register 14 on, except in the TMS9918A's modes.
    private void StepAddress()
    {
        _address = (_address + 1) & 0x3FFF;
        if (_address == 0
            && Mode is not (V9938Mode.Graphic1 or V9938Mode.Graphic2 or V9938Mode.Multicolor or V9938Mode.Text1))
        {
            _registers[14] = (byte)((_registers[14] + 1) & 7);
        }
    }

    // Starts the next line, and the next frame after the last.
    private void StartLine()
    {
        _clock = 0;
        if (++_line >= LinesPerFrame)
        {
            ClearAroundFrame();
            _line = 0;
            _pictureLine = int.MinValue;
            _secondField = !_secondField;
            Frames++;
            StepAlternation();
        }

        // Until the picture's first line the registers can still move it.
        if (_pictureLine >= 0)
        {
            _pictureLine++;
        }
        else
        {
            _pictureLine = Math.Min(_line - PictureTop, 0);
            if (_pictureLine == 0) { _pictureEnded = false; }
        }

        // The line after the picture sets the frame flag. A program that changes the picture's height so that this line
        // never comes has the picture go on through the borders.
        if (_pictureLine == PictureHeight && !_pictureEnded)
        {
            _pictureEnded = true;
            _frameFlag = true;
        }
    }

    // The monitor's lines that a shorter frame has none for are black, whatever a longer one before it left there.
    private void ClearAroundFrame()
    {
        int above = Math.Clamp(-FirstShownLine, 0, _frameLines);
        int below = Math.Clamp(LinesPerFrame - FirstShownLine, 0, _frameLines);
        _frame.AsSpan(0, above * 2 * FrameWidth).Clear();
        _frame.AsSpan(below * 2 * FrameWidth).Clear();
    }

    // The line flag comes as the beam finishes the line register 19 names, counted as register 23 scrolls the picture
    // (the handbook, chapter 4, "Generating interrupts by the scanning line location"). It lasts only to the end of the
    // next line unless its interrupt is on. Lines count to 255, so that no line comes twice.
    private void EndPictureLine()
    {
        if (_pictureLine is >= 0 and <= 0xFF && ((_pictureLine + _registers[23]) & 0xFF) == _registers[19])
        {
            _lineFlag = true;
        }
        else if ((_registers[0] & 0x10) == 0)
        {
            _lineFlag = false;
        }
    }

    // Draws the line the beam is on into the frame.
    private void DrawLine()
    {
        _drawsSecondField = _secondField;
        int line = _line - FirstShownLine;
        if (line < 0 || line >= _frameLines)
        {
            // The status still follows a picture line that a monitor of the other standard can't show.
            if (IsInPicture) { DrawRow(_pictureLine, inPicture: true, _spareRow, updateStatus: true); }
            return;
        }

        // The second field's lines lie between the first's; without interlace a line fills both rows.
        bool interlaced = (_registers[9] & 0x08) != 0;
        Span<ushort> row = _frame.AsSpan(((line * 2) + (interlaced && _secondField ? 1 : 0)) * FrameWidth, FrameWidth);
        if (_line < TopBlankLines || _line >= LinesPerFrame - BottomBlankLines)
        {
            row.Clear();
        }
        else
        {
            DrawRow(_pictureLine, IsInPicture, row, updateStatus: true);
        }

        if (!interlaced) { row.CopyTo(_frame.AsSpan(((line * 2) + 1) * FrameWidth, FrameWidth)); }
    }

    // Register 13 has two times, each in units of ten frames: bits 4-7 the time TEXT 2's marked characters show
    // register 12's colors, or GRAPHIC 4 to 7 the even page, and bits 0-3 the time they show the usual ones.
    private void StartAlternating()
    {
        _alternate = (_registers[13] & 0xF0) != 0;
        _alternateFrames = (_registers[13] >> 4) * 10;
    }

    private void StepAlternation()
    {
        int on = _registers[13] >> 4;
        int off = _registers[13] & 15;
        if (on == 0 || off == 0 || --_alternateFrames > 0) { return; }
        _alternate = !_alternate;
        _alternateFrames = (_alternate ? on : off) * 10;
    }
}
