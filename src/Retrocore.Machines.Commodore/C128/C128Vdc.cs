// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The 8563 VDC: its registers and its own RAM, as the processor reaches them through the address and data registers
///  at <c>$D600</c> and <c>$D601</c> (the update address, the data register's reads and writes, block write and block
///  copy), its frame timing, and its display, which <see cref="Render"/> draws.
/// </summary>
/// <remarks>
///  <para>
///   From the guide's chapter 10 ("Programming the 80-column (8563) chip": "Block write and block copy", and the
///   register descriptions after it). <c>$D600</c> written selects a register; read, it is the status register, whose
///   bit 7 (update ready) is always 1 here, since every access completes at once; bit 6 (light pen) is 0, as nothing
///   drives the light pen; bit 5 is VBLANK; bits 0-2 are the version. <c>$D601</c> reads and writes the
///   selected register.
///  </para>
///  <para>
///   R18/R19 are the update address, high byte first. Writing either makes the chip read that location into R31.
///   Reading R31 returns that byte, then the chip steps the address and reads the next location into R31; writing R31
///   writes the location, steps the address and reads the next. Writing R30, the word count, runs a block write of
///   R31's byte (R24 bit 7 clear) or a block copy from the source address in R32/R33 (bit 7 set) over that many
///   locations, stepping R18/R19 (and R32/R33) past them. The guide says both that the chip reads the next location
///   into R31 after a write and that a block write writes "the data in R31", so the byte written last is kept apart
///   from the byte read, and a block write repeats the former (inferred). The guide's note that "one write cycle will
///   follow the initial write of data to R31" is why it says to write one less than the count wanted.
///  </para>
///  <para>
///   The RAM is the flat 128's 16K of 4416s (<c>parts.txt</c>: U23 and U25; R28 bit 4 is 0 for them, the guide
///   says). The chip "internally calculates 16-bit RAM addresses" (the guide's R28 entry), so R18/R19 and R32/R33
///   count all 16 bits, and the RAM sees the low 14, whatever R28 says: an inference from the 16K, since the guide's
///   row and column table for 4416s does not settle which address lines reach the RAM. A word count of 0 is taken as
///   256 (inferred: R30 is eight bits and a write starts the operation).
///  </para>
///  <para>
///   The version: the guide's table gives 0 for the 8563-R7A and 1 for the R8 and R9, and the kernal (318020, at
///   <c>$E17E</c>) reads it and, when it is not 0, writes a further register table. The default is 1, for the later
///   chips (an assumption about which chip a given 128 has).
///  </para>
///  <para>
///   The frame, from the timing registers (the guide's register reference): a scan line is R0 + 1 characters of
///   R22(7-4) + 1 dots, or with R25 bit 4 (pixel double width; the guide's heading says R25(5), its text bit 4) of
///   R22(7-4) pixels of two dots each; a frame is R4 + 1 character rows of R9 + 1 scan lines, plus R5 lines; the
///   displayed rows are R6, and the status register's VBLANK is set from the end of the displayed rows to the end of
///   the frame (inferred: the guide says only that the bit is high in vertical blanking). The dot clock is 16 MHz: the
///   310378 schematics' sheet 2 wires the 16 MHz crystal module Y1's output to the 8563's DCLK (pin 2).
///  </para>
///  <para>
///   The display (the guide's chapter 10, R12-R15 and R20-R29, and its attribute table): in text mode (R25 bit 7 clear)
///   each of R6 rows of R1 characters takes a pointer from R12/R13 on, and with attributes (R25 bit 6) an attribute
///   from R20/R21 on, each row stepping R1 + R27 bytes. A character's scan lines are 16 bytes from the character set at
///   R28(7-5) (32 from R28(7-6) with R9 above 15), the alternate attribute (bit 7) taking the next 256. Bits 0-3 of an
///   attribute are the foreground RGBI, bit 4 blinks, bit 5 underlines on R29's scan line, bit 6 reverses; without
///   attributes the foreground is R26(7-4). R26(3-0) is the background, R24 bit 6 reverses the screen, and R24 bit 5
///   picks the blink rate (1/16 or 1/32 of the frame rate). The cursor at R14/R15 reverses scan lines R10(4-0) to
///   R11(4-0) - 1, as R10(6-5) has it: solid, none, or blinking at 1/16 or 1/32 of the frame rate. In bitmap mode (R25
///   bit 7) each scan line takes R1 bytes from R12/R13 on, stepping R1 + R27, in the character cell's attribute's
///   colours, foreground bits 0-3 and background bits 4-7 (the guide's bitmap R12/R13 entry), or R26's. <see
///   cref="Render"/> draws a character's pixels, R22(7-4) + 1 (R22(7-4) in pixel double width, each pixel two dots): of
///   those R22(3-0) shows, the first 8 come from its byte, reversed as the attribute, the cursor and R24 bit 6 have it;
///   the rest, and the intercharacter space, are the background's, or in semigraphic mode (R25 bit 5) the last shown
///   pixel's (reversing the space too is left out: the guide says only that it is "normally forced to the background
///   color"). Vertical smooth scrolling starts R24(4-0) scan lines into the first row, and horizontal smooth scrolling
///   starts each line some pixels in, from the row's R27 extra characters (the guide's R24(4-0) entry and its two
///   accounts of horizontal scrolling). On the R8 and R9 it is R22(7-4) - R25(3-0) pixels, R25(3-0) = R22(7-4) being
///   unscrolled, and R22(3-0) = (shown + R25(3-0)) modulo the character's pixels (the register reference's R25(3-0)
///   entry, whose table this follows). On the 8563-R7A (version 0) it is R25(3-0) pixels, with R22(3-0) + 1 - R25(3-0)
///   pixels shown (chapter 10's "Smooth horizontal scrolling", which has the program raise R22(3-0) with R25(3-0)).
///   That chapter 10's account is the R7A's is inferred from the guide's table of R25 values, $40 for the R7A and $47
///   for the R8 and R9, which these two readings make unscrolled; here the other chip's value moves every line 7
///   pixels, more than the edge trouble the guide's note describes. On the R8 and R9, R22(3-0) at or above the
///   character's pixels, the setting for no intercharacter space, shows the whole character at any scroll (the R22(3-0)
///   entry); on the R7A the no-space setting follows chapter 10's arithmetic, R22(3-0) rising with the scroll. In pixel
///   double width R22(3-0) is one more (the R22(3-0) entry), and the modulus is then R22(7-4) (inferred: the guide
///   doesn't cover scrolling in double width). The picture leaves out interlace and the borders.
///  </para>
///  <para>
///   When R1, R9 or R22 to R29 change partway down the display, <see cref="Render"/> draws the last whole frame, each
///   scan line with the registers as they were when it started. The guide doesn't say when in a line or a frame each
///   register counts, so this rests on Risen from Oblivion by Oxyron and Crest, written and timed on real 128s: it
///   writes R26 and R25 just before a line that they are for, R27 before the end of the line it steps from, and R9 in
///   the middle of a row's last line. A line is one or the other here: a change within a line shows from the next.
///   The start addresses count at a frame's start there, as the MC6845's data sheet has it; MAME takes them as the
///   display ends, and no measurement decides. A frame without such a change is drawn with the registers as they are
///   now. The RAM is read, and the cursor placed, as the picture is drawn, not as the lines were scanned.
///  </para>
/// </remarks>
internal sealed class C128Vdc
{
    private const int UpdateHigh = 18;
    private const int UpdateLow = 19;
    private const int CopyMode = 24;
    private const int WordCount = 30;
    private const int Data = 31;
    private const int SourceHigh = 32;
    private const int SourceLow = 33;
    private const int AddressMask = 0x3FFF;

