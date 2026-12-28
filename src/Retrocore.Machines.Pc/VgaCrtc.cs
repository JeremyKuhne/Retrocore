// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The VGA's CRT controller, which has the Enhanced Graphics Adapter's registers with more bits, and reads them back.
/// </summary>
/// <remarks>
///  <para>
///   From the registers' descriptions in "Video Subsystem (Type 1)", in IBM's <i>Personal System/2 Hardware Interface
///   Technical Reference</i> (May 1988), and its timing diagrams. A line has five characters more than its register
///   says, and a frame two lines more. The end registers hold only the low bits of the character or line at which a
///   signal ends.
///  </para>
///  <para>
///   The vertical blanking starts and ends a line after its registers, which IBM says of the start alone. Here that is
///   in the horizontal blanking that ends that line, so that the border's lines are whole ones. Each of the three
///   timing diagrams then comes out with the BIOS's values, with a border of the same height above and below. The
///   horizontal blanking is taken to come a character late too, though the text doesn't say so: the BIOS's modes of 80
///   columns have the diagram's width either way, and this puts a border of one character on each side of the picture
///   instead of two on its left. By the same reading the modes of 40 columns have a border that IBM says they don't.
///   The horizontal retrace is where its registers put it, which is two or three characters later than in the diagram.
///  </para>
///  <para>
///   Some of it IBM leaves to Video Seven's <i>V7 VGA Technical Reference Manual</i> (June 30, 1988): the cursor's
///   end register names its last line, the count by two wins over the count by four, and with the end horizontal
///   blanking register's bit 7 off, registers <c>10h</c> and <c>11h</c> read the memory address counter, where the
///   older adapter has its light pen. Where the two differ, IBM's is used, as for the skew of the cursor and the line
///   of the interrupt.
///  </para>
///  <para>
///   IBM asks for an even line compare when lines are doubled, for "the double scanning logic", and says no more. Here
///   the lower part of a split screen then waits for the end of the pair of lines, so both parts have only whole pairs.
///   An odd line compare is a pair's end itself. That the line of the line compare still belongs to the upper part, which
///   IBM leaves open, is from chapter 30 of Michael Abrash's <i>Graphics Programming Black Book</i> (1997). The refresh
///   cycles aren't modeled.
///  </para>
/// </remarks>
public sealed class VgaCrtc
{
    private const int EndHorizontalBlank = 0x03;
    private const int EndHorizontalRetrace = 0x05;
    private const int Overflow = 0x07;
    private const int PresetRowScan = 0x08;
    private const int MaximumScanLine = 0x09;
    private const int CursorStart = 0x0A;
    private const int CursorEnd = 0x0B;
    private const int VerticalRetraceEnd = 0x11;
    private const int Underline = 0x14;
    private const int ModeControl = 0x17;

    private byte[] _registers = new byte[0x19];
    private int _index;

    // The character of the line, the line of the frame, and whether the second of two lines is next where the vertical
    // counter or the row scan counter counts them by pairs.
    private int _character;
    private int _line;
    private bool _isHalfLine;
    private bool _isSecondScan;
    private int _rowStart;
    private int _startAddress;
    private bool _isBlankLine;
    private bool _isBlankCharacter;
    private bool _wasBlankCharacter;
    private bool _isRetrace;
    private int _retraces;
    private bool _isVerticalRetrace;
    private bool _startsSplit;
    private bool _hasInterrupt;
    private Action? _catchUp;

    /// <summary>
    ///  Creates a stand-alone controller.
    /// </summary>
    public VgaCrtc() { }

    /// <summary>
    ///  Creates a controller whose card scans ahead only as needed.
    /// </summary>
    /// <param name="catchUp">Runs the card to the current channel clock before an outside read.</param>
    internal VgaCrtc(Action catchUp) => _catchUp = catchUp;

    /// <summary>
    ///  Gets the registers.
    /// </summary>
    public ReadOnlySpan<byte> Registers => _registers;

    /// <summary>
    ///  Gets the line of the frame, from the picture's first.
    /// </summary>
    public int Line { get { _catchUp?.Invoke(); return _line; } }

    /// <summary>
    ///  Gets the line of the row of characters.
    /// </summary>
    public int RowScan { get { _catchUp?.Invoke(); return CurrentRowScan; } }

    /// <summary>
    ///  Gets the frames counted since power-on, which time the blinking.
    /// </summary>
    public int Fields { get { _catchUp?.Invoke(); return FieldCount; } }

    /// <summary>
    ///  Gets whether the picture is on now.
    /// </summary>
    public bool DisplayEnable { get { _catchUp?.Invoke(); return IsDisplaying; } }

