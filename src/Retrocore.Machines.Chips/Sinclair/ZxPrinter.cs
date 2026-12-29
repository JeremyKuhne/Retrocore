// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The Sinclair ZX Printer of 1981, for the ZX81 and ZX Spectrum: two styli on a belt that burn dots into the metal
///  coating of a roll of paper, one row of 256 at a time. The computer sends each dot as the stylus passes its place.
/// </summary>
/// <remarks>
///  <para>
///   From Ferranti's drawings of its chip, the ULA 1026, the circuit of 2 March 1982, Sinclair's <i>ZX Printer
///   Operating Instructions</i>, whose technical appendix has the port and the speeds, and the <i>Service Manual</i>.
///  </para>
///  <para>
///   <b>The port</b> is any with A2 clear, as <c>$FB</c>. A write keeps D7, power on the stylus, D2, stop the motor,
///   and D1, run it slowly; and it clears the two latches that a read gives. D7 of a read is set when the stylus comes onto
///   the paper, and D0 when the disc on the motor says that the next dot is due. D6 reads 0, and nothing drives the others.
///  </para>
///  <para>
///   <b>The motor</b> with D2 set runs slowly on until the stylus is off the paper, so each row is whole and what is printed
///   next joins it. Slowly means that the chip cuts its power for a time after each of the disc's pulses, by R13 and C8.
///  </para>
///  <para>
///   At full speed a stylus is on the paper for 32 ms and off it for 16, and the disc's pulses are 60 µs apart
///   (Sinclair's appendix). Two make a dot, as the chip's drawing has it and as 256 dots fit in 32 ms: the appendix's
///   text has one for each dot, and the <i>Service Manual</i> four. The motor reaches its speed at once here. A dot is
///   black if power comes while it is under the stylus, or is still there as it ends: the Spectrum's ROM takes the power
///   away early at a row's last dot.
///  </para>
///  <para>
///   No document says how far a row feeds the paper, so dots are taken to be as high as they are wide, 256 in 92 mm.
///   The roll is cut into sheets of eight inches, 71 lines of text, for the file, and the device's next page stands for the feed
///   button.
///  </para>
///  <para>
///   The characters as they were sent, for a file to print again from, are the rows, 32 bytes each, the first dot the
///   first byte's highest bit.
///  </para>
/// </remarks>
public sealed class ZxPrinter : IPagePrinter
{
    /// <summary>
    ///  The dots of a row.
    /// </summary>
    public const int RowDots = 256;

    /// <summary>
    ///  The bits of a read that the printer drives.
    /// </summary>
    public const byte DrivenBits = OnPaper | Absent | DotDue;

    /// <summary>
    ///  What the printer is called.
    /// </summary>
    public const string Name = "Sinclair ZX Printer";

    private const int RowBytes = RowDots / 8;

    // The port's bits when it is written and when it is read.
    private const byte Power = 0x80;
    private const byte Stop = 0x04;
    private const byte Slow = 0x02;
    private const byte OnPaper = 0x80;
    private const byte Absent = 0x40;
    private const byte DotDue = 0x01;

    // The belt's way from one stylus to the next, in microseconds at full speed: over the paper, and beside it.
    private const int PaperEnd = 32_000;
    private const int Pass = 48_000;
    private const int DotTime = 120;

    // The disc's first pulse for a row comes when it next changes, at most half of one of its 60 µs from the paper's edge.
    private const int FirstDot = 30;

    // The motor's power is off for 0.69 of R13's 100 KΩ times C8's 4.7 nF after each pulse, which then come so far apart
    // instead of 60 µs.
    private const int PulseTime = 60;
    private const int SlowPulseTime = 326;

    // The paper is 100 mm wide. Four of the grid's columns to a dot make the row 91.6 mm.
    private const int DotsPerInch = 71;
    private const int GridPerDot = 4;
    private const int MarginRows = 16;