    // The dot clock, 16 MHz (the 310378 schematics: crystal module Y1 on DCLK).
    private const double DotHertz = 16_000_000;

    private readonly byte[] _ram = new byte[0x4000];
    private readonly double _dotsPerCycle;
    private readonly int _version;
    private double _dotPhase;
    private int _dot;
    private int _lineDots;

    // The character row and the scan line in it, or the extra line of R5 after the last row.
    private int _row;
    private int _scan;
    private bool _isRowsLast = true;
    private int _extraLine;
    private bool _isExtra;

    // The addresses of the scanned line's first character, or bitmap byte, and attribute.
    private int _pointers;
    private int _bitmap;
    private int _attributes;

    // The displayed lines of the frame being scanned and of the last, with the registers that each was drawn with.
    private C128VdcFrame _scanning = new();
    private C128VdcFrame _scanned = new();
    private bool _isRunEnded = true;
    private C128VdcLine[] _drawn = [];
    private readonly byte[] _registers = new byte[0x40];
    private int _selected;

    // The byte last written to R31, which a block write repeats; R31's reads return the location the chip read last.
    private byte _written;

    // The character ROM's glyphs by their 8 scan lines (little-endian), from KnowGlyphs.
    private Dictionary<ulong, char>? _glyphs;

    /// <summary>
    ///  Creates the VDC at power-on.
    /// </summary>
    /// <param name="cpuHertz">The processor's 1 MHz clock, against which <see cref="Tick"/> runs the dot clock.</param>
    /// <param name="version">The status register's version: 0 for the 8563-R7A, 1 for the R8 and R9.</param>
    public C128Vdc(double cpuHertz = 1_022_727, int version = 1)
    {
        _dotsPerCycle = DotHertz / cpuHertz;
        _version = version & 7;
        UpdateTiming();
    }

