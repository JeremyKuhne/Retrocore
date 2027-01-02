// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Apple's ImageWriter and ImageWriter II: serial dot matrix printers with a head of nine wires, for the Macintosh, the
///  Lisa and the Apple II family. Their pages go into a file of a form that <see cref="PrinterJob"/> has.
/// </summary>
/// <remarks>
///  <para>
///   The first is built from the <i>Apple ImageWriter User's Manual, Part I: Reference</i> (030-0730-B): the control
///   codes of its chapters 4 and 5, with those that its appendix G says came with serial number 216001, the characters
///   of appendix D and the handshake of appendix F. The second is built from the <i>Apple ImageWriter II Technical
///   Reference Manual</i> (Addison-Wesley, 1986): the codes of chapters 3 to 8, the characters of appendix C, the
///   specifications of appendix D and the interface of appendix E. Where its paper starts is from its Owner's Guide. A
///   code that a printer doesn't have, such as the second's on the first, is passed over with the one character after
///   its <c>ESC</c>.
///  </para>
///  <para>
///   <b>Switches</b> are as they leave the factory: American, 66 lines a page, the eighth bit of text ignored, elite,
///   no line feed after a carriage return, 9600 baud and the handshake on DTR.
///  </para>
///  <para>
///   <b>The line.</b> What comes in waits in a buffer of 1K, or 2K on the ImageWriter II, (<see cref="Receive"/>) until
///   the printer is free to take it. Dots gather in a line, which a carriage return, a line feed, a form feed, a move to
///   one of the first printer's vertical tabs or a character that doesn't fit in its 8 inches prints. The printer is then busy for as long as the
///   head takes to pass over them: the specifications' 120 characters a second at 10 to the inch, taken here as 960 columns of dots a second at every
///   pitch, and two passes for boldface. A line feed at 6 to the inch takes their 1/10 second. With it and the pause at
///   the line's end, a line of 80 characters takes the 1/72 minute that they give.
///  </para>
///  <para>
///   The ImageWriter II's specifications have 250, 180 and 45 characters a second in draft, correspondence and near
///   letter quality, the last in two passes, and a line feed in 1/24 second. Boldface has the head go half as fast. It
///   passes over a line once for each of the ribbon's inks, twice for a color made of two. The pause at the line's end
///   isn't given, and is the first printer's.
///  </para>
///  <para>
///   <b>The handshake</b> (the first manual's appendix F, the second's E): <see cref="IsReady"/>, the printer's DTR,
///   goes off when fewer than 30 characters are free in the buffer, and comes back on with 100. The buffer drops what
///   comes when it is full. The DTR is off, too, from a DC3 character, after which the printer passes over everything
///   up to a DC1; the ImageWriter II passes over a DC3 itself unless its switch A-5 is open, which it isn't at
///   power-up.
///  </para>
///  <para>
///   <b>Where the manual doesn't say.</b> A character that ends exactly at the line's right end doesn't print it; the
///   next one does. Boldface's second strike is half a dot of a fixed pitch to the right, or a whole one of a
///   proportional pitch, whose dots are half as far apart. Pictures get it, too, as the second manual says; the first
///   only speaks of characters, but the driver of the Macintosh's System 4.1 turns it on for the pictures of its Faster
///   quality. A custom character that isn't loaded is a blank 8 dots wide. With the eighth bit recognized, a character
///   that has it and is neither a custom one nor the ImageWriter II's MouseText prints nothing. <c>ESC 1</c> to
///   <c>ESC 6</c> work in both proportional pitches, as a note of chapter 4 and appendix G have it, though the
///   chapter's table names only the elite one, and tabs in either count 10 to the inch on the first printer, as the
///   text says and a table doesn't. What follows a mistake in a list of tabs is text.
///  </para>
///  <para>
///   The second manual has text of half the height use wires 4 to 7 only, but two passes of those have eight rows: the
///   ninth row, which letters such as the g reach, is wire 8's here. While the paper feeds in reverse, a form feed goes
///   back up to the top of the form, or of the one before; the manual has only line feeds in reverse. A form of an inch
///   or less has nothing left once the perforation is skipped, so there it isn't.
///  </para>
///  <para>
///   MouseText has no proportional characters, and prints the fixed ones' dots as far apart as the proportional pitch
///   has them. The ImageWriter II starts in draft, which its panel's button for the quality has it in at power-up, and
///   its ribbon is a color one. A line in a color that is made of two inks says so for both.
///  </para>
///  <para>
///   <b>Not modeled.</b> Paper doesn't run out, so the codes for its detector, <c>ESC O</c> and <c>ESC o</c>, do
///   nothing, and neither do those for the direction that the head prints in, <c>ESC &lt;</c> and <c>ESC &gt;</c>.
///   Whatever moves the paper prints the line first, whichever characters the first printer's switches have end one.
///   The ImageWriter II has no sheet feeder, AppleTalk card or 32K buffer.
///  </para>
/// </remarks>
public sealed partial class ImageWriter : ISerialPrinter, IPagePrinter
{
    /// <summary>
    ///  How many characters the first ImageWriter's buffer holds.
    /// </summary>
    public const int BufferSize = 1024;

