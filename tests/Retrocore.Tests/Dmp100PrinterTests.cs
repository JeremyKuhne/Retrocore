// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The DMP-100's commands, speed and lines, by the dots on its pages: what its two manuals say of each.
/// </summary>
[TestClass]
public class Dmp100PrinterTests
{
    private const int TicksPerSecond = 1_000_000;

    // The paper's steps, 1/18 inch, from a line to the next.
    private const int Line = 3;
    private const int PictureLine = 2;

    /// <summary>
    ///  The A, B and C are as the service manual's figure 4 has them, a column of no dots after each.
    /// </summary>
    [TestMethod]
    public void PrintsTheManualsCharacters()
    {
        string[] rows = Rows(Print("ABC\r"), 0);
        rows.Should().Equal(
            ".###..####...###",
            "#...#.#...#.#...#",
            "#...#.#...#.#",
            "#####.####..#",
            "#...#.#...#.#",
            "#...#.#...#.#...#",
            "#...#.####...###");
    }

    /// <summary>
    ///  The rest are as the GP-100's charts have them, and none hangs below the line. The codes are those of ASCII,
    ///  with a blank for 127, and all others above 31 print nothing.
    /// </summary>
    [TestMethod]
    public void HasTheChartsCharacters()
    {
        Rows(Print("gd0\r"), 0).Should().Equal(
            "..........#..###",
            ".###......#.#...#",
            "#...#..##.#.#..##",
            "#...#.#..##.#.#.#",
            ".####.#...#.##..#",
            "....#.#...#.#...#",
            ".###...####..###");

        for (int code = 32; code < 127; code++)
        {
            Dmp100Font.Columns((byte)code).Length.Should().Be(5);
            Print($"{(char)code}\r").Count.Should().Be(Dmp100Font.Columns((byte)code).ToArray().Sum(
                dots => int.PopCount(dots)), $"of {code}");
        }

        Rows(Print("\u007F!\u0080\u00FF!\r"), 0)[0].Should().Be("........#.....#");
    }

    /// <summary>
    ///  The operation manual's "SMALL", "LARGE", "SMALL AGAIN": each dot of a wide character is there twice.
    /// </summary>
    [TestMethod]
    public void PrintsWideCharacters() =>
        Rows(Print("!\u001F!\u001E!\r"), 0)[0].Should().Be("..#.......##........#");

    /// <summary>
    ///  Positions count from the start of the line, back too, and those past its end are ignored.
    /// </summary>
    /// <param name="codes">What comes before the character.</param>
    /// <param name="column">The first dot column of the character.</param>
    [TestMethod]
    [DataRow("\u001010", 60)]
    [DataRow("ABC\u001000", 0)]
    [DataRow("\u001079", 474)]
    [DataRow("A\u001080", 6)]
    [DataRow("A\u00101X", 6)]
    [DataRow("\e\u0010\0\u0032", 50)]
    [DataRow("\e\u0010\u0001\u008F", 399)]
    [DataRow("A\e\u0010\u0001\u00E0", 6)]
    [DataRow("\u001F\u001010\u001E", 60)]
    [DataRow("\e", 0)]
    public void GoesToPositions(string codes, int column)
    {
        // The L has all seven dots in its first column.
        HashSet<(int Column, int Row)> dots = Print($"{codes}L\r");
        for (int pin = 0; pin < 7; pin++) { dots.Should().Contain(Dot(0, pin, column)); }
        dots.Should().NotContain(Dot(0, 0, column + 1));
    }

    /// <summary>
    ///  What is written over something takes its place.
    /// </summary>
    [TestMethod]
    public void WritesOverTheLine()
    {
        Rows(Print("LL\u001000!\r"), 0)[6].Should().Be("..#...#####");
        Text("ABC\u001001X\r").Should().StartWith("AXC");
        Text("\u001FA\u001E\u001001X\r").Should().StartWith(" X");
    }

    /// <summary>
    ///  In the graphic mode the lowest bit is the top dot, and a pattern can repeat up to 256 times. Each mode passes
    ///  over the other's codes.
    /// </summary>
    [TestMethod]
    public void PrintsPictures()
    {
        HashSet<(int Column, int Row)> dots = Print("\u0012A\u00AB\u0080\u00C0\u001E\u00FF!\r");
        string[] rows = Rows(dots, 0);
        rows.Should().Equal("#....#", "#....#", ".....#", "#....#", ".....#", "#", "..#..#");
        Print("\u0012\u001C\u0078\u00FF\r").Should().HaveCount(120 * 7);
        Print("\u0012\u001C\0\u0081\r").Should().HaveCount(256);
        Print("\u001C\u0078\u00FF\r").Should().BeEmpty("the character mode has no patterns");
        Rows(Print("\u001C\u0078\u0012\u0081\r"), 0)[0].Should().Be("#", "a code in a pattern's place is itself");
        Rows(Print("!\u0012\u0081\u001F!\r"), 0)[0].Should().Be("..#...#....##", "all modes go on one line");
    }

