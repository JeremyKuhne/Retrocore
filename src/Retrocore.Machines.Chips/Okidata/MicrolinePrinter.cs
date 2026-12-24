// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  What Okidata's Microline printers have in common: the parallel port, the head, the block graphics and the paper.
///  Their pages go into a file of a form that <see cref="PrinterJob"/> has.
/// </summary>
/// <remarks>
///  <para>
///   From Oki Electric's maintenance manuals for the Microline 80 (M-520059), 82A (M-520117) and 83A (M-520119).
///  </para>
///  <para>
///   <b>Characters</b> have twelve places for a dot in a row, half a dot apart, of which nine can have one. Wide ones
///   have each dot twice, a whole dot apart.
///  </para>
///  <para>
///   <b>Block graphics</b> are the codes from 128: two blocks beside each other and three below, one for each of bits 0
///   to 5 from the top left. They fill their space, so that those of the next character and line touch them: 12 rows of
///   dots on lines 1/6 inch apart and 9 on lines 1/8 inch apart. The head prints the upper half of a line that has any,
///   the paper moves half a line, and it prints the lower one. The paper then goes on to the next line without being
///   told to.
///  </para>
/// </remarks>
public abstract partial class MicrolinePrinter : IParallelPrinter, IPagePrinter
{
    /// <summary>
    ///  How far apart lines are at first: 1/6 inch.
    /// </summary>
    private protected const int WideLineSteps = MicrolinePaper.StepsPerInch / 6;

    /// <summary>
    ///  How far apart they are at 8 to the inch.
    /// </summary>
    private protected const int CloseLineSteps = MicrolinePaper.StepsPerInch / 8;

    /// <summary>
    ///  The columns of the paper's grid that half a dot has at 10 characters to the inch.
    /// </summary>
    private protected const int PicaHalfDot = 5;

    /// <summary>
    ///  The columns that it has at 16.5.
    /// </summary>
    private protected const int CondensedHalfDot = 3;

    /// <summary>
    ///  A character's width, in half dots.
    /// </summary>
    private protected const int CharacterHalfDots = 12;

    /// <summary>
    ///  How many microseconds a second has.
    /// </summary>
    private protected const int MicrosecondsPerSecond = 1_000_000;

    // The acknowledge pulse lasts 5 us, the shortest that the manuals have.
    private const int AcknowledgesPerSecond = 200_000;

    private readonly long _ticksPerSecond;
    private readonly PrinterPaper _paper;
    private readonly PrinterJob? _job;

    // The pins that strike at each column of the paper's grid, those of characters and those of graphics.
    private readonly ushort[] _characterPins;
    private readonly ushort[] _graphicPins;

    private PrinterLines _lines = PrinterLines.Selected;
    private long _now;
    private long _busyUntil;
    private long _printsUntil;
    private long _acknowledgedUntil;

    // Whether the paper has moved last, and not the head.
    private bool _hasFed;

    /// <summary>
    ///  Creates the printer, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier.</param>
    /// <param name="name">What the device is called.</param>
    /// <param name="paper">Its paper.</param>
    /// <param name="pins">How many pins its head has.</param>
    /// <param name="lineTenths">How long the head's way is, in tenths of an inch.</param>
    /// <param name="font">Its characters.</param>
    /// <param name="takeSheet">What takes each sheet, or null for the device's file.</param>
    private protected MicrolinePrinter(
        long ticksPerSecond,
        string controller,
        string id,
        string name,
        PaperFormat paper,
        int pins,
        int lineTenths,
        PrinterFont font,
        Action<PrintedSheet>? takeSheet)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(ticksPerSecond, 1);
        _ticksPerSecond = ticksPerSecond;
        _characterPins = new ushort[lineTenths * MicrolinePaper.ColumnsPerInch / 10];
        _graphicPins = new ushort[_characterPins.Length];
        Device = new(
            id,
            DeviceKind.Printer,
            new DeviceInfo
            {
                Name = name,
                Description = $"{name} dot matrix printer",
                Controller = controller,
                SaveFormats = PrinterJob.Formats,
                Operations = MediaOperations.Record | MediaOperations.Eject
            });

        if (takeSheet is null)
        {
            _job = new(Device, [font], this, CreateAnother);
            Device.Job = _job;
            takeSheet = _job.Add;
        }

