// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Radio Shack's DMP-100 (26-1253), 1982: a dot matrix printer with a single hammer, made by Seikosha, for the
///  TRS-80s' parallel ports and the Color Computer's serial one. Its pages go into a file of a form that
///  <see cref="PrinterJob"/> has.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>TRS-80 DMP-100 Operation Manual</i> (Radio Shack), its control codes, programming notes and
///   specifications, and the <i>Service Manual</i> (26-1253), its flowcharts and timing diagrams.
///  </para>
///  <para>
///   <b>The line.</b> The printer has 480 dot columns of memory, and writes characters and pictures into them, a later
///   one over an earlier. A carriage return and a line feed each print them and feed the paper, whichever the computer
///   sends, so both together feed it twice; there is no switch for it. <c>SUB</c> prints without a feed. The line also
///   prints by itself, with a feed, as soon as the last column is written: the operation manual has it so "when the
///   Printer's storage buffer is filled", and the service manual's figure 2 looks after each character that it stores.
///   So a line of 80 characters and its carriage return are followed by a blank one.
///  </para>
///  <para>
///   <b>The paper</b> moves by 1/18 inch: three times for a line of characters and twice in the graphic mode, by the
///   mode that the printer is in when the line ends. There is no form feed.
///  </para>
///  <para>
///   <b>Underlines</b> are struck in a pass of their own, after two of the line's steps (service manual, figure 9),
///   when the hammer's first dot is right below the characters' seventh. Which of its dots underlines isn't said; the
///   first is used here.
///  </para>
///  <para>
///   <b>The speed.</b> The motor takes 160 ms to start. Three characters take a turn of the platen, 60 ms (the
///   operation manual has 62). Then the paper feeds, each step 66 ms, while a spring pulls the head back, and 66 ms
///   after both the printer is ready (service manual, figures 4, 9, 11 and 13). How fast the spring is comes from the
///   27 lines a minute of the self test, whose lines have 80 characters: about 0.4 s for the whole line.
///  </para>
///  <para>
///   <b>Where the manuals don't say.</b> A character that doesn't fit prints the line and starts the next one. The last
///   of a character's six columns is its blank one, as in the service manual's figure 4; in the operation manual's
///   figure 11 it is the first. An underline waits for the next line feed also when <c>SUB</c> prints its line, as the
///   paper can't go back, and stays when something is written over its characters. An <c>ESC</c> without <c>POS</c> and
///   an <c>FS</c> without a pattern are forgotten, and a <c>POS</c> without two digits does nothing. The first line
///   starts at once: the head's motions at power on aren't modeled.
///  </para>
/// </remarks>
public sealed partial class Dmp100Printer : ParallelPagePrinter
{
    /// <summary>
    ///  Creates the printer, on, with its paper loaded.
    /// </summary>
    /// <param name="ticksPerSecond">How many of <see cref="ParallelPagePrinter.Advance"/>'s ticks a second has.</param>
    /// <param name="controller">What drives it, such as <c>the PIO's port B</c>.</param>
    /// <param name="id">The device's identifier.</param>
    public Dmp100Printer(long ticksPerSecond, string controller, string id = "printer")
        : this(ticksPerSecond, controller, id, takeSheet: null)
    {
    }

    private Dmp100Printer(long ticksPerSecond, string controller, string id, Action<PrintedSheet>? takeSheet)
        : base(
            ticksPerSecond,
            controller,
            id,
            "Radio Shack DMP-100",
            "Radio Shack DMP-100 dot matrix printer (26-1253)",
            Fonts,
            Dmp100Paper.Format,
            Dmp100Paper.Start,
            Dots,
            takeSheet)
    {
    }

    /// <summary>
    ///  Gets the printer's characters, by the numbers of its faces: it has one.
    /// </summary>
    public static IReadOnlyList<PrinterFont> Fonts { get; } = [Dmp100Font.Font];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   It is busy for 100 us or more after each (operation manual, "Parallel Input Timing Chart").
    ///  </para>
    /// </remarks>
    private protected override int CharactersPerSecond => 10_000;

    /// <summary>
    ///  Creates a printer whose sheets go somewhere else than into its device's file.
    /// </summary>
    /// <param name="takeSheet">What takes each sheet.</param>
    /// <returns>The printer, which no computer drives.</returns>
    public static IPagePrinter Create(Action<PrintedSheet> takeSheet)
    {
        ArgumentNullException.ThrowIfNull(takeSheet);
        return new Dmp100Printer(ticksPerSecond: 1, controller: "none", "printer", takeSheet);
    }

    /// <inheritdoc/>
    private protected override IPagePrinter CreateAnother(Action<PrintedSheet> takeSheet) => Create(takeSheet);
}