    /// <summary>
    ///  A carriage return and a line feed each feed the paper, by 1/6 inch or, in the graphic mode, 1/9, where the
    ///  pictures' lines join. <c>SUB</c> leaves it.
    /// </summary>
    [TestMethod]
    public void FeedsLines()
    {
        HashSet<(int Column, int Row)> dots = Print("L\rL\nL\r\nL\u001A L\u0012\r\u00FF\r\u00FF\r\u001EL\r");
        int[] places = [0, Line, 2 * Line, 4 * Line];
        foreach (int place in places) { dots.Should().Contain(Dot(place, 0, 0)); }
        dots.Should().Contain(Dot(4 * Line, 0, 6), "after SUB the line starts again");
        dots.Should().NotContain(Dot(3 * Line, 0, 0));
        int first = (4 * Line) + PictureLine;
        dots.Should().Contain(Dot(first, 0, 0)).And.Contain(Dot(first + PictureLine, 0, 0));
        Dot(first, 7, 0).Should().Be(Dot(first + PictureLine, 0, 0));
        dots.Should().Contain(Dot(first + (2 * PictureLine), 0, 0));
    }

    /// <summary>
    ///  The line prints as soon as it is full, and what doesn't fit goes on the next one.
    /// </summary>
    [TestMethod]
    public void WrapsLines()
    {
        HashSet<(int Column, int Row)> dots = Print(new string('L', 80) + "\rL\r");
        dots.Should().Contain(Dot(0, 0, 474)).And.NotContain(Dot(Line, 0, 0)).And.Contain(Dot(2 * Line, 0, 0));

        dots = Print(new string('L', 81) + "\r");
        dots.Should().Contain(Dot(Line, 0, 0));

        dots = Print("\u001079\u001FL\r");
        dots.Should().HaveCount(22).And.Contain(Dot(Line, 0, 0));

        dots = Print("\u0012\u001C\0\u0081\u001C\0\u0081\r");
        dots.Should().HaveCount(512).And.Contain(Dot(0, 0, 479)).And.Contain(Dot(PictureLine, 0, 31));
    }

    /// <summary>
    ///  The underline is a pass of its own, right below the characters and the blanks between them, and the paper then
    ///  goes the rest of the line's way.
    /// </summary>
    [TestMethod]
    public void Underlines()
    {
        HashSet<(int Column, int Row)> dots = Print("A\u000FA A\u000EA\rL\r");
        Row(dots, 0, 7).Should().Be("......" + new string('#', 18));
        dots.Should().Contain(Dot(Line, 0, 0));

        // The mode goes on over the line's end, and in the graphic mode the next picture is on the underline's row.
        dots = Print("\u000FA\rA\r\u0012\u0080\r\u000E\u0080\u0081\r");
        Row(dots, 0, 7).Should().Be("######");
        Row(dots, Line, 7).Should().Be("######");
        Row(dots, 2 * Line, 7).Should().Be("##");

        // The paper can't go back, so the underline waits while SUB prints.
        dots = Print("\u000FA\u001A\u000EL\r");
        Row(dots, 0, 0).Should().Be("####");
        Row(dots, 0, 7).Should().Be("######");
    }

    /// <summary>
    ///  The speeds of the specifications and of the service manual's timing diagrams.
    /// </summary>
    [TestMethod]
    public void PrintsAtItsSpeed()
    {
        string line = new('A', 79);
        (60 / Time($"{line}A")).Should().BeApproximately(27, 0.2, "the self test prints 27 lines a minute");
        Time("\r").Should().BeApproximately(1 / 5.0, 0.01, "it feeds 5 lines a second");
        Time("\u0012\r").Should().BeApproximately(1 / 7.5, 0.01, "and 7.5 in the graphic mode");
        Time("A").Should().BeApproximately(0.0001, 0.00001);
        Time($"{line}\u001A").Should().BeInRange(2.1, 2.3);
        Time("A\r").Should().BeInRange(0.44, 0.45);
        Time($"\u000F{line}\r").Should().BeInRange(4.2, 4.5, "an underline takes another pass");
        Time($"{line}\r", isInstant: true).Should().BeLessThan(0.01);

        static double Time(string text, bool isInstant = false)
        {
            Dmp100Printer printer = new(TicksPerSecond, "a test") { IsInstant = isInstant };
            long ticks = 0;
            foreach (byte character in Encoding.Latin1.GetBytes(text))
            {
                printer.Strobe(character);
                while ((printer.Lines & PrinterLines.Busy) != 0)
                {
                    printer.Advance(10);
                    ticks += 10;
                }
            }

            return (double)ticks / TicksPerSecond;
        }
    }