    /// <summary>
    ///  Gets the frames the chip has scanned since power-on.
    /// </summary>
    public long Frames { get; private set; }

    /// <summary>
    ///  Gets whether the scan is in the vertical blanking interval.
    /// </summary>
    public bool VerticalBlank => _isExtra || _row >= Rows;

    /// <summary>
    ///  Gets the characters on each displayed row, R1.
    /// </summary>
    public int Columns => _registers[1];

    /// <summary>
    ///  Gets the displayed character rows, R6.
    /// </summary>
    public int Rows => _registers[6];

    /// <summary>
    ///  Gets the scan lines in a character row, R9 + 1.
    /// </summary>
    public int CharacterHeight => (_registers[9] & 0x1F) + 1;

    /// <summary>
    ///  Gets the width of <see cref="Render"/>'s picture: each displayed character's pixels, two dots each in pixel
    ///  double width. When the last frame changed partway, it is that of its widest lines.
    /// </summary>
    public int Width
    {
        get
        {
            if (!_scanned.IsSplit) { return DisplayedDots(_registers); }
            int width = 0;
            for (int run = 0; run < _scanned.Runs; run++)
            {
                width = Math.Max(width, DisplayedDots(_scanned.Registers(run)));
            }

            return width;
        }
    }

    /// <summary>
    ///  Gets the height of <see cref="Render"/>'s picture: the displayed rows' scan lines, or those of the last frame if
    ///  it changed partway.
    /// </summary>
    public int Height => _scanned.IsSplit ? _scanned.Count : Rows * CharacterHeight;

    /// <summary>
    ///  Gets the address of the top-left character's pointer, R12/R13.
    /// </summary>
    public int DisplayStart => (_registers[12] << 8) | _registers[13];

    /// <summary>
    ///  Gets the address of the top-left character's attribute, R20/R21.
    /// </summary>
    public int AttributeStart => (_registers[20] << 8) | _registers[21];

    /// <summary>
    ///  Gets the cursor's address, R14/R15.
    /// </summary>
    public int CursorAddress => (_registers[14] << 8) | _registers[15];

