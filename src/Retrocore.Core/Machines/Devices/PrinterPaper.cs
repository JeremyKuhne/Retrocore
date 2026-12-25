// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using System.Text;

namespace Retrocore.Machines.Devices;

/// <summary>
///  A dot matrix printer's paper: sheets joined at their ends, that move past the head and are torn off one by one.
/// </summary>
/// <remarks>
///  <para>
///   A sheet can be torn off once it has passed the head. Until the printer does it (<see cref="TearOff"/>), the paper
///   can still move back to it.
///  </para>
/// </remarks>
public sealed class PrinterPaper
{
    private readonly PaperFormat _format;
    private readonly Action<PrintedSheet> _takeSheet;
    private readonly Dictionary<long, PrintedSheet> _sheets = [];
    private readonly int _rowsPerStep;
    private readonly int _strikeRows;
    private readonly int _margin;

    // How far above the head's place its top pin is when pages start at the perforation, in the paper's steps.
    private readonly int _pinsAbove;
    private int _start;

    // The grid's row, on a sheet, that the head's top pin was at when a page last started where it is set to. The printer's
    // own form feeds go on from there, also when the setting has changed since.
    private int _firstRow;
    private long _tornOff;

    /// <summary>
    ///  Loads the paper.
    /// </summary>
    /// <param name="format">What its sheets are.</param>
    /// <param name="position">
    ///  How far the head's top pin is from the first sheet's top edge, in the paper's steps, unless
    ///  <see cref="StartsAtPerforation"/> is set.
    /// </param>
    /// <param name="pins">How many pins the head has, one below the other.</param>
    /// <param name="takeSheet">What takes each sheet that is torn off.</param>
    public PrinterPaper(PaperFormat format, int position, int pins, Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(format);
        ArgumentNullException.ThrowIfNull(takeSheet);
        _format = format;
        _takeSheet = takeSheet;
        _rowsPerStep = format.RowsPerInch / format.StepsPerInch;
        _margin = _start = position;
        _firstRow = format.FirstRow;
        _strikeRows = ((pins - 1) * format.PinRows) + format.Dot.Count;

        // A printer whose steps are higher than the head, whole lines, would have the first line above the sheet.
        int above = (Math.Min(pins, 8) - 1) * format.PinRows;
        _pinsAbove = _rowsPerStep < _strikeRows ? (above + (_rowsPerStep / 2)) / _rowsPerStep : 0;
        Position = position;
    }

    /// <summary>
    ///  Gets what the sheets are.
    /// </summary>
    public PaperFormat Format => _format;

    /// <summary>
    ///  Gets how far down the paper the head is, in the paper's steps from the first sheet's top edge: its top pin, or
    ///  with <see cref="StartsAtPerforation"/> the last pin of a byte's eight.
    /// </summary>
    public long Position { get; private set; }

    /// <summary>
    ///  Gets whether a sheet has passed the head and isn't torn off.
    /// </summary>
    public bool HasFinishedSheet => Position >= (_tornOff + 1) * _format.SheetSteps;

    /// <summary>
    ///  Gets the sheets that aren't torn off, to the one at the head or the last one that is printed on: null for one
    ///  with nothing on it.
    /// </summary>
    public IReadOnlyList<PrintedSheet?> Sheets
    {
        get
        {
            long last = Math.Max(_sheets.Keys.Append(_tornOff).Max(), Position / _format.SheetSteps);
            PrintedSheet?[] sheets = new PrintedSheet?[last - _tornOff + 1];
            for (int index = 0; index < sheets.Length; index++)
            {
                sheets[index] = _sheets.GetValueOrDefault(_tornOff + index);
            }

            return sheets;
        }
    }

    /// <summary>
    ///  Gets how far the head is from the top edge of the first of <see cref="Sheets"/>, in the paper's steps, as
    ///  <see cref="Position"/> is.
    /// </summary>
    public long PlaceOnSheets => Position - (_tornOff * _format.SheetSteps);

    /// <summary>
    ///  Gets or sets whether a page starts with the head at the perforation above its sheet, and not as far below it as
    ///  the paper is loaded otherwise. Paper that is at the start of a sheet with nothing on it moves to the new start.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   At the perforation, to the nearest of the paper's steps, is the last of the eight pins that a byte of graphics
    ///   strikes, or the last of a head that has fewer, so the top one is above it. The Print Shop's manual (Test Paper
    ///   Position) has the paper set so that the line of dots it prints runs over the perforation, and it prints that line
    ///   with this pin. Its pages then have even margins.
    ///  </para>
    ///  <para>
    ///   A printer that only moves its paper by whole lines, as the Centronics 779 does, has no graphics, and keeps its top
    ///   pin there.
    ///  </para>
    /// </remarks>
    public bool StartsAtPerforation
    {
        get => _start == 0;
        set
        {
            int start = value ? 0 : _margin;
            bool isAtStart = false;
            long top = SheetAtHead * _format.SheetSteps;
            if (Position == top + _start && !IsPrintedOn(SheetAtHead))
            {
                Position = top + start;
                isAtStart = true;
            }
            else if (value != StartsAtPerforation)
            {
                // The paper stays where it is, and its place is another pin's.
                Position += value ? _pinsAbove : -_pinsAbove;
            }

            _start = start;
            if (isAtStart) { StartSheet(SheetAtHead); }
        }
    }

    // The grid's row that the head's top pin is at.
    private long TopPinRow => (Position - (StartsAtPerforation ? _pinsAbove : 0)) * _rowsPerStep;

    // The sheet that the head is at, or the first that is there when the paper was moved back past it.
    private long SheetAtHead => Math.Max(_tornOff, Position / _format.SheetSteps);

