// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Commodore.Printers;

/// <summary>
///  What Commodore's dot matrix printers for the serial bus have in common: the buffer, the head and the paper. A
///  <see cref="CommodorePrinterPort"/> connects one to the bus. Its pages go into a file of a form that
///  <see cref="PrinterJob"/> has.
/// </summary>
/// <remarks>
///  <para>
///   Characters go into a buffer of 90, as the MPS-801's and MPS-803's manuals have it, or 256 on the MPS-802 (its
///   service manual's "temporary line buffer"), and from it into a line, which the head passes over when it is ended or
///   full. While the head or the paper moves, only the buffer takes characters.
///  </para>
///  <para>
///   <b>What was sent.</b> A computer sends each character to a secondary address, which says what it is for. In the
///   characters as they were sent, which a file can have and which the printer prints again from, <see cref="Print"/>
///   takes <c>CHR$(31)</c>, a code that none of the printers has, for the start of a mark: with a byte from <c>$60</c>
///   to <c>$7F</c> after it, the secondary address as the bus has it, what follows is sent there; with <c>$00</c> the
///   printer is reset; and with another <c>CHR$(31)</c> it is that character. Without marks everything is sent to
///   secondary address 0, so that a file of plain characters prints as it is.
///  </para>
///  <para>
///   The paper starts with the first sheet's top edge half an inch above the head, and the 8 inches that are printed on
///   are in the middle of the sheet's 8.5. The manuals leave both to whoever loads the paper.
///  </para>
/// </remarks>
public abstract class CommodorePrinter : IPagePrinter
{
    /// <summary>
    ///  The columns to the inch of the grid that the dots are drawn on.
    /// </summary>
    internal const int GridColumns = 720;

    private const byte Mark = 31;
    private const byte ResetMark = 0;
    private const byte AddressMark = 0x60;

    private const int MicrosecondsPerSecond = 1_000_000;

    // What the buffer holds: a character, or one of these.
    private const int AddressItem = 0x100;

    private readonly Queue<int> _buffer = [];
    private readonly PrinterPaper _paper;
    private readonly PrinterJob? _job;
    private readonly byte[] _dots;
    private readonly byte[] _pictures;
    private readonly List<(int Place, int Width, PrintedText Text)> _text = [];
    private readonly int _gridColumnsPerDot;
    private long _now;
    private long _busyUntil;
    private int _buffered;
    private int _sentAddress;
    private bool _isMarked;

    /// <summary>
    ///  Creates the printer, with its paper loaded.
    /// </summary>
    /// <param name="name">What the device is called.</param>
    /// <param name="format">What its sheets are.</param>
    /// <param name="pins">How many rows of dots the head prints in a pass.</param>
    /// <param name="dotsPerInch">How many of them it prints side by side in an inch.</param>
    /// <param name="font">Its characters.</param>
    /// <param name="takeSheet">What takes each sheet, or null for the device's file.</param>
    private protected CommodorePrinter(
        string name,
        PaperFormat format,
        int pins,
        int dotsPerInch,
        PrinterFont font,
        Action<PrintedSheet>? takeSheet)
    {
        _dots = new byte[8 * dotsPerInch];
        _pictures = new byte[_dots.Length];
        _gridColumnsPerDot = GridColumns / dotsPerInch;
        Device = new(
            "printer",
            DeviceKind.Printer,
            new DeviceInfo
            {
                Name = name,
                Description = $"{name} dot matrix printer",
                Controller = "the serial bus",
                SaveFormats = PrinterJob.Formats,
                Operations = MediaOperations.Record | MediaOperations.Eject | MediaOperations.NextPage
            });

        if (takeSheet is null)
        {
            _job = new(Device, [font], this, CreateAnother);
            Device.Job = _job;
            takeSheet = _job.Add;
        }

        _paper = new(format, format.StepsPerInch / 2, pins, takeSheet);
    }

    /// <summary>
    ///  Gets the printer's device.
    /// </summary>
    public OutputDevice Device { get; }

    /// <inheritdoc/>
    public bool IsInstant { get; set; }

    /// <inheritdoc/>
    public bool IsPrinting => _now < _busyUntil || _buffer.Count != 0;

    /// <inheritdoc/>
    public bool KeepsLines
    {
        get => _job is { KeepsLines: true };
        set => _job?.KeepsLines = value;
    }

    /// <inheritdoc/>
    public bool EmbedsCompleteFonts
    {
        get => _job is { EmbedsCompleteFonts: true };
        set => _job?.EmbedsCompleteFonts = value;
    }

