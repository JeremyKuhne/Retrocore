// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The Centronics 779, which Radio Shack sold as the first TRS-80 Line Printer: a parallel dot matrix printer with a
///  head of seven pins and capital letters only. Its pages go into a file of a form that <see cref="PrinterJob"/> has.
/// </summary>
/// <remarks>
///  <para>
///   Built from Radio Shack's operator's manual and service manual for the <i>TRS-80 Line Printer</i> (26-1150 and
///   26-1152), the second with Centronics' schematic (figure 4-1), which settles what the text leaves open.
///  </para>
///  <para>
///   <b>Characters</b> have seven bits. Those with bit 6 or 7 set go into a line of 132. The character generator gets
///   bits 1 to 5 and 7 but not bit 6, so small letters print as capitals, and the five codes after them as <c>[</c> to
///   <c>_</c>.
///  </para>
///  <para>
///   <b>Two control codes</b> are decoded, by the gates ME17 and ME23. A carriage return prints the line; with nothing
///   in the line it does nothing, as it is then the first character in the memory, where it ends the printing before it
///   starts. A line feed moves the paper at once, and what is in the line is lost: the end of the busy time that it makes sets
///   the memory's address back to the start (the service manual's <c>TEBUSY</c>). The manuals' other two, 11 and 12 for the
///   top of the form, aren't decoded: the Model I's ROM sends line feeds for both, the Models III and 4's for 12. The
///   132nd character prints the line too, and a carriage return after it is again one with nothing in the line.
///  </para>
///  <para>
///   <b>The density</b> of the characters is a knob at the rear, from 10 to 16.5 to the inch: it sets how fast the
///   columns of dots follow each other while the head moves at one speed. At the end of its 8 inches the head turns back,
///   and what is left of the line is lost.
///  </para>
///  <para>
///   <b>Speed.</b> 60 characters a second at 10 to the inch and so 99 at 16.5, which the manuals round to 100, in one
///   direction. For the way back the service manual's appendix A, a table for several printers, has only the most that it
///   takes, 1.6 or 2.4 seconds. The times here give the 21 full lines a minute of the operator's
///   manual's table 1 at both densities, and its short lines within a tenth or so. The printer is busy until the head is
///   back, and for 60 ms after each control code (the service manual's <c>LBUSY</c>).
///  </para>
///  <para>
///   <b>The paper</b> is a sheet of 8.5 inches by 11, as the tractor of the 26-1152 takes, with the head's 8 inches in its
///   middle and the first line half an inch from the top. The manuals don't give the pins' size or distance. Here they
///   are those of Epson's printers, 0.32 mm with the ink's spread and 1/72 inch, which make letters a tenth of an inch high.
///  </para>
///  <para>
///   <b>Not modeled.</b> The PRINT switch is on, and paper doesn't run out.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Centronics779Printer : IParallelPrinter, IPagePrinter
{
    /// <summary>
    ///  The fewest characters to the inch.
    /// </summary>
    public const double LeastDensity = 10;

    /// <summary>
    ///  The most characters to the inch.
    /// </summary>
    public const double MostDensity = 16.5;

    private const int LineLength = 132;
    private const int HeadInches = 8;
    private const int LinesPerInch = 6;
    private const int Pins = 7;

    // The head's 6 inches a second, and what it takes to turn back and to go back an inch.
    private const int HeadInchesPerSecond = 6;
    private const int TurnMilliseconds = 280;
    private const int ReturnMillisecondsPerInch = 155;
    private const int ControlMilliseconds = 60;

    // The 4 us of the acknowledge pulse.
    private const int AcknowledgesPerSecond = 250_000;

    // A column of dots is ten of the grid's columns at each density, whose tenths make that a whole number to the inch.
    private const int GridColumnsPerDot = 10;
    private const int CharacterColumns = Centronics779Font.Pitch * GridColumnsPerDot;
    private const int RowsPerInch = 648;
    private const int DotRows = 8;
    private const double DotInches = (0.29 + PrinterFont.InkSpreadMillimeters) / 25.4;

    [NotState("Gathered again from the job's characters")]
    private readonly byte[] _line = new byte[LineLength];
    private readonly long _ticksPerSecond;
    private int _densityTenths;
    [NotState("Printed again from the job's characters")]
    private readonly PrinterPaper _paper;
    private readonly PrinterJob? _job;

    [NotState("Counted again from the job's characters")]
    private int _count;
    private PrinterLines _lines = PrinterLines.Selected;
    private bool _isAcknowledgeDue;
    private long _now;
    private long _busyUntil;
    private long _acknowledgedUntil;

    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier.</param>
    /// <param name="density">
    ///  How many characters it prints to the inch, from <see cref="LeastDensity"/> to <see cref="MostDensity"/>, to a
    ///  tenth.
    /// </param>
    public Centronics779Printer(
        long ticksPerSecond,
        string controller,
        string id = "printer",
        double density = LeastDensity)
        : this(ticksPerSecond, controller, id, density, takeSheet: null)
    {
    }

    private Centronics779Printer(
        long ticksPerSecond,
        string controller,
        string id,
        double density,
        Action<PrintedSheet>? takeSheet)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(ticksPerSecond, 1);
        if (!IsDensity(density)) { throw new ArgumentOutOfRangeException(nameof(density)); }
        _ticksPerSecond = ticksPerSecond;
        _densityTenths = (int)Math.Round(10 * density);
        Device = new(
            id,
            DeviceKind.Printer,
            new DeviceInfo
            {
                Name = "Centronics 779",
                Description = "Centronics 779 dot matrix printer, the TRS-80 Line Printer",
                Controller = controller,
                SaveFormats = PrinterJob.Formats,
                Operations = MediaOperations.Record | MediaOperations.Eject | MediaOperations.NextPage
            });

        if (takeSheet is null)
        {
            _job = new(Device, Fonts, this, sheets => Create(FeedsAfterReturn, Density, sheets));
            Device.Job = _job;
            takeSheet = _job.Add;
        }

        _paper = new(Format(_densityTenths), position: LinesPerInch / 2, Pins, takeSheet);
    }

    /// <summary>
    ///  Gets the printer's characters, by the numbers of its faces: it has one.
    /// </summary>
    public static IReadOnlyList<PrinterFont> Fonts { get; } = [Centronics779Font.Font];

    /// <inheritdoc/>
    [NotState("Made with the printer")]
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets how many characters it prints to the inch.
    /// </summary>
    public double Density => _densityTenths / 10.0;

    /// <summary>
    ///  Gets whether the paper is fed after each line that is printed: the jumper between E1 and E2, which the TRS-80
    ///  Line Printer has. Without it, for a computer that sends line feeds, it is between E1 and E3.
    /// </summary>
    public bool FeedsAfterReturn { get; init; }

    /// <inheritdoc/>
    [NotState("A setting")]
    public bool IsInstant { get; set; }

    /// <inheritdoc/>
    public bool IsPrinting => _now < _busyUntil;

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
    ///  Gets whether the printer's knob goes to a density.
    /// </summary>
    /// <param name="density">The characters to the inch.</param>
    /// <returns>Whether it does.</returns>
    public static bool IsDensity(double density) => density is >= LeastDensity and <= MostDensity;

    /// <summary>
    ///  Creates a printer whose sheets go somewhere else than into its device's file.
    /// </summary>
    /// <param name="feedsAfterReturn">Its <see cref="FeedsAfterReturn"/>.</param>
    /// <param name="density">Its <see cref="Density"/>.</param>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    public static IPagePrinter Create(bool feedsAfterReturn, double density, Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new Centronics779Printer(ticksPerSecond: 1, controller: "none", "printer", density, takeSheet)
        {
            FeedsAfterReturn = feedsAfterReturn
        };
    }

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
        if (IsInstant) { _busyUntil = _now; }

        // A character that only goes into the line doesn't make the printer busy.
        _isAcknowledgeDue = true;
        Lines = _busyUntil > _now ? PrinterLines.Selected | PrinterLines.Busy : PrinterLines.Selected;
    }

    /// <inheritdoc/>
    public void Advance(long ticks)
    {
        _now += ticks;
        if (_isAcknowledgeDue)
        {
            if (_now >= _busyUntil)
            {
                _isAcknowledgeDue = false;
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
        PrintLine();
        _paper.Reload();
    }

    /// <inheritdoc/>
    public void StartNextPage()
    {
        PrintLine();
        _paper.FeedToNextSheet();
        _job?.AddMove(PaperMove.StartNextPage);
    }

    /// <inheritdoc/>
    public void TearOff()
    {
        // What is printed next can reach back over the edge, where a sheet that is torn off isn't.
        _job?.AddMove(PaperMove.TearOff);
        _paper.TearOff();
    }

    // The job's characters and the paper's moves give back all but the lines and the time, which printing them
    // again changes. They do that at the density that they were printed with.
    private void StateRead()
    {
        if (Format(_densityTenths).ColumnsPerInch != Paper.ColumnsPerInch)
        {
            throw new SaveStateException("The state has the Centronics 779 at another density.");
        }

        long busyUntil = _busyUntil;
        _job?.Replay();
        _busyUntil = busyUntil;
    }

    // The grid that the dots of a density are on, with a dot as round as its columns allow.
    private static PaperFormat Format(int densityTenths)
    {
        int columnsPerInch = Centronics779Font.Pitch * GridColumnsPerDot * densityTenths / 10;
        double width = DotInches * columnsPerInch;
        ushort[] dot = new ushort[DotRows];
        for (int row = 0; row < DotRows; row++)
        {
            double height = ((2 * row) + 1 - DotRows) / (double)DotRows;
            int columns = (int)Math.Round(width * Math.Sqrt(1 - (height * height)));
            int left = ((int)Math.Round(width) - columns) / 2;
            dot[row] = (ushort)(((1 << columns) - 1) << (PaperFormat.MaximumDotWidth - left - columns));
        }

        return new()
        {
            WidthPoints = 612,
            HeightPoints = 792,
            ColumnsPerInch = columnsPerInch,
            RowsPerInch = RowsPerInch,
            StepsPerInch = LinesPerInch,
            LeftEdge = columnsPerInch / 4,
            PinRows = RowsPerInch / 72,
            Dot = dot
        };
    }

    private void Take(byte value)
    {
        int code = value & 0x7F;
        if (code >= ' ')
        {
            _line[_count++] = (byte)code;
            if (_count == LineLength) { PrintLine(); }
        }
        else if (code == '\r')
        {
            if (_count != 0) { PrintLine(); }
            else { Work(ControlMilliseconds, perSecond: 1000); }
        }
        else if (code == '\n')
        {
            _count = 0;
            _paper.Feed(1);
            Work(ControlMilliseconds, perSecond: 1000);
        }
    }

    // Has the head pass over what is in the line, up to the end of its way, and go back.
    private void PrintLine()
    {
        int count = Math.Min(_count, HeadInches * _densityTenths / 10);
        _count = 0;
        if (count == 0)
        {
            return;
        }

        for (int index = 0; index < count; index++)
        {
            // Bit 6 isn't wired to the character generator, so the codes from 96 are those 32 before.
            int code = _line[index];
            if (code >= 0x60) { code -= 0x20; }
            int left = index * CharacterColumns;
            ReadOnlySpan<byte> columns = Centronics779Font.Character(code);
            for (int column = 0; column < columns.Length; column++)
            {
                if (columns[column] != 0) { _paper.Strike(left + (column * GridColumnsPerDot), columns[column]); }
            }

            _paper.Mark(left, CharacterColumns, (char)code, PrintedStyles.None);
        }

        _paper.TearOff();
        if (FeedsAfterReturn) { _paper.Feed(1); }
        Work(10L * count, HeadInchesPerSecond * _densityTenths);
        Work(TurnMilliseconds, perSecond: 1000);
        Work(10L * count * ReturnMillisecondsPerInch, 1000 * _densityTenths);
    }

    // Has the printer busy for a time, after what it is busy with.
    private void Work(long amount, int perSecond) => _busyUntil += amount * _ticksPerSecond / perSecond;
}
