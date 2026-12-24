// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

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
public abstract class ParallelPagePrinter : IParallelPrinter, IPagePrinter
{
    // The 5 us that the acknowledge pulse lasts.
    private const int AcknowledgesPerSecond = 200_000;

    private readonly long _ticksPerSecond;
    private readonly PrinterJob? _job;

    private PrinterLines _lines = PrinterLines.Selected;
    private long _now;
    private long _busyUntil;
    private long _acknowledgedUntil;

    /// <summary>
    ///  The paper.
    /// </summary>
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
                Operations = MediaOperations.Record | MediaOperations.Eject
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
    public OutputDevice Device { get; }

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
    ///  Gets how many characters it takes in a second while it doesn't print.
    /// </summary>
    private protected abstract int CharactersPerSecond { get; }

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
    public virtual void TakePaper()
    {
        EndLine();
        _paper.Reload();
    }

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
}