    /// <inheritdoc/>
    public bool StartsAtPerforation
    {
        get => _paper.StartsAtPerforation;
        set
        {
            if (value == _paper.StartsAtPerforation) { return; }
            _paper.StartsAtPerforation = value;
            _job?.AddMove(printer => printer.StartsAtPerforation = value);
        }
    }

    /// <inheritdoc/>
    public PaperFormat Paper => _paper.Format;

    /// <inheritdoc/>
    public IReadOnlyList<PrintedSheet?> LoadedSheets => _paper.Sheets;

    /// <inheritdoc/>
    public long HeadPosition => _paper.PlaceOnSheets;

    /// <summary>
    ///  Gets whether the buffer has room for a character.
    /// </summary>
    public bool IsReady => _buffered < BufferSize;

    /// <summary>
    ///  Gets how many characters the buffer holds.
    /// </summary>
    private protected virtual int BufferSize => 90;

    /// <summary>
    ///  Gets where in the line the next character goes, in dots.
    /// </summary>
    private protected int Place { get; set; }

    /// <summary>
    ///  Gets how many dots a line has.
    /// </summary>
    private protected int LineDots => _dots.Length;

    /// <summary>
    ///  Takes a character into the buffer.
    /// </summary>
    /// <param name="character">The character.</param>
    public void Receive(byte character)
    {
        if (character == Mark) { _job?.Add(Mark); }
        _job?.Add(character);
        _buffer.Enqueue(character);
        _buffered++;
        TakeBuffered();
    }

    /// <summary>
    ///  Says what the characters that follow are for.
    /// </summary>
    /// <param name="address">The secondary address, from 0 to 31.</param>
    public void Select(int address)
    {
        // Where text goes stays as it is. The others can do something each time that they are chosen.
        if (address != _sentAddress || !IsText(address))
        {
            _sentAddress = address;
            _job?.Add(Mark);
            _job?.Add((byte)(AddressMark | address));
            _buffer.Enqueue(AddressItem | address);
            TakeBuffered();
        }
    }

    /// <summary>
    ///  Resets the printer, as the bus's RESET line does. What it was sent before is printed, and a line that wasn't
    ///  ended is lost. The paper stays where it is.
    /// </summary>
    public void Reset()
    {
        Drain();
        _job?.AddReset([Mark, ResetMark]);
        StartAgain();
    }

