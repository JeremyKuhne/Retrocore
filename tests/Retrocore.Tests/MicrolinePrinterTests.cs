// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The commands, characters, paper and speeds of Okidata's Microline 80, 82A and 83A: what their manuals say of each.
/// </summary>
[TestClass]
public class MicrolinePrinterTests
{
    private const int TicksPerSecond = 1_000_000;

    // The rows of the paper's grid from its edge to the first line's top pin, and from a line to the next at 6 and 8 to
    // the inch.
    private const int Top = 360;
    private const int WideLine = 120;
    private const int CloseLine = 90;

    // Half a dot at 10 and 16.5 characters to the inch, in the grid's columns.
    private const int Pica = 5;
    private const int Condensed = 3;

    /// <summary>
    ///  The 82A's characters are the charts', with tails of one dot on lines 1/8 inch apart.
    /// </summary>
    [TestMethod]
    public void PrintsTheChartsCharacters()
    {
        PrintedSheet sheet = Page("ml82a", "g\r\n");
        Glyph(sheet, Top, 156, Pica).Should().Equal(
            ".........",
            ".........",
            ".#.#.#.#.",
            ".#.....#.",
            ".#.....#.",
            ".#.....#.",
            ".#.#.#.#.",
            ".......#.",
            ".#.#.#.#.");

        sheet = Page("ml82a", "2g\r\n\e8g\r\n");
        Glyph(sheet, Top, 156, Pica).Should().Equal(
            "..#.#.#..",
            "#.......#",
            "........#",
            "..#.#.#..",
            "#........",
            "#........",
            "#.#.#.#.#",
            ".........",
            ".........");

        Glyph(sheet, Top + WideLine, 156, Pica).Should().Equal(
            ".........",
            ".........",
            ".#.#.#.#.",
            ".#.....#.",
            ".#.....#.",
            ".#.#.#.#.",
            ".......#.",
            ".#.#.#.#.",
            ".........");
    }

    /// <summary>
    ///  The 80 has no letters below the line, digits of its own, as on the page of 1980, and arrows.
    /// </summary>
    [TestMethod]
    public void PrintsTheMicroline80sCharacters()
    {
        PrintedSheet sheet = Page("ml80", "2g[~\r\n");
        Glyph(sheet, Top, 156, Pica).Should().Equal(
            "..#.#.#..",
            "#.......#",
            "........#",
            "......#..",
            "....#....",
            "..#......",
            "#.#.#.#.#",
            ".........",
            ".........");

        Glyph(sheet, Top, 156 + 60, Pica).Should().Equal(
            ".........",
            ".#.#.#.#.",
            "#......#.",
            "#......#.",
            ".#.#.#.#.",
            ".......#.",
            "..#.#.#..",
            ".........",
            ".........");

        Text(sheet).Should().Be("2g↑‾");
        Text(Page("ml80", "[\\]^\u007F!\r\n")).Should().Be("↑↓←→ !");
        Text(Page("ml82a", "[\\]^~\u007F!\r\n")).Should().Be("[\\]^~!");
    }

    /// <summary>
    ///  Every character but the space has dots, none of them next to another that the same pin strikes, and the 80's
    ///  are all on its seven pins.
    /// </summary>
    [TestMethod]
    public void HasAllCharacters()
    {
        for (int code = ' '; code <= '~'; code++)
        {
            Check(MicrolineFont.Character((byte)code), 0x1FF);
            Check(MicrolineFont.ShortCharacter((byte)code), 0xFF);
            Check(MicrolineFont.SevenPinCharacter((byte)code), 0x7F);

            void Check(PrinterGlyph? glyph, uint pins)
            {
                IReadOnlyList<uint> columns = glyph.GetValueOrDefault().Columns;
                columns.Count.Should().Be(9);
                columns.Any(column => column != 0).Should().Be(code != ' ', $"of {(char)code}");
                columns.All(column => (column & ~pins) == 0).Should().BeTrue($"of {(char)code}");
                columns.Zip(columns.Skip(1)).Any(pair => (pair.First & pair.Second) != 0).Should()
                    .BeFalse($"of {(char)code}");
            }
        }

        foreach (IReadOnlyList<PrinterFont> fonts in (IReadOnlyList<PrinterFont>[])
            [Microline80Printer.Fonts, Microline82Printer.Fonts(MicrolineModel.Ml82A)])
        {
            // ASCII and the block graphics, without the blank one.
            fonts.Should().ContainSingle().Which.Upright.Count.Should().Be(95 + 63);
            fonts[0].ToTrueType(isBold: false, isItalic: false).Length.Should().BeGreaterThan(5_000);
        }
    }

