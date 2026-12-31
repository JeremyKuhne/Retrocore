// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Hitachi HD6845S CRT controller, or a UM6845, as a program that writes it in the middle of a line finds it.
/// </summary>
/// <remarks>
///  <para>
///   For a program that sets the registers and leaves them, to a display and syncs that end before the lines and the
///   frame do and none of which is 0 wide or high, it is a <see cref="Crtc6845"/>, which has the registers' meanings,
///   but for interlace: here the field that isn't odd has a line more and its vertical sync half a line later, and there
///   neither. This one also has what the chip does as they change: it has no copies of the registers, and compares its
///   counters with them at moments of its own. The rules are from Longshot's <i>Amstrad CPC CRTC Compendium</i>
///   (CC BY-NC-ND), whose CRTC 0 this is, chapters 10 to 20.
///  </para>
///  <para>
///   In the first three characters of a line it settles what the next line is. In the first two, a line that matches both
///   R4 and R9 is the frame's last. In the third, R5 has lines added after it or not: a line too short to have a third
///   character always has one added. The added lines count on in the raster counter until it would be R5. A line of one
///   character doesn't count at all, but for a row that ended on the line before.
///  </para>
///  <para>
///   It has no cursor output, but says which character shows the cursor, for a machine that uses it to delay as R8 says.
///  </para>
/// </remarks>
public sealed class Hd6845S
{
    private const int HorizontalTotal = 0;
    private const int HorizontalDisplayed = 1;
    private const int HorizontalSyncPosition = 2;
    private const int SyncWidths = 3;
    private const int VerticalTotal = 4;
    private const int VerticalAdjust = 5;
    private const int VerticalDisplayed = 6;
    private const int VerticalSyncPosition = 7;
    private const int InterlaceAndSkew = 8;
    private const int MaximumRaster = 9;
    private const int CursorStart = 10;
    private const int CursorEnd = 11;

    // The character of a line from which nothing about the next is settled any more.
    private const int Settled = 2;

    // The characters whose display enable is kept for the skew, a bit for each.
    private const int RecentCharacters = 0x0F;

    private static readonly byte[] s_writeMasks =
        [0xFF, 0xFF, 0xFF, 0xFF, 0x7F, 0x1F, 0x7F, 0x7F, 0xF3, 0x1F, 0x7F, 0x1F, 0x3F, 0xFF, 0x3F, 0xFF];

    private byte[] _registers = new byte[18];
    private int _select;
    private int _column;
    private int _row;
    private int _raster;
    private int _address;
    private int _rowStart;

    // How far the line has got: whether the raster counter counts at its end, and whether R5 has had its say.
    private bool _counts;
    private bool _isSettled;

    // Whether it is the frame's last, whether lines are being added, or the one of an interlaced frame, and whether the
    // row counter still has to count a row that ended as the line became one character long.
    private bool _isLastLine;
    private bool _isAdjusting;
    private bool _isInterlaceLine;

    // Whether the line shows every other raster, as interlace sync and video mode was on when it started.
    private bool _showsAlternate;

    // Whether the line is the one more that an even row has in interlace sync and video mode when R9 is odd.
    private bool _isExtraLine;

    // Whether the row shows the rasters that the field's other rows leave out, as an odd row does when R9 is odd.
    private bool _isSwappedRow;

    // Whether the line being added is the one that a last line too short for R5 to have its say brings.
    private bool _isUnaskedLine;
    private bool _owesRow;

    // Whether the line before was counted, so that this one can owe a row.
    private bool _followsCounted;

    // Whether the line is one character long and follows another, so that nothing counts.
    private bool _isFrozen;

    // Whether R9 was moved off the raster in the line's last character, too late for the row not to end.
    private bool _endsRowAnyway;

    // Whether R0 was moved off 1 in the last character of a row's last line, too late for the row not to be counted.
    private bool _countsRowEarly;

    private bool _columnDisplay = true;
    private bool _rowDisplay = true;

    // Whether R6 was moved to the row, which ends the display from the next character on.
    private bool _endsRowDisplay;
    private int _displayHistory;

    private bool _horizontalSync;
    private int _horizontalCount;

    // Whether a horizontal sync ended as this character started.
    private bool _hasSyncEnded;
    private bool _verticalSync;
    private bool _verticalStartedLate;
    private int _verticalCount;

    // The row that has matched R7 and had its one chance to start a vertical sync, or -1.
    private int _matchedRow = -1;
    private bool _awaitsMiddle;

