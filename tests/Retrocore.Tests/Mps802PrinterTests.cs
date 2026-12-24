// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.Printers;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  The MPS-802's commands and speed, as its guide tells of them, with the guide's own examples of formats.
/// </summary>
[TestClass]
public class Mps802PrinterTests
{
    // A line, in 1/144 inch.
    private const int Line = 24;

    /// <summary>
    ///  The guide's tables of formats, data and what they print (pages 17 to 21 and the appendix), and what a zero prints.
    /// </summary>
    /// <param name="format">What goes to secondary address 2.</param>
    /// <param name="data">What goes to secondary address 1.</param>
    /// <param name="printed">What is printed.</param>
    [TestMethod]
    [DataRow("AAAAA", "ABC", "ABC  ")]
    [DataRow("AAAAA", "ABCDEFG", "ABCDE")]
    [DataRow("$$$$", "99", " $99")]
    [DataRow("$9999", "99", "$  99")]
    [DataRow("$99.99", "77", "$77.00")]
    [DataRow("$99.99", "-77", "$77.00")]
    [DataRow("$99.99-", "-77", "$77.00-")]
    [DataRow("$99.99-", "77", "$77.00 ")]
    [DataRow("S$99.99", "77", "+$77.00")]
    [DataRow("ZZZZ", "77", "0077")]
    [DataRow("ZZ.999", "77", "77.000")]
    [DataRow("ZZZ.99", "77", "077.00")]
    [DataRow("999.99", "77", " 77.00")]
    [DataRow(".99", "77", ".**")]
    [DataRow(".99", ".001", ".00")]
    [DataRow("S.999", "1.5E-02", "+.015")]
    [DataRow("Z.999-", "1.5E-02", "0.015 ")]
    [DataRow("Z.999-", "-1.5E-02", "0.015-")]
    [DataRow("$$$.99", ".05", "  $.05")]
    [DataRow("999 S999 999-", "-1{29}-1{29}-1", "  1 -  1   1-")]
    [DataRow("SZZZZ. SZZZZ. ZZZZ. ZZZZ", "1{29}2{29}3{29}4", "+0001. +0002. 0003. 0004")]
    [DataRow("AAA AAA AAA", "ABC{29}{160}{29}DEF", "ABC \u00A0   DEF")]
    [DataRow("$99.99 $$$.99 $99999 $.99", " 66.29871  6.629871  6629.871  .6629871 ", "$66.29  $6.62 $ 6629 $.66")]
    [DataRow(
        "ZZZZZ AAAAAAAAAAAAAAAAAAAA $$$$$.99 999",
        " 2 PET COMPUTER{29} 795  50 ",
        "00002 PET COMPUTER          $795.00  50")]
    [DataRow("AA AA AA AA", "ABC{29}AB{29}AB{29}AB", "AB AB AB AB")]
    [DataRow("999.99 S999.99999 999", "-5{29}-1.25{29}3", "  5.00 -  1.25000   3")]
    [DataRow("{18}[AAAA{18}] {18}?99", "A{29}4", "[A   ] ? 4")]
    [DataRow("$$$ 999 ZZ .99", "0{29}0{29}0{29}0", " $0   0 00 .00")]
    public void PrintsByTheGuidesFormats(string format, string data, string printed) => Print(
        (2, $"{format}{{13}}"),
        (1, $"{data}{{13}}")).Lines.Should().Equal(printed);

    /// <summary>
    ///  Data that isn't a number, for a number's field, is printed as it is, after a message if secondary address 4 asked
    ///  for them.
    /// </summary>
    [TestMethod]
    public void ReportsDataThatIsWrong()
    {
        Print((2, "999{13}"), (1, "COMMODORE{13}")).Lines.Should().Equal("COMMODORE");
        Print((4, ""), (2, "999{13}"), (1, "COMMODORE{13}")).Lines.Should().Equal("*PE:M*", "COMMODORE");
        Print((4, ""), (9, ""), (2, "999{13}"), (1, "COMMODORE{13}")).Lines.Should().Equal("COMMODORE");
    }