    /// <summary>
    ///  Gets the VDC's RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the update address, R18/R19, all 16 bits.
    /// </summary>
    public int UpdateAddress => (_registers[UpdateHigh] << 8) | _registers[UpdateLow];

    /// <summary>
    ///  Reads <c>$D600</c> (even) or <c>$D601</c> (odd).
    /// </summary>
    /// <param name="offset">The offset from <c>$D600</c>; bit 0 is decoded.</param>
    /// <returns>The status register, or the selected register.</returns>
    public byte Read(int offset)
    {
        if ((offset & 1) == 0)
        {
            return Status;
        }

        byte value = _registers[_selected];
        if (_selected == Data)
        {
            SetUpdateAddress(UpdateAddress + 1);
        }

        return value;
    }

    /// <summary>
    ///  Reads <c>$D600</c> or <c>$D601</c> without a read's side effects: reading R31 does not step the address.
    /// </summary>
    /// <param name="offset">The offset from <c>$D600</c>; bit 0 is decoded.</param>
    /// <returns>The status register, or the selected register.</returns>
    public byte Peek(int offset) => (offset & 1) == 0 ? Status : _registers[_selected];

    /// <summary>
    ///  Reads a register without side effects.
    /// </summary>
    /// <param name="register">The register, 0-63.</param>
    /// <returns>Its value as last written or set.</returns>
    public byte PeekRegister(int register) => _registers[register & 0x3F];

    /// <summary>
    ///  Runs the dot clock for one of the processor's 1 MHz cycles.
    /// </summary>
    public void Tick()
    {
        _dotPhase += _dotsPerCycle;
        int dots = (int)_dotPhase;
        _dotPhase -= dots;
        _dot += dots;
        int lineDots = _lineDots;
        while (_dot >= lineDots)
        {
            _dot -= lineDots;
            NextLine();
        }
    }

    // Ends a scan line and starts the next. As in the Motorola 6845, whose registers R0 to R17 the chip has, the
    // counters of rows and of a row's lines are compared with R4 and R9 for equality, and the start addresses count
    // at a frame's start. Whether a line is its row's last is settled as it starts: Risen from Oblivion writes R9 in
    // the middle of a row's last line, and its rows make the 312 lines of a PAL frame only if that counts from the next
    // row (see C128VdcDisplayTests).
    private void NextLine()
    {
        int stride = Columns + _registers[27];
        _bitmap += stride;
        if (_isExtra)
        {
            _extraLine++;
        }
        else if (!_isRowsLast)
        {
            _scan = (_scan + 1) & 0x1F;
        }
        else
        {
            _scan = 0;
            _pointers += stride;
            _attributes += stride;
            _isExtra = _row == _registers[4];
            _row = (_row + 1) & 0xFF;

            // R4 was lowered below the row, so the rows come round again: only their last display is the frame's. With
            // the highest R4 the count comes round too, but as the frame's last row ends, whose display is kept.
            if (_row == 0 && !_isExtra)
            {
                _scanning.Clear();
                _isRunEnded = true;
            }
        }

        if (_isExtra && _extraLine >= (_registers[5] & 0x1F))
        {
            _isExtra = false;
            _extraLine = 0;
            _row = 0;
            _pointers = _bitmap = DisplayStart;
            _attributes = AttributeStart;
            Frames++;
            (_scanning, _scanned) = (_scanned, _scanning);
            _scanning.Clear();
            _isRunEnded = true;
        }

        _isRowsLast = _scan == (_registers[9] & 0x1F);
        if (VerticalBlank) { return; }
        if (_isRunEnded) { _scanning.AddRun(_registers); }
        _isRunEnded = false;
        _scanning.AddLine(new(_pointers, _bitmap, _attributes, _scan));
    }

