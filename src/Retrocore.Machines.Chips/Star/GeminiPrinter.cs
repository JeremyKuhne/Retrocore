// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Star's Gemini-10X: a parallel dot matrix printer with a head of nine pins, whose commands are like those of Epson's
///  MX-80 but not the same. Its pages go into a file of a form that <see cref="PrinterJob"/> has.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>Gemini-10X/15X User's Manual</i> (Star Micronics, 1983): the function codes of chapter 9, the
///   definitions of chapter 8, the specifications of chapter 1, the characters of appendices I to K and the interface
///   of appendix N. The <i>Delta-10/15 User's Manual</i> (Star Micronics), of a printer with the same commands, settles
///   some that the first leaves open: a line feed takes the head back to the left margin, and so does <c>ESC J</c>, but
///   <c>ESC a</c> doesn't; <c>ESC b</c> is as many spaces; margins and tabs count columns from 1, and the margins stay
///   where they are when the pitch changes; and <c>ESC @</c> leaves the macro and the defined characters.
///  </para>
///  <para>
///   <b>Switches</b> are as they come from the factory (chapter 4): pica, upright, the characters of the USA, 1/6 inch
///   from line to line, 11 inches a page and all eight bits of the port. <c>ESC &gt;</c> needs the switch for seven,
///   so it does nothing. The one for a line feed after each carriage return is <see
///   cref="EpsonPrinter.FeedsAfterReturn"/>.
///  </para>
///  <para>
///   <b>Pitches</b> are 10, 12 and 17.14 characters to the inch. Emphasized is for pica alone; the other two print as
///   if it was off. <c>ESC S</c> does nothing while characters are wide or emphasized, as figure 5-2 shows.
///  </para>
///  <para>
///   <b>Two passes.</b> The second one of double strike is 1/144 inch lower, half of what the pins are apart. Within a
///   line the paper stays there, and the next line feed is shorter by it: the lines of figure 5-2 are as far apart
///   after double strike as after the others. Small characters are the usual ones with their rows two by two, as on the
///   MX-80, a subscript three pins lower than a superscript, and one that hangs below the line two more. Measured in
///   figures 5-2 and 5-3. Chapter 6 has double strike half a dot to the right as well, which neither chapter 9 nor the
///   figures do.
///  </para>
///  <para>
///   <b>Speeds.</b> The head prints 120 characters a second at 10 to the inch, and the paper moves 10 lines a second
///   (chapter 1). The manual gives no speed for the other pitches, or for wide or emphasized characters. Here the
///   first print as many characters a second, wide or emphasized ones half as many, and ones that are both a quarter.
///  </para>
///  <para>
///   <b>Pages.</b> The lines of <c>ESC C</c> are as far apart as they are when the paper next moves, as chapter 9's
///   example for <c>ESC N</c> needs. That example and chapter 5 have <c>ESC R</c> skip as many lines as its number,
///   though chapter 9 calls it the first line's number, and 1 the usual one; the Delta's manual says both. So 1 skips
///   none here, and 2 to 16 as many as they say.
///  </para>
///  <para>
///   <b>Where neither manual says.</b> The header and the vertical tabs stay where they are when the space between
///   lines changes, and so does the page's length once the paper has moved. A command that turns something on or off
///   goes by its number's lowest bit, so the digits do too. The codes after <c>ESC</c> are known with their eighth bit
///   set. A code that the printer doesn't have is passed over, with the <c>ESC</c> before it. <c>ESC y</c> prints every
///   dot that it is sent, as this printer's manual has it; the one of its successor, the SG-10, says that every second
///   one of a row is left out.
///  </para>
///  <para>
///   <b>Not modeled.</b> Paper doesn't run out, so <c>ESC 8</c> and <c>ESC 9</c> do nothing, and the bell is silent.
///  </para>
/// </remarks>
public sealed partial class GeminiPrinter : EpsonPrinter
{
    /// <summary>
    ///  The pin that prints the top of a subscript, counted from 0.
    /// </summary>
    internal const int TopOfSubscript = 3;

    /// <summary>
    ///  Gets the measures of the printer's paper.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The paper moves in steps of 1/144 inch, 5 rows of the grid. A dot is a circle 0.32 mm across, as wide as those of
    ///   figure 6-5, which is as large as life; chapter 6's text says 1/72 inch, 0.35 mm.
    ///  </para>
    /// </remarks>
    internal static PaperFormat Format { get; } = new()
    {
        WidthPoints = 612,
        HeightPoints = 792,
        ColumnsPerInch = EpsonPaper.ColumnsPerInch,
        RowsPerInch = 720,
        StepsPerInch = 144,
        LeftEdge = EpsonPaper.ColumnsPerInch / 4,
        PinRows = 10,
        Dot = [0x3E00, 0x7F00, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0x7F00, 0x3E00]
    };

    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="ParallelPagePrinter.Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier.</param>
    public GeminiPrinter(long ticksPerSecond, string controller, string id = "printer")
        : this(ticksPerSecond, controller, id, takeSheet: null)
    {
    }

    private GeminiPrinter(long ticksPerSecond, string controller, string id, Action<PrintedSheet>? takeSheet)
        : base(
            ticksPerSecond,
            controller,
            id,
            "Star Gemini-10X",
            "Star Gemini-10X dot matrix printer",
            Format,
            Fonts,
            takeSheet) => Reset();

    /// <summary>
    ///  Gets the printer's characters, by the numbers of its faces: it has one.
    /// </summary>
    public static IReadOnlyList<PrinterFont> Fonts { get; } = [GeminiFont.Font];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The port takes up to 6,000 (appendix N).
    ///  </para>
    /// </remarks>
    private protected override int CharactersPerSecond => 6_000;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The pulse is about 9 us long (appendix N).
    ///  </para>
    /// </remarks>
    private protected override int AcknowledgesPerSecond => 1_000_000 / 9;

    /// <inheritdoc/>
    private protected override int StepsPerSecond => 10 * DefaultLineSteps;

    /// <inheritdoc/>
    private protected override int PlacesPerSecond => 12 * EpsonPaper.PlacesPerInch;

    /// <inheritdoc/>
    private protected override bool GoesBackAfterPasses => false;

    /// <inheritdoc/>
    private protected override bool UnderlinesEdges => true;

    /// <inheritdoc/>
    private protected override int UnderlineOffset => 0;

    /// <inheritdoc/>
    private protected override int SubscriptPin => TopOfSubscript;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Pictures are printed one way too (chapter 9, <c>ESC U</c>).
    ///  </para>
    /// </remarks>
    private protected override bool IsOneWay => _isOneWay || _line.Exists(item => item.Dots != 0);

    /// <summary>
    ///  Creates a printer whose sheets go somewhere else than into its device's file.
    /// </summary>
    /// <param name="feedsAfterReturn">Its <see cref="EpsonPrinter.FeedsAfterReturn"/>.</param>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    public static IPagePrinter Create(bool feedsAfterReturn, Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new GeminiPrinter(ticksPerSecond: 1, controller: "none", "printer", takeSheet)
        {
            FeedsAfterReturn = feedsAfterReturn
        };
    }

    /// <inheritdoc/>
    private protected override IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet) =>
        Create(FeedsAfterReturn, takeSheet);
}
