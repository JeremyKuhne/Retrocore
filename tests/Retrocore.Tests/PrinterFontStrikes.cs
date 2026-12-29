// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  Compares the characters of a printer's TrueType font with what the emulated printer's head strikes.
/// </summary>
internal static class PrinterFontStrikes
{
    /// <summary>
    ///  How many characters fit on a line, also twice as wide.
    /// </summary>
    public const int LineLength = 32;

    private const int UnitsPerInch = 12_960;

    // Two dots are never as near, and the grids of the printers' pages are finer.
    private const int Tolerance = 30;

    /// <summary>
    ///  Compares a line, the first on a sheet.
    /// </summary>
    /// <param name="font">The font.</param>
    /// <param name="glyphs">Its TrueType font.</param>
    /// <param name="features">The tags of the features that are on.</param>
    /// <param name="line">The line's characters.</param>
    /// <param name="create">Creates the printer, by what takes its sheets.</param>
    /// <param name="text">What prints the line.</param>
    public static void Compare(
        PrinterFont font,
        TrueTypeGlyphs glyphs,
        string[] features,
        IEnumerable<Rune> line,
        Func<Action<PrintedSheet>, IPagePrinter> create,
        string text)
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = create(sheets.Add);
        printer.Print(Encoding.Latin1.GetBytes(text));
        printer.TakePaper();
        PaperFormat paper = sheets[0].Format;
        HashSet<(int X, int Y)> actual = [];
        foreach (PrinterStrike strike in sheets[0].Strikes)
        {
            for (int pin = 0; pin < 9; pin++)
            {
                if ((strike.Pins >> pin & 1) == 0) { continue; }
                int row = strike.Row + (pin * paper.PinRows) - paper.FirstRow;
                actual.Add(((strike.Column - paper.LeftEdge) * UnitsPerInch / paper.ColumnsPerInch, row * UnitsPerInch / paper.RowsPerInch));
            }
        }

        // The seventh pin's dot stands on the baseline.
        int radius = (int)Math.Round(font.DotMillimeters / 25.4 * UnitsPerInch / 2);
        int top = radius + (6 * UnitsPerInch / font.PinsPerInch);
        HashSet<(int X, int Y)> expected = [];
        int place = 0;
        foreach (Rune character in line)
        {
            (int width, List<(int X, int Y)> dots) = glyphs.Read(character, features);
            foreach ((int x, int y) in dots) { expected.Add((place + x - radius, top - y)); }
            place += width;
        }

        string reason = $"of the line {string.Concat(line)} of {font.Family} with {string.Join(' ', features)}";
        expected.Should().NotBeEmpty(reason);
        expected.Where(dot => !IsAmong(actual, dot)).Should().BeEmpty($"the printer has every dot {reason}");
        actual.Where(dot => !IsAmong(expected, dot)).Should().BeEmpty($"the font has every dot {reason}");
    }

    private static bool IsAmong(HashSet<(int X, int Y)> dots, (int X, int Y) dot) =>
        dots.Any(other => Math.Abs(other.X - dot.X) <= Tolerance && Math.Abs(other.Y - dot.Y) <= Tolerance);
}