    /// <summary>
    ///  Moves the paper to where a page starts on the first sheet from the head's on that nothing is printed on. When
    ///  that is the sheet at the head, the paper can move back.
    /// </summary>
    public void FeedToNextSheet()
    {
        long number = SheetAtHead;
        while (IsPrintedOn(number)) { number++; }
        Position = (number * _format.SheetSteps) + _start;
        StartSheet(number);
    }

    /// <summary>
    ///  Moves the paper.
    /// </summary>
    /// <param name="steps">How far, up past the head, or down when negative.</param>
    public void Feed(int steps) => Position += steps;

    /// <summary>
    ///  Strikes the paper with the head's pins.
    /// </summary>
    /// <param name="column">
    ///  The dots' left edge, in the format's columns from its <see cref="PaperFormat.LeftEdge"/>.
    /// </param>
    /// <param name="pins">The pins, bit 0 the top one.</param>
    /// <param name="isPicture">Whether the dots are a picture's and not a character's.</param>
    /// <param name="ink">The ribbon's inks that they are struck through.</param>
    public void Strike(int column, uint pins, bool isPicture = false, PrinterInk ink = PrinterInk.Black)
    {
        // The head can reach over the edge between two sheets, and then marks both. Above the paper's top edge, or on a
        // sheet that is gone, there is nothing to print on.
        long row = TopPinRow;
        long last = Math.DivRem(row + _strikeRows - 1, _format.Height).Quotient;
        for (long number = Math.Max(_tornOff, row / _format.Height); number <= last; number++)
        {
            int top = (int)(row - (number * _format.Height));
            Sheet(number).Add(new PrinterStrike(_format.LeftEdge + column, top, pins, isPicture, ink));
        }
    }

    /// <summary>
    ///  Says what the head's strikes print where the paper is.
    /// </summary>
    /// <param name="column">
    ///  The left edge of the character's space, in the format's columns from its <see cref="PaperFormat.LeftEdge"/>.
    /// </param>
    /// <param name="width">The width of the character's space, in columns.</param>
    /// <param name="character">The character, in Unicode.</param>
    /// <param name="styles">How it looks.</param>
    /// <param name="face">Which of the printer's faces it is in.</param>
    /// <param name="pitch">
    ///  The width of a blank beside it, in columns, or 0 when that is <paramref name="width"/>.
    /// </param>
    /// <param name="ink">The ribbon's inks that it is printed in.</param>
    public void Mark(
        int column,
        int width,
        char character,
        PrintedStyles styles,
        int face = 0,
        int pitch = 0,
        PrinterInk ink = PrinterInk.Black) => Mark(column, width, new Rune(character), styles, face, pitch, ink);

    /// <inheritdoc cref="Mark(int, int, char, PrintedStyles, int, int, PrinterInk)"/>
    public void Mark(
        int column,
        int width,
        Rune character,
        PrintedStyles styles,
        int face = 0,
        int pitch = 0,
        PrinterInk ink = PrinterInk.Black)
    {
        // Over the edge between two sheets, it is text of the one that has its middle, or that the head's place is on.
        long number = Math.Max((TopPinRow + (_strikeRows / 2)) / _format.Height, Position / _format.SheetSteps);
        if (Position >= 0 && number >= _tornOff)
        {
            int top = (int)(TopPinRow - (number * _format.Height));
            Sheet(number).Add(new PrintedText(_format.LeftEdge + column, top, width, character, styles)
            {
                Face = face,
                Pitch = pitch,
                Ink = ink
            });
        }
    }

    /// <summary>
    ///  Tears off the sheets that have passed the head.
    /// </summary>
    public void TearOff()
    {
        while (HasFinishedSheet)
        {
            // A sheet that nothing was printed on is blank.
            _takeSheet(_sheets.Remove(_tornOff++, out PrintedSheet? sheet) ? sheet : new(_format));
        }
    }

    /// <summary>
    ///  Takes the paper out, up to the last sheet that is printed on or has passed the head, and loads new paper.
    /// </summary>
    public void Reload()
    {
        long end = Math.Max(_sheets.Keys.Append(-1).Max() + 1, Position / _format.SheetSteps);
        for (long number = _tornOff; number < end; number++)
        {
            _takeSheet(_sheets.GetValueOrDefault(number) ?? new(_format));
        }

        _sheets.Clear();
        _tornOff = 0;
        Position = _start;
        StartSheet(0);
    }

    // A sheet with only blanks on it can be from before the pages started elsewhere.
    private void StartSheet(long number)
    {
        _firstRow = StartsAtPerforation ? -_pinsAbove * _rowsPerStep : _format.FirstRow;
        if (_sheets.TryGetValue(number, out PrintedSheet? sheet)) { sheet.FirstRow = _firstRow; }
    }

    // A strike is on each sheet that the head reaches, also where none of its pins that struck do. A line that the edge cuts
    // off can have no dots on the sheet, whose text it is all the same.
    private bool IsPrintedOn(long number) => _sheets.TryGetValue(number, out PrintedSheet? sheet)
        && (sheet.Strikes.Any(IsOnSheet) || sheet.Text.Any(text => !Rune.IsWhiteSpace(text.Character)));

    private bool IsOnSheet(PrinterStrike strike) => strike.Pins != 0
        && strike.Row + (BitOperations.TrailingZeroCount(strike.Pins) * _format.PinRows) < _format.Height
        && strike.Row + (BitOperations.Log2(strike.Pins) * _format.PinRows) + _format.Dot.Count > 0;

    private PrintedSheet Sheet(long number)
    {
        if (!_sheets.TryGetValue(number, out PrintedSheet? sheet))
        {
            sheet = new(_format) { FirstRow = _firstRow };
            _sheets.Add(number, sheet);
        }

        return sheet;
    }
}