    /// <summary>
    ///  Lines have as many characters as the manuals' tables say, from where they say, and the next one goes on the
    ///  line below when the return feeds the paper.
    /// </summary>
    /// <param name="printer">The printer.</param>
    /// <param name="codes">What comes before the characters.</param>
    /// <param name="count">How many fit.</param>
    /// <param name="start">Where the first one is, in the grid's columns from the first dot of a long line.</param>
    /// <param name="width">How wide each is, in columns.</param>
    [TestMethod]
    [DataRow("ml80", "", 80, 0, 60)]
    [DataRow("ml80", "\u001D", 132, 0, 36)]
    [DataRow("ml80", "\u001F", 40, 0, 120)]
    [DataRow("ml80", "\eB", 64, 480, 60)]
    [DataRow("ml80", "\eB\u001D", 105, 480, 36)]
    [DataRow("ml80", "\eB\u001F", 32, 480, 120)]
    [DataRow("ml80", "\eB\u001D\eA\u001E", 80, 0, 60)]
    [DataRow("ml82a", "", 80, 0, 60)]
    [DataRow("ml82a", "\u001D", 132, 0, 36)]
    [DataRow("ml82a", "\u001F", 40, 0, 120)]
    [DataRow("ml82a", "\u001D\u001F", 66, 0, 72)]
    [DataRow("ml82a", "\eB", 64, 480, 60)]
    [DataRow("ml82a", "\eB\u001D", 106, 468, 36)]
    [DataRow("ml82a", "\eB\u001D\u001F", 53, 468, 72)]
    [DataRow("ml83a", "", 136, 0, 60)]
    [DataRow("ml83a", "\u001D", 224, 0, 36)]
    [DataRow("ml83a", "\u001F", 68, 0, 120)]
    [DataRow("ml83a", "\eB", 80, 0, 60)]
    [DataRow("ml83a", "\eB\u001D", 132, 0, 36)]
    public void LinesHaveTheirCharacters(string printer, string codes, int count, int start, int width)
    {
        PrintedSheet sheet = Page(printer, codes + new string('H', count + 1) + "\r", feedsAfterReturn: true);
        int edge = sheet.Format.LeftEdge;
        PrintedText[] first = [.. sheet.Text.Where(text => text.Row == Top)];
        first.Length.Should().Be(count);
        first[0].Column.Should().Be(edge + start);
        first.Should().OnlyContain(text => text.Width == width);
        first[^1].Column.Should().Be(edge + start + ((count - 1) * width));
        sheet.Text[^1].Should().Be(new PrintedText(edge + start, Top + WideLine, width, new Rune('H'), PrintedStyles.None)
        {
            Ink = PrinterInk.Black
        });

        // The dots are where the characters are.
        sheet.Strikes.Where(strike => strike.Row == Top).Min(strike => strike.Column).Should().Be(edge + start);
        int halfDot = width / (codes.Contains('\u001F') ? 24 : 12);
        sheet.Strikes.Where(strike => strike.Row == Top).Max(strike => strike.Column).Should().Be(
            first[^1].Column + (codes.Contains('\u001F') ? 18 : 8) * halfDot);
    }