    // The fields: this frame's, and the next one's, which turns over as the display ends.
    private bool _isOdd;
    private bool _isNextOdd;
    private int _fields;

    /// <summary>
    ///  Gets the memory address of the current character: 14 bits.
    /// </summary>
    public int Address => _address;

    /// <summary>
    ///  Gets the memory address at which each line of the current character row starts.
    /// </summary>
    public int RowStart => _rowStart;

    /// <summary>
    ///  Gets the raster line within the current character row: 5 bits.
    /// </summary>
    public int RowAddress => _showsAlternate ? ((_raster << 1) | (IsOddRow ? 1 : 0)) & 0x1F : _raster;

    /// <summary>
    ///  Gets the display enable output, after the display skew: whether the character is in the displayed area.
    /// </summary>
    public bool DisplayEnable => DisplaySkew switch
    {
        0 => _columnDisplay && _rowDisplay,
        3 => false,
        int skew => (_displayHistory & (1 << skew)) != 0
    };

    /// <summary>
    ///  Gets whether the current character is in the displayed area, before the display skew.
    /// </summary>
    public bool Displayed => _columnDisplay && _rowDisplay;

    /// <summary>
    ///  Gets whether the current character is still in the displayed area as it ends, before the display skew, which
    ///  passes this on: see <see cref="EndsDisplayHalfway"/>.
    /// </summary>
    public bool EndsDisplayed => _columnDisplay && _rowDisplay && !GoesOffHalfway;

    /// <summary>
    ///  Gets the characters the display enable output lags the address by: R8 bits 4-5, where 3 turns it off.
    /// </summary>
    public int DisplaySkew => (_registers[InterlaceAndSkew] >> 4) & 3;

    /// <summary>
    ///  Gets the characters the cursor output lags the address by: R8 bits 6-7, where 3 turns it off.
    /// </summary>
    public int CursorSkew => (_registers[InterlaceAndSkew] >> 6) & 3;

    /// <summary>
    ///  Gets whether the display enable output goes off halfway through the character. It does in a line's last, when R1
    ///  hasn't been reached, and in each of the frame's first line when R6 is 0.
    /// </summary>
    public bool EndsDisplayHalfway => DisplayEnable
        && DisplaySkew == 0
        && GoesOffHalfway;

    /// <summary>
    ///  Gets the horizontal sync output.
    /// </summary>
    public bool HorizontalSync => _horizontalSync;

    /// <summary>
    ///  Gets the vertical sync output.
    /// </summary>
    public bool VerticalSync => _verticalSync;

    /// <summary>
    ///  Gets whether the frame being drawn is the odd field of an interlaced picture.
    /// </summary>
    public bool OddField => Interlaced && _isOdd;

    /// <summary>
    ///  Gets whether R8 selects an interlaced picture (interlace sync, or interlace sync and video).
    /// </summary>
    public bool Interlaced => (_registers[InterlaceAndSkew] & 1) != 0;

    /// <summary>
    ///  Gets the number of fields begun since power-on, which times the cursor's blinking.
    /// </summary>
    public int Fields => _fields;

    /// <summary>
    ///  Gets a register's value, as last written (or latched, for the light pen).
    /// </summary>
    /// <param name="register">The register, 0-17.</param>
    /// <returns>The value.</returns>
    public byte this[int register] => _registers[register];

    /// <summary>
    ///  Gets the start address, from R12 and R13.
    /// </summary>
    public int StartAddress => (_registers[12] << 8) | _registers[13];

    /// <summary>
    ///  Gets the cursor address, from R14 and R15.
    /// </summary>
    public int CursorAddress => (_registers[14] << 8) | _registers[15];

    /// <summary>
    ///  Gets whether a displayed character shows the cursor now, before the cursor skew.
    /// </summary>
    /// <param name="address">The character's address.</param>
    /// <param name="line">Its raster line.</param>
    /// <returns><see langword="true"/> if it does.</returns>
    public bool ShowsCursor(int address, int line)
    {
        if (address != CursorAddress) { return false; }
        int start = _registers[CursorStart] & 0x1F;
        int end = _registers[CursorEnd];
        bool isOnLine = start <= end ? line >= start && line <= end : line >= start || line <= end;
        return isOnLine && (((_registers[CursorStart] >> 5) & 3) switch
        {
            0 => true,
            1 => false,
            2 => (_fields & 8) != 0,
            _ => (_fields & 16) != 0
        });
    }

