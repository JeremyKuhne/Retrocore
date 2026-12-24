// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  What Epson's dot matrix printers with nine pins, and Star's after them, have in common: the parallel port, the head
///  and the paper. Their pages go into a file of a form that <see cref="PrinterJob"/> has.
/// </summary>
/// <remarks>
///  <para>
///   A printer takes characters into a line (<see cref="Take"/>), and the head passes over it when it is full or ended.
///   The printer is busy for as long as that takes. The paper's place and the page's are counted here, in the paper's
///   steps: 1/216 inch on Epson's printers.
///  </para>
/// </remarks>
public abstract partial class EpsonPrinter : IParallelPrinter, IPagePrinter
{
    private readonly long _ticksPerSecond;
    private readonly PrinterPaper _paper;
    private readonly PrinterJob? _job;

    private PrinterLines _lines = PrinterLines.Selected;
    private long _now;
    private long _busyUntil;
    private long _acknowledgedUntil;

    // The page's length, how far down it the line is, and how far a second pass has the paper below that.
    private int _pageSteps;
    private int _pagePlace;
    private int _sag;

    /// <summary>
    ///  How far it is from each line to the next.
    /// </summary>
    private protected int _lineSteps;

    /// <summary>
    ///  How many lines at the end of a page aren't printed on.
    /// </summary>
    private protected int _skippedLines;

    /// <summary>
    ///  How far down the next pages their first line is.
    /// </summary>
    private protected int _headerSteps;

    /// <summary>
    ///  Creates the printer, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier.</param>
    /// <param name="name">What the device is called.</param>
    /// <param name="description">What the device is.</param>
    /// <param name="format">What its sheets are.</param>
    /// <param name="fonts">Its characters, by the numbers of its faces.</param>
    /// <param name="takeSheet">What takes each sheet, or null for the device's file.</param>
    private protected EpsonPrinter(
        long ticksPerSecond,
        string controller,
        string id,
        string name,
        string description,
        PaperFormat format,
        IReadOnlyList<PrinterFont> fonts,
        Action<PrintedSheet>? takeSheet)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(ticksPerSecond, 1);
        _ticksPerSecond = ticksPerSecond;
        Device = new(
            id,
            DeviceKind.Printer,
            new DeviceInfo
            {
                Name = name,
                Description = description,
                Controller = controller,
                SaveFormats = PrinterJob.Formats,
                Operations = MediaOperations.Record | MediaOperations.Eject
            });

        if (takeSheet is null)
        {
            _job = new(Device, fonts, this, CreateAnother);
            Device.Job = _job;
            takeSheet = _job.Add;
        }