    /// <summary>
    ///  Wide characters have each dot twice.
    /// </summary>
    [TestMethod]
    public void WideCharactersHaveEachDotTwice()
    {
        foreach (string printer in (string[])["ml80", "ml82a"])
        {
            PrintedSheet sheet = Page(printer, "\u001FT\r\n");
            Columns(sheet, Top, pin: 0).Should().Equal(
                Enumerable.Range(0, 10).Select(dot => 156 + (10 * dot)));

            Columns(sheet, Top, pin: 1).Should().Equal(156 + 40, 156 + 50);
        }
    }

    /// <summary>
    ///  On the 80 the pitch is the whole line's, and what is then too much for it is lost (section 3.6.2). On the 82A
    ///  wide characters can start in the line, whose first character has settled the pitch, and end with the pitch
    ///  codes.
    /// </summary>
    [TestMethod]
    public void PitchesAreALines()
    {
        PrintedSheet sheet = Page("ml80", "AB\u001DC\u001FD\r\nE\r\n");
        sheet.Text.Select(text => ((char)text.Character.Value, text.Width)).Should().Equal(
            ('A', 120), ('B', 120), ('C', 120), ('D', 120), ('E', 120));

        Page("ml80", new string('A', 60) + "\u001F\r\n").Text.Count.Should().Be(40);

        sheet = Page("ml82a", "A\u001FB\u001DC\r\nD\u001FE\r\nF\r\n");
        sheet.Text.Select(text => ((char)text.Character.Value, text.Width)).Should().Equal(
            ('A', 60), ('B', 120), ('C', 60), ('D', 36), ('E', 72), ('F', 72));

        // The last of 80 places has a wide character that is printed as wide as the others.
        sheet = Page("ml82a", new string('A', 79) + "\u001FBC\r\n");
        sheet.Text.Skip(79).Select(text => ((char)text.Character.Value, text.Row, text.Width)).Should().Equal(
            ('B', Top, 60), ('C', Top + WideLine, 120));
    }

    /// <summary>
    ///  A full line is printed. The 82A moves the paper on when more comes, and the 80 prints over it, unless the
    ///  return feeds the paper. A return and a line feed after it make no blank line.
    /// </summary>
    [TestMethod]
    public void FullLinesArePrinted()
    {
        string full = new('A', 80);
        Rows(Page("ml82a", full + "B\r\n")).Should().Equal(Top, Top + WideLine);
        Rows(Page("ml82a", full + "\r\nB\r\n")).Should().Equal(Top, Top + WideLine);
        Rows(Page("ml82a", full + "\rB\r\n")).Should().Equal(Top);
        Rows(Page("ml82a", full + "\rB\r", feedsAfterReturn: true)).Should().Equal(Top, Top + WideLine);
        Rows(Page("ml80", full + "B\r\n")).Should().Equal(Top);
        Rows(Page("ml80", full + "\r\nB\r\n")).Should().Equal(Top, Top + WideLine);
        Rows(Page("ml80", full + "\rB\r", feedsAfterReturn: true)).Should().Equal(Top, Top + WideLine);
    }

    /// <summary>
    ///  A return alone does nothing, and one after characters has the next ones on them. A line feed prints what there
    ///  is.
    /// </summary>
    /// <param name="printer">The printer.</param>
    [TestMethod]
    [DataRow("ml80")]
    [DataRow("ml82a")]
    public void ReturnsAndLineFeeds(string printer)
    {
        Rows(Page(printer, "A\r\r\rB\nC\r\n\nD\r\n")).Should().Equal(Top, Top + WideLine, Top + (3 * WideLine));
        Rows(Page(printer, "\r\rA\r\nB\r\n", feedsAfterReturn: true)).Should().Equal(Top, Top + (2 * WideLine));
        Rows(Page(printer, "\e8A\r\nB\r\n\e6C\r\nD\r\n")).Should().Equal(
            Top, Top + CloseLine, Top + (2 * CloseLine), Top + (2 * CloseLine) + WideLine);
    }