    /// <summary>
    ///  Latches the current address into the light pen registers, as a strobe on LPSTB does.
    /// </summary>
    public void StrobeLightPen()
    {
        _registers[16] = (byte)(_address >> 8);
        _registers[17] = (byte)_address;
    }

    private bool GoesOffHalfway => _column == _registers[HorizontalTotal]
        || (_registers[VerticalDisplayed] == 0 && IsFirstLine);


    private bool IsSyncAndVideo => (_registers[InterlaceAndSkew] & 3) == 3;

    private bool IsFirstLine => !_isFrozen && _row == 0 && _raster == 0;

    // Whether a row shows odd rasters in interlace sync and video mode.
    private bool IsOddRow => _isOdd ^ _isSwappedRow;

    // The raster that is shown is compared with R9, which in interlace sync and video mode an odd row makes odd. As that
    // mode starts and ends R9's side changes at once, and the raster's on the next line, so a row can miss its end. An even
    // row whose R9 is odd ends a line after the one whose raster is one below it, and does so even if the mode
    // goes off in that added line.
    private bool IsRowsLastLine => _isExtraLine
        || (!EndsWithExtraLine
            && RowAddress == (_registers[MaximumRaster] | (IsSyncAndVideo && IsOddRow ? 1 : 0)));

    private bool EndsWithExtraLine => IsSyncAndVideo && !IsOddRow && (_registers[MaximumRaster] & 1) != 0;

    private bool IsFramesLastLine => _row == _registers[VerticalTotal] && IsRowsLastLine;

    /// <summary>
    ///  Reads the status (<paramref name="register"/> even), which reads as 0, or the selected register (odd), of which
    ///  R12-R17 can be read.
    /// </summary>
    /// <param name="register">The register select.</param>
    /// <returns>The value.</returns>
    public byte Read(int register) => (register & 1) != 0 && _select is >= 12 and < 18 ? _registers[_select] : (byte)0;

    /// <summary>
    ///  Writes the address register (<paramref name="register"/> even) or the selected register (odd), in the current
    ///  character.
    /// </summary>
    /// <param name="register">The register select: bit 0 chooses the data register.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        if ((register & 1) == 0)
        {
            _select = value & 0x1F;
            return;
        }

        if (_select >= s_writeMasks.Length) { return; }
        bool wasRowsLastLine = IsRowsLastLine;
        bool wasLastCharacter = _column == _registers[HorizontalTotal];
        _registers[_select] = (byte)(value & s_writeMasks[_select]);
        switch (_select)
        {
            case HorizontalTotal:
                _countsRowEarly = _column == 1
                    && _counts
                    && wasRowsLastLine
                    && _registers[HorizontalTotal] != 1
                    && (wasLastCharacter || _countsRowEarly);

                break;
            case HorizontalDisplayed:
                MatchDisplayed();
                break;
            case HorizontalSyncPosition:
                if (_column == _registers[HorizontalSyncPosition]) { StartHorizontalSync(); }
                break;
            case SyncWidths:
                int width = _registers[SyncWidths] & 0x0F;
                bool isWidth = _horizontalCount == width;
                if (_horizontalSync)
                {
                    _horizontalSync = !isWidth;
                }
                else if (_hasSyncEnded && !isWidth && width != 0 && _column == _registers[HorizontalSyncPosition])
                {
                    // Another sync was to start in the character in which one ended, and didn't. With another width it
                    // does, and the counter goes on from where it was (Compendium, 15.3.3).
                    _horizontalSync = true;
                }

                break;
            case VerticalAdjust:
                if (_column == Settled) { Settle(); }
                break;
            case VerticalDisplayed:
                bool wasShown = _rowDisplay;
                MatchDisplayedRows();
                _endsRowDisplay |= wasShown && !_rowDisplay;
                _rowDisplay = wasShown;
                break;
            case VerticalSyncPosition:
                // In a row's last character it's too late: the row moves on before the sync starts. No photograph shows
                // the last character of the row's other lines, whose sync starts with the next line here. A line's first
                // two characters spend the match, also when one of them is its last.
                if (!wasLastCharacter || _column < Settled)
                {
                    MatchVerticalSync(canStart: _column >= Settled, isLate: true);
                }

                break;
            case InterlaceAndSkew:
            case VerticalTotal:
            case MaximumRaster:
                _endsRowAnyway = _select == MaximumRaster
                    && wasRowsLastLine
                    && _isAdjusting
                    && _column == _registers[HorizontalTotal]
                    && _row == _registers[VerticalTotal];

                if (_column < Settled) { FindLastLine(); }
                break;
        }