    /// <summary>
    ///  Teaches <see cref="ReadTextScreen"/> the character ROM's glyphs, so that it reads each character by what its
    ///  glyph in the VDC's RAM draws rather than by its pointer.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The kernal copies the character ROM's 128 sets into the VDC's RAM, upper case first and lower case as the
    ///   alternate set, so its pointers are screen codes; CP/M's BIOS loads the same glyphs in ASCII order. Reading the
    ///   glyph a cell draws reads both, and BASIC's lower case, without knowing which program wrote the screen.
    ///  </para>
    /// </remarks>
    /// <param name="sets">
    ///  The upper- and lower-case sets, 512 glyphs of 8 bytes: each set's 128 characters, then their reversals.
    /// </param>
    public void KnowGlyphs(ReadOnlySpan<byte> sets)
    {
        Dictionary<ulong, char> glyphs = [];
        for (int glyph = 0; glyph < sets.Length / 8; glyph++)
        {
            // Each set is 128 glyphs and their 128 reversals; a reversed glyph reads as its character.
            bool lowerCase = (glyph & 0x100) != 0;
            char character = Character(glyph & 0x7F, lowerCase);
            glyphs.TryAdd(BitConverter.ToUInt64(sets.Slice(glyph * 8, 8)), character);
        }

        _glyphs = glyphs;
    }

    /// <summary>
    ///  Reads the displayed text as characters. With the glyphs from <see cref="KnowGlyphs"/>, each cell reads as the
    ///  character its glyph draws (from the set and alternate set at R28, as <see cref="Render"/> picks them, reversed
    ///  or not), and a glyph that is none of the ROM's, such as one a program redefined or one not yet loaded, as a
    ///  space. Without them the pointers from R12/R13 read as screen codes, <c>$00-$1F</c> as <c>@A-Z[£]↑←</c> (£ as
    ///  <c>\</c> and the arrows as <c>^</c> and <c>_</c>), <c>$20-$3F</c> as themselves, <c>$80-$FF</c> as their
    ///  <c>$00-$7F</c> codes, and the rest as spaces. In bitmap mode (R25 bit 7) there is no text: every row is spaces.
    /// </summary>
    /// <returns>The displayed rows.</returns>
    public string[] ReadTextScreen()
    {
        string[] lines = new string[Rows];
        char[] line = new char[Columns];
        int stride = Columns + _registers[27];
        bool attributes = (_registers[25] & 0x40) != 0;
        bool tall = (_registers[9] & 0x1F) > 15;
        int characterSet = tall ? (_registers[28] & 0xC0) << 8 : (_registers[28] & 0xE0) << 8;
        int characterBytes = tall ? 32 : 16;
        if ((_registers[25] & 0x80) != 0)
        {
            Array.Fill(lines, new string(' ', Columns));
            return lines;
        }

        for (int row = 0; row < Rows; row++)
        {
            for (int column = 0; column < Columns; column++)
            {
                int cell = (row * stride) + column;
                int character = _ram[(DisplayStart + cell) & AddressMask];
                if (_glyphs is null)
                {
                    line[column] = Character(character & 0x7F, lowerCase: false);
                    continue;
                }

                if (attributes && (_ram[(AttributeStart + cell) & AddressMask] & 0x80) != 0)
                {
                    character += 256;
                }

                ulong glyph = 0;
                int address = characterSet + (character * characterBytes);
                for (int scan = 0; scan < 8; scan++)
                {
                    glyph |= (ulong)_ram[(address + scan) & AddressMask] << (scan * 8);
                }

                line[column] = _glyphs.GetValueOrDefault(glyph, ' ');
            }

            lines[row] = new string(line);
        }

        return lines;
    }