    /// <summary>
    ///  Graphics have two blocks by three, printed in two passes half a line apart that fill the line and touch the
    ///  next one's (the 82A's section 4.4). They feed the paper with a return alone, and a line feed right after it
    ///  does nothing.
    /// </summary>
    /// <param name="printer">The printer.</param>
    [TestMethod]
    [DataRow("ml80")]
    [DataRow("ml82a")]
    [DataRow("ml83a")]
    public void PrintsBlockGraphics(string printer)
    {
        // Each of the six blocks alone: 6 dots a row on lines 1/6 inch apart, in rows of 4.
        int edge = printer == "ml83a" ? 126 : 156;
        PrintedSheet sheet = Page(printer, "\u0081\u0082\u0084\u0088\u0090\u00A0\r\n");
        sheet.Strikes.Should().OnlyContain(strike => strike.IsPicture);
        Strikes(sheet, Top).Should().Equal(
        [
            .. Block(0, 0, 0x0F), .. Block(1, 1, 0x0F), .. Block(2, 0, 0x30), .. Block(3, 1, 0x30)
        ]);

        Strikes(sheet, Top + 60).Should().Equal(
        [
            .. Block(2, 0, 0x03), .. Block(3, 1, 0x03), .. Block(4, 0, 0x3C), .. Block(5, 1, 0x3C)
        ]);

        // In rows of 3 on lines 1/8 inch apart, of which the first pass has 5.
        sheet = Page(printer, "\e8\u0081\u0082\u0084\u0088\u0090\u00A0\r\n");
        Strikes(sheet, Top).Should().Equal(
        [
            .. Block(0, 0, 0x07), .. Block(1, 1, 0x07), .. Block(2, 0, 0x18), .. Block(3, 1, 0x18)
        ]);

        Strikes(sheet, Top + 45).Should().Equal(
        [
            .. Block(2, 0, 0x01), .. Block(3, 1, 0x01), .. Block(4, 0, 0x0E), .. Block(5, 1, 0x0E)
        ]);

        // The seventh bit doesn't count, and a wide one has twice the dots.
        Strikes(Page(printer, "\u00C1\r\n"), Top).Should().Equal(Block(0, 0, 0x0F));
        Columns(Page(printer, "\u001F\u0081\r\n"), Top, pin: 0).Should().Equal(
            Enumerable.Range(0, 6).Select(dot => edge + (10 * dot)));

        foreach (string ending in (string[])["\r", "\n", "\r\n"])
        {
            Rows(Page(printer, $"\u00BF{ending}A\r\n")).Should().Equal(
                [Top, Top + 60, Top + WideLine], $"after {ending.Length}");
        }

        Rows(Page(printer, "\u00BF\r\n\nA\r\n")).Should().Equal(Top, Top + 60, Top + (2 * WideLine));
        Rows(Page(printer, "\u00BF\rA\r", feedsAfterReturn: true)).Should().Equal(Top, Top + 60, Top + WideLine);

        // A full line of them, with and without a return.
        string full = new('\u00BF', printer == "ml83a" ? 136 : 80);
        Rows(Page(printer, full + "A\r\n")).Should().Equal(Top, Top + 60, Top + WideLine);
        Rows(Page(printer, full + "\r\nA\r\n")).Should().Equal(Top, Top + 60, Top + WideLine);

        // Without any dots it is a blank, and a letter is in the first pass.
        Page(printer, "A\u0080\u00C0B\r\n").Text.Select(text => ((char)text.Character.Value, text.Column)).Should().Equal(
            ('A', edge), ('B', edge + 180));

        Page(printer, " \u0080\u00BF \r\n").Text.Should().BeEmpty("a picture isn't behind blanks");
        Text(Page(printer, " \u00BFA\r\n")).Should().Be(" A");
        Rows(Page(printer, "\u0080\rA\r\n")).Should().Equal(Top);
        Strikes(Page(printer, "\u0081I\r\n"), Top).Select(strike => strike.Column).Should().Contain(edge + 60 + 20);

        IEnumerable<(int Column, uint Pins)> Block(int cell, int side, uint pins) => Enumerable.Range(0, 3).Select(
            dot => (edge + (60 * cell) + (30 * side) + (10 * dot), pins));
    }