        _paper = new(format, format.StepsPerInch / 2, EpsonPaper.Pins, takeSheet);
    }

    /// <inheritdoc/>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets whether the printer feeds the paper after each carriage return: its switch for that, or the cable's
    ///  <c>AUTO FEED XT</c>, for a computer that doesn't send line feeds.
    /// </summary>
    public bool FeedsAfterReturn { get; init; }

    /// <summary>
    ///  Gets or sets whether it prints as fast as characters come, and not at its own speed.
    /// </summary>
    public bool IsInstant { get; set; }

    /// <summary>
    ///  Gets or sets whether Word documents have every line where it was printed (<see cref="PrinterJob.KeepsLines"/>).
    /// </summary>
    public bool KeepsLines
    {
        get => _job is { KeepsLines: true };
        set => _job?.KeepsLines = value;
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
    ///  Gets how many of the paper's steps an inch has.
    /// </summary>
    private protected int StepsPerInch => _paper.Format.StepsPerInch;

    /// <summary>
    ///  Gets how far apart lines are at first: 1/6 inch.
    /// </summary>
    private protected int DefaultLineSteps => StepsPerInch / 6;

    /// <summary>
    ///  Gets how many of the paper's steps the head's pins are apart.
    /// </summary>
    private protected int StepsPerDot => StepsPerInch / 72;

    /// <summary>
    ///  Gets how many characters a second the port takes: 4,000, in Epson's specifications.
    /// </summary>
    private protected virtual int CharactersPerSecond => 4_000;

    /// <summary>
    ///  Gets how many times the acknowledge pulse, Epson's 5 us, goes into a second.
    /// </summary>
    private protected virtual int AcknowledgesPerSecond => 200_000;

    /// <summary>
    ///  Gets how many of the paper's steps a second has.
    /// </summary>
    private protected abstract int StepsPerSecond { get; }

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
        if (IsInstant) { _busyUntil = _now; }
        Work(1, CharactersPerSecond);
        Lines = PrinterLines.Selected | PrinterLines.Busy;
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
                Lines = PrinterLines.Selected | PrinterLines.Acknowledge;
            }
        }
        else if ((_lines & PrinterLines.Acknowledge) != 0)
        {
            if (_now >= _acknowledgedUntil) { Lines = PrinterLines.Selected; }
        }
        else if (_paper.HasFinishedSheet && _now - _busyUntil >= _ticksPerSecond)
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
        EndLine();
        _paper.Reload();
        _pagePlace = 0;
        _sag = 0;
    }

    /// <summary>
    ///  Takes a character or part of a command.
    /// </summary>
    /// <param name="value">What the computer sends.</param>
    private protected abstract void Take(byte value);

    /// <summary>
    ///  Prints the line and goes back to its start.
    /// </summary>
    private protected abstract void EndLine();

    /// <summary>
    ///  Creates a printer like this one, just turned on, whose sheets go somewhere else.
    /// </summary>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    private protected abstract IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet);

    /// <summary>
    ///  Has lines and pages as they are when the printer is turned on, with the top of the page where the paper is.
    /// </summary>
    private protected void ResetPage()
    {
        _lineSteps = DefaultLineSteps;
        _skippedLines = 0;
        _headerSteps = 0;
        SetPage(11 * StepsPerInch);
    }

    /// <summary>
    ///  Sets the page's length, with its top where the paper is.
    /// </summary>
    /// <param name="steps">The length.</param>
    private protected void SetPage(int steps)
    {
        if (steps > 0)
        {
            _pageSteps = steps;
            _pagePlace = 0;
        }
    }

    /// <summary>
    ///  Gets how long a page is, in the paper's steps.
    /// </summary>
    private protected int PageSteps => _pageSteps;

    /// <summary>
    ///  Gets how far down the page the line is, in the paper's steps.
    /// </summary>
    private protected int PagePlace => _pagePlace;

    /// <summary>
    ///  Gets how many times the paper was fed, to tell whether it still is where it was.
    /// </summary>
    private protected int Feeds { get; private set; }

    // How much of the page's end isn't printed on.
    private int SkippedSteps => _skippedLines * _lineSteps is int skipped && skipped < _pageSteps ? skipped : 0;

    /// <summary>
    ///  Feeds the paper to the next line.
    /// </summary>
    private protected void FeedLine() => FeedPast(_lineSteps);

    /// <summary>
    ///  Feeds the paper to the first line of the next page.
    /// </summary>
    private protected void FeedPage() => FeedOn(_pageSteps - _pagePlace + _headerSteps);

    /// <summary>
    ///  Feeds the paper to the first of some places on the page that is below the line, or to the next page when it
    ///  isn't printed on there.
    /// </summary>
    /// <param name="places">How far down the page they are, in the paper's steps, in order.</param>
    private protected void FeedTo(List<int> places)
    {
        if (!TryFeedTo(places)) { FeedPage(); }
    }

    /// <summary>
    ///  Feeds the paper to the first of some places on the page that is below the line, if it is printed on there.
    /// </summary>
    /// <param name="places">How far down the page they are, in the paper's steps, in order.</param>
    /// <returns>Whether there is one.</returns>
    private protected bool TryFeedTo(List<int> places)
    {
        foreach (int place in places)
        {
            if (place > _pagePlace && place < _pageSteps - SkippedSteps)
            {
                FeedOn(place - _pagePlace);
                return true;
            }
        }

        return false;
    }

    /// <summary>
    ///  Feeds the paper, and past the end of the page from the lines there that aren't printed on.
    /// </summary>
    /// <param name="steps">How far.</param>
    private protected void FeedPast(int steps)
    {
        FeedOn(steps);
        if (SkippedSteps != 0 && _pagePlace >= _pageSteps - SkippedSteps) { FeedPage(); }
    }

    /// <summary>
    ///  Feeds the paper by steps, less those that double strikes have made already.
    /// </summary>
    /// <param name="steps">How far, or back when negative.</param>
    private protected void FeedOn(int steps)
    {
        if (steps != 0) { Feeds++; }
        _pagePlace = (_pagePlace + steps) % _pageSteps;
        if (_pagePlace < 0) { _pagePlace += _pageSteps; }
        Feed(steps < 0 ? steps : Math.Max(0, steps - _sag));
        _sag = Math.Max(0, _sag - Math.Abs(steps));
    }

    private void Feed(int steps)
    {
        _paper.Feed(steps);
        Work(Math.Abs(steps), StepsPerSecond);
    }

    // Has the printer busy for a time, after what it is busy with.
    private void Work(long count, int perSecond) => _busyUntil += count * _ticksPerSecond / perSecond;
}
