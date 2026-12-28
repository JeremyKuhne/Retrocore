// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The Enhanced Graphics Adapter's CRT controller, a custom part of IBM's that has a 6845's address and data ports and
///  mostly other registers.
/// </summary>
/// <remarks>
///  <para>
///   From its registers' descriptions in "IBM Enhanced Graphics Adapter" (August 2, 1984), in the <i>Technical
///   Reference Options and Adapters</i>. The registers count characters and lines, not rows of characters. A line has
///   two characters more than its register says. The text has a frame of as many lines as its register says, but two
///   more are what make the BIOS's modes the 262 lines of the color display and the 370 of the monochrome one.
///  </para>
///  <para>
///   The end registers hold only the low bits of the character or line at which a signal ends.
///  </para>
///  <para>
///   The skew of the display enable signal is what lines the picture up with the time that its bytes take to come
///   through the adapter, so here it moves the picture as well. The horizontal retrace end register's bit 7, which
///   makes a line's first address odd, and which the BIOS sets in the 350-line graphics modes with 64K, isn't modeled.
///  </para>
/// </remarks>
public sealed class EgaCrtc
{
    private const int EndHorizontalBlank = 0x03;
    private const int EndHorizontalRetrace = 0x05;
    private const int Overflow = 0x07;
    private const int CursorStart = 0x0A;
    private const int CursorEnd = 0x0B;
    private const int VerticalRetraceEnd = 0x11;
    private const int ModeControl = 0x17;

    private byte[] _registers = new byte[0x20];
    private int _index;

    // The character of the line, the line of the frame, and whether the line's second half of a doubled count is next.
    private int _character;
    private int _line;
    private bool _isHalfLine;
    private int _rowStart;
    private int _startAddress;
    private bool _isBlankLine;
    private bool _isBlankCharacter;
    private bool _isRetrace;
    private int _retraces;
    private bool _isCursorLine;
    private bool _hasInterrupt;
    private int _lightPen;

    /// <summary>
    ///  Gets the registers as last written.
    /// </summary>
    public ReadOnlySpan<byte> Registers => _registers;

    /// <summary>
    ///  Gets the line of the frame, from the picture's first.
    /// </summary>
    public int Line => _line;

    /// <summary>
    ///  Gets the line of the row of characters.
    /// </summary>
    public int RowScan { get; private set; }

    /// <summary>
    ///  Gets the frames counted since power-on, which time the blinking.
    /// </summary>
    public int Fields { get; private set; }

    /// <summary>
    ///  Gets whether the picture is on now.
    /// </summary>
    public bool DisplayEnable => IsDisplayLine && Cell >= 0 && Cell <= _registers[0x01];

    /// <summary>
    ///  Gets whether the beam is off now.
    /// </summary>
    public bool Blank => _isBlankLine || _isBlankCharacter;

    /// <summary>
    ///  Gets the horizontal retrace.
    /// </summary>
    public bool HorizontalSync =>
        IsRunning && ((_retraces >> ((_registers[EndHorizontalRetrace] >> 5) & 3)) & 1) != 0;

    /// <summary>
    ///  Gets the vertical retrace.
    /// </summary>
    public bool VerticalSync { get; private set; }

    /// <summary>
    ///  Gets the interrupt line, which goes to the bus's IRQ 2 and to the input status register 0.
    /// </summary>
    public bool Interrupt => _hasInterrupt && (_registers[VerticalRetraceEnd] & 0x20) == 0;

    /// <summary>
    ///  Gets the characters until IRQ 2 rises, or <see langword="null"/> if it won't.
    /// </summary>
    internal int? CharactersUntilInterrupt
    {
        get
        {
            // The mask does not stop the latch, but a write that unmasks it catches up first.
            if (_hasInterrupt || !IsRunning || (_registers[VerticalRetraceEnd] & 0x30) != 0x10) { return null; }
            int last = Extended(0x06, 0) + 1;
            int target = Extended(0x10, 2);
            if (target > last) { return null; }
            int lines = _line < target ? target - _line : Math.Max(1, last + 1 - _line) + target;
            if ((_registers[ModeControl] & 0x04) != 0) { lines = (lines * 2) - (_isHalfLine ? 1 : 0); }
            int length = _registers[0x00] + 2;
            return Math.Max(1, length - _character) + ((lines - 1) * length);
        }
    }

    /// <summary>
    ///  Gets how many more characters fit before the line ends or any signal changes.
    /// </summary>
    internal int QuietCharacters
    {
        get
        {
            // Wait for the retrace to pass through the skew.
            if ((_retraces & 0x0F) != (_isRetrace ? 0x0F : 0)) { return 0; }
            int remaining = _registers[0x00] + 1 - _character;
            Limit(ref remaining, _isBlankCharacter ? End(EndHorizontalBlank) : _registers[0x02] - _character);
            Limit(ref remaining, _isRetrace ? End(EndHorizontalRetrace) : _registers[0x04] - _character);
            if (IsDisplayLine)
            {
                Limit(ref remaining, -Cell);
                Limit(ref remaining, _registers[0x01] + 1 - Cell);
            }

            return Math.Max(0, remaining);

            static void Limit(ref int remaining, int until)
            {
                if (until > 0) { remaining = Math.Min(remaining, until - 1); }
            }
        }
    }

