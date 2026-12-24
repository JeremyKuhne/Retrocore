// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The Centronics 779's characters, line, speed and lines to the computer, as the manuals of Radio Shack's TRS-80 Line
///  Printer and the schematic in the second have them.
/// </summary>
[TestClass]
public class Centronics779PrinterTests
{
    private const int TicksPerSecond = 1_000_000;

    /// <summary>
    ///  Characters are as the operator's manual charts them, in columns a sixth of a character apart.
    /// </summary>
    [TestMethod]
    public void PrintsTheChartsCharacters()
    {
        PrintedSheet sheet = Print("AQ;_\r").Should().ContainSingle().Which;
        Character(sheet, 0).Should().Equal(".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#");
        Character(sheet, 1).Should().Equal(".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#");
        Character(sheet, 2).Should().Equal(".....", ".....", ".#...", ".....", ".#...", ".#...", "#....");
        Character(sheet, 3).Should().Equal(".....", ".....", ".....", ".....", ".....", ".....", "#####");
    }

    /// <summary>
    ///  The character generator doesn't get bit 6, nor the printer bit 8: small letters print as capitals, and the
    ///  codes from 123 as those from 91. Control codes but for two do nothing.
    /// </summary>
    [TestMethod]
    public void PrintsCapitalsOnly()
    {
        Text("Mixed `{|}~\u007F\r").Should().Equal("MIXED @[\\]^_");
        Text("\u00C1\u00E2\u00B1\u008D").Should().Equal("AB1");
        Text("A\0\a\b\t\u000B\f\u000E\u001BB\r").Should().Equal("AB");
    }

    /// <summary>
    ///  A carriage return prints the line, and feeds the paper with the jumper for it; with nothing in the line it does
    ///  nothing. A line feed moves the paper at once and drops what is in the line.
    /// </summary>
    [TestMethod]
    public void ReturnsPrintAndLineFeedsMoveThePaper()
    {
        Rows("A\r\r\rB\r", feeds: true).Should().Equal(('A', 0), ('B', 1));
        Rows("A\r \rB\r", feeds: true).Should().Equal(('A', 0), (' ', 1), ('B', 2));
        Rows("A\r\r\n\nB\r\n", feeds: false).Should().Equal(('A', 0), ('B', 2));
        Rows("A\nB\r", feeds: true).Should().Equal(('B', 1));
        Rows("A\n\rB\r", feeds: false).Should().Equal(('B', 1));

        static IEnumerable<(char, int)> Rows(string text, bool feeds)
        {
            PrintedSheet sheet = Print(text, feeds: feeds).Should().ContainSingle().Which;
            int line = sheet.Format.RowsPerInch / 6;
            return sheet.Text.Select(character => ((char)character.Character.Value, (character.Row / line) - 3));
        }
    }

    /// <summary>
    ///  The line holds 132 characters, and the last prints it: a carriage return then has nothing to print. At the end
    ///  of its 8 inches the head turns back, and the rest of the line is lost.
    /// </summary>
    /// <param name="density">The characters to the inch.</param>
    /// <param name="columns">How many fit.</param>
    [TestMethod]
    [DataRow(10.0, 80)]
    [DataRow(12.5, 100)]
    [DataRow(16.4, 131)]
    [DataRow(16.5, 132)]
    public void ALongLineEndsAtTheHeadsStop(double density, int columns)
    {
        string line = new('X', 131);
        Text($"{line}Y\rZ\r", density).Should().Equal($"{line}Y"[..columns], "Z");
        Text($"{line}Y{line}\r", density).Should().Equal($"{line}Y"[..columns], line[..Math.Min(columns, 131)]);
    }

    /// <summary>
    ///  The knob sets how wide the characters are, and not how high; dots keep their size. The paper is as wide.
    /// </summary>
    /// <param name="density">The characters to the inch.</param>
    [TestMethod]
    [DataRow(10.0)]
    [DataRow(13.7)]
    [DataRow(16.5)]
    public void DensitySetsTheWidth(double density)
    {
        PrintedSheet sheet = Print("HH\r", density).Should().ContainSingle().Which;
        PaperFormat format = sheet.Format;
        ((double)(sheet.Text[1].Column - sheet.Text[0].Column) / format.ColumnsPerInch).Should().BeApproximately(1 / density, 1e-9);
        (format.Width / (double)format.ColumnsPerInch).Should().BeApproximately(8.5, 0.01);
        double width = format.Dot.Max(row => ushort.PopCount(row)) / (double)format.ColumnsPerInch;
        double height = format.Dot.Count / (double)format.RowsPerInch;
        width.Should().BeApproximately(0.29 / 25.4, 0.001);
        height.Should().BeApproximately(0.29 / 25.4, 0.001);
        format.Dot.Should().Equal(format.Dot.Reverse());
    }

    /// <summary>
    ///  The knob goes from 10 to 16.5 characters to the inch.
    /// </summary>
    /// <param name="density">A density that it doesn't have.</param>
    [TestMethod]
    [DataRow(9.9)]
    [DataRow(16.6)]
    [DataRow(double.NaN)]
    public void RefusesOtherDensities(double density) =>
        ((Action)(() => _ = new Centronics779Printer(TicksPerSecond, "a test", density: density)))
            .Should().Throw<ArgumentOutOfRangeException>();

