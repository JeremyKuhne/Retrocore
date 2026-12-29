// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The paper of Okidata's Microline printers, and where the head's way is on it.
/// </summary>
/// <remarks>
///  <para>
///   The Microline 80 and 82A have sheets 8.5 inches by 11, and the 83A the wide ones of computer rooms, 14 7/8 inches
///   by 11 with their holes and 13 7/8 without, as they come out here. The first dot is 0.26 inch from the edge on the
///   first two; on the 83A the middle of the first character's dots is a quarter of an inch from it. The paper starts
///   with its first sheet's top edge half an inch above the head's top pin.
///  </para>
///  <para>
///   The grid has 600 columns and 720 rows to the inch. Half a dot is 5 columns at 10 characters to the inch and 3 at
///   the 16.5 that is really 16 2/3, 1/200 inch; the paper's steps, 1/144 inch, are 5 rows. The pins are 0.385 mm
///   apart, 1/66 inch, which are 11 rows to the nearest one, and a dot is 0.39 mm across. The manual's
///   drawings of characters give it 0.36, and the ink spreads a little: on a page that a Microline 80 printed in 1980
///   the dots are 0.4 mm and more.
///  </para>
/// </remarks>
internal static class MicrolinePaper
{
    /// <summary>
    ///  The paper's steps to the inch.
    /// </summary>
    internal const int StepsPerInch = 144;

    /// <summary>
    ///  The head's pins to the inch.
    /// </summary>
    internal const int PinsPerInch = 66;

    /// <summary>
    ///  How wide a dot is: the 0.36 mm of the manual's drawings, and the ink's spread.
    /// </summary>
    internal const double DotMillimeters = 0.36 + PrinterFont.InkSpreadMillimeters;

    /// <summary>
    ///  How far down the first sheet the head's top pin starts, in the paper's steps.
    /// </summary>
    internal const int Start = StepsPerInch / 2;

    /// <summary>
    ///  The grid's columns to the inch.
    /// </summary>
    internal const int ColumnsPerInch = 600;

    private const int RowsPerInch = 720;

    /// <summary>
    ///  Gets the sheets of the Microline 80 and 82A.
    /// </summary>
    internal static PaperFormat Narrow { get; } = Sheets(widthPoints: 612, leftEdge: 156);

    /// <summary>
    ///  Gets the Microline 83A's.
    /// </summary>
    internal static PaperFormat Wide { get; } = Sheets(widthPoints: 999, leftEdge: 126);

    private static PaperFormat Sheets(int widthPoints, int leftEdge) => new()
    {
        WidthPoints = widthPoints,
        HeightPoints = 792,
        ColumnsPerInch = ColumnsPerInch,
        RowsPerInch = RowsPerInch,
        StepsPerInch = StepsPerInch,
        LeftEdge = leftEdge,
        PinRows = 11,
        Dot = [0x3E00, 0x7F00, 0x7F00, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0xFF80, 0x7F00, 0x7F00, 0x3E00]
    };
}