    /// <summary>
    ///  Advances by characters that change no signal.
    /// </summary>
    /// <param name="count">The characters, at most <see cref="QuietCharacters"/>.</param>
    internal void SkipQuietCharacters(int count) => _character += count;

    // The characters until a signal's end, the next with the register's low bits.
    private int End(int register) => ((_registers[register] - _character - 1) & 0x1F) + 1;

    /// <summary>
    ///  Gets the character in the line that shows now, from 0, whether or not the picture is on.
    /// </summary>
    internal int Cell => _character - ((_registers[EndHorizontalBlank] >> 5) & 3);

    private bool IsRunning => (_registers[ModeControl] & 0x80) != 0;

    private bool IsDisplayLine => _line <= Extended(0x12, 1);

    /// <summary>
    ///  Makes a copy that runs on its own.
    /// </summary>
    /// <returns>The copy.</returns>
    internal EgaCrtc Clone()
    {
        EgaCrtc copy = (EgaCrtc)MemberwiseClone();
        copy._registers = [.. _registers];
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
        if ((mode & 0x40) == 0) { address = (address << 1) | ((address >> ((mode & 0x20) != 0 ? 15 : 13)) & 1); }
        if ((mode & 0x01) == 0) { address = (address & ~0x2000) | ((RowScan & 1) << 13); }
        if ((mode & 0x02) == 0) { address = (address & ~0x4000) | ((RowScan & 2) << 13); }
        return address & 0xFFFF;
    }

    /// <summary>
    ///  Gets whether the cursor is at a character of the line.
    /// </summary>
    /// <param name="cell">The character.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsCursorAt(int cell)
    {
        int skew = (_registers[CursorEnd] >> 5) & 3;
        return _isCursorLine
            && cell >= skew
            && CounterAt(cell - skew) == ((_registers[0x0E] << 8) | _registers[0x0F]);
    }

    /// <summary>
    ///  Reads one of the two ports.
    /// </summary>
    /// <param name="port">0 for the index, 1 for the register.</param>
    /// <returns>The byte.</returns>
    internal byte Read(int port) => port == 0 ? (byte)0xFF : _index switch
    {
        >= 0x0C and <= 0x0F => _registers[_index],
        0x10 => (byte)(_lightPen >> 8),
        0x11 => (byte)_lightPen,
        _ => (byte)0xFF
    };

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

        _registers[_index] = value;
        if (_index == VerticalRetraceEnd && (value & 0x10) == 0) { _hasInterrupt = false; }
    }

    /// <summary>
    ///  Takes the light pen's strobe.
    /// </summary>
    internal void StrobeLightPen() => _lightPen = CounterAt(_character);

    /// <summary>
    ///  Goes on by a character.
    /// </summary>
    internal void Tick()
    {
        if (++_character >= _registers[0x00] + 2)
        {
            _character = 0;
            NextLine();
        }

        // Each signal starts at its register's character and ends at the first after it with the end's low bits.
        if (_character == _registers[0x02])
        {
            _isBlankCharacter = true;
        }
        else if ((_character & 0x1F) == (_registers[EndHorizontalBlank] & 0x1F))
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
        VerticalSync = false;
    }

    private int CounterAt(int cell) =>
        (_rowStart + ((_registers[ModeControl] & 0x08) != 0 ? cell >> 1 : cell)) & 0xFFFF;

    private int Extended(int register, int overflowBit) =>
        _registers[register] | (((_registers[Overflow] >> overflowBit) & 1) << 8);

    private void NextLine()
    {
        // The row's lines are lines of the screen; the rest can go by pairs.
        if (RowScan == (_registers[0x09] & 0x1F))
        {
            RowScan = 0;
            _rowStart = (_rowStart + (_registers[0x13] * 2)) & 0xFFFF;
        }
        else
        {
            RowScan = (RowScan + 1) & 0x1F;
        }

        _isHalfLine = (_registers[ModeControl] & 0x04) != 0 && !_isHalfLine;
        if (!_isHalfLine) { CountLine(); }

        // The cursor goes on at one line and off at another, so one that ends at line 0 goes to the row's last.
        if (RowScan == (_registers[CursorStart] & 0x1F))
        {
            _isCursorLine = true;
        }
        else if (RowScan == (_registers[CursorEnd] & 0x1F))
        {
            _isCursorLine = false;
        }
    }

    private void CountLine()
    {
        if (_line == Extended(0x18, 4))
        {
            RowScan = 0;
            _rowStart = 0;
        }

        if (_line >= Extended(0x06, 0) + 1)
        {
            _line = 0;
            RowScan = _registers[0x08] & 0x1F;
            _rowStart = _startAddress;
        }
        else
        {
            _line++;
        }

        if (_line == Extended(0x15, 3))
        {
            _isBlankLine = true;
        }
        else if ((_line & 0x1F) == (_registers[0x16] & 0x1F))
        {
            _isBlankLine = false;
        }

        if (IsRunning && _line == Extended(0x10, 2))
        {
            VerticalSync = true;
            Fields++;
            _startAddress = (_registers[0x0C] << 8) | _registers[0x0D];
            if ((_registers[VerticalRetraceEnd] & 0x10) != 0) { _hasInterrupt = true; }
        }
        else if ((_line & 0x0F) == (_registers[VerticalRetraceEnd] & 0x0F) || !IsRunning)
        {
            VerticalSync = false;
        }
    }
}