    /// <summary>
    ///  The 82A's form feed goes to the next page, whose length <c>ESC F</c> sets and <c>ESC 5</c> starts, and which is
    ///  counted in lines.
    /// </summary>
    [TestMethod]
    public void FeedsForms()
    {
        Heads("A\fB\fC").Should().Equal(0, 66, 132);
        Heads("A\r\nB\fC\fD").Should().Equal(0, 1, 66, 132);
        Heads("\eF20\e5A\fB\fC").Should().Equal(0, 20, 40);
        Heads("\eF20A\fB\fC").Should().Equal(0, 66, 86);
        Heads("\eF20\e5\eF00A\fB\fC").Should().Equal(0, 20, 86);
        Heads("\nA\n\e5B\fC").Should().Equal(1, 2, 68);
        Heads("A\e\u000B12B\e\u000B00C\r\n").Should().Equal(0, 12, 12);

        // Graphics have fed the first of the lines already, when they end with a return.
        Heads("\u00BF\r\e\u000B05B").Should().Equal(5);
        Heads("\u00BF\r\e\u000B01B").Should().Equal(1);
        Heads("\u00BF\e\u000B05B").Should().Equal(5);
        Text(Page("ml82a", "B\e\u000B00C\r\n")).Should().Be("BC", "no lines to skip leaves the line as it is");
        Page("ml82a", "B\e\u000B00C\r\n").Text[1].Column.Should().Be(156 + 60);

        // At 8 to the inch, a page has 88 lines from the next one on.
        Heads("\e8\e5A\fB\fC", lineRows: CloseLine).Should().Equal(0, 88, 176);
        Heads("\e8A\fB\fC", lineRows: CloseLine).Should().Equal(0, 66, 154);

        // The 80 has none of these codes.
        Rows(Page("ml80", "A\fB\u000B1C\r\n")).Should().Equal(Top);
        Text(Page("ml80", "A\fB\u000B1C\r\n")).Should().Be("AB1C");
    }

    /// <summary>
    ///  The 82A's vertical format has a line for each space after <c>DC4</c> and channels at the lines between them,
    ///  goes around at its end, and is where the paper is.
    /// </summary>
    [TestMethod]
    public void SkipsToChannels()
    {
        // The manual's example (4.5.2), whose last line has three channels, and what it says of it.
        string example = $"\u0014{new(' ', 9)}1{new(' ', 15)}2{new(' ', 30)}3  123?";
        string fiveLines = string.Concat(Enumerable.Repeat("\n", 5));
        Heads($"{example}{fiveLines}A\u000B1B").Should().Equal(5, 9);
        Heads($"{example}{fiveLines}\u000B1{fiveLines}{fiveLines}A\u000B3B").Should().Equal(19, 54);
        Heads($"{example}{fiveLines}A\u000B2{fiveLines}{fiveLines}{fiveLines}B\u000B1C").Should().Equal(5, 39, 56);

        // Channel 1 where the format starts, 2 two lines down and 3 at the last of its five.
        const string Format = "\u00141  2  3 ?";
        Heads($"{Format}A\u000B2B\u000B3C\u000B1D\u000B2E").Should().Equal(0, 2, 4, 5, 7);
        Heads($"{Format}A\r\nB\u000B2C\u000B2D").Should().Equal(0, 1, 2, 7);
        Heads($"{Format}A\n\e5\u000B2B").Should().Equal(0, 3);

        // A code that is no channel, or a channel that the format doesn't have, is passed over with VT.
        Text(Page("ml82a", $"{Format}A\u000B4B\u000BqC\u000B?D\r\n")).Should().Be("ABCD");
        Heads($"{Format}A\u000B4B\u000BqC\u000B?D").Should().Equal(0, 0, 0, 0);

        // So is one without a format or with one that has no lines, and a format within a line.
        Heads("A\u000B1B").Should().Equal(0, 0);
        Heads("\u001412?A\u000B1B").Should().Equal(0, 0);
        Text(Page("ml82a", "A\u0014B1?\r\n")).Should().Be("AB1?");

        // The memory has 53 runs of lines and channels, and is full without the code for the end.
        Heads($"\u0014{string.Concat(Enumerable.Repeat(" 2", 26))} A\u000B2B").Should().Equal(0, 1);
        Heads($"\u0014{new(' ', 60)}2?A\u000B2B").Should().Equal(0, 60);
    }