    /// <summary>
    ///  Reads a screen code, <c>$00-$7F</c>, as a character of the upper-case set (see <see cref="ReadTextScreen"/>)
    ///  or the lower-case set (see <see cref="C128Machine.ReadTextScreen"/>).
    /// </summary>
    /// <param name="code">The screen code without its reverse bit.</param>
    /// <param name="lowerCase">Whether the lower-case set draws it.</param>
    /// <returns>The character, or a space for a graphic.</returns>
    internal static char Character(int code, bool lowerCase) => code switch
    {
        0 => '@',
        < 0x1B when lowerCase => (char)(code + 0x60),
        < 0x20 => (char)(code + 0x40),
        < 0x40 => (char)code,
        >= 0x41 and <= 0x5A when lowerCase => (char)code,
        _ => ' '
    };

    /// <summary>
    ///  Draws the displayed part of the frame as RGBI colours, 0-15 (bit 3 red, 2 green, 1 blue, 0 intensity), one byte
    ///  a dot, <see cref="Width"/> by <see cref="Height"/>.
    /// </summary>
    /// <param name="pixels">The picture, at least <see cref="Width"/> × <see cref="Height"/> bytes.</param>
    public void Render(Span<byte> pixels)
    {
        int width = Width;
        if (_scanned.IsSplit)
        {
            for (int run = 0; run < _scanned.Runs; run++)
            {
                ReadOnlySpan<C128VdcLine> lines = _scanned.Lines(run, out int first);
                DrawLines(pixels[(first * width)..], width, _scanned.Registers(run), lines);
            }

            return;
        }

        int count = Height;
        if (_drawn.Length < count) { _drawn = new C128VdcLine[count]; }
        int height = CharacterHeight;
        int stride = Columns + _registers[27];
        for (int y = 0; y < count; y++)
        {
            int cells = y / height * stride;
            _drawn[y] = new(DisplayStart + cells, DisplayStart + (y * stride), AttributeStart + cells, y % height);
        }

        DrawLines(pixels, width, _registers, _drawn.AsSpan(0, count));
    }

