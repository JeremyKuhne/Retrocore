// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  What a dot matrix printer's sheets are, and the grid that its dots are drawn on.
/// </summary>
/// <remarks>
///  <para>
///   The grid's columns and rows are fine enough for every place that the head and the paper stop at. They are where a
///   <see cref="PrinterStrike"/> is, and the pixels of <see cref="PrintedSheet.Draw()"/>.
///  </para>
/// </remarks>
public sealed class PaperFormat
{
    /// <summary>
    ///  The most columns that a dot can be wide.
    /// </summary>
    public const int MaximumDotWidth = 16;

    /// <summary>
    ///  Gets the sheet's width, in points, 72 to the inch.
    /// </summary>
    public required int WidthPoints { get; init; }

    /// <summary>
    ///  Gets the sheet's height, in points.
    /// </summary>
    public required int HeightPoints { get; init; }

    /// <summary>
    ///  Gets the grid's columns to the inch.
    /// </summary>
    public required int ColumnsPerInch { get; init; }

    /// <summary>
    ///  Gets the grid's rows to the inch.
    /// </summary>
    public required int RowsPerInch { get; init; }

    /// <summary>
    ///  Gets the paper's steps to the inch, of which <see cref="RowsPerInch"/> is a multiple.
    /// </summary>
    public required int StepsPerInch { get; init; }

    /// <summary>
    ///  Gets the column of the leftmost dot that the head can print.
    /// </summary>
    public required int LeftEdge { get; init; }

    /// <summary>
    ///  Gets the row of the first line on a sheet that is loaded or fed to: half an inch down, unless it is given.
    /// </summary>
    public int FirstRow
    {
        get => field != 0 ? field : RowsPerInch / 2;
        init;
    }

    /// <summary>
    ///  Gets how many rows below a pin the next one is.
    /// </summary>
    public required int PinRows { get; init; }

    /// <summary>
    ///  Gets a dot's shape: its rows from the top, each with a bit for a column, the leftmost
    ///  <see cref="MaximumDotWidth"/>'s highest.
    /// </summary>
    public required IReadOnlyList<ushort> Dot { get; init; }

    /// <summary>
    ///  Gets the grid's columns on a sheet.
    /// </summary>
    public int Width => WidthPoints * ColumnsPerInch / 72;

    /// <summary>
    ///  Gets the grid's rows on a sheet.
    /// </summary>
    public int Height => HeightPoints * RowsPerInch / 72;

    /// <summary>
    ///  Gets the paper's steps from one sheet to the next.
    /// </summary>
    public int SheetSteps => HeightPoints * StepsPerInch / 72;
}