    /// <summary>
    ///  Gets whether the beam is off now.
    /// </summary>
    public bool Blank { get { _catchUp?.Invoke(); return IsBlank; } }

    /// <summary>
    ///  Gets the horizontal retrace.
    /// </summary>
    public bool HorizontalSync { get { _catchUp?.Invoke(); return IsHorizontalSync; } }

    /// <summary>
    ///  Gets the vertical retrace.
    /// </summary>
    public bool VerticalSync { get { _catchUp?.Invoke(); return IsVerticalSync; } }

    /// <summary>
    ///  Gets the interrupt line.
    /// </summary>
    public bool Interrupt => _hasInterrupt && (_registers[VerticalRetraceEnd] & 0x20) == 0;

    /// <summary>
    ///  Gets the scan line of the character being drawn.
    /// </summary>
    internal int CurrentRowScan { get; private set; }

    /// <summary>
    ///  Gets the field count of the character being drawn.
    /// </summary>
    internal int FieldCount { get; private set; }

    /// <summary>
    ///  Gets whether the character being drawn is in the picture.
    /// </summary>
    internal bool IsDisplaying => IsDisplayLine && Cell >= 0 && Cell <= _registers[0x01];

    /// <summary>
    ///  Gets whether the character being drawn is blank.
    /// </summary>
    internal bool IsBlank => _isBlankLine || _wasBlankCharacter;

    /// <summary>
    ///  Gets the horizontal sync of the character being drawn.
    /// </summary>
    internal bool IsHorizontalSync =>
        IsRunning && ((_retraces >> ((_registers[EndHorizontalRetrace] >> 5) & 3)) & 1) != 0;

    /// <summary>
    ///  Gets the vertical sync of the character being drawn.
    /// </summary>
    internal bool IsVerticalSync => IsRunning && _isVerticalRetrace;

    /// <summary>
    ///  Gets the characters until the card can raise its IRQ, or null if the line cannot change on its own.
    /// </summary>
    internal int? CharactersUntilInterrupt
    {
        get
        {
            // The mask does not stop the latch, but a write that unmasks it catches up first.
            if (_hasInterrupt || (_registers[VerticalRetraceEnd] & 0x30) != 0x10) { return null; }
            int last = WithOverflow(0x06, 0, 5) + 1;
            int target = DisplayEnd + 1;
            if (target > last) { return null; }
            int lines = _line < target ? target - _line : Math.Max(1, last + 1 - _line) + target;
            if ((_registers[ModeControl] & 4) != 0) { lines = (lines * 2) - (_isHalfLine ? 1 : 0); }
            int length = _registers[0] + 5;
            return Math.Max(1, length - _character) + ((lines - 1) * length);
        }
    }

    /// <summary>
    ///  Gets how many more characters fit before a line ends or any display or retrace signal changes.
    /// </summary>
    internal int QuietCharacters
    {
        get
        {
            // A blanking transition can clock vertical blanking on the following character. Horizontal sync may
            // still be traveling through the four positions tapped by the retrace skew.
            if (_isBlankCharacter != _wasBlankCharacter || (_retraces & 0x0F) != (_isRetrace ? 0x0F : 0)) { return 0; }
            int remaining = _registers[0] + 4 - _character;
            int blankEnd = (_registers[EndHorizontalBlank] & 0x1F) | ((_registers[EndHorizontalRetrace] & 0x80) >> 2);
            int retraceEnd = _registers[EndHorizontalRetrace] & 0x1F;
            int blank = _isBlankCharacter ? NextWrappedMatch(blankEnd, _character, 0x3F) : _registers[0x02] - _character;
            int retrace = _isRetrace ? NextWrappedMatch(retraceEnd, _character, 0x1F) : _registers[0x04] - _character;
            Limit(ref remaining, blank);
            Limit(ref remaining, retrace);
            if (IsDisplayLine)
            {
                int cell = Cell;
                Limit(ref remaining, -cell);
                Limit(ref remaining, _registers[0x01] + 1 - cell);
            }

            return remaining;

            static int NextWrappedMatch(int end, int current, int mask) => ((end - current - 1) & mask) + 1;

            static void Limit(ref int remaining, int until)
            {
                if (until > 0 && until <= remaining) { remaining = until - 1; }
            }
        }
    }

    /// <summary>
    ///  Advances through characters with no change of the controller's signals.
    /// </summary>
    /// <param name="count">The characters after the current one, at most <see cref="QuietCharacters"/>.</param>
    internal void SkipQuietCharacters(int count)
    {
        _character += count;
        // QuietCharacters requires all four observable bits of the skew history to have settled.
        _retraces = _isRetrace ? -1 : 0;
    }

