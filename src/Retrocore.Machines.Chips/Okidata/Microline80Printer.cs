// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Okidata's Microline 80 dot matrix printer of 1980: a head with seven pins that prints one line at a time from left
///  to right, 80 characters a second, on the parallel port.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>Microline 80 Maintenance Manual</i> (Oki Electric, M-520059, issue 3C): table 2-1 has its codes,
///   section 3.6 what they do and section 2.3 the interface.
///  </para>
///  <para>
///   <b>The line.</b> Characters gather in a line until a carriage return, a line feed or the last one that fits. The
///   pitch, 10, 16.5 or 5 characters to the inch, is one for the whole line: the last that is chosen before it is
///   printed. What a line then has too much of is lost. A carriage return with nothing gathered does nothing. The
///   printer has no form feed or tabs, and passes over the codes that it doesn't have.
///  </para>
///  <para>
///   <b>Time.</b> The printer is busy until the head is back at the left, at the speed that it prints with. The paper
///   moves in the meantime, 149 ms for a line.
///  </para>
///  <para>
///   <b>Where the manual doesn't say.</b> A line of block graphics feeds the paper with a carriage return alone, and a
///   line feed right after it then does nothing, as the listing of the Microline 82A's program has it. A short line
///   starts 0.8 inch in from a long one's start at every pitch, as on a page that a Microline 80 printed in 1980. The
///   version for Japan, with kana in place of some of the graphics, isn't modeled.
///  </para>
/// </remarks>
public sealed class Microline80Printer : MicrolinePrinter
{
    private const int LineTenths = 80;
    private const int CharactersPerSecond = 80;

    // The head starts for 3.6 ms and waits for 20 ms before it goes back. The chart, figure 4-9, seems to have lost the
    // points of its numbers: it has 36 ms here, and 62 for the step that has to be 6.2.
    private const int StartMicroseconds = 3_600;
    private const int TurnMicroseconds = 20_000;

    // Both motors make a step in 6.2 ms, and two of the head's are a tenth of an inch.
    private const int StepMicroseconds = 6_200;
    private const int ColumnsPerHeadStep = MicrolinePaper.ColumnsPerInch / 20;

    private const int ShortLineStart = 8 * CharacterHalfDots * PicaHalfDot;

    private readonly List<LineCell> _line = [];
    private int _halfDot = PicaHalfDot;
    private bool _isWide;
    private bool _isShort;
    private int _lineSteps = WideLineSteps;
    private bool _isEscape;

    // Whether graphics have fed the paper for the line feed to come.
    private bool _isFed;

    // How long the head still goes back, while the paper can move.
    private long _returnMicroseconds;

    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="MicrolinePrinter.Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier.</param>
    public Microline80Printer(long ticksPerSecond, string controller, string id = "printer")
        : this(ticksPerSecond, controller, id, takeSheet: null)
    {
    }

    private Microline80Printer(long ticksPerSecond, string controller, string id, Action<PrintedSheet>? takeSheet)
        : base(
            ticksPerSecond,
            controller,
            id,
            "Okidata Microline 80",
            MicrolinePaper.Narrow,
            pins: 7,
            LineTenths,
            MicrolineFont.SevenPinFont,
            takeSheet)
    {
    }

    /// <summary>
    ///  Gets the printer's characters, by the numbers of its faces: it has one.
    /// </summary>
    public static IReadOnlyList<PrinterFont> Fonts { get; } = [MicrolineFont.SevenPinFont];

    /// <inheritdoc/>
    private protected override int CharacterMicroseconds => 400;

    /// <inheritdoc/>
    private protected override bool HasTwoLines => false;

    // How many characters a line has.
    private int Capacity => (_isWide, _halfDot) switch
    {
        (true, _) => _isShort ? 32 : 40,
        (_, CondensedHalfDot) => _isShort ? 105 : 132,
        _ => _isShort ? 64 : 80
    };