        // The character may be border by now, or end as border, which a skew passes on.
        _displayHistory = (_displayHistory & ~1) | (EndsDisplayed ? 1 : 0);
    }

    /// <summary>
    ///  Ends the current character and starts the next one.
    /// </summary>
    public void Tick()
    {
        if (_endsRowDisplay) { _rowDisplay = _endsRowDisplay = false; }
        bool wasHorizontalSync = _horizontalSync;
        _hasSyncEnded = false;
        if (wasHorizontalSync)
        {
            _horizontalCount = (_horizontalCount + 1) & 0x0F;
            _hasSyncEnded = _horizontalCount == (_registers[SyncWidths] & 0x0F);
            _horizontalSync = !_hasSyncEnded;
        }

        if (_column == _registers[HorizontalTotal])
        {
            EndLine();
        }
        else
        {
            // The counter is 8 bits, so after R0 is lowered below it, it wraps round to meet the new total.
            _column = (_column + 1) & 0xFF;
            _address = (_address + 1) & 0x3FFF;
            if (_column == 1)
            {
                _counts = true;
                _isFrozen = false;
            }

            if (_column == Settled)
            {
                if (_countsRowEarly) { CountRowEarly(); }
                Settle();
            }
        }

        MatchDisplayed();
        if (_column == _registers[HorizontalSyncPosition] && !wasHorizontalSync) { StartHorizontalSync(); }
        if (_awaitsMiddle && _column == (_registers[HorizontalTotal] + 1) / 2)
        {
            _awaitsMiddle = false;
            StartVerticalSync(isLate: true);
        }

        RecordDisplay();
    }

    /// <summary>
    ///  Gets how many more characters fit before the line ends or any output but the address changes.
    /// </summary>
    public int QuietCharacters
    {
        get
        {
            // A skewed output still shows one of the last characters.
            bool display = _columnDisplay && _rowDisplay;
            if ((DisplaySkew != 0 && _displayHistory != (display ? RecentCharacters : 0))
                || _awaitsMiddle
                || _countsRowEarly
                || _isFrozen
                || _endsRowDisplay
                || GoesOffHalfway)
            {
                return 0;
            }

            int remaining = (_registers[HorizontalTotal] - _column) & 0xFF;
            if (display) { remaining--; }
            Limit(ref remaining, _registers[HorizontalDisplayed] - _column, 0xFF);
            Limit(ref remaining, _registers[HorizontalSyncPosition] - _column, 0xFF);
            if (_horizontalSync) { Limit(ref remaining, _registers[SyncWidths] - _horizontalCount, 0x0F); }
            return remaining;

            // The counters wrap round, so a match that has just been is a whole turn away.
            static void Limit(ref int remaining, int until, int mask) =>
                remaining = Math.Min(remaining, (until - 1) & mask);
        }
    }

    /// <summary>
    ///  Gets the characters to the first tick that could change <see cref="VerticalSync"/> with the registers as they are.
    ///  It can come later, but not sooner.
    /// </summary>
    public int CharactersToVerticalSync
    {
        get
        {
            if (_awaitsMiddle || _countsRowEarly) { return 1; }
            int characters = ((_registers[HorizontalTotal] - _column) & 0xFF) + 1;
            int lines = 0;
            if (_verticalSync)
            {
                lines = ((_registers[SyncWidths] >> 4) - _verticalCount - 1) & 0x0F;
            }
            else if (!_isLastLine
                && !_isAdjusting
                && !_isInterlaceLine
                && !IsSyncAndVideo
                && !_showsAlternate
                && !_isExtraLine
                && (_row == _matchedRow || _row != _registers[VerticalSyncPosition])
                && _registers[HorizontalTotal] >= Settled)
            {
                lines = (_registers[MaximumRaster] - _raster) & 0x1F;

                // The rows after this one, up to the sync's or the frame's last, whichever comes first.
                int rows = Math.Min(
                    (_registers[VerticalSyncPosition] - _row - 1) & 0x7F,
                    (_registers[VerticalTotal] - _row) & 0x7F);

                lines += rows * (_registers[MaximumRaster] + 1);
            }

            return characters + (lines * (_registers[HorizontalTotal] + 1));
        }
    }

    /// <summary>
    ///  Goes on by characters that change no output but the address.
    /// </summary>
    /// <param name="count">The characters, at most <see cref="QuietCharacters"/>.</param>
    public void SkipQuietCharacters(int count)
    {
        int column = _column;
        if (count > 0) { _hasSyncEnded = false; }
        _column = (column + count) & 0xFF;
        _address = (_address + count) & 0x3FFF;
        if (_horizontalSync) { _horizontalCount = (_horizontalCount + count) & 0x0F; }
        int recent = Math.Min(count, 4);
        int display = _columnDisplay && _rowDisplay ? (1 << recent) - 1 : 0;
        _displayHistory = ((_displayHistory << recent) | display) & RecentCharacters;

        // A line whose end was moved to before where it had got to comes to its first characters again.
        if (Passes(1)) { _counts = true; }
        if (Passes(Settled)) { Settle(); }

        bool Passes(int character) => ((character - column - 1) & 0xFF) < count;
    }

    /// <summary>
    ///  Copies the counters and registers, so a frame can be drawn ahead without disturbing this one.
    /// </summary>
    /// <returns>The copy.</returns>
    public Hd6845S Clone()
    {
        Hd6845S copy = (Hd6845S)MemberwiseClone();
        copy._registers = (byte[])_registers.Clone();
        return copy;
    }

    /// <summary>
    ///  Resets the counters to the top of a frame, keeping the registers, as the RESET input does.
    /// </summary>
    public void Reset()
    {
        _column = 0;
        _counts = _isSettled = false;
        _isAdjusting = _isInterlaceLine = _owesRow = _isFrozen = _endsRowAnyway = _countsRowEarly = _isExtraLine = false;
        _followsCounted = _endsRowDisplay = false;
        _horizontalSync = _verticalSync = _awaitsMiddle = _hasSyncEnded = false;
        _matchedRow = -1;
        _displayHistory = 0;
        StartFrame();
        StartLine(hasSettled: true);
        MatchDisplayed();
        if (_registers[HorizontalSyncPosition] == 0) { StartHorizontalSync(); }
        RecordDisplay();
    }

    // The skew passes on what the display enable was as each character ended.
    private void RecordDisplay() =>
        _displayHistory = ((_displayHistory << 1) | (EndsDisplayed ? 1 : 0)) & RecentCharacters;

    private void EndLine()
    {
        bool hasSettled = _isSettled;
        if (_counts)
        {
            bool isExtraNext = !_isExtraLine && EndsWithExtraLine && RowAddress + 1 == _registers[MaximumRaster];
            CountLine(hasSettled);

            // A frame that ended here starts a row with raster 0, which has no such line yet.
            _isExtraLine = isExtraNext && _raster != 0;
            if (_verticalSync) { CountVerticalSync(); }
        }
        else if (_owesRow)
        {
            // The raster counter waits for a second character, but the row that ended is counted, once.
            _row = (_row + 1) & 0x7F;
            _isAdjusting |= _isLastLine;
            _owesRow = _isLastLine = false;
        }
        else
        {
            // Nothing counts, and nothing is settled again.
            _isFrozen = true;
            _followsCounted = false;
            _column = 0;
            _address = _rowStart;
            _columnDisplay = true;
            return;
        }

        _column = 0;
        _followsCounted = _counts;
        _counts = _isSettled = false;
        StartLine(hasSettled);
        _owesRow = _followsCounted && IsRowsLastLine;
    }

    private void CountLine(bool hasSettled)
    {
        // A line too short for R5 to have its say has a line added.
        if (_isLastLine && !hasSettled)
        {
            _isAdjusting = _isUnaskedLine = true;
            _isLastLine = false;
            CountRaster();
            return;
        }

        if (_isLastLine || _isInterlaceLine)
        {
            EndFrame();
            return;
        }

        if (!_isAdjusting || _row == _registers[VerticalTotal])
        {
            bool raster = _endsRowAnyway;
            CountRaster();
            if (raster) { _raster = (_raster + 1) & 0x1F; }
            return;
        }

        bool wasAsked = !_isUnaskedLine && hasSettled;
        _isUnaskedLine = false;
        int next = (_raster + 1) & 0x1F;
        if (next == _registers[VerticalAdjust] || (_registers[VerticalAdjust] == 0 && !wasAsked))
        {
            EndFrame();
        }
        else
        {
            _raster = next;
        }
    }

    private void CountRaster()
    {
        if (IsRowsLastLine || _endsRowAnyway)
        {
            _row = (_row + 1) & 0x7F;
            _raster = _endsRowAnyway ? _raster : 0;
            _endsRowAnyway = false;
        }
        else
        {
            _raster = (_raster + 1) & 0x1F;
        }
    }

    // Starts the next frame, or the line that comes before it in an interlaced picture when it is to be odd.
    private void EndFrame()
    {
        if (Interlaced && _isNextOdd && !_isInterlaceLine)
        {
            _isInterlaceLine = true;
            _isLastLine = false;
            if (!_isAdjusting) { CountRaster(); }
            return;
        }

        StartFrame();
    }

    private void StartFrame()
    {
        _isAdjusting = _isInterlaceLine = _isUnaskedLine = false;
        _isOdd = _isNextOdd;
        _fields++;
        _row = 0;
        _raster = 0;
        _rowStart = StartAddress;
        _rowDisplay = true;
    }

    private void StartLine(bool hasSettled)
    {
        _address = _rowStart;
        _columnDisplay = true;
        _showsAlternate = IsSyncAndVideo;

        // With an odd R9, whose rows have an odd number of lines, the fields take turns at the longer half by the row.
        if (_raster == 0) { _isSwappedRow = (_row & _registers[MaximumRaster] & 1) != 0; }
        MatchDisplayedRows();
        MatchVerticalSync(canStart: hasSettled, isLate: false);
        _isLastLine = !_isAdjusting && !_isInterlaceLine && IsFramesLastLine;
    }

    // Finds whether the line is the last again, as R4, R8 or R9 changes in its first two characters.
    private void FindLastLine()
    {
        if (_isAdjusting || _isInterlaceLine) { return; }
        bool isLast = IsFramesLastLine;
        if (_column == 1 && _isLastLine && !isLast) { _isAdjusting = true; }
        _isLastLine = isLast;
        if (_column == 0) { _owesRow = _followsCounted && IsRowsLastLine; }
    }

    // Counts the row while its last line goes on. After the frame's last row that leaves lines being added, up to R5.
    private void CountRowEarly()
    {
        _countsRowEarly = false;
        _row = (_row + 1) & 0x7F;
        _isAdjusting |= _isLastLine;
        _isLastLine = false;
        MatchDisplayedRows();
        MatchVerticalSync(canStart: true, isLate: true);
    }

    // Has R5 add lines after the last.
    private void Settle()
    {
        _isSettled = true;
        if (_isLastLine && _registers[VerticalAdjust] != 0)
        {
            _isLastLine = false;
            _isAdjusting = true;
        }
    }

    private void MatchDisplayed()
    {
        if (_column != _registers[HorizontalDisplayed]) { return; }
        _columnDisplay = false;
        if (IsRowsLastLine) { _rowStart = _address; }
        if (_registers[VerticalDisplayed] == 0 && IsFirstLine) { _rowDisplay = false; }
    }

    private void MatchDisplayedRows()
    {
        if (_row != _registers[VerticalDisplayed]) { return; }
        _isNextOdd = !_isOdd;

        // On the frame's first line the start of the frame has the display on again, in each character.
        if (!IsFirstLine) { _rowDisplay = false; }
    }

    private void StartHorizontalSync()
    {
        if (_horizontalSync || (_registers[SyncWidths] & 0x0F) == 0) { return; }
        _horizontalSync = true;
        _horizontalCount = 0;
    }

    // Starts the vertical sync if the row has just come to match R7, or R7 the row. A match that can't start one is spent
    // all the same, until another row comes or the raster is 0 again with another R7.
    private void MatchVerticalSync(bool canStart, bool isLate)
    {
        // Where an odd field's row is a line longer than the even one's, its first line is left out, to keep the fields half
        // a line apart.
        bool matches = _row == _registers[VerticalSyncPosition]
            && !(IsSyncAndVideo && _isOdd && !IsOddRow && _raster == 0);

        bool isSpent = _row == _matchedRow && (isLate || _raster != 0 || matches);
        if (!isSpent) { _matchedRow = matches ? _row : -1; }
        if (!matches) { _awaitsMiddle = false; }
        if (isSpent || !matches || !canStart || _verticalSync) { return; }
        if (Interlaced && !_isOdd && !isLate)
        {
            // The even field's is half a line late.
            _awaitsMiddle = true;
            return;
        }

        StartVerticalSync(isLate);
    }

    private void StartVerticalSync(bool isLate)
    {
        _verticalSync = true;
        _verticalStartedLate = isLate;
        _verticalCount = 0;
    }

    private void CountVerticalSync()
    {
        // Its lines are counted from the start of one.
        if (_verticalStartedLate)
        {
            _verticalStartedLate = false;
            return;
        }

        _verticalCount = (_verticalCount + 1) & 0x0F;
        if (_verticalCount == _registers[SyncWidths] >> 4) { _verticalSync = false; }
    }
}