    /// <summary>
    ///  Lines are 80 characters of eight dots by eight, and each CHR$(14) makes them as wide again.
    /// </summary>
    [TestMethod]
    public void PrintsWiderAndWider()
    {
        CommodorePage page = Print((0, $"{new string('H', 81)}{{13}}H{{14}}H{{14}}H{{129}}H{{14}}{{13}}H{{13}}"));
        page.Lines.Should().Equal(new string('H', 80), "H", "HHHH", "H");
        int width = page.Text[0].Width;
        page.Text.Skip(81).Select(text => text.Width / width).Should().Equal(1, 2, 3, 1, 1);
        page.Places.Should().Equal(0, Line, 2 * Line, 3 * Line);
    }

    /// <summary>
    ///  Secondary address 5 stores a character, its bytes the columns and their highest bit the top row, which
    ///  CHR$(254) prints: a carriage return can be one of the bytes.
    /// </summary>
    [TestMethod]
    public void PrintsAProgrammedCharacter()
    {
        CommodorePage page = Print((5, "{128}{64}{32}{16}{8}{4}{13}{1}{13}"), (0, "A{254}{18}{254}{13}"));
        page.Dots(0, 8, 8, 8).Should().Equal(
            "#.......",
            ".#......",
            "..#.....",
            "...#....",
            "....#.#.",
            ".....##.",
            "........",
            "......##");

        page.Dots(0, 16, 8, 1).Should().Equal(".#######");
    }

    /// <summary>
    ///  Secondary address 6 sets the space between lines, in 1/144 inch, and 10 sets it back.
    /// </summary>
    [TestMethod]
    public void SetsTheSpaceBetweenLines() => Print(
        (6, "{16}"),
        (6, "{13}"),
        (0, "A{13}A{141}A{10}A{13}"),
        (10, ""),
        (0, "A{13}A{13}")).Places.Should().Equal(0, 16, 32, 48, 72);

    /// <summary>
    ///  With paging a page has three blank lines at its top and its bottom, and CHR$(19) goes to the next page's top.
    /// </summary>
    [TestMethod]
    public void LeavesThePagesEdgesBlank()
    {
        string lines = string.Concat(Enumerable.Repeat("A{13}", 61));
        CommodorePage[] pages = Pages((0, $"{{147}}{lines}{{19}}B{{13}}"));
        pages.Should().HaveCount(3);
        pages[0].Places[0].Should().Be(3 * Line);
        pages.SelectMany(page => page.Lines).Should().HaveCount(62);

        // The second page has its first line three lines below the first one's last blank ones, and the third none.
        pages[1].Lines.Should().Equal("A");
        pages[1].Places.Should().Equal(3 * Line);
        pages[2].Lines.Should().Equal("B");
        pages[2].Places.Should().Equal(0);

        string shortPage = $"{{147}}{string.Concat(Enumerable.Repeat("A{13}", 15))}";
        CommodorePage page = Print((3, "{20}{13}"), (0, shortPage));
        page.Places.Skip(13).Should().Equal(16 * Line, 23 * Line);
        Print((4, ""), (3, "{12}{13}")).Lines.Should().Equal("*PE:L*");
    }

    /// <summary>
    ///  A shorter page starts after the one that the paper is on, and new paper has its blank lines too.
    /// </summary>
    [TestMethod]
    public void ChangesThePagesLength()
    {
        string lines = string.Concat(Enumerable.Repeat("A{13}", 60));
        CommodorePage[] pages = Pages((0, $"{{147}}{lines[..200]}"), (3, "{20}{13}"), (0, $"{lines[..100]}{{19}}"));
        pages[0].Places.Should().Equal(Enumerable.Range(3, 60).Select(line => line * Line));

        List<PrintedSheet> sheets = [];
        IPagePrinter printer = Mps802Printer.Create(sheets.Add);
        printer.Print(CommodorePage.Codes("{147}A{13}"));
        printer.TakePaper();
        printer.Print(CommodorePage.Codes("B{13}"));
        printer.TakePaper();
        sheets.Select(sheet => new CommodorePage(sheet, 80).Places).Should()
            .AllSatisfy(places => places.Should().Equal(3 * Line));
    }