    /// <summary>
    ///  How many characters the ImageWriter II's holds.
    /// </summary>
    public const int BufferSize2 = 2048;

    // The free characters below which DTR goes off, and from which it comes on.
    private const int BusyBelow = 30;
    private const int ReadyFrom = 100;

    // The head's pause at a line's end, in parts of a second: 1/72 minute, less 80 characters and a line feed.
    private const int PausesPerSecond = 15;

    private readonly ImageWriterModel _model;
    private readonly long _ticksPerSecond;
    private readonly int _bufferSize;
    private readonly Queue<byte> _buffer = [];
    private readonly PrinterPaper _paper;
    private readonly PrinterJob? _job;
    private Action<byte>? _answer;

    private long _now;
    private long _busyUntil;

    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="Advance"/>'s ticks a second has.</param>
    /// <param name="model">Which printer it is.</param>
    /// <param name="id">Its device's identifier, for a machine that can have more than one.</param>
    /// <param name="name">Its device's name, or null for the printer's.</param>
    /// <param name="controller">What drives it.</param>
    public ImageWriter(
        long ticksPerSecond,
        ImageWriterModel model = ImageWriterModel.ImageWriter,
        string id = "printer",
        string? name = null,
        string controller = "the printer port")
        : this(ticksPerSecond, model, id, name ?? Name(model), controller, takeSheet: null)
    {
    }

    private ImageWriter(
        long ticksPerSecond,
        ImageWriterModel model,
        string id,
        string name,
        string controller,
        Action<PrintedSheet>? takeSheet)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(ticksPerSecond, 1);
        _ticksPerSecond = ticksPerSecond;
        _model = model;
        _bufferSize = IsSecond ? BufferSize2 : BufferSize;
        Device = new(
            id,
            DeviceKind.Printer,
            new DeviceInfo
            {
                Name = name,
                Description = $"Apple {Name(model)} dot matrix printer",
                Controller = controller,
                SaveFormats = PrinterJob.Formats,
                Operations = MediaOperations.Record | MediaOperations.Eject | MediaOperations.NextPage
            });

        if (takeSheet is null)
        {
            _job = new(Device, Fonts(model), this, take => Create(model, FeedsAfterReturn, take));
            Device.Job = _job;
            takeSheet = _job.Add;
        }

