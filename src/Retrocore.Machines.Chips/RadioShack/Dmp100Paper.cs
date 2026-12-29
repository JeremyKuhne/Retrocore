// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The paper of Radio Shack's DMP-100: sheets 8.5 inches by 11, and where the hammer's 8 inches are on them.
/// </summary>
/// <remarks>
///  <para>
///   The paper is 9.5 inches wide with the strips of holes that its pins pull it by, and 8.5 without them. Printing
///   starts about 1.2 inches from the printer's left edge, and the holes' middles are about 3/4 inch from it
///   (<i>Operation Manual</i>, figures 3 and 7), so the 8 inches are in the middle, as nearly as those say. The first
///   line is half an inch from the top, so that 60 lines leave half an inch at both ends of a sheet; the manual leaves
///   that to the paper feed dial.
///  </para>
///  <para>
///   A line has 480 dots, 60 to the inch, and the seven dots of a column are 1/9 inch high, 63 to the inch. The paper
///   moves by 1/18 inch, three and a half dots. The grid has ten columns and ten rows for each dot. A dot is where the
///   hammer's edge crosses a ridge of the platen, and square in the manuals' figures, about seven tenths of the space
///   between two, which is 0.3 mm. The ink spreads a little more. In a font a dot is as round as other printers'.
///  </para>
/// </remarks>
internal static class Dmp100Paper
{
    /// <summary>
    ///  The paper's steps to the inch.
    /// </summary>
    internal const int StepsPerInch = 18;

    /// <summary>
    ///  The dots of a column to the inch.
    /// </summary>
    internal const int DotsPerInch = 63;

    /// <summary>
    ///  How wide a dot is, with the ink's spread.
    /// </summary>
    internal const double DotMillimeters = 0.3 + PrinterFont.InkSpreadMillimeters;

    /// <summary>
    ///  How many of the grid's columns a dot's space is wide.
    /// </summary>
    internal const int GridColumns = 10;

    /// <summary>
    ///  How far down the first sheet the top dot starts, in the paper's steps.
    /// </summary>
    internal const int Start = StepsPerInch / 2;

    private const int ColumnsPerInch = 60 * GridColumns;
    private const int GridRows = 10;

    /// <summary>
    ///  Gets what the sheets are.
    /// </summary>
    internal static PaperFormat Format { get; } = new()
    {
        WidthPoints = 612,
        HeightPoints = 792,
        ColumnsPerInch = ColumnsPerInch,
        RowsPerInch = DotsPerInch * GridRows,
        StepsPerInch = StepsPerInch,
        LeftEdge = ColumnsPerInch / 4,
        PinRows = GridRows,
        Dot = [0xFF00, 0xFF00, 0xFF00, 0xFF00, 0xFF00, 0xFF00, 0xFF00, 0xFF00]
    };
}
