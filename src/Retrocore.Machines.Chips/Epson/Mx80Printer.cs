// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Epson's MX-80 with Graftrax Plus, the ROMs that its last ones came with: a parallel dot matrix printer with a head
///  of nine pins. Its pages go into a file of a form that <see cref="PrinterJob"/> has.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>MX Printer Manual: Graftrax Plus</i> (Epson America, 1982): the control codes of its appendix B,
///   the characters of appendix F, the specifications of appendix M, the interface of appendix O and the mixtures of
///   modes of appendix T. Appendix D of the <i>FX Series Printer User's Manual, Volume 2</i> (Epson America, 1984),
///   which tells the FX's commands from this printer's, "the MX III", settles some that the first leaves open.
///  </para>
///  <para>
///   <b>Switches</b> are as appendix E has them: ten characters to the inch, upright, a plain zero and 66 lines a page,
///   printed on to the last. The one for a line feed after each carriage return is <see cref="FeedsAfterReturn"/>.
///  </para>
///  <para>
///   <b>The line.</b> Characters gather in a line, which a carriage return, a line feed, a form feed, a backspace, the
///   underline command, the end of the compressed mode, <c>ESC J</c> or a character that doesn't fit prints. The
///   printer is busy for as long as the head takes to pass over them, 80 characters a second at 10 to the inch. In the
///   compressed mode the head's motor steps half as fast (<i>MX-80 Technical Manual</i>, 2.4) and in the emphasized one
///   it prints half as fast (chapter 4). The paper moves 1/6 inch in 200 ms.
///  </para>
///  <para>
///   <b>Double strike</b> prints twice, the paper moved up 1/216 inch in between. Within a line the paper stays there,
///   as chapter 6 says, so each change out of it is a third of a dot lower. The next line feed is shorter by all of
///   them: the lines of appendix D's samples are as far apart after double strike as after the others.
///  </para>
///  <para>
///   <b>Small characters</b> are the usual ones with their rows two by two: the odd rows are struck in the first pass
///   and the even ones in the second, by pins 1 to 5 for a superscript and 5 to 9 for a subscript. The manual doesn't
///   say; figures 6-6 and 6-7 show it.
///  </para>
///  <para>
///   <b>Where the manual doesn't say.</b> A line feed takes the head back to the left, as appendix B's "resets buffer
///   pointer to zero" is read here, and so do a vertical tab and a form feed; <c>ESC J</c> doesn't. The widest
///   character ends exactly at the right margin; the next one prints the line and feeds the paper. The codes after
///   <c>ESC</c> are known with their eighth bit set too, but for <c>D</c>, whose example fails in chapter 9. The FX's
///   manual says the same of <c>K</c>, but figure 14-6 of the printer's own was printed with it. Dots of pictures are
///   struck once, whatever the mode, and those of <c>ESC L</c>, which can be side by side, take twice as long. A code
///   that the printer doesn't have is passed over, with the <c>ESC</c> before it.
///  </para>
///  <para>
///   <b>Not modeled.</b> Paper doesn't run out, so <c>ESC 8</c> and <c>ESC 9</c> do nothing; the bell is silent; and
///   the dots are where they should be whichever way the head goes, so the commands for one direction only take their
///   time.
///  </para>
/// </remarks>
public sealed partial class Mx80Printer : IParallelPrinter, IPagePrinter
{
    // The specifications' 4,000 characters a second, and the 5 us that the acknowledge pulse lasts.
    private const int CharactersPerSecond = 4_000;
    private const int AcknowledgesPerSecond = 200_000;

    // The head's 80 characters a second at 10 to the inch, in its places, and the paper's steps.
    private const int PlacesPerSecond = 8 * EpsonPaper.PlacesPerInch;
    private const int StepsPerSecond = 180;

    private readonly long _ticksPerSecond;
    private readonly PrinterPaper _paper;
    private readonly PrinterJob? _job;

    private PrinterLines _lines = PrinterLines.Selected;
    private long _now;
    private long _busyUntil;
    private long _acknowledgedUntil;

    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier.</param>
    public Mx80Printer(long ticksPerSecond, string controller, string id = "printer")
        : this(ticksPerSecond, controller, id, takeSheet: null)
    {
    }

    private Mx80Printer(long ticksPerSecond, string controller, string id, Action<PrintedSheet>? takeSheet)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(ticksPerSecond, 1);
        _ticksPerSecond = ticksPerSecond;
        Device = new(
            id,
            DeviceKind.Printer,
            new DeviceInfo
            {
                Name = "Epson MX-80",
                Description = "Epson MX-80 dot matrix printer with Graftrax Plus",
                Controller = controller,
                SaveFormats = PrinterJob.Formats,
                Operations = MediaOperations.Record | MediaOperations.Eject
            });

        if (takeSheet is null)
        {
            _job = new(Device, Mx80Font.Font, this, take => Create(FeedsAfterReturn, take));
            Device.Job = _job;
            takeSheet = _job.Add;
        }

        _paper = new(EpsonPaper.Format, EpsonPaper.Start, EpsonPaper.Pins, takeSheet);
        Reset();
    }

    /// <inheritdoc/>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets whether the printer feeds the paper after each carriage return: its switch 2-3, or the cable's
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

    /// <summary>
    ///  Gets the printer's characters.
    /// </summary>
    public static PrinterFont Font => Mx80Font.Font;

    /// <inheritdoc/>
    public PaperFormat Paper => _paper.Format;

    /// <summary>
    ///  Creates a printer whose sheets go somewhere else than into its device's file.
    /// </summary>
    /// <param name="feedsAfterReturn">Its <see cref="FeedsAfterReturn"/>.</param>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    public static IPagePrinter Create(bool feedsAfterReturn, Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new Mx80Printer(ticksPerSecond: 1, controller: "none", "printer", takeSheet)
        {
            FeedsAfterReturn = feedsAfterReturn
        };
    }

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

    // Has the printer busy for a time, after what it is busy with.
    private void Work(long count, int perSecond) => _busyUntil += count * _ticksPerSecond / perSecond;
}