    /// <summary>
    ///  After a line with a number too large for its field, data is printed as it comes, and a full line ends reversed
    ///  characters.
    /// </summary>
    [TestMethod]
    public void EndsFormatsAndReversedCharacters()
    {
        CommodorePage page = Print((2, "99{13}"), (1, "123{13}{10}4{13}5{13}"));
        page.Lines.Should().Equal("**", "4", "5");
        page.Places.Should().Equal(0, Line, 2 * Line);
        Print((2, "99{13}"), (1, "1{13}2{13}")).Lines.Should().Equal(" 1", " 2");
        IReadOnlyList<PrintedText> text = Print((0, $"{{18}}{new string('A', 82)}{{13}}")).Text;
        text.Count(character => character.Styles == PrintedStyles.Reversed).Should().Be(80);
        Print((0, "ABC"), (10, ""), (0, "D{13}")).Lines.Should().Equal("D");
        Print((4, ""), (0, "ABC"), (10, ""), (0, "D{13}")).Lines.Should().Equal("D");
    }

    /// <summary>
    ///  A secondary address that it doesn't have is an error.
    /// </summary>
    [TestMethod]
    public void ReportsAnAddressItLacks()
    {
        Print((4, ""), (25, "A{13}")).Lines.Should().Equal("*PE:C*", "A");
        Print((25, "A{13}")).Lines.Should().Equal("A");
    }

    /// <summary>
    ///  A command can come in parts, each with its secondary address, as <c>PRINT#</c> sends them. Another address
    ///  before its end is an error.
    /// </summary>
    [TestMethod]
    public void TakesACommandInParts()
    {
        Print((4, ""), (2, "99"), (2, " AA{13}"), (1, "1"), (1, "{29}B{13}")).Lines.Should().Equal(" 1 B ");
        Print((4, ""), (2, "99"), (1, "1{13}")).Lines.Should().Equal("*PE:T*", "1");
        Print((2, "999{13}"), (2, "{13}"), (1, "1{13}")).Lines.Should().Equal("1");
    }

    /// <summary>
    ///  After an error, and after a line with an overflow, characters are those of secondary address 0 again.
    /// </summary>
    [TestMethod]
    public void EndsTheBusinessCharacters()
    {
        Print((4, ""), (7, "A{13}"), (25, "A{13}")).Lines.Should().Equal("a", "*PE:C*", "A");
        Print((2, "9 AA{13}"), (7, "A{13}"), (1, "12{29}A{13}A{13}")).Lines.Should().Equal("a", "* a ", "A");
    }

    /// <summary>
    ///  The guide has 45 lines of 80 characters a minute, 78 of 40 and 124 of 20.
    /// </summary>
    /// <param name="columns">The characters in a line.</param>
    /// <param name="linesPerMinute">How many lines are printed in a minute.</param>
    [TestMethod]
    [DataRow(80, 45)]
    [DataRow(40, 78)]
    [DataRow(20, 124)]
    public void PrintsAtItsOwnSpeed(int columns, int linesPerMinute)
    {
        Mps802Printer printer = new();
        int time = 0;
        for (int line = 0; line < 12; line++)
        {
            for (int column = 0; column <= columns; column++)
            {
                while (!printer.IsReady)
                {
                    printer.StepCycle();
                    time++;
                }

                printer.Receive(column == columns ? (byte)13 : (byte)'M');
            }
        }

        // The last lines are in the buffer.
        while (printer.LoadedSheets[0]?.Text.Count != 12 * columns)
        {
            printer.StepCycle();
            time++;
        }

        (11 * 60_000_000.0 / time).Should().BeApproximately(linesPerMinute, 1);
    }

    private static CommodorePage Print(params (int Address, string Codes)[] parts) => Pages(parts)[0];

    private static CommodorePage[] Pages(params (int Address, string Codes)[] parts) => CommodorePage.Print(
        Mps802Printer.Create,
        80,
        [.. parts.Select(part => (part.Address, CommodorePage.Codes(part.Codes)))]);
}
