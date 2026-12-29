// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  Compares the characters of an Epson printer's TrueType font with the pages that the emulated printer prints.
/// </summary>
internal static class PrinterFontPages
{
    private const int TicksPerSecond = 1_000_000;
    private const int LineLength = 32;

    // A page's columns and rows to the inch, and the font's units in each.
    private const int ColumnsPerInch = 720;
    private const int RowsPerInch = 648;
    private const int UnitsPerPlace = 9;
    private const int UnitsPerRow = 20;
    private const int Baseline = 6 * 180;
    private const int DotRadius = 82;

    /// <summary>
    ///  Prints characters, and compares each line but its last character, as the underline can end with that one's dots.
    /// </summary>
    /// <param name="font">The font.</param>
    /// <param name="features">The tags of the features that are on.</param>
    /// <param name="printer">The printer, whose ticks are millionths of a second.</param>
    /// <param name="codes">What turns the printer's modes on.</param>
    /// <param name="printed">The characters, with the codes that print each.</param>
    public static void Compare(
        TrueTypeGlyphs font,
        string[] features,
        EpsonPrinter printer,
        string codes,
        List<(char Character, string Codes)> printed)
    {
        List<string> text = [codes];
        for (int index = 0; index < printed.Count; index++)
        {
            text.Add(printed[index].Codes);
            if (index % LineLength == LineLength - 1 || index == printed.Count - 1) { text.Add("A\n"); }
        }

        (_, int width, int height, byte[] page) = Print(printer, string.Concat(text));
        (width, height).Should().Be((ColumnsPerInch * 17 / 2, RowsPerInch * 11));
        int stride = (width + 7) / 8;
        const int LineHeight = RowsPerInch / 6;
        HashSet<(int X, int Y)> below = [];
        for (int line = 0; line * LineLength < printed.Count; line++)
        {
            // The dots of the last row of a line that reaches the next one are partly in that.
            HashSet<(int X, int Y)> expected = [.. below];
            int place = 0;
            int end = 0;
            foreach ((char character, _) in printed.Skip(line * LineLength).Take(LineLength).Append(('A', "")))
            {
                (int advance, List<(int X, int Y)> dots) = font.Read(character, features);
                foreach ((int x, int y) in dots)
                {
                    AddDot(expected, (place + ((x - DotRadius) / UnitsPerPlace)) / 2, (Baseline + DotRadius - y) / UnitsPerRow);
                }

                end = place / 2;
                place += advance / UnitsPerPlace;
            }

            // What a line's last character prints is left out, on the page as in the font.
            int top = (RowsPerInch / 2) + (line * LineHeight);
            HashSet<(int X, int Y)> actual = [];
            for (int y = 0; y < LineHeight; y++)
            {
                for (int x = 0; x < end; x++)
                {
                    int column = (ColumnsPerInch / 4) + x;
                    int pixels = page[((top + y) * stride) + (column >> 3)];
                    if ((pixels & (0x80 >> (column & 7))) != 0) { actual.Add((x, y)); }
                }
            }

            below = [.. expected.Where(dot => dot.Y >= LineHeight).Select(dot => (dot.X, dot.Y - LineHeight))];
            expected.RemoveWhere(dot => dot.X >= end || dot.Y >= LineHeight);
            expected.SymmetricExceptWith(actual);
            expected.Should().BeEmpty($"of line {line} with {string.Join(' ', features)}");
        }
    }

    // A dot as the printer's pages have it, by its left edge and its top.
    private static void AddDot(HashSet<(int X, int Y)> page, int left, int top)
    {
        IReadOnlyList<ushort> rows = EpsonPaper.Format.Dot;
        for (int row = 0; row < rows.Count; row++)
        {
            for (int column = 0; column < 16; column++)
            {
                if ((rows[row] & (0x8000 >> column)) != 0) { page.Add((left + column, top + row)); }
            }
        }
    }

    private static (string Paper, int Width, int Height, byte[] Dots) Print(EpsonPrinter printer, string text)
    {
        foreach (byte value in Encoding.Latin1.GetBytes($"{text}\r\e@\f"))
        {
            printer.Strobe(value);
            while (printer.Lines != PrinterLines.Selected) { printer.Advance(TicksPerSecond / 100); }
        }

        printer.Advance(TicksPerSecond);
        printer.Advance(TicksPerSecond);
        return PdfPages.Read(printer.Device.TakeContents("PDF"))[0];
    }
}