        _paper = new(ImageWriterPaper.Format(model), ImageWriterPaper.Start(model), ImageWriterPaper.Wires, takeSheet);
        ResetForm();
        RestoreSettings();
    }

    /// <summary>
    ///  Gets a printer's characters, by the numbers of its faces.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <returns>Its fonts.</returns>
    public static IReadOnlyList<PrinterFont> Fonts(ImageWriterModel model) =>
        model == ImageWriterModel.ImageWriter2 ? ImageWriter2Font.Fonts : ImageWriterFont.Fonts;

    /// <summary>
    ///  Creates a printer whose sheets go somewhere else than into its device's file.
    /// </summary>
    /// <param name="model">Which printer it is.</param>
    /// <param name="feedsAfterReturn">Its <see cref="FeedsAfterReturn"/>.</param>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    public static IPagePrinter Create(ImageWriterModel model, bool feedsAfterReturn, Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new ImageWriter(ticksPerSecond: 1, model, "printer", Name(model), "none", takeSheet)
        {
            FeedsAfterReturn = feedsAfterReturn
        };
    }

    /// <summary>
    ///  Gets which printer it is.
    /// </summary>
    public ImageWriterModel Model => _model;

    /// <inheritdoc/>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets whether the printer's switch has it feed the paper after each carriage return, for a computer that doesn't
    ///  send line feeds.
    /// </summary>
    public bool FeedsAfterReturn
    {
        get;
        init
        {
            field = value;
            RestoreSettings();
        }
    }

    /// <inheritdoc/>
    public bool IsInstant { get; set; }

    /// <inheritdoc/>
    bool IPagePrinter.IsPrinting => _now < _busyUntil || _buffer.Count != 0 || _repeats != 0;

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
            FinishRepeats();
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
    public bool IsReady { get; private set; } = true;

    /// <inheritdoc/>
    public Action? ReadyChanged { get; set; }

    private bool IsSecond => _model == ImageWriterModel.ImageWriter2;

    /// <inheritdoc/>
    public void AnswerTo(Action<byte> take) => _answer = take;

    /// <inheritdoc/>
    public void Receive(byte value)
    {
        if (_buffer.Count < _bufferSize)
        {
            _buffer.Enqueue(value);
        }

        UpdateReady();
    }

    /// <inheritdoc/>
    public void Print(ReadOnlySpan<byte> characters)
    {
        foreach (byte character in characters)
        {
            Take(character);
            FinishRepeats();
        }
    }

    /// <inheritdoc/>
    public void TakePaper()
    {
        FinishRepeats();
        EndLine();
        _paper.Reload();
        _formLine = 0;
        _pagePlace = 0;
    }

    /// <inheritdoc/>
    public void StartNextPage()
    {
        FinishRepeats();
        EndLine();
        _paper.FeedToNextSheet();
        _formLine = 0;
        _pagePlace = 0;
        _job?.AddMove(PaperMove.StartNextPage);
    }

    /// <inheritdoc/>
    public void TearOff()
    {
        // What is printed next can reach back over the edge, where a sheet that is torn off isn't.
        _job?.AddMove(PaperMove.TearOff);
        _paper.TearOff();
    }

    /// <inheritdoc/>
    public void Advance(long ticks)
    {
        _now += ticks;
        if (_buffer.Count == 0 && _repeats == 0)
        {
            if (_paper.HasFinishedSheet && _now - _busyUntil >= _ticksPerSecond)
            {
                TearOff();
            }

            return;
        }

        while (_busyUntil <= _now)
        {
            if (_repeats != 0) { Repeat(); }
            else if (_buffer.TryDequeue(out byte value))
            {
                _job?.Add(value);
                Take(value);
            }
            else { break; }
        }

        UpdateReady();
    }

    private void UpdateReady()
    {
        int free = _bufferSize - _buffer.Count;
        bool isReady = _isSelected && free >= (IsReady ? BusyBelow : ReadyFrom);
        if (isReady != IsReady)
        {
            IsReady = isReady;
            ReadyChanged?.Invoke();
        }
    }

    // Has the printer busy for a time, after what it is busy with.
    private void Work(long count, int perSecond)
    {
        if (!IsInstant) { _busyUntil = Math.Max(_busyUntil, _now) + (count * _ticksPerSecond / perSecond); }
    }

    private void FinishRepeats()
    {
        while (_repeats != 0)
        {
            Repeat();
        }
    }

    /// <summary>
    ///  Gets what a printer's device is called.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <returns>Its name.</returns>
    public static string Name(ImageWriterModel model) =>
        model == ImageWriterModel.ImageWriter2 ? "ImageWriter II" : "ImageWriter";
}
