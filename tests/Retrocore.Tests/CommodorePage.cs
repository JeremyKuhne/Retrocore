// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.Printers;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  A page of one of Commodore's printers, read by its lines and the places its dots go.
/// </summary>
/// <param name="sheet">The page.</param>
/// <param name="dotsPerInch">How many dots the head prints side by side in an inch.</param>
internal sealed class CommodorePage(PrintedSheet sheet, int dotsPerInch)
{
    private readonly int _first = sheet.Format.RowsPerInch / 2;
    private readonly int _columnsPerDot = sheet.Format.ColumnsPerInch / dotsPerInch;

    /// <summary>
    ///  Gets the lines that have text, from the top, each with its characters in the order of their places.
    /// </summary>
    public string[] Lines =>
    [
        .. sheet.Text
            .GroupBy(text => text.Row)
            .OrderBy(line => line.Key)
            .Select(line => string.Concat(line.OrderBy(text => text.Column).Select(text => text.Character.ToString())))
    ];

    /// <summary>
    ///  Gets the characters in the order they were printed.
    /// </summary>
    public IReadOnlyList<PrintedText> Text => sheet.Text;

    /// <summary>
    ///  Gets where the lines that have dots are, in 1/144 inch below the first one.
    /// </summary>
    public int[] Places =>
    [
        .. sheet.Strikes
            .Select(strike => strike.Row)
            .Distinct()
            .Order()
            .Select(row => (row - _first) * 144 / sheet.Format.RowsPerInch)
    ];

    /// <summary>
    ///  Gets where a line's first dot and the place after its last one are.
    /// </summary>
    /// <param name="place">How far the line is below the first one, in 1/144 inch.</param>
    /// <returns>The places, in dots.</returns>
    public (int First, int End) Width(int place)
    {
        int[] dots = [.. Strikes(place).Select(strike => Dot(strike.Column))];
        return (dots.Min(), dots.Max() + 1);
    }

    /// <summary>
    ///  Gets part of a line, a number sign for each dot.
    /// </summary>
    /// <param name="place">How far the line is below the first one, in 1/144 inch.</param>
    /// <param name="first">The first dot from the left.</param>
    /// <param name="width">How many dots.</param>
    /// <param name="pins">How many rows.</param>
    /// <returns>The rows.</returns>
    public string[] Dots(int place, int first, int width, int pins)
    {
        uint[] columns = new uint[width];
        foreach (PrinterStrike strike in Strikes(place))
        {
            int column = Dot(strike.Column) - first;
            if (column >= 0 && column < width) { columns[column] |= strike.Pins; }
        }

        return
        [
            .. Enumerable.Range(0, pins).Select(
                pin => string.Concat(columns.Select(column => (column & (1u << pin)) != 0 ? '#' : '.')))
        ];
    }

    /// <summary>
    ///  Prints as a computer sends it, each part to a secondary address, and takes the paper out.
    /// </summary>
    /// <param name="create">Creates the printer, given what takes its sheets.</param>
    /// <param name="dotsPerInch">How many dots the head prints side by side in an inch.</param>
    /// <param name="parts">The secondary addresses and what goes to each.</param>
    /// <returns>The pages.</returns>
    public static CommodorePage[] Print(
        Func<Action<PrintedSheet>, IPagePrinter> create,
        int dotsPerInch,
        params (int Address, byte[] Codes)[] parts)
    {
        List<PrintedSheet> sheets = [];
        CommodorePrinter printer = (CommodorePrinter)create(sheets.Add);
        foreach ((int address, byte[] codes) in parts)
        {
            printer.Select(address);
            foreach (byte code in codes) { printer.Receive(code); }
        }

        printer.TakePaper();
        return [.. sheets.Select(sheet => new CommodorePage(sheet, dotsPerInch))];
    }

    /// <summary>
    ///  Gets codes from text, where <c>{n}</c> is a code by its number as in a listing.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The codes.</returns>
    public static byte[] Codes(string text)
    {
        List<byte> codes = [];
        for (int index = 0; index < text.Length; index++)
        {
            if (text[index] == '{')
            {
                int end = text.IndexOf('}', index);
                codes.Add(byte.Parse(text.AsSpan(index + 1, end - index - 1)));
                index = end;
            }
            else
            {
                codes.Add((byte)text[index]);
            }
        }

        return [.. codes];
    }

    private IEnumerable<PrinterStrike> Strikes(int place) =>
        sheet.Strikes.Where(strike => strike.Row == _first + (place * sheet.Format.RowsPerInch / 144));

    private int Dot(int column) => (column - sheet.Format.LeftEdge) / _columnsPerDot;
}