    /// <summary>
    ///  Gets the character in the line that shows now, from 0, whether or not the picture is on.
    /// </summary>
    internal int Cell => _character - ((_registers[EndHorizontalBlank] >> 5) & 3);

    /// <summary>
    ///  Gets whether the line compare has started the lower part of a split screen, up to the next frame.
    /// </summary>
    internal bool IsSplit { get; private set; }

    /// <summary>
    ///  Gets how many characters the preset row scan register's byte panning moves the picture to the left.
    /// </summary>
    internal int BytePanning => (_registers[PresetRowScan] >> 5) & 3;

    /// <summary>
    ///  Gets whether the row of characters is at the line of its underline.
    /// </summary>
    internal bool IsUnderline => CurrentRowScan == (_registers[Underline] & 0x1F);

    // The bits that the registers have.
    private static ReadOnlySpan<byte> Bits =>
    [
        0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F, 0xFF, 0x3F, 0x7F, 0xFF,
        0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F, 0xFF, 0xFF, 0xEF, 0xFF
    ];

    private bool IsRunning => (_registers[ModeControl] & 0x80) != 0;

    private bool IsDisplayLine => _line <= DisplayEnd;

    private int DisplayEnd => WithOverflow(0x12, 1, 6);

    private int RetraceStart => WithOverflow(0x10, 2, 7);

    private int BlankStart => WithOverflow(0x15, 3) | ((_registers[MaximumScanLine] & 0x20) << 4);

    private int LineCompare => WithOverflow(0x18, 4) | ((_registers[MaximumScanLine] & 0x40) << 3);

    /// <summary>
    ///  Copies the controller, to draw a whole frame with.
    /// </summary>
    /// <returns>The copy.</returns>
    internal VgaCrtc Clone()
    {
        VgaCrtc copy = (VgaCrtc)MemberwiseClone();
        copy._registers = [.. _registers];
        copy._catchUp = null;
        return copy;
    }

    /// <summary>
    ///  Gets the memory address of a character of the line, as the part's address pins have it.
    /// </summary>
    /// <param name="cell">The character.</param>
    /// <returns>The address, 16 bits.</returns>
    internal int AddressAt(int cell)
    {
        int mode = _registers[ModeControl];
        int address = CounterAt(cell);
        if ((_registers[Underline] & 0x40) != 0)
        {
            address = (address << 2) | ((address >> 12) & 3);
        }
        else if ((mode & 0x40) == 0)
        {
            address = (address << 1) | ((address >> ((mode & 0x20) != 0 ? 15 : 13)) & 1);
        }

        if ((mode & 0x01) == 0) { address = (address & ~0x2000) | ((CurrentRowScan & 1) << 13); }
        if ((mode & 0x02) == 0) { address = (address & ~0x4000) | ((CurrentRowScan & 2) << 13); }
        return address & 0xFFFF;
    }

    /// <summary>
    ///  Gets whether the cursor is at a character of the line.
    /// </summary>
    /// <param name="cell">The character.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsCursorAt(int cell)
    {
        int start = _registers[CursorStart];
        int end = _registers[CursorEnd];
        int skew = end >> 5;
        return (start & 0x20) == 0
            && CurrentRowScan >= start
            && CurrentRowScan <= (end & 0x1F)
            && cell >= skew
            && CounterAt(cell - skew) == ((_registers[0x0E] << 8) | _registers[0x0F]);
    }

    /// <summary>
    ///  Reads one of the two ports.
    /// </summary>
    /// <param name="port">0 for the index, 1 for the register.</param>
    /// <returns>The byte.</returns>
    internal byte Read(int port)
    {
        if (port == 0) { return (byte)_index; }
        if (_index >= _registers.Length) { return 0xFF; }
        bool readsCounter = _index is 0x10 or 0x11 && (_registers[EndHorizontalBlank] & 0x80) == 0;
        return readsCounter
            ? (byte)(CounterAt(_character) >> (_index == 0x10 ? 8 : 0))
            : _registers[_index];
    }

    /// <summary>
    ///  Writes one of the two ports.
    /// </summary>
    /// <param name="port">0 for the index, 1 for the register.</param>
    /// <param name="value">The byte.</param>
    internal void Write(int port, byte value)
    {
        if (port == 0)
        {
            _index = value & 0x1F;
            return;
        }

        if (_index >= _registers.Length) { return; }
        int bits = Bits[_index];

        // The protection leaves only the overflow register's bit of the line compare.
        if (_index <= Overflow && (_registers[VerticalRetraceEnd] & 0x80) != 0)
        {
            bits = _index == Overflow ? 0x10 : 0;
        }

        _registers[_index] = (byte)((_registers[_index] & ~bits) | (value & bits));
        if (_index == VerticalRetraceEnd && (value & 0x10) == 0) { _hasInterrupt = false; }
    }