    /// <summary>
    ///  A sheet is 66 lines long, and taking the paper out prints what the line has, with its underline.
    /// </summary>
    [TestMethod]
    public void TakesThePaperOut()
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = Dmp100Printer.Create(sheets.Add);
        printer.Print(Encoding.Latin1.GetBytes($"{new string('\r', 66)}\u000FL"));
        printer.TakePaper();
        sheets.Should().HaveCount(2);
        sheets[0].Strikes.Should().BeEmpty();
        HashSet<(int Column, int Row)> dots = Dots(sheets[1]);
        dots.Should().Contain(Dot(0, 0, 0));
        Row(dots, 0, 7).Should().Be("######");
    }

    /// <summary>
    ///  The documents have the text and the underlines, and the font has the dots 1/63 inch apart.
    /// </summary>
    [TestMethod]
    public void MakesDocuments()
    {
        Text("PLAIN\u000F UNDER\u000E\r").Should().StartWith("PLAIN UNDER");
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = Dmp100Printer.Create(sheets.Add);
        printer.Print("A\u000FB\r"u8);
        printer.TakePaper();
        sheets[0].Text.Select(text => ((char)text.Character.Value, text.Width, text.Styles)).Should().Equal(
            ('A', 60, PrintedStyles.None),
            ('B', 60, PrintedStyles.Underline));

        PrinterFont font = Dmp100Printer.Fonts[0];
        font.Upright.Should().HaveCount(95);
        font.ToTrueType(isBold: false, isItalic: false).Should()
            .NotEqual((font with { PinsPerInch = 72 }).ToTrueType(isBold: false, isItalic: false));

        // The underline is 1/63 inch below the seventh dot, which is on the baseline: 12,960 units to the inch, and
        // from the middle of the dot to the top of a line as thick as it is.
        UnderlinePosition(font).Should().Be((-12960 / 63) + 148);
        UnderlinePosition(font with { UnderlineRow = 8 }).Should().Be((-2 * 12960 / 63) + 148);
    }

    // Finds the post table in the font's directory, and in it the underline's place.
    private static int UnderlinePosition(PrinterFont font)
    {
        ReadOnlySpan<byte> file = font.ToTrueType(isBold: false, isItalic: false);
        ReadOnlySpan<byte> entry = file[file.IndexOf("post"u8)..];
        int table = BinaryPrimitives.ReadInt32BigEndian(entry[8..]);
        return BinaryPrimitives.ReadInt16BigEndian(file[(table + 8)..]);
    }

    private static string Text(string codes) => Encoding.UTF8.GetString(PrinterJob.Convert(
        Encoding.Latin1.GetBytes(codes), "txt", Dmp100Printer.Fonts, keepsLines: true, Dmp100Printer.Create));

    // Prints, and gets where the first sheet's dots are.
    private static HashSet<(int Column, int Row)> Print(string text)
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = Dmp100Printer.Create(sheets.Add);
        printer.Print(Encoding.Latin1.GetBytes(text));
        printer.TakePaper();
        return sheets.Count == 0 ? [] : Dots(sheets[0]);
    }

    private static HashSet<(int Column, int Row)> Dots(PrintedSheet sheet)
    {
        HashSet<(int Column, int Row)> dots = [];
        foreach (PrinterStrike strike in sheet.Strikes)
        {
            for (int pin = 0; pin < 7; pin++)
            {
                if ((strike.Pins & (1u << pin)) != 0) { dots.Add((strike.Column, strike.Row + (pin * 10))); }
            }
        }

        return dots;
    }

    // Where a dot of a line is on the sheet's grid, of 600 columns and 630 rows to the inch.
    private static (int Column, int Row) Dot(int steps, int pin, int column) =>
        (150 + (column * 10), 315 + (steps * 35) + (pin * 10));

    private static string[] Rows(HashSet<(int Column, int Row)> dots, int steps) =>
        [.. Enumerable.Range(0, 7).Select(pin => Row(dots, steps, pin))];

    private static string Row(HashSet<(int Column, int Row)> dots, int steps, int pin) => string.Concat(
        Enumerable.Range(0, 480).Select(column => dots.Contains(Dot(steps, pin, column)) ? '#' : '.')).TrimEnd('.');
}
