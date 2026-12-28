// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Epson's FX-80, JX-80 or FX-850: parallel dot matrix printers with a head of nine pins and the commands that most
///  programs know as ESC/P. Its pages go into a file of a form that <see cref="PrinterJob"/> has.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>FX Series Printer User's Manual</i> (Epson America, 1983 and 1984; volume 1 teaches the commands
///   and volume 2 has them by number in appendix B, with the characters in appendix A), the <i>FX-850/FX-1050 User's
///   Manual</i> (Seiko Epson, 1988, with the commands in chapter 8) and the <i>ESC/P Reference Manual</i> (Epson
///   America, 1997), whose pages for 9-pin printers settle what the others leave open.
///  </para>
///  <para>
///   <b>The JX-80</b> is an FX-80 with a ribbon of four colors. Epson's <i>JX-80 Color Printer Quick Reference</i> card
///   and the ESC/P manual (T-24 to T-36 and F-112) give it the FX-80's commands, speed and switches, and beyond them
///   <c>ESC r</c> for the color and two more languages for <c>ESC R</c>; its User's Manual wasn't found. The printer
///   moves the ribbon up and down, and prints a mixed color twice, the lighter ink first (<i>Creative Computing</i>,
///   September 1985). Here the head passes over a line once for each ink that is in it. None of these says how long
///   the ribbon takes to move, which is left out, or what a line does with a change of color: it is taken as other
///   changes are, from the next character on. The card's blue is the ESC/P manual's cyan, and its orange the red.
///  </para>
///  <para>
///   <b>Switches</b> are as they leave the factory: ten characters to the inch, single strike, a plain zero, the
///   characters of the USA, 11 inches a page printed on to the last line, and codes above 127 for italics. The one for
///   a line feed after each carriage return is <see cref="EpsonPrinter.FeedsAfterReturn"/>.
///  </para>
///  <para>
///   <b>Pitches.</b> Of the FX-80's modes that make characters wider or narrower the first of these is in force: elite,
///   proportional, emphasized, compressed (volume 1, figure 4-3). Emphasized characters are therefore pica, and
///   proportional ones, which are always emphasized, are neither struck twice nor small. On the FX-850 proportional
///   comes first, everything can be emphasized, and compressed makes elite narrower as well, 20 characters to the inch.
///  </para>
///  <para>
///   <b>Two passes.</b> Characters that are struck twice, small ones and those of near letter quality take a second
///   pass with the paper 1/216 inch further on, which the <i>LX-800 Technical Manual</i> gives for its near letter
///   quality. The FX-80 can turn the paper back, and underlines in a pass of its own, one pin lower than the head
///   reaches (volume 1, chapter 5). The FX-850's twice as high characters are printed here in two passes as well,
///   upward from the line that other characters stand on.
///  </para>
///  <para>
///   <b>Speeds</b> are those that the manuals give: the FX-80's head prints 160 characters a second at 10 to the inch,
///   the FX-850's 220, or 45 of near letter quality, and the paper moves a line in 150 or 53 ms. What each kind of
///   picture takes is from volume 1's table 11-1.
///  </para>
///  <para>
///   <b>Not modeled.</b> Paper doesn't run out, so <c>ESC 8</c> and <c>ESC 9</c> do nothing; the bell is silent; there
///   is no sheet feeder, so nor does <c>ESC EM</c>; and lines aren't shown while they are typed, as <c>ESC i</c> has
///   them on the FX-80. The FX-850's panel and its commands for IBM printers are left out.
///  </para>
/// </remarks>
public sealed partial class FxPrinter : EpsonPrinter
{
    private readonly FxPrinterModel _model;

    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    /// <param name="model">Which printer it is.</param>
    /// <param name="ticksPerSecond">How many of <see cref="ParallelPagePrinter.Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier.</param>
    public FxPrinter(FxPrinterModel model, long ticksPerSecond, string controller, string id = "printer")
        : this(model, ticksPerSecond, controller, id, takeSheet: null)
    {
    }

    private FxPrinter(
        FxPrinterModel model,
        long ticksPerSecond,
        string controller,
        string id,
        Action<PrintedSheet>? takeSheet)
        : base(
            ticksPerSecond,
            controller,
            id,
            Name(model),
            $"{Name(model)} dot matrix printer",
            EpsonPaper.Format,
            Fonts(model),
            takeSheet)
    {
        _model = model;
        Reset();
    }

    /// <summary>
    ///  Gets a printer's characters, by the numbers of its faces.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <returns>Its fonts.</returns>
    public static IReadOnlyList<PrinterFont> Fonts(FxPrinterModel model) => FxFont.Fonts(model);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A line of 36 steps in 150 and 53 ms.
    ///  </para>
    /// </remarks>
    private protected override int StepsPerSecond => IsFx850 ? 679 : 240;

    /// <inheritdoc/>
    private protected override int PlacesPerSecond => (IsFx850 ? 22 : 16) * EpsonPaper.PlacesPerInch;

    /// <inheritdoc/>
    private protected override bool GoesBackAfterPasses => true;

    /// <inheritdoc/>
    private protected override bool UnderlinesEdges => true;

    /// <inheritdoc/>
    private protected override int UnderlineOffset => IsFx850 ? 0 : StepsPerDot;

    /// <inheritdoc/>
    private protected override bool IsOneWay => _isOneWay || _isLineOneWay;

    private bool IsFx850 => _model == FxPrinterModel.Fx850;

    /// <summary>
    ///  Creates a printer whose sheets go somewhere else than into its device's file.
    /// </summary>
    /// <param name="model">Which printer it is.</param>
    /// <param name="feedsAfterReturn">Its <see cref="EpsonPrinter.FeedsAfterReturn"/>.</param>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    public static IPagePrinter Create(FxPrinterModel model, bool feedsAfterReturn, Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new FxPrinter(model, ticksPerSecond: 1, controller: "none", "printer", takeSheet)
        {
            FeedsAfterReturn = feedsAfterReturn
        };
    }

    /// <inheritdoc/>
    private protected override IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet) =>
        Create(_model, FeedsAfterReturn, takeSheet);

    /// <summary>
    ///  Gets a printer's name.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <returns>Its maker's name and its own.</returns>
    internal static string Name(FxPrinterModel model) => model switch
    {
        FxPrinterModel.Fx80 => "Epson FX-80",
        FxPrinterModel.Jx80 => "Epson JX-80",
        _ => "Epson FX-850"
    };
}