    private static readonly PaperFormat s_paper = new()
    {
        WidthPoints = 283,
        HeightPoints = 576,
        ColumnsPerInch = DotsPerInch * GridPerDot,
        RowsPerInch = DotsPerInch * GridPerDot,
        StepsPerInch = DotsPerInch,
        LeftEdge = 46,
        FirstRow = MarginRows * GridPerDot,
        PinRows = GridPerDot,
        Dot = [0xF000, 0xF000, 0xF000, 0xF000]
    };

    private readonly PrinterPaper _paper;
    private readonly PrinterJob? _job;
    private readonly byte[] _row = new byte[RowBytes];
    private readonly long _ticksPerSecond;

    // A microsecond of the belt's way at full speed, in what a tick adds to its place.
    private readonly long _unit;

    private byte _control = Stop;
    private byte _latches;
    private bool _isOnPaper;

    // Where the belt is: 0 when a stylus comes onto the paper. It stands beside it until the motor first runs.
    private long _place;
    private long _nextPulse;
    private int _dot;
    private bool _rowHasDots;
    private int _printed;
    private long _idle;

    /// <summary>
    ///  Creates the printer, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How often <see cref="Tick"/> is called in a second.</param>
    public ZxPrinter(int ticksPerSecond) : this(ticksPerSecond, takeSheet: null) { }

    private ZxPrinter(int ticksPerSecond, Action<PrintedSheet>? takeSheet)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(ticksPerSecond);
        _ticksPerSecond = ticksPerSecond;
        _unit = ticksPerSecond;
        _place = PaperEnd * _unit;

        // Not at once: at full speed a read moves the belt to the next pulse, which has to be some way on.
        _nextPulse = _place + (DotTime * _unit);
        Device = new(
            "printer",
            DeviceKind.Printer,
            new DeviceInfo
            {
                Name = Name,
                Description = $"{Name}, on metal-coated paper",
                Controller = "the expansion port",
                SaveFormats = ["pdf", "prn"],
                Operations = MediaOperations.Record | MediaOperations.Eject | MediaOperations.NextPage
            });

        if (takeSheet is null)
        {
            _job = new(Device, [], this, Create);
            Device.Job = _job;
            takeSheet = _job.Add;
        }

