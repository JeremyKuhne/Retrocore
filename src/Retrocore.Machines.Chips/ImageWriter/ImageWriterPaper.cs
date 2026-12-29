// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The ImageWriter's paper: sheets 8.5 inches by 11, and where its head's 8 inches are on them.
/// </summary>
/// <remarks>
///  <para>
///   The paper starts with its first sheet's top edge half an inch above the head's top wire: the three lines below the
///   perforation that the manual has its pages of 60 lines start at, and where the Macintosh's pages expect it. The
///   ImageWriter II's starts an inch above, with its edge under the paper bail, as the <i>ImageWriter II Owner's Guide</i>
///   has it loaded for tearing sheets off; the Macintosh first rolls it back by about half an inch. The 8 inches that the head prints on are in the middle of
///   the paper's 8.5. A sheet is torn off, and goes into the file, once it has passed the head and either something is printed on a later one or the printer is idle.
///  </para>
///  <para>
///   The grid has 432 rows and columns to the inch, so that the paper's steps, 1/144 inch, are 3 of them and the wires,
///   1/72 inch apart, are 6. The first printer's wires are 0.35 mm across and the second's 0.3 (<i>Apple Technical
///   Procedures: ImageWriter II</i>, 1987, Basics, page 13). With the ink's spread a dot of the first is as large as
///   1/72 inch each way without the corners, and one of the second is smaller by about a quarter.
///  </para>
/// </remarks>
internal static class ImageWriterPaper
{
    /// <summary>
    ///  The paper's steps to the inch.
    /// </summary>
    internal const int StepsPerInch = 144;

    /// <summary>
    ///  The head's wires.
    /// </summary>
    internal const int Wires = 9;

    /// <summary>
    ///  How wide the ImageWriter's dots are: its wires, and the ink's spread.
    /// </summary>
    internal const double DotMillimeters = 0.35 + PrinterFont.InkSpreadMillimeters;

    /// <summary>
    ///  How wide the ImageWriter II's dots are.
    /// </summary>
    internal const double SecondDotMillimeters = 0.3 + PrinterFont.InkSpreadMillimeters;

    /// <summary>
    ///  How many parts the head's 8 inches have, for the places of dots: a whole number for each pitch's, and for a half
    ///  and two thirds of one, which the ImageWriter II's near letter quality and draft are apart.
    /// </summary>
    internal const int LineLength = 6 * 576 * 340 * 107;

    /// <summary>
    ///  How many of the grid's columns the head's 8 inches have.
    /// </summary>
    internal const int LineColumns = 8 * DotsPerInch;

    private const int DotsPerInch = 432;

    private static readonly PaperFormat s_format = Create(ImageWriterModel.ImageWriter);
    private static readonly PaperFormat s_secondFormat = Create(ImageWriterModel.ImageWriter2);

    /// <summary>
    ///  Gets how far down the first sheet the head's top wire starts, in the paper's steps.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <returns>The steps.</returns>
    internal static int Start(ImageWriterModel model) =>
        model == ImageWriterModel.ImageWriter2 ? StepsPerInch : StepsPerInch / 2;

    /// <summary>
    ///  Gets what a printer's sheets are.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <returns>Their format.</returns>
    internal static PaperFormat Format(ImageWriterModel model) =>
        model == ImageWriterModel.ImageWriter2 ? s_secondFormat : s_format;

    private static PaperFormat Create(ImageWriterModel model) => new()
    {
        WidthPoints = 612,
        HeightPoints = 792,
        ColumnsPerInch = DotsPerInch,
        RowsPerInch = DotsPerInch,
        StepsPerInch = StepsPerInch,
        LeftEdge = DotsPerInch / 4,
        FirstRow = Start(model) * (DotsPerInch / StepsPerInch),
        PinRows = DotsPerInch / 72,
        Dot = model == ImageWriterModel.ImageWriter2
            ? [0x3000, 0x7800, 0xFC00, 0xFC00, 0x7800, 0x3000]
            : [0x7800, 0xFC00, 0xFC00, 0xFC00, 0xFC00, 0x7800]
    };

    /// <summary>
    ///  Gets the grid's column where the left edge of a dot is.
    /// </summary>
    /// <param name="place">The dot's place, below <see cref="LineLength"/>.</param>
    /// <returns>The column, from 0 to <see cref="LineColumns"/>, exclusive.</returns>
    internal static int Column(int place) => (int)((long)place * LineColumns / LineLength);
}