    /// <summary>
    ///  Lets a microsecond pass.
    /// </summary>
    public void StepCycle()
    {
        _now++;
        if (_now < _busyUntil)
        {
            return;
        }

        if (_buffer.Count != 0)
        {
            TakeBuffered();
        }
        else if (_paper.HasFinishedSheet && _now - _busyUntil >= MicrosecondsPerSecond)
        {
            TearOff();
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   What is printed is as in a file of the characters as they were sent, with the marks that the class's remarks
    ///   tell of.
    ///  </para>
    /// </remarks>
    public void Print(ReadOnlySpan<byte> characters)
    {
        foreach (byte character in characters)
        {
            if (!_isMarked && character == Mark)
            {
                _isMarked = true;
                continue;
            }

            if (_isMarked && character == ResetMark) { StartAgain(); }
            else if (_isMarked && (character & 0xE0) == AddressMark) { Choose(character & 0x1F); }
            else { Take(character); }
            _isMarked = false;
        }
    }

    /// <inheritdoc/>
    public void TakePaper()
    {
        Drain();
        EndLine();
        _paper.Reload();
        LoadPage();
    }

    /// <inheritdoc/>
    public void StartNextPage()
    {
        Drain();
        EndLine();
        _paper.FeedToNextSheet();
        LoadPage();
        _job?.AddMove(static printer => printer.StartNextPage());
    }

    /// <inheritdoc/>
    public void TearOff()
    {
        // What is printed next can reach back over the edge, where a sheet that is torn off isn't.
        _job?.AddMove(static printer => printer.TearOff());
        _paper.TearOff();
    }

    /// <summary>
    ///  Gets whether characters sent to a secondary address are only printed.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether they are.</returns>
    private protected static bool IsText(int address) => address is 0 or 7;

    /// <summary>
    ///  Says what the characters that follow are for.
    /// </summary>
    /// <param name="address">The secondary address, from 0 to 31.</param>
    private protected abstract void Choose(int address);

    /// <summary>
    ///  Takes a character or part of a command.
    /// </summary>
    /// <param name="value">What the computer sends.</param>
    private protected abstract void Take(byte value);

    /// <summary>
    ///  Has the printer as it is when it is turned on, but for the paper.
    /// </summary>
    private protected abstract void ResetModes();

    /// <summary>
    ///  Has a page start where the paper is, for new paper.
    /// </summary>
    private protected virtual void LoadPage() { }

    /// <summary>
    ///  Gets how long the head takes over a line.
    /// </summary>
    /// <param name="dots">How many dots it is to the end of the last one that is printed.</param>
    /// <returns>The time, in microseconds.</returns>
    private protected abstract long PassTime(int dots);

    /// <summary>
    ///  Creates a printer like this one, just turned on, whose sheets go somewhere else.
    /// </summary>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, on no bus.</returns>
    private protected abstract IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet);

    /// <summary>
    ///  Puts dots into the line, on top of those that are there.
    /// </summary>
    /// <param name="place">Where, in dots.</param>
    /// <param name="pins">The rows, bit 0 the top one.</param>
    /// <param name="isPicture">Whether they are a picture's.</param>
    private protected void AddDots(int place, int pins, bool isPicture)
    {
        if (place < LineDots) { (isPicture ? _pictures : _dots)[place] |= (byte)pins; }
    }

    /// <summary>
    ///  Puts a character into the line at <see cref="Place"/>, which moves past it.
    /// </summary>
    /// <param name="characters">The printer's characters.</param>
    /// <param name="code">The code, one that prints a character.</param>
    /// <param name="isBusiness">Whether it is of the business set.</param>
    /// <param name="isReversed">Whether it is white on black.</param>
    /// <param name="scale">How many times as wide as usual it is.</param>
    /// <param name="rows">All of a character's rows, as pins.</param>
    private protected void AddCharacter(
        CommodoreCharacters characters,
        byte code,
        bool isBusiness,
        bool isReversed,
        int scale,
        int rows)
    {
        ReadOnlySpan<byte> columns = characters.Columns(code, isBusiness);
        int width = columns.Length * scale;
        for (int column = 0; column < width; column++)
        {
            int pins = columns[column / scale];
            AddDots(Place + column, isReversed ? pins ^ rows : pins, isPicture: false);
        }

        _text.Add((Place, width, new(
            0,
            0,
            0,
            CommodoreCharacters.Unicode(code, isBusiness),
            isReversed ? PrintedStyles.Reversed : PrintedStyles.None)));

        Place += width;
    }

    /// <summary>
    ///  Prints the line and goes back to its start.
    /// </summary>
    private protected virtual void EndLine()
    {
        int end = 0;
        for (int place = 0; place < LineDots; place++)
        {
            if ((_dots[place] | _pictures[place]) == 0) { continue; }
            end = place + 1;
            int column = place * _gridColumnsPerDot;
            if (_pictures[place] != 0) { _paper.Strike(column, _pictures[place], isPicture: true); }
            if (_dots[place] != 0) { _paper.Strike(column, _dots[place]); }
        }

        if (end != 0)
        {
            foreach ((int place, int width, PrintedText text) in _text)
            {
                _paper.Mark(place * _gridColumnsPerDot, width * _gridColumnsPerDot, text.Character, text.Styles);
            }

            Work(PassTime(end));
            _paper.TearOff();
        }

        ClearLine();
    }

    /// <summary>
    ///  Feeds the paper.
    /// </summary>
    /// <param name="steps">How far, in its steps.</param>
    /// <param name="stepsPerSecond">How fast.</param>
    private protected void Feed(int steps, int stepsPerSecond)
    {
        _paper.Feed(steps);
        Work((long)steps * MicrosecondsPerSecond / stepsPerSecond);
    }

    private void Work(long time) => _busyUntil = Math.Max(_busyUntil, _now) + (IsInstant ? 0 : time);

    /// <summary>
    ///  Forgets a line that isn't printed yet.
    /// </summary>
    private protected void ClearLine()
    {
        Array.Clear(_dots);
        Array.Clear(_pictures);
        _text.Clear();
        Place = 0;
    }

    private void StartAgain()
    {
        ClearLine();
        _sentAddress = 0;
        ResetModes();
    }

    private void TakeBuffered()
    {
        while (_now >= _busyUntil && _buffer.Count != 0) { TakeNext(); }
    }

    private void Drain()
    {
        while (_buffer.Count != 0) { TakeNext(); }
    }

    private void TakeNext()
    {
        int item = _buffer.Dequeue();
        if (item >= AddressItem)
        {
            Choose(item & 0x1F);
        }
        else
        {
            _buffered--;
            Take((byte)item);
        }
    }
}