    /// <summary>
    ///  <c>CAN</c> clears the 82A's line and its wide characters.
    /// </summary>
    [TestMethod]
    public void ClearsTheLine()
    {
        PrintedSheet sheet = Page("ml82a", "AB\u001FC\u0018D\u000E\u000F\u0001\eZE\r\n");
        sheet.Text.Select(text => ((char)text.Character.Value, text.Column, text.Width)).Should().Equal(
            ('D', 156, 60), ('E', 216, 60));
    }

    /// <summary>
    ///  <c>DC3</c> takes the 82A off line, at the end of a line that it has started, until <c>DC1</c> or until the
    ///  paper is taken out.
    /// </summary>
    [TestMethod]
    public void GoesOffLine()
    {
        Text(Page("ml82a", "A\u0013B\r\nC\r\n\u0011D\r\n")).Should().Be("ABD");

        Microline82Printer printer = new(MicrolineModel.Ml82A, TicksPerSecond, "a test") { IsInstant = true };
        Send(printer, "\u0013");
        printer.Lines.Should().Be(PrinterLines.None);
        Send(printer, "\u0011");
        printer.Lines.Should().Be(PrinterLines.Selected);
        Send(printer, "\u0013");
        ((IPagePrinter)printer).TakePaper();
        printer.Lines.Should().Be(PrinterLines.Selected);
    }

    /// <summary>
    ///  The 80 is busy for a line's 80 characters a second, while the head goes back as fast, and for a line feed when
    ///  the head is already back.
    /// </summary>
    [TestMethod]
    public void TheMicroline80TakesItsTime()
    {
        Microline80Printer printer = new(TicksPerSecond, "a test");
        Busy(printer, "A").Should().BeApproximately(0.0004, 0.0001);
        Busy(printer, "\n").Should().BeApproximately(0.0036 + 0.0125 + 0.02 + 0.149, 0.002);
        Busy(printer, "\n").Should().BeApproximately(0.149, 0.002);
        Send(printer, new string('A', 79));
        Busy(printer, "A").Should().BeApproximately(0.0036 + 1 + 0.02 + 0.992, 0.002);
        Busy(printer, "\r").Should().BeLessThan(0.001);
        Send(printer, "\u001D" + new string('A', 79));
        Busy(printer, "\n").Should().BeApproximately(0.0036 + 0.9875 + 0.02 + 0.588, 0.003);
    }

