// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Okidata's Microline 82A and 83A dot matrix printers: a head with nine pins that prints both ways, 120 characters a
///  second, on the parallel port. The 83A is the 82A for wide paper.
/// </summary>
/// <remarks>
///  <para>
///   Built from Oki Electric's <i>Microline 82A Maintenance Manual</i> (M-520117, issue 4) and <i>Microline 83A
///   Maintenance Manual</i> (M-520119, issue 4): chapter 4 has their codes. Where the manuals leave something open, or
///   the printer differs, it is as Oki's own listing of the printer's program has it (<i>Microline 82A/83A Program
///   List</i>).
///  </para>
///  <para>
///   <b>Switches</b> are as for the USA: the ASCII set with a slash through the zero, eight bits, pages of 11 inches
///   and a DEL code that prints nothing. The one for a line feed after each carriage return is <see
///   cref="MicrolinePrinter.FeedsAfterReturn"/>.
///  </para>
///  <para>
///   <b>The line.</b> Characters gather in a line until a code that ends it or the last one that fits. Its pitch, 10 or
///   16.5 characters to the inch, and whether it is a short line are settled by its first character; section 4.8 of the
///   manual says that a later <c>GS</c> changes the whole line, but the program doesn't have it so. Wide characters can
///   be anywhere in it, and one that has only half its space left at the end is printed narrow.
///   After a full line, the paper moves on only when more is printed or it is told to.
///  </para>
///  <para>
///   <b>Graphics</b> feed the paper even with a carriage return alone. A line feed right after that then does nothing,
///   so that the usual two make one line, and <c>ESC VT</c> skips one line less.
///  </para>
///  <para>
///   <b>The page</b> is counted in lines, however far apart. A new length counts from the next page or <c>ESC 5</c>,
///   and so does the one that comes with another line spacing.
///  </para>
///  <para>
///   <b>Time.</b> The printer takes a line while it prints the one before, and is busy when both are full; the feeds
///   after a line's first one count as lines. The head goes to the nearer end of the next line, whose first blanks it
///   leaves out, but prints graphics from left to right only. The time that a line takes on top of the head's way is
///   fitted to the lines a minute in table 2-1.
///  </para>
///  <para>
///   <b>Not modeled.</b> Paper doesn't run out, and the other nine sets of characters, for other languages and the
///   TRS-80, can't be chosen, nor can seven bits, which <c>SO</c> and <c>SI</c> are for.
///  </para>
/// </remarks>
public sealed partial class Microline82Printer : MicrolinePrinter
{
    private const int Pins = 9;
    private const int PrintedPerSecond = 120;
    private const int PageInches = 11;

    // A line feed takes 115 ms at 6 lines to the inch and 95 at 8, and the paper goes on at 2 inches a second.
    private const int FeedStartMicroseconds = 32_000;
    private const int FeedStepsPerSecond = 2 * MicrolinePaper.StepsPerInch;

    private readonly MicrolineModel _model;

    // The column where the head is.
    private int _head;

    // Whether the paper has moved last, and not the head.
    private bool _hasFed;

    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    /// <param name="model">Which printer it is.</param>
    /// <param name="ticksPerSecond">How many of <see cref="ParallelPagePrinter.Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier.</param>
    public Microline82Printer(MicrolineModel model, long ticksPerSecond, string controller, string id = "printer")
        : this(model, ticksPerSecond, controller, id, takeSheet: null)
    {
    }

    private Microline82Printer(
        MicrolineModel model,
        long ticksPerSecond,
        string controller,
        string id,
        Action<PrintedSheet>? takeSheet)
        : base(
            ticksPerSecond,
            controller,
            id,
            model == MicrolineModel.Ml83A ? "Okidata Microline 83A" : "Okidata Microline 82A",
            model == MicrolineModel.Ml83A ? MicrolinePaper.Wide : MicrolinePaper.Narrow,
            Pins,
            lineTenths: model == MicrolineModel.Ml83A ? 136 : 80,
            Fonts(model)[0],
            takeSheet)
    {
        _model = model;
        _pageLines = SwitchedPageLines;
        _linesLeft = _pageLines;
    }

    /// <summary>
    ///  Gets a printer's characters, by the numbers of its faces: it has one.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <returns>Its font.</returns>
    public static IReadOnlyList<PrinterFont> Fonts(MicrolineModel model) =>
        [model == MicrolineModel.Ml83A ? MicrolineFont.WideFont : MicrolineFont.Font];

    /// <inheritdoc/>
    private protected override int CharactersPerSecond => 6_666;

    /// <inheritdoc/>
    private protected override bool IsSelected => _isSelected;

    /// <summary>
    ///  Creates a printer whose sheets go somewhere else than into its device's file.
    /// </summary>
    /// <param name="model">Which printer it is.</param>
    /// <param name="feedsAfterReturn">Its <see cref="MicrolinePrinter.FeedsAfterReturn"/>.</param>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    public static IPagePrinter Create(
        MicrolineModel model,
        bool feedsAfterReturn,
        Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new Microline82Printer(model, ticksPerSecond: 1, controller: "none", "printer", takeSheet)
        {
            FeedsAfterReturn = feedsAfterReturn
        };
    }

    /// <inheritdoc/>
    private protected override IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet) =>
        Create(_model, FeedsAfterReturn, takeSheet);

    /// <inheritdoc/>
    private protected override PrinterGlyph? Character(byte code, int lineSteps) =>
        lineSteps == WideLineSteps ? MicrolineFont.Character(code) : MicrolineFont.ShortCharacter(code);

    /// <inheritdoc/>
    private protected override void WorkPass(int first, int end, int halfDot, bool hasGraphics)
    {
        int toFirst = Math.Abs(_head - first);
        int toEnd = Math.Abs(_head - end);
        bool goesRight = hasGraphics || toFirst <= toEnd;
        long way = (goesRight ? toFirst : toEnd) + end - first;
        _head = goesRight ? end : first;
        int overhead = (_model, halfDot) switch
        {
            (MicrolineModel.Ml83A, PicaHalfDot) => 63_000,
            (MicrolineModel.Ml83A, _) => 89_000,
            (_, PicaHalfDot) => 39_000,
            _ => 52_000
        };

        WorkAhead(
            overhead + (way * MicrosecondsPerSecond / (PrintedPerSecond * CharacterHalfDots * halfDot)),
            isNextLine: true);

        _hasFed = false;
    }

    /// <inheritdoc/>
    private protected override void WorkFeed(int steps)
    {
        // Only the first feed after a pass belongs to its line.
        WorkAhead(
            FeedStartMicroseconds + ((long)steps * MicrosecondsPerSecond / FeedStepsPerSecond),
            isNextLine: _hasFed);

        _hasFed = true;
    }
}