        _paper = new(paper, MicrolinePaper.Start, pins, takeSheet);
    }

    /// <inheritdoc/>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets whether the printer feeds the paper after each carriage return: its switch for that, or the cable's
    ///  <c>AUTO FEED XT</c>, for a computer that doesn't send line feeds.
    /// </summary>
    public bool FeedsAfterReturn { get; init; }

    /// <summary>
    ///  Gets whether it prints as fast as characters come, and not at its own speed.
    /// </summary>
    public bool IsInstant { get; init; }

    /// <summary>
    ///  Gets whether Word documents have every line where it was printed (<see cref="PrinterJob.KeepsLines"/>).
    /// </summary>
    public bool KeepsLines
    {
        get => _job is { KeepsLines: true };
        init => _job?.KeepsLines = value;
    }

    /// <inheritdoc/>
    public PaperFormat Paper => _paper.Format;

    /// <inheritdoc/>
    public IReadOnlyList<PrintedSheet?> LoadedSheets => _paper.Sheets;

    /// <inheritdoc/>
    public long HeadPosition => _paper.PlaceOnSheets;

    /// <inheritdoc/>
    public PrinterLines Lines
    {
        get => _lines;
        private set
        {
            if (_lines != value)
            {
                _lines = value;
                LinesChanged?.Invoke();
            }
        }
    }

    /// <inheritdoc/>
    public Action? LinesChanged { get; set; }

    /// <summary>
    ///  Gets how long the printer takes for a character that it only gathers, in microseconds.
    /// </summary>
    private protected abstract int CharacterMicroseconds { get; }

    /// <summary>
    ///  Gets whether the printer takes a line while it prints the one before.
    /// </summary>
    private protected abstract bool HasTwoLines { get; }

    /// <summary>
    ///  Gets whether the printer is on line. When it isn't, it takes characters but only looks for the one that selects
    ///  it.
    /// </summary>
    private protected virtual bool IsSelected => true;

    // The lines that stay as they are while the printer is busy or acknowledges.
    private PrinterLines Selection => IsSelected ? PrinterLines.Selected : PrinterLines.None;

    /// <inheritdoc/>
    public void Strobe(byte value)
    {
        if ((_lines & PrinterLines.Busy) != 0)
        {
            return;
        }

        _busyUntil = _now;
        _job?.Add(value);
        Take(value);
        _acknowledgedUntil = 0;
        if (IsInstant) { _busyUntil = _printsUntil = _now; }
        _busyUntil += Ticks(CharacterMicroseconds);
        Lines = Selection | PrinterLines.Busy;
    }

    /// <inheritdoc/>
    public void Advance(long ticks)
    {
        _now += ticks;
        if ((_lines & PrinterLines.Busy) != 0)
        {
            if (_now >= _busyUntil)
            {
                _acknowledgedUntil = _now + Math.Max(1, _ticksPerSecond / AcknowledgesPerSecond);
                Lines = Selection | PrinterLines.Acknowledge;
            }
        }
        else if ((_lines & PrinterLines.Acknowledge) != 0)
        {
            if (_now >= _acknowledgedUntil) { Lines = Selection; }
        }
        else if (_paper.HasFinishedSheet && _now - Math.Max(_busyUntil, _printsUntil) >= _ticksPerSecond)
        {
            _paper.TearOff();
        }
    }

    /// <inheritdoc/>
    public void Print(ReadOnlySpan<byte> characters)
    {
        foreach (byte character in characters) { Take(character); }
    }

    /// <inheritdoc/>
    public void TakePaper()
    {
        FinishPage();
        _paper.Reload();
        if ((_lines & ~PrinterLines.Selected) == 0) { Lines = Selection; }
    }

    /// <summary>
    ///  Takes a character or part of a command.
    /// </summary>
    /// <param name="value">What the computer sends.</param>
    private protected abstract void Take(byte value);

    /// <summary>
    ///  Prints what is gathered of a line, and has the next one be the first of a page.
    /// </summary>
    private protected abstract void FinishPage();

    /// <summary>
    ///  Creates a printer like this one, just turned on, whose sheets go somewhere else.
    /// </summary>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    private protected abstract IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet);

    /// <summary>
    ///  Gets a character.
    /// </summary>
    /// <param name="code">Its code.</param>
    /// <param name="lineSteps">How far apart lines are.</param>
    /// <returns>The character, or null when it is blank.</returns>
    private protected abstract PrinterGlyph? Character(byte code, int lineSteps);

    /// <summary>
    ///  Has the printer be busy while the head passes over a line.
    /// </summary>
    /// <param name="first">The column where the first character that isn't a blank starts, or the last blank.</param>
    /// <param name="end">The column where the last one ends.</param>
    /// <param name="halfDot">The columns that half a dot has.</param>
    /// <param name="hasGraphics">Whether it is one of the two passes for graphics.</param>
    private protected abstract void WorkPass(int first, int end, int halfDot, bool hasGraphics);

    /// <summary>
    ///  Has the printer be busy while the paper moves.
    /// </summary>
    /// <param name="steps">How far.</param>
    private protected abstract void WorkFeed(int steps);

    /// <summary>
    ///  Feeds the paper.
    /// </summary>
    /// <param name="steps">How far.</param>
    private protected void Feed(int steps)
    {
        _paper.Feed(steps);
        WorkFeed(steps);
    }

    /// <summary>
    ///  Has the printer be busy for a time, after what it is busy with. A printer with two lines is only busy until it
    ///  starts with the second, which can be a feed alone: only the first feed after a pass belongs to its line.
    /// </summary>
    /// <param name="microseconds">The time.</param>
    /// <param name="isPass">Whether the head prints, and not the paper moves after it has.</param>
    private protected void Work(long microseconds, bool isPass)
    {
        long start = Math.Max(_now, _printsUntil);
        _printsUntil = start + Ticks(microseconds);
        if (!HasTwoLines) { _busyUntil = _printsUntil; }
        else if (isPass || _hasFed) { _busyUntil = start; }
        _hasFed = !isPass;
    }

    /// <summary>
    ///  Prints a line, and the lower half of its graphics half a line below.
    /// </summary>
    /// <param name="cells">Its characters.</param>
    /// <param name="start">The column where the first one is.</param>
    /// <param name="halfDot">The columns that half a dot has.</param>
    /// <param name="lineSteps">How far apart lines are.</param>
    /// <returns>How far the paper was fed for the lower half, or 0 without graphics.</returns>
    private protected int PrintLine(List<LineCell> cells, int start, int halfDot, int lineSteps)
    {
        if (cells.Count == 0)
        {
            return 0;
        }

        // Two passes of the upper pins have a graphic's 12 rows, 6 in each, or its 9, 5 and 4.
        int blockRows = lineSteps == WideLineSteps ? 4 : 3;
        int upperRows = (3 * blockRows + 1) / 2;
        int width = CharacterHalfDots * halfDot;
        int column = start;
        bool hasGraphics = cells.Any(cell => cell.Blocks != 0);

        // The head only goes to the first character that isn't a blank, or to the last blank.
        int first = start;
        foreach (LineCell cell in cells.Take(cells.Count - 1).TakeWhile(cell => cell.Code == 0x20))
        {
            first += width * cell.Width;
        }

        // The blanks of a line that has graphics and no other characters aren't text.
        bool hasText = !hasGraphics || cells.Any(cell => cell.Code is > 0x20 and < 0x80);
        foreach (LineCell cell in cells)
        {
            if (cell.Blocks != 0)
            {
                AddGraphic(cell, column, halfDot, blockRows, firstRow: 0, upperRows);
            }
            else if (cell.Code < 0x80 && hasText)
            {
                PrinterGlyph? glyph = Character(cell.Code, lineSteps);
                if (glyph is { } character) { AddCharacter(character, cell, column, halfDot); }
                _paper.Mark(column, width * cell.Width, glyph?.Character ?? ' ', PrintedStyles.None);
            }

            column += width * cell.Width;
        }

        Pass();
        WorkPass(first, column, halfDot, hasGraphics);
        if (!hasGraphics)
        {
            _paper.TearOff();
            return 0;
        }

        int half = lineSteps / 2;
        Feed(half);
        int end = column;
        column = start;
        foreach (LineCell cell in cells)
        {
            AddGraphic(cell, column, halfDot, blockRows, upperRows, (3 * blockRows) - upperRows);
            column += width * cell.Width;
        }

        Pass();
        WorkPass(first, end, halfDot, hasGraphics);
        _paper.TearOff();
        return half;
    }

    private void AddCharacter(PrinterGlyph character, LineCell cell, int column, int halfDot)
    {
        for (int index = 0; index < character.Columns.Count; index++)
        {
            ushort pins = (ushort)character.Columns[index];
            int place = column + (index * halfDot * cell.Width);
            _characterPins[place] |= pins;
            if (cell.IsWide) { _characterPins[place + (2 * halfDot)] |= pins; }
        }
    }

    // Adds some of a graphic's rows, the first to the top pin: six dots in each, or twelve, half of them the left
    // block's.
    private void AddGraphic(LineCell cell, int column, int halfDot, int blockRows, int firstRow, int rows)
    {
        int left = 0;
        int right = 0;
        for (int row = 0; row < rows; row++)
        {
            int blocks = cell.Blocks >> (2 * ((firstRow + row) / blockRows));
            left |= (blocks & 1) << row;
            right |= ((blocks >> 1) & 1) << row;
        }

        int dots = 3 * cell.Width;
        for (int dot = 0; dot < 2 * dots; dot++)
        {
            _graphicPins[column + (2 * dot * halfDot)] |= (ushort)(dot < dots ? left : right);
        }
    }

    private void Pass()
    {
        for (int column = 0; column < _characterPins.Length; column++)
        {
            if (_graphicPins[column] != 0) { _paper.Strike(column, _graphicPins[column], isPicture: true); }
            if (_characterPins[column] != 0) { _paper.Strike(column, _characterPins[column]); }
        }

        Array.Clear(_graphicPins);
        Array.Clear(_characterPins);
    }

    private long Ticks(long microseconds) => microseconds * _ticksPerSecond / MicrosecondsPerSecond;
}