    /// <summary>
    ///  The 82A takes a line while it prints the one before it. Of many lines it prints about as many a minute as table
    ///  2-1 has.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <param name="codes">What comes first.</param>
    /// <param name="count">How many characters each line has.</param>
    /// <param name="linesPerMinute">How many lines a minute the table has.</param>
    [TestMethod]
    [DataRow(MicrolineModel.Ml82A, "", 80, 73)]
    [DataRow(MicrolineModel.Ml82A, "\u001D", 132, 47)]
    [DataRow(MicrolineModel.Ml82A, "", 20, 187)]
    [DataRow(MicrolineModel.Ml82A, "\u001D", 20, 180)]
    [DataRow(MicrolineModel.Ml82A, "\u001F", 40, 73)]
    [DataRow(MicrolineModel.Ml83A, "", 136, 46)]
    [DataRow(MicrolineModel.Ml83A, "", 80, 71)]
    [DataRow(MicrolineModel.Ml83A, "\u001D", 132, 46)]
    [DataRow(MicrolineModel.Ml83A, "\u001D", 80, 69)]
    public void TheMicroline82ATakesItsTime(MicrolineModel model, string codes, int count, int linesPerMinute)
    {
        Microline82Printer printer = new(model, TicksPerSecond, "a test");
        string line = new string('A', count) + "\r\n";
        Send(printer, codes);
        Busy(printer, line).Should().BeLessThan(0.05, "it only gathers it");
        Busy(printer, line);
        double time = 0;
        const int Lines = 10;
        for (int index = 0; index < Lines; index++) { time += Busy(printer, line); }
        (60 * Lines / time).Should().BeApproximately(linesPerMinute, 1);
    }

    /// <summary>
    ///  The 82A's head leaves out the blanks at the start of a line.
    /// </summary>
    [TestMethod]
    public void TheMicroline82ASkipsBlanks()
    {
        Microline82Printer printer = new(MicrolineModel.Ml82A, TicksPerSecond, "a test");
        Busy(printer, new string(' ', 60) + "A\r\n");
        Busy(printer, new string(' ', 60) + "A\r\n");
        double time = Busy(printer, new string(' ', 60) + "A\r\n");

        // A character's way, what each pass takes and the feed: the head stays at the other end.
        time.Should().BeApproximately((1.0 / 120) + 0.039 + 0.115, 0.004);
    }

    /// <summary>
    ///  The 82A takes one feed while the one before it moves the paper, and no more.
    /// </summary>
    [TestMethod]
    public void TheMicroline82AWaitsForFeeds()
    {
        Microline82Printer printer = new(MicrolineModel.Ml82A, TicksPerSecond, "a test");
        Busy(printer, "A\r\n").Should().BeLessThan(0.05);
        Busy(printer, "\n");
        for (int index = 0; index < 3; index++) { Busy(printer, "\n").Should().BeApproximately(0.115, 0.002); }
        Busy(printer, "\f");
        Busy(printer, "\f").Should().BeGreaterThan(4, "it feeds nearly a page at 2 inches a second");
    }

    /// <summary>
    ///  The 83A's sheets are 13 7/8 inches wide in every form of file, and lie on their side in a Word document.
    /// </summary>
    [TestMethod]
    public void WidePaperIsWideInEveryFile()
    {
        Microline82Printer printer = new(MicrolineModel.Ml83A, TicksPerSecond, "a test") { IsInstant = true };
        Send(printer, new string('H', 136) + "\r\n\f");
        printer.Advance(2 * TicksPerSecond);
        printer.Advance(2 * TicksPerSecond);

        (string paper, int width, int height, byte[] dots) = PdfPages.Read(printer.Device.TakeContents("pdf"))[0];
        paper.Should().Be("999 792");
        (width, height).Should().Be((8325, 7920));

        // The last character's right edge, at the seventh pin.
        int stride = (width + 7) / 8;
        int column = 126 + (135 * 60) + 40 + 3;
        (dots[((Top + (6 * 11) + 5) * stride) + (column / 8)] & (0x80 >> (column % 8))).Should().NotBe(0);

        byte[] file = PrinterJob.Convert(
            Encoding.Latin1.GetBytes(new string('H', 136) + "\r\n"),
            "docx",
            Microline82Printer.Fonts(MicrolineModel.Ml82A),
            keepsLines: false,
            takeSheet => Microline82Printer.Create(MicrolineModel.Ml83A, feedsAfterReturn: false, takeSheet));

        Document(file).Should().Contain("<w:pgSz w:w=\"19980\" w:h=\"15840\" w:orient=\"landscape\"");
    }