    /// <summary>
    ///  Goes on by a character.
    /// </summary>
    internal void Tick()
    {
        if (++_character >= _registers[0x00] + 5)
        {
            _character = 0;
            NextLine();
        }

        // Each signal starts at its register's character and ends at the first after it with the end's low bits.
        if (_isBlankCharacter && !_wasBlankCharacter && _isHalfLine == ((_registers[ModeControl] & 0x04) != 0))
        {
            BlankLine();
        }

        _wasBlankCharacter = _isBlankCharacter;
        int blankEnd = (_registers[EndHorizontalBlank] & 0x1F) | ((_registers[EndHorizontalRetrace] & 0x80) >> 2);
        if (_character == _registers[0x02])
        {
            _isBlankCharacter = true;
        }
        else if ((_character & 0x3F) == blankEnd)
        {
            _isBlankCharacter = false;
        }

        if (_character == _registers[0x04])
        {
            _isRetrace = true;
        }
        else if ((_character & 0x1F) == (_registers[EndHorizontalRetrace] & 0x1F))
        {
            _isRetrace = false;
        }

        // The signal comes out up to three characters later.
        _retraces = (_retraces << 1) | (_isRetrace ? 1 : 0);
    }

    /// <summary>
    ///  Takes RESET.
    /// </summary>
    internal void Reset()
    {
        Array.Clear(_registers);
        _index = 0;
        _hasInterrupt = false;
        _isVerticalRetrace = false;
    }

    // The counter of a character in the line. It can go on at every second one, or at every fourth.
    private int CounterAt(int cell)
    {
        int shift = (_registers[ModeControl] & 0x08) != 0 ? 1 : (_registers[Underline] & 0x20) != 0 ? 2 : 0;
        return (_rowStart + (cell >> shift)) & 0xFFFF;
    }

    private int WithOverflow(int register, int bit8) =>
        _registers[register] | (((_registers[Overflow] >> bit8) & 1) << 8);

    private int WithOverflow(int register, int bit8, int bit9) =>
        WithOverflow(register, bit8) | (((_registers[Overflow] >> bit9) & 1) << 9);

    private void NextLine()
    {
        _isSecondScan = (_registers[MaximumScanLine] & 0x80) != 0 && !_isSecondScan;
        if (!_isSecondScan)
        {
            if (CurrentRowScan == (_registers[MaximumScanLine] & 0x1F))
            {
                CurrentRowScan = 0;
                _rowStart = (_rowStart + (_registers[0x13] * 2)) & 0xFFFF;
            }
            else
            {
                CurrentRowScan = (CurrentRowScan + 1) & 0x1F;
            }
        }

        _isHalfLine = (_registers[ModeControl] & 0x04) != 0 && !_isHalfLine;
        if (!_isHalfLine && _line == LineCompare) { _startsSplit = true; }

        // The lower part of a split screen is taken to start with the row scan counter's clock, at a pair's end.
        if (_startsSplit && !_isSecondScan)
        {
            CurrentRowScan = 0;
            _rowStart = 0;
            IsSplit = true;
            _startsSplit = false;
        }

        if (!_isHalfLine) { CountLine(); }
    }

    // The line whose picture has ended starts or ends the vertical blanking.
    private void BlankLine()
    {
        if (_line == BlankStart)
        {
            _isBlankLine = true;
        }
        else if ((_line & 0xFF) == _registers[0x16])
        {
            _isBlankLine = false;
        }
    }

    private void CountLine()
    {
        // This has happened already, but for a line that has no horizontal blanking.
        BlankLine();
        if (_line >= WithOverflow(0x06, 0, 5) + 1)
        {
            _line = 0;
            CurrentRowScan = _registers[PresetRowScan] & 0x1F;
            _rowStart = _startAddress;
            _isSecondScan = false;
            IsSplit = false;
            _startsSplit = false;
        }
        else
        {
            _line++;
        }

        if (_line == DisplayEnd + 1 && (_registers[VerticalRetraceEnd] & 0x10) != 0) { _hasInterrupt = true; }

        if (IsRunning && _line == RetraceStart)
        {
            _isVerticalRetrace = true;
            FieldCount++;
            _startAddress = (_registers[0x0C] << 8) | _registers[0x0D];
        }
        else if ((_line & 0x0F) == (_registers[VerticalRetraceEnd] & 0x0F) || !IsRunning)
        {
            _isVerticalRetrace = false;
        }
    }
}
