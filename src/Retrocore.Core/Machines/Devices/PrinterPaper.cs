// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
    private long _tornOff;

    /// <summary>
    ///  Loads the paper.
    /// </summary>
    /// <param name="format">What its sheets are.</param>
    /// <param name="position">
    ///  How far the head's top pin is from the first sheet's top edge, in the paper's steps.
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
        _strikeRows = ((pins - 1) * format.PinRows) + format.Dot.Count;
        Position = position;
    }

    /// <summary>
    ///  Gets how far down the paper the head's top pin is, in the paper's steps from the first sheet's top edge.
    /// </summary>
    public long Position { get; private set; }

    /// <summary>
    ///  Gets whether a sheet has passed the head and isn't torn off.
    /// </summary>
    public bool HasFinishedSheet => Position >= (_tornOff + 1) * _format.SheetSteps;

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
    public void Strike(int column, uint pins)
    {
        // The head can reach over the edge between two sheets, and then marks both. Above the paper's top edge, or on a
        // sheet that is gone, there is nothing to print on.
        long row = Position * _rowsPerStep;
        long last = Math.DivRem(row + _strikeRows - 1, _format.Height).Quotient;
        for (long number = Math.Max(_tornOff, row / _format.Height); number <= last; number++)
        {
            Sheet(number).Add(
                new PrinterStrike(_format.LeftEdge + column, (int)(row - (number * _format.Height)), pins));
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
    public void Mark(int column, int width, char character, PrintedStyles styles)
    {
        // Over the edge between two sheets, it is text of the one that has its middle.
        long row = Position * _rowsPerStep;
        long number = (row + (_strikeRows / 2)) / _format.Height;
        if (row >= 0 && number >= _tornOff)
        {
            int top = (int)(row - (number * _format.Height));
            Sheet(number).Add(new PrintedText(_format.LeftEdge + column, top, width, character, styles));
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

    private PrintedSheet Sheet(long number)
    {
        if (!_sheets.TryGetValue(number, out PrintedSheet? sheet))
        {
            sheet = new(_format);
            _sheets.Add(number, sheet);
        }

        return sheet;
    }
}