    /// <summary>
    ///  Lines take the times of the operator's manual's table 1: 21 full lines a minute at either density, and short
    ///  ones within about a tenth.
    /// </summary>
    /// <param name="density">The characters to the inch.</param>
    /// <param name="characters">The characters on a line.</param>
    /// <param name="linesPerMinute">How many lines the table has.</param>
    /// <param name="tolerance">How many more or fewer there can be.</param>
    [TestMethod]
    [DataRow(10.0, 80, 21, 0.5)]
    [DataRow(16.5, 132, 21, 0.5)]
    [DataRow(10.0, 10, 90, 11.0)]
    [DataRow(16.5, 80, 36, 4.0)]
    [DataRow(16.5, 10, 130, 13.0)]
    public void PrintsAsManyLinesAsItsTable(double density, int characters, int linesPerMinute, double tolerance)
    {
        Centronics779Printer printer = new(TicksPerSecond, "a test", density: density) { FeedsAfterReturn = true };
        double milliseconds = 0;
        for (int index = 0; index < characters; index++)
        {
            milliseconds.Should().Be(0);
            milliseconds = Send(printer, 'X');
        }

        // The 132nd prints the line itself.
        if (characters < 132) { milliseconds = Send(printer, '\r'); }
        (60_000 / milliseconds).Should().BeApproximately(linesPerMinute, tolerance);
    }

    /// <summary>
    ///  A character that only goes into the line is acknowledged and never makes the printer busy, a control code does
    ///  for 60 ms, and while the printer is busy it takes nothing.
    /// </summary>
    [TestMethod]
    public void AnswersOnItsLines()
    {
        Centronics779Printer printer = new(TicksPerSecond, "a test") { FeedsAfterReturn = true };
        List<PrinterLines> seen = [];
        printer.LinesChanged = () => seen.Add(printer.Lines);
        Send(printer, 'A').Should().Be(0);
        seen.Should().Equal(PrinterLines.Selected | PrinterLines.Acknowledge, PrinterLines.Selected);

        seen.Clear();
        printer.Strobe((byte)'\r');
        printer.Lines.Should().Be(PrinterLines.Selected | PrinterLines.Busy);
        printer.Strobe((byte)'B');
        Busy(printer);
        seen.Should().Equal(
            PrinterLines.Selected | PrinterLines.Busy,
            PrinterLines.Selected | PrinterLines.Acknowledge,
            PrinterLines.Selected);

        Send(printer, '\r').Should().BeApproximately(60, 1);
        Send(printer, '\n').Should().BeApproximately(60, 1);
        Send(printer, '\f').Should().Be(0);
        printer.LoadedSheets.SelectMany(sheet => sheet?.Text ?? []).Should().ContainSingle().Which.Character.Value.Should().Be('A');
    }

    /// <summary>
    ///  Its characters are a font for the documents, with their bottom row on the seventh pin.
    /// </summary>
    [TestMethod]
    public void HasAFont()
    {
        PrinterFont font = Centronics779Printer.Fonts.Should().ContainSingle().Which;
        string.Concat(font.Upright.Select(glyph => glyph.Character))
            .Should().Be(string.Concat(Enumerable.Range(32, 64).Select(code => (char)code)));

        font.Upright.Single(glyph => glyph.Character.Value == 'L').Columns.Should().Equal(0x7F, 0, 0x40, 0, 0x40, 0, 0x40, 0, 0x40);
        font.ToTrueType(isBold: false, isItalic: false).Should().NotBeEmpty();
    }

    private static List<PrintedSheet> Print(string text, double density = 10, bool feeds = true)
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = Centronics779Printer.Create(feeds, density, sheets.Add);
        printer.Print(Encoding.Latin1.GetBytes(text));
        printer.TakePaper();
        return sheets;
    }

    private static IEnumerable<string> Text(string text, double density = 10) =>
        Print(text, density).SelectMany(sheet => sheet.Text).GroupBy(character => character.Row)
            .Select(line => string.Concat(line.OrderBy(character => character.Column).Select(character => character.Character)));

    private static string[] Character(PrintedSheet sheet, int place)
    {
        int left = sheet.Text[place].Column;
        uint[] columns =
        [
            .. Enumerable.Range(0, 5).Select(column =>
                sheet.Strikes.SingleOrDefault(strike => strike.Column == left + (column * 10)).Pins)
        ];

        return [.. Enumerable.Range(0, 7).Select(pin => string.Concat(columns.Select(pins => (pins >> pin & 1) != 0 ? '#' : '.')))];
    }

    // Sends a character, and gets how many milliseconds the printer is busy with it.
    private static double Send(Centronics779Printer printer, char character)
    {
        printer.Strobe((byte)character);
        return Busy(printer);
    }

    private static double Busy(Centronics779Printer printer)
    {
        int ticks = 0;
        while ((printer.Lines & PrinterLines.Busy) != 0)
        {
            printer.Advance(100);
            ticks += 100;
        }

        for (int count = 0; count < 3; count++) { printer.Advance(10); }
        return ticks * 1000.0 / TicksPerSecond;
    }
}
