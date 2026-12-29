// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The paper of Epson's 9-pin printers: sheets 8.5 inches by 11, and where the head's 8 inches are on them.
/// </summary>
/// <remarks>
///  <para>
///   The paper starts with its first sheet's top edge half an inch above the head's top pin. The manual lines the
///   perforation up with a mark on the platen, not with the head; the half inch leaves a page of 60 lines in the middle
///   of its sheet. The 8 inches that the head prints on are in the middle of the paper's 8.5. A sheet is torn off, and
///   goes into the file, once it has passed the head and either something is printed on a later one or the printer is
///   idle.
///  </para>
///  <para>
///   The grid has 720 columns and 648 rows to the inch, so that the paper's steps, 1/216 inch, are 3 rows and the pins,
///   1/72 inch apart, are 9. A dot is a circle 0.32 mm across: the 0.29 mm that Epson's
///   <i>LX-800 Technical Manual</i> gives for the pins of a later head with nine, and 0.03 that the ink spreads.
///  </para>
/// </remarks>
internal static class EpsonPaper
{
    /// <summary>
    ///  The head's pins.
    /// </summary>
    internal const int Pins = 9;

    /// <summary>
    ///  The places to the inch that the head's place on a line is counted in: a whole number for half a dot of each
    ///  pitch.
    /// </summary>
    internal const int PlacesPerInch = 1440;

    /// <summary>
    ///  How many places the head's 8 inches have.
    /// </summary>
    internal const int LineLength = 8 * PlacesPerInch;

    /// <summary>
    ///  How many of the grid's columns the head's 8 inches have.
    /// </summary>
    internal const int LineColumns = 8 * ColumnsPerInch;

    /// <summary>
    ///  The grid's columns to the inch, on every printer that <see cref="EpsonPrinter"/> is the base of.
    /// </summary>
    internal const int ColumnsPerInch = 720;

    private const int RowsPerInch = 648;
    private const int StepsPerInch = 216;

    /// <summary>
    ///  Gets what the sheets are.
    /// </summary>
    internal static PaperFormat Format { get; } = new()
    {
        WidthPoints = 612,
        HeightPoints = 792,
        ColumnsPerInch = ColumnsPerInch,
        RowsPerInch = RowsPerInch,
        StepsPerInch = StepsPerInch,
        LeftEdge = ColumnsPerInch / 4,
        PinRows = RowsPerInch / 72,
        Dot = [0x3E00, 0x7F00, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0x7F00, 0x3E00]
    };

    /// <summary>
    ///  Gets the grid's column where the left edge of a dot is.
    /// </summary>
    /// <param name="place">The dot's place.</param>
    /// <returns>The column.</returns>
    internal static int Column(int place) => place * ColumnsPerInch / PlacesPerInch;
}