    /// <summary>
    ///  In a Word document, a line of graphics is a picture between the lines of text, not behind the next one.
    /// </summary>
    /// <param name="spacing">The command for how far apart lines are.</param>
    [TestMethod]
    [DataRow("\e6")]
    [DataRow("\e8")]
    public void GraphicsAreBetweenLinesOfText(string spacing)
    {
        byte[] file = PrinterJob.Convert(
            Encoding.Latin1.GetBytes($"{spacing}One\r\nTwo\r\nAbove\r\n\u00BF\u0080\u00BF\r\nBelow\r\n"),
            "docx",
            Microline80Printer.Fonts,
            keepsLines: false,
            takeSheet => Microline80Printer.Create(feedsAfterReturn: false, takeSheet));

        Document(file).Should().Contain("<wp:inline").And.NotContain("<wp:anchor");
    }

    // A Word document's text and its marks.
    private static string Document(byte[] file)
    {
        using ZipArchive word = new(new MemoryStream(file));
        using StreamReader reader = new(word.Entries.Single(entry => entry.FullName == "word/document.xml").Open());
        return reader.ReadToEnd();
    }

    // The lines, from the first one, that each character is on, when the text is sent to an 82A.
    private static IEnumerable<int> Heads(string text, int lineRows = WideLine)
    {
        List<PrintedSheet> sheets = Print("ml82a", text + "\n");
        int height = sheets[0].Format.Height;
        return sheets.SelectMany((sheet, number) => sheet.Text.Select(
            character => ((number * height) + character.Row - Top) / lineRows));
    }

    private static IEnumerable<int> Rows(PrintedSheet sheet) => sheet.Strikes.Select(strike => strike.Row).Distinct();

    private static string Text(PrintedSheet sheet) => string.Concat(sheet.Text.Select(text => text.Character));

    private static IEnumerable<(int Column, uint Pins)> Strikes(PrintedSheet sheet, int row) =>
        sheet.Strikes.Where(strike => strike.Row == row).Select(strike => (strike.Column, strike.Pins));

    private static IEnumerable<int> Columns(PrintedSheet sheet, int row, int pin) =>
        Strikes(sheet, row).Where(strike => (strike.Pins & (1u << pin)) != 0).Select(strike => strike.Column);

    // A character's nine rows of nine places, a number sign for a dot.
    private static IEnumerable<string> Glyph(PrintedSheet sheet, int row, int column, int halfDot) =>
        Enumerable.Range(0, 9).Select(pin =>
        {
            HashSet<int> dots = [.. Columns(sheet, row, pin)];
            return string.Concat(Enumerable.Range(0, 9).Select(
                place => dots.Contains(column + (place * halfDot)) ? '#' : '.'));
        });

    private static PrintedSheet Page(string printer, string text, bool feedsAfterReturn = false) =>
        Print(printer, text, feedsAfterReturn)[0];

    private static List<PrintedSheet> Print(string printer, string text, bool feedsAfterReturn = false)
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter paged = printer switch
        {
            "ml80" => Microline80Printer.Create(feedsAfterReturn, sheets.Add),
            "ml82a" => Microline82Printer.Create(MicrolineModel.Ml82A, feedsAfterReturn, sheets.Add),
            _ => Microline82Printer.Create(MicrolineModel.Ml83A, feedsAfterReturn, sheets.Add)
        };

        paged.Print(Encoding.Latin1.GetBytes(text));
        paged.TakePaper();
        return sheets;
    }

    private static void Send(IParallelPrinter printer, string text) => Busy(printer, text);

    // Sends characters as soon as the printer takes them, and gets for how many seconds it was busy.
    private static double Busy(IParallelPrinter printer, string text)
    {
        long ticks = 0;
        foreach (byte value in Encoding.Latin1.GetBytes(text))
        {
            printer.Strobe(value);
            while ((printer.Lines & PrinterLines.Busy) != 0)
            {
                printer.Advance(20);
                ticks += 20;
            }

            printer.Advance(20);
        }

        return (double)ticks / TicksPerSecond;
    }
}