    /// <summary>
    ///  Creates a printer whose sheets go somewhere else than into its device's file.
    /// </summary>
    /// <param name="feedsAfterReturn">Its <see cref="MicrolinePrinter.FeedsAfterReturn"/>.</param>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    public static IPagePrinter Create(bool feedsAfterReturn, Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new Microline80Printer(ticksPerSecond: 1, controller: "none", "printer", takeSheet)
        {
            FeedsAfterReturn = feedsAfterReturn
        };
    }

    /// <inheritdoc/>
    private protected override IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet) =>
        Create(FeedsAfterReturn, takeSheet);

    /// <inheritdoc/>
    private protected override PrinterGlyph? Character(byte code, int lineSteps) =>
        MicrolineFont.SevenPinCharacter(code);

    /// <inheritdoc/>
    private protected override void Take(byte value)
    {
        _returnMicroseconds = 0;
        if (_isEscape)
        {
            _isEscape = false;
            Escape(value);
            return;
        }

        switch (value)
        {
            case 0x0A:
                LineFeed();
                break;
            case 0x0D:
                if (_line.Count != 0) { Return(); }
                break;
            case 0x1B:
                _isEscape = true;
                break;
            case 0x1D:
                SetPitch(CondensedHalfDot, isWide: false);
                break;
            case 0x1E:
                SetPitch(PicaHalfDot, isWide: false);
                break;
            case 0x1F:
                SetPitch(PicaHalfDot, isWide: true);
                break;
            case >= 0x20:
                Add(value);
                break;
        }
    }

    /// <inheritdoc/>
    private protected override void FinishPage()
    {
        PrintGathered();
        _isFed = false;
    }

    /// <inheritdoc/>
    private protected override void WorkPass(int first, int end, int halfDot, bool hasGraphics)
    {
        long printing = (long)end * MicrosecondsPerSecond / (CharactersPerSecond * CharacterHalfDots * halfDot);
        _returnMicroseconds = (long)end * StepMicroseconds / ColumnsPerHeadStep;
        Work(StartMicroseconds + printing + TurnMicroseconds + _returnMicroseconds, isPass: true);
    }

    /// <inheritdoc/>
    private protected override void WorkFeed(int steps)
    {
        long feeding = (long)steps * StepMicroseconds;
        Work(Math.Max(0, feeding - _returnMicroseconds), isPass: false);
        _returnMicroseconds = Math.Max(0, _returnMicroseconds - feeding);
    }

    private void Escape(byte value)
    {
        switch ((char)value)
        {
            case '6':
                _lineSteps = WideLineSteps;
                break;
            case '8':
                _lineSteps = CloseLineSteps;
                break;
            case 'A':
                _isShort = false;
                break;
            case 'B':
                _isShort = true;
                break;
        }
    }

    private void SetPitch(int halfDot, bool isWide)
    {
        _halfDot = halfDot;
        _isWide = isWide;
    }

    private void Add(byte code)
    {
        _isFed = false;
        _line.Add(new(code, IsWide: false));
        if (_line.Count >= Capacity) { Return(); }
    }

    private void Return()
    {
        int half = PrintGathered();
        if (half != 0 || FeedsAfterReturn) { Feed(_lineSteps - half); }
        _isFed = half != 0 && !FeedsAfterReturn;
    }

    private void LineFeed()
    {
        int half = PrintGathered();
        if (!_isFed) { Feed(_lineSteps - half); }
        _isFed = false;
    }

    // Prints the line, and gets how far the paper moved for the lower half of its graphics.
    private int PrintGathered()
    {
        if (_line.Count > Capacity) { _line.RemoveRange(Capacity, _line.Count - Capacity); }
        if (_isWide)
        {
            for (int index = 0; index < _line.Count; index++) { _line[index] = _line[index] with { IsWide = true }; }
        }

        int half = PrintLine(_line, _isShort ? ShortLineStart : 0, _halfDot, _lineSteps);
        _line.Clear();
        return half;
    }
}