    // Draws lines with the registers' colors, sizes and scrolls. The cursor is where it is now.
    private void DrawLines(Span<byte> pixels, int width, ReadOnlySpan<byte> registers, ReadOnlySpan<C128VdcLine> lines)
    {
        int columns = registers[1];
        int height = (registers[9] & 0x1F) + 1;
        int stride = columns + registers[27];
        bool bitmap = (registers[25] & 0x80) != 0;
        bool attributes = (registers[25] & 0x40) != 0;
        bool semigraphic = (registers[25] & 0x20) != 0;
        bool reverseScreen = (registers[24] & 0x40) != 0;
        int background = registers[26] & 0x0F;
        int plainForeground = registers[26] >> 4;
        int displayedLines = (registers[23] & 0x1F) + 1;
        int underline = registers[29] & 0x1F;
        int characterPixels = CharacterPixels(registers);
        int pixelDots = PixelDots(registers);
        int horizontalScroll = Math.Min(HorizontalScroll(registers), characterPixels - 1);
        int verticalScroll = registers[24] & 0x1F;
        int shown = DisplayedPixels(registers, characterPixels);
        bool blinkOn = (Frames & ((registers[24] & 0x20) != 0 ? 16 : 8)) != 0;
        int cursorMode = (_registers[10] >> 5) & 3;
        bool cursorOn = cursorMode switch
        {
            0 => true,
            1 => false,
            2 => (Frames & 8) == 0,
            _ => (Frames & 16) == 0
        };

        bool tall = (registers[9] & 0x1F) > 15;
        int characterSet = tall ? (registers[28] & 0xC0) << 8 : (registers[28] & 0xE0) << 8;
        int characterBytes = tall ? 32 : 16;

        // Lines can be narrower than the picture, which is as wide as the frame's widest.
        int screenPixels = columns * characterPixels;
        for (int y = 0; y < lines.Length; y++)
        {
            Span<byte> line = pixels.Slice(y * width, width);
            line[(screenPixels * pixelDots)..].Fill((byte)background);

            // Vertical smooth scrolling starts R24(4-0) scan lines into the first row, showing part of one more row.
            C128VdcLine scanned = lines[y];
            int scan = scanned.Scan;
            int cells = 0;
            if (scan < height)
            {
                cells = (scan + verticalScroll) / height * stride;
                scan = (scan + verticalScroll) % height;
            }

            int pointers = scanned.Pointers + cells;
            int attributeCells = scanned.Attributes + cells;
            int bitmapBytes = scanned.Bitmap + (verticalScroll * stride);

            // Horizontal smooth scrolling starts each line HorizontalScroll pixels into its first character, showing
            // part of the next character in the row's R27 beyond the displayed ones.
            int last = (screenPixels + horizontalScroll - 1) / characterPixels;
            for (int column = 0; column <= last; column++)
            {
                int attribute = attributes ? _ram[(attributeCells + column) & AddressMask] : plainForeground;
                int foreground = attribute & 0x0F;
                int cellBackground = bitmap && attributes ? attribute >> 4 : background;
                int bits;
                bool invert = reverseScreen;
                if (bitmap)
                {
                    bits = _ram[(bitmapBytes + column) & AddressMask];
                }
                else
                {
                    int pointer = pointers + column;
                    int character = _ram[pointer & AddressMask];
                    if (attributes && (attribute & 0x80) != 0)
                    {
                        character += 256;
                    }

                    int glyph = characterSet + (character * characterBytes);
                    bits = scan < displayedLines ? _ram[(glyph + scan) & AddressMask] : 0;
                    if (attributes && (attribute & 0x20) != 0 && scan == underline)
                    {
                        bits = 0xFF;
                    }

                    if (attributes && (attribute & 0x10) != 0 && blinkOn)
                    {
                        bits = 0;
                    }

                    bool cursor = cursorOn && (pointer & 0xFFFF) == CursorAddress;
                    invert ^= cursor && scan >= (_registers[10] & 0x1F) && scan < (_registers[11] & 0x1F);
                    invert ^= attributes && (attribute & 0x40) != 0;
                }

                // The character's pixels that are on the line: scrolling cuts the first and last characters short.
                int left = (column * characterPixels) - horizontalScroll;
                int end = Math.Min(characterPixels, screenPixels - left);
                int pattern = Pattern(bits, shown, semigraphic, invert);
                for (int pixel = Math.Max(0, -left); pixel < end; pixel++)
                {
                    byte colour = (byte)((pattern & (0x8000 >> pixel)) != 0 ? foreground : cellBackground);
                    int x = (left + pixel) * pixelDots;
                    line[x] = colour;
                    if (pixelDots == 2) { line[x + 1] = colour; }
                }
            }
        }
    }

    /// <summary>
    ///  Writes <c>$D600</c> (even, selecting a register) or <c>$D601</c> (odd, the selected register).
    /// </summary>
    /// <param name="offset">The offset from <c>$D600</c>; bit 0 is decoded.</param>
    /// <param name="value">The byte.</param>
    public void Write(int offset, byte value)
    {
        if ((offset & 1) == 0)
        {
            _selected = value & 0x3F;
            return;
        }

        switch (_selected)
        {
            case UpdateHigh or UpdateLow:
                _registers[_selected] = value;
                Fetch();
                break;
            case Data:
                _written = value;
                _ram[UpdateAddress & AddressMask] = value;
                SetUpdateAddress(UpdateAddress + 1);
                break;
            case WordCount:
                _registers[WordCount] = value;
                RunBlock(value == 0 ? 256 : value);
                break;
            default:
                _registers[_selected] = value;
                _isRunEnded |= _selected is 1 or 9 or (>= 22 and <= 29);
                if (_selected is 0 or 22 or 25)
                {
                    UpdateTiming();
                }

                break;
        }
    }

