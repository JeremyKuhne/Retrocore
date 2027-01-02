// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  What dot matrix printers on a parallel port have in common: the port's lines, the time that the printer is busy,
///  and the paper, whose pages go into a file of a form that <see cref="PrinterJob"/> has.
/// </summary>
/// <remarks>
///  <para>
///   A printer takes characters into a line (<see cref="Take"/>), and the head passes over it when it is full or ended.
///   The printer is busy for as long as that takes (<see cref="Work"/>).
///  </para>
/// </remarks>
[Stateful]
public abstract partial class ParallelPagePrinter : IParallelPrinter, IPagePrinter
{
    private readonly long _ticksPerSecond;
    private readonly PrinterJob? _job;

    private PrinterLines _lines = PrinterLines.Selected;
    private long _now;
    private long _busyUntil;

    // Until when it works on a line that it has taken while it can take the next.
    private long _worksUntil;
    private long _acknowledgedUntil;

    /// <summary>
    ///  The paper.
    /// </summary>
    [NotState("Printed again from the job")]
    private protected readonly PrinterPaper _paper;

    /// <summary>
    ///  Creates the printer, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier.</param>
    /// <param name="name">What the device is called.</param>
    /// <param name="description">What the device is.</param>
    /// <param name="fonts">Its characters, by the numbers of its faces.</param>
    /// <param name="paper">What its sheets are.</param>
    /// <param name="start">How far down the first sheet the head's top pin starts, in the paper's steps.</param>
    /// <param name="pins">How many pins the head has.</param>
    /// <param name="takeSheet">What takes each sheet, or null for the device's file.</param>
    private protected ParallelPagePrinter(
        long ticksPerSecond,
        string controller,
        string id,
        string name,
        string description,
        IReadOnlyList<PrinterFont> fonts,
        PaperFormat paper,
        int start,
        int pins,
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
                Operations = MediaOperations.Record | MediaOperations.Eject | MediaOperations.NextPage
            });

        if (takeSheet is null)
        {
            _job = new(Device, fonts, this, CreateAnother);
            Device.Job = _job;
            takeSheet = _job.Add;
        }

        _paper = new(paper, start, pins, takeSheet);
    }

    /// <inheritdoc/>
    [NotState("Made with the printer")]
    public OutputDevice Device { get; }

    /// <inheritdoc/>
    [NotState("A setting")]
    public bool IsInstant { get; set; }

    /// <inheritdoc/>
    public bool IsPrinting => _now < Math.Max(_busyUntil, _worksUntil);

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
            _job?.AddMove(value ? PaperMove.StartAtPerforation : PaperMove.StartBelowPerforation);
        }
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
    [NotState("Set as the machine is built")]
    public Action? LinesChanged { get; set; }

    /// <summary>
    ///  Gets how many characters it takes in a second while it doesn't print.
    /// </summary>
    private protected abstract int CharactersPerSecond { get; }

    /// <summary>
    ///  Gets how many times the acknowledge pulse goes into a second: 5 us, unless the printer's is longer.
    /// </summary>
    private protected virtual int AcknowledgesPerSecond => 200_000;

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
        if (IsInstant) { _busyUntil = _worksUntil = _now; }
        Work(1, CharactersPerSecond);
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
        else if (_paper.HasFinishedSheet && _now - Math.Max(_busyUntil, _worksUntil) >= _ticksPerSecond)
        {
            TearOff();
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
        StartPage();
        if ((_lines & ~PrinterLines.Selected) == 0) { Lines = Selection; }
    }

    /// <inheritdoc/>
    public void StartNextPage()
    {
        EndLine();
        _paper.FeedToNextSheet();
        StartPage();
        if ((_lines & ~PrinterLines.Selected) == 0) { Lines = Selection; }
        _job?.AddMove(PaperMove.StartNextPage);
    }

    /// <inheritdoc/>
    public void TearOff()
    {
        // What is printed next can reach back over the edge, where a sheet that is torn off isn't.
        _job?.AddMove(PaperMove.TearOff);
        _paper.TearOff();
    }

    // The job's characters and the paper's moves give back all but the lines and the time, which printing them again
    // changes, and of which the computer hears nothing.
    private void StateRead()
    {
        (PrinterLines lines, long busyUntil, long worksUntil, Action? changed) = (_lines, _busyUntil, _worksUntil, LinesChanged);
        LinesChanged = null;
        _job?.Replay();
        (_lines, _busyUntil, _worksUntil, LinesChanged) = (lines, busyUntil, worksUntil, changed);
    }

    /// <summary>
    ///  Has the top of the printer's page where the paper is, after its owner has moved that to the start of a sheet.
    /// </summary>
    private protected virtual void StartPage() { }

    /// <summary>
    ///  Takes a character or part of a command.
    /// </summary>
    /// <param name="value">What the computer sends.</param>
    private protected abstract void Take(byte value);

    /// <summary>
    ///  Prints what is gathered of a line and goes back to its start.
    /// </summary>
    private protected abstract void EndLine();

    /// <summary>
    ///  Creates a printer like this one, just turned on, whose sheets go somewhere else.
    /// </summary>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    private protected abstract IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet);

    /// <summary>
    ///  Has the printer busy for a time, after what it is busy with.
    /// </summary>
    /// <param name="count">How many of something it does.</param>
    /// <param name="perSecond">How many of them a second takes.</param>
    private protected void Work(long count, int perSecond) => _busyUntil += count * _ticksPerSecond / perSecond;

    /// <summary>
    ///  Has a printer with room for a second line work for a time, after what it works on. It is only busy when that is
    ///  the second line, and until it starts with it.
    /// </summary>
    /// <param name="microseconds">The time.</param>
    /// <param name="isNextLine">Whether it is for the next line, and not for the one that it works on.</param>
    private protected void WorkAhead(long microseconds, bool isNextLine)
    {
        long start = Math.Max(_now, _worksUntil);
        _worksUntil = start + (microseconds * _ticksPerSecond / 1_000_000);
        if (isNextLine) { _busyUntil = start; }
    }
}