        _paper = new(s_paper, MarginRows, pins: 1, takeSheet);
    }

    /// <summary>
    ///  Creates a printer that no computer drives, whose sheets go where it is told.
    /// </summary>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer.</returns>
    public static IPagePrinter Create(Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new ZxPrinter(ticksPerSecond: 1, takeSheet);
    }

    /// <summary>
    ///  Gets the printer's device.
    /// </summary>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets whether the motor runs.
    /// </summary>
    public bool IsRunning => (_control & Stop) == 0 || _isOnPaper;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Then the stylus is at its next dot, or at the paper, whenever the computer looks whether it is.
    ///  </para>
    /// </remarks>
    public bool IsInstant { get; set; }

    /// <inheritdoc/>
    public bool IsPrinting => IsRunning;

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

    // Whether the stylus conducts, to the paper or, as Sinclair's appendix warns, because it has power.
    private bool IsConducting => _place < PaperEnd * _unit || (_control & Power) != 0;

    /// <summary>
    ///  Reads the port.
    /// </summary>
    /// <returns>The byte, with the bits that the printer doesn't drive set.</returns>
    public byte Read()
    {
        if (IsInstant && IsRunning)
        {
            // To the pulse that a program waits for, or if that one is there and no dot is left, to the paper's edge.
            if ((_latches & DotDue) == 0) { Move(_nextPulse - _place); }
            else if ((_latches & OnPaper) == 0 && (_dot == RowDots || _place >= PaperEnd * _unit))
            {
                Move((Pass * _unit) - _place);
            }
        }

        return (byte)(~DrivenBits | _latches);
    }

    /// <summary>
    ///  Writes the port.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void Write(byte value)
    {
        _control = (byte)(value & (Power | Stop | Slow));
        _latches = 0;
        SensePaper();
        if ((value & Power) != 0 && _place < PaperEnd * _unit) { Blacken(); }
    }

    /// <summary>
    ///  Lets a tick of the computer's clock pass.
    /// </summary>
    public void Tick()
    {
        if (IsRunning)
        {
            _idle = 0;
            Move((_control & (Stop | Slow)) != 0 ? 1_000_000L * PulseTime / SlowPulseTime : 1_000_000);
        }
        else if (_paper.HasFinishedSheet && ++_idle >= _ticksPerSecond)
        {
            _idle = 0;
            TearOff();
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The characters are rows of dots, as the class's remarks have them.
    ///  </para>
    /// </remarks>
    public void Print(ReadOnlySpan<byte> characters)
    {
        foreach (byte dots in characters)
        {
            _row[_printed++] = dots;
            _rowHasDots |= dots != 0;
            if (_printed == RowBytes) { EndRow(); }
        }
    }

    /// <inheritdoc/>
    public void TakePaper()
    {
        FinishRow();
        _paper.Reload();
    }

    /// <inheritdoc/>
    public void StartNextPage()
    {
        FinishRow();
        _paper.FeedToNextSheet();
        _job?.AddMove(static printer => printer.StartNextPage());
    }

    /// <inheritdoc/>
    public void TearOff()
    {
        _job?.AddMove(static printer => printer.TearOff());
        _paper.TearOff();
    }

    // Moves the belt, and does what is on the way: the disc's pulses, the dots' ends and the paper's edges.
    private void Move(long way)
    {
        while (way > 0 && IsRunning)
        {
            long edge = (_place < PaperEnd * _unit ? PaperEnd : Pass) * _unit;
            long dotEnd = _dot < RowDots && _place < PaperEnd * _unit
                ? (FirstDot + (((long)_dot + 1) * DotTime)) * _unit
                : long.MaxValue;

            long next = Math.Min(Math.Min(edge, _nextPulse), dotEnd);
            if (next > _place + way)
            {
                _place += way;
                return;
            }

            way -= next - _place;
            _place = next;
            if (next == dotEnd) { EndDot(); }
            if (next == _nextPulse)
            {
                _latches |= DotDue;
                _nextPulse += DotTime * _unit;
            }

            if (next == edge) { PassEdge(); }
        }
    }

    private void EndDot()
    {
        if ((_control & Power) != 0) { Blacken(); }
        _dot++;
    }

    // Burns the dot under the stylus, if the row has one there.
    private void Blacken()
    {
        if (_dot == RowDots) { return; }
        _row[_dot >> 3] |= (byte)(0x80 >> (_dot & 7));
        _rowHasDots = true;
    }

    private void PassEdge()
    {
        if (_place == PaperEnd * _unit)
        {
            EndRow();
        }
        else
        {
            _place = 0;
            _dot = 0;
            _nextPulse -= Pass * _unit;
        }

        SensePaper();
    }

    // The latch for the paper, and the counter of the disc's pulses, start when the stylus first conducts.
    private void SensePaper()
    {
        bool wasOnPaper = _isOnPaper;
        _isOnPaper = IsConducting;
        if (!_isOnPaper || wasOnPaper) { return; }
        _latches = OnPaper;
        _nextPulse = _place + (FirstDot * _unit);
    }

    private void EndRow()
    {
        foreach (byte dots in _row) { _job?.Add(dots); }
        for (int dot = 0; _rowHasDots && dot < RowDots; dot++)
        {
            bool isBlack = (_row[dot >> 3] & (0x80 >> (dot & 7))) != 0;
            if (isBlack) { _paper.Strike(dot * GridPerDot, pins: 1, isPicture: true); }
        }

        Array.Clear(_row);
        _rowHasDots = false;
        _printed = 0;
        _paper.Feed(1);
    }

    // The part of a row that is there when the paper is taken.
    private void FinishRow()
    {
        if (_rowHasDots) { EndRow(); }
    }
}