    // Writes R31's byte, or copies from R32/R33, to count locations from R18/R19.
    private void RunBlock(int count)
    {
        bool copy = (_registers[CopyMode] & 0x80) != 0;
        int destination = UpdateAddress;
        int source = (_registers[SourceHigh] << 8) | _registers[SourceLow];
        byte data = _written;
        for (int i = 0; i < count; i++)
        {
            if (copy)
            {
                data = _ram[source & AddressMask];
                source++;
            }

            _ram[destination & AddressMask] = data;
            destination = (destination + 1) & 0xFFFF;
        }

        if (copy)
        {
            _registers[SourceHigh] = (byte)(source >> 8);
            _registers[SourceLow] = (byte)source;
        }

        _registers[UpdateHigh] = (byte)(destination >> 8);
        _registers[UpdateLow] = (byte)destination;
        Fetch();
    }

    private void SetUpdateAddress(int address)
    {
        address &= 0xFFFF;
        _registers[UpdateHigh] = (byte)(address >> 8);
        _registers[UpdateLow] = (byte)address;
        Fetch();
    }

    // Which of a character's pixels are the foreground's, the first in bit 15: the first 8 of its shown pixels are its
    // byte's bits, MSB first, reversed by invert; the rest are the background's, or in semigraphic mode the last shown
    // pixel's.
    private static int Pattern(int bits, int shown, bool semigraphic, bool invert)
    {
        int data = Math.Min(8, shown);
        if (data <= 0) { return 0; }
        int rest = 0xFFFF >> data;
        int pattern = ((invert ? bits ^ 0xFF : bits) << 8) & ~rest;
        return semigraphic && (pattern & (rest + 1)) != 0 ? pattern | rest : pattern;
    }

    // How many of a character's pixels are shown, as the class's remarks give it per version.
    private int DisplayedPixels(ReadOnlySpan<byte> registers, int characterPixels)
    {
        int field = (registers[22] & 0x0F) - ((registers[25] & 0x10) != 0 ? 1 : 0);
        int total = characterPixels;
        // On the R7A chapter 10's arithmetic covers the no-space setting too (R22(3-0) rising with the scroll).
        if (_version != 0 && field >= total)
        {
            return characterPixels;
        }

        int scroll = registers[25] & 0x0F;
        int shown;
        if (_version == 0)
        {
            shown = field + 1 - scroll;
        }
        else
        {
            shown = (((field - scroll) % total) + total) % total;
            if (shown == 0)
            {
                shown = total;
            }
        }

        return Math.Clamp(shown, 0, characterPixels);
    }

    // The pixels horizontal smooth scrolling starts each line in, as the class's remarks give it per version.
    private int HorizontalScroll(ReadOnlySpan<byte> registers) => _version == 0
        ? registers[25] & 0x0F
        : Math.Max(0, (registers[22] >> 4) - (registers[25] & 0x0F));

    private byte Status => (byte)(0x80 | (VerticalBlank ? 0x20 : 0) | _version);

    // A character's pixels: R22(7-4) + 1, or in pixel double width R22(7-4) (the guide's R22(7-4) entry).
    private static int CharacterPixels(ReadOnlySpan<byte> registers) =>
        (registers[25] & 0x10) != 0 ? Math.Max(1, registers[22] >> 4) : (registers[22] >> 4) + 1;

    // A pixel's dots: two in pixel double width (the guide's R25(5) entry, whose text names bit 4).
    private static int PixelDots(ReadOnlySpan<byte> registers) => (registers[25] & 0x10) != 0 ? 2 : 1;

    // A line's dots that show characters.
    private static int DisplayedDots(ReadOnlySpan<byte> registers) =>
        registers[1] * CharacterPixels(registers) * PixelDots(registers);

    // A character's dots.
    private int CharacterDots => CharacterPixels(_registers) * PixelDots(_registers);

    // A scan line's dots; never less than one character's, so a chip not yet set up still scans.
    private int LineDots => Math.Max(1, (_registers[0] + 1) * CharacterDots);

    // The chip reads the update address into R31.
    private void Fetch() => _registers[Data] = _ram[UpdateAddress & AddressMask];

    private void UpdateTiming() => _lineDots = LineDots;
}
