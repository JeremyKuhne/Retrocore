// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  The MX-80's commands, speed and lines, by the dots on its pages: what the manual says of each and shows of it.
/// </summary>
[TestClass]
public class Mx80PrinterTests
{
    private const int TicksPerSecond = 1_000_000;

    // The paper's steps from a line to the next at 6 to the inch.
    private const int Line = 36;

    /// <summary>
    ///  Characters are as the charts of appendix F have them, those that hang below the line one pin lower.
    /// </summary>
    [TestMethod]
    public void PrintsTheChartsCharacters()
    {
        EpsonPage page = Print("AgI\u0081\n");
        page.Paper.Should().Be("612 792");
        page.Character(0, 0).Should().Equal(
            "...#.#...",
            "..#...#..",
            ".#.....#.",
            "#.......#",
            "#.#.#.#.#",
            "#.......#",
            "#.......#",
            ".........",
            ".........");

        page.Character(0, 1).Should().Equal(
            ".........",
            ".........",
            ".#.#.#.#.",
            "#......#.",
            "#......#.",
            "#......#.",
            ".#.#.#.#.",
            ".......#.",
            "..#.#.#..");

        page.Character(0, 2)[0].Should().Be("..#.#.#..");
        page.Character(0, 3)[3].Should().Be("#.#.#....", "the pound sign's bar");
    }

    /// <summary>
    ///  The charts have the characters from 32 to 126, the same in italics, and the symbols and lines among the codes
    ///  above 128. No dot of a character is half a dot beside another, which the head can't strike.
    /// </summary>
    [TestMethod]
    public void HasTheChartsCodes()
    {
        List<int> codes = [];
        for (int code = 0; code < 256; code++)
        {
            if (Mx80Font.Character((byte)code)?.Columns is not { } columns)
            {
                continue;
            }

            codes.Add(code);
            columns.Length.Should().Be(9);
            for (int column = 1; column < columns.Length; column++)
            {
                (columns[column] & columns[column - 1]).Should().Be(0, $"of character {code}");
            }
        }

        codes.Should().Equal(
        [
            .. Enumerable.Range(32, 95), .. Enumerable.Range(129, 6), .. Enumerable.Range(149, 6),
            .. Enumerable.Range(156, 4), .. Enumerable.Range(160, 95)
        ]);

        "Aa~ £¨´`§┌┐├┤┬└┘│─┴┼Aa~ ".Should().Be(string.Concat(
            new byte[]
            {
                65, 97, 126, 32, 129, 130, 131, 132, 133, 134, 149, 150, 151, 152, 153, 154, 156, 157, 158, 159, 193, 225,
                254, 160
            }.Select(code => Mx80Font.Character(code)?.Unicode)));
    }

    /// <summary>
    ///  Characters are 10, 17.14 and half as many to the inch, and emphasized ones 10 whether compressed or not.
    /// </summary>
    /// <param name="codes">What comes before the characters.</param>
    /// <param name="width">How wide each is, in 1/720 inch.</param>
    [TestMethod]
    [DataRow("", 72)]
    [DataRow("\u000F", 42)]
    [DataRow("\u000E", 144)]
    [DataRow("\u000F\u000E", 84)]
    [DataRow("\eW\u0001", 144)]
    [DataRow("\u000F\eE", 72)]
    [DataRow("\eE\u000F\eF", 42)]
    [DataRow("\u000F\u0012", 72)]
    [DataRow("\u000E\u0014", 72)]
    [DataRow("\eW\u0001\eW\0", 72)]
    [DataRow("\eW\u0001\u0014", 144)]
    [DataRow("\u000E\eW\0", 144)]
    [DataRow("\eG\u000E\u000F\eE\e@", 72)]
    public void HasItsPitches(string codes, int width)
    {
        EpsonPage page = Print($"{codes}|||\n");
        int first = Enumerable.Range(0, 200).First(column => page.HasDot(0, 0, column));
        page.HasDot(0, 0, first + width).Should().BeTrue();
        page.HasDot(0, 0, first + (2 * width)).Should().BeTrue();
        page.HasDot(0, 0, first + (width / 2)).Should().BeFalse();
    }

    /// <summary>
    ///  Wide characters strike each dot twice, side by side; emphasized ones again half a dot to the right; double
    ///  strike a third of a dot lower. Italics are the characters 128 higher.
    /// </summary>
    [TestMethod]
    public void StrikesAsItsModesSay()
    {
        EpsonPage page = Print("\u000E!\n\eE!\eF\n\eG!\eH\n\e4!\e5\u00A1\n");
        page.Row(0, 0).Should().Be("........#.#");
        page.Row(Line, 0).Should().Be("....##");
        page.Row(2 * Line, 0).Should().Be("....#");
        page.Row((2 * Line) + 1, 0).Should().Be("....#");
        page.Row(3 * Line, 0).Should().Be("......#...........#", "the line feed makes up for the step");
        page.Row((3 * Line) + 1, 0).Should().BeEmpty();
    }

    /// <summary>
    ///  Superscripts have the odd rows on pins 1 to 5 and the even ones a third of a dot lower; subscripts are four
    ///  pins below them (figure 6-7). Leaving the mode leaves the double strike on, the paper a third of a dot further
    ///  each time, until <c>ESC H</c>.
    /// </summary>
    [TestMethod]
    public void PrintsSmallCharacters()
    {
        EpsonPage page = Print("\eS\u0001E\eTE\eS\0E\eHE\n");
        const string Bar = "#.#.#.#.#";
        page.Character(0, 0)[4].Should().Be(Bar);
        page.Character(1, 0)[5].Should().Be("#.#.#.#..", "the sixth row is the second pass's third");
        page.Character(0, 0)[7].Should().Be(Bar);
        page.Character(1, 1)[0].Should().Be(Bar);
        page.Character(2, 1)[6].Should().Be(Bar);
        page.Character(2, 2)[0].Should().Be(Bar);
        page.Character(3, 2)[1].Should().Be("#.#.#.#..");
        page.Character(2, 2)[3].Should().Be(Bar);
        page.Character(3, 3)[0].Should().Be(Bar);
        page.Character(4, 3)[0].Should().Be(".........", "a single strike");
    }

    /// <summary>
    ///  Wide and emphasized characters aren't made small, but struck twice, and are small again once their mode is off
    ///  (appendix T).
    /// </summary>
    [TestMethod]
    public void WideAndEmphasizedCharactersArentSmall()
    {
        EpsonPage page = Print("\eS\0\eEE\eFE\n");
        page.Row(0, 6)[..10].Should().Be("##########");
        page.Row(1, 6)[..10].Should().Be("##########");
        page.Character(0, 1)[3].Should().Be("#.#.#.#.#");
        page.Character(0, 1)[6].Should().Be(".........");
    }

    /// <summary>
    ///  The underline is one line below the characters and the blanks between them, as wide as the last one's dots
    ///  (figure 6-1), a tab's space too.
    /// </summary>
    [TestMethod]
    public void Underlines()
    {
        EpsonPage page = Print("A\e-\u0001 B C \e-\0D\n\e-\u0001A\tB\n");
        page.Row(0, 8).Should().Be(new string('.', 24) + string.Concat(Enumerable.Repeat("#.", 16)) + "#");
        page.Row(Line, 8).Should().Be(string.Concat(Enumerable.Repeat("#.", 52)) + "#");
    }

    /// <summary>
    ///  A backspace goes back by a character, and by a plain one's width after the first in the wide mode. DEL takes
    ///  back a character that isn't printed.
    /// </summary>
    [TestMethod]
    public void GoesBack()
    {
        EpsonPage page = Print("0\b/!\n\u000EAB\b\b!\u0014\nAB\u007F!\u007F\u007F\u007F!\n");
        page.Character(0, 0)[3].Should().Be("#...#...#", "the slash goes through the zero");
        page.Character(0, 1)[0].Should().Be("....#....");
        page.Row(Line, 1).Should().Contain("#").And.HaveLength(48 - 5);
        page.HasDot(Line, 0, 6 * (12 + 8)).Should().BeTrue("back by two and by one of the pica columns");
        page.Row(2 * Line, 0).Should().Be("....#");
    }

    /// <summary>
    ///  Tabs are every 8 columns, or where <c>ESC D</c> has them, in the columns of the pitch they are used in: chapter
    ///  9's program.
    /// </summary>
    [TestMethod]
    public void Tabulates()
    {
        EpsonPage page = Print("\t!A\t!\n\eD\u000A\u003C\u006E\0\u000F\t!\t!\t!\n\u0012\t!\t!\t!\n");
        page.Row(0, 6).Should().StartWith(new string('.', 100) + "#").And.HaveLength((16 * 12) + 5);
        int[] tabs = [10, 60, 110];
        foreach (int tab in tabs)
        {
            page.HasDot(Line, 0, (42 * tab) + 14).Should().BeTrue($"at {tab}");
        }

        page.HasDot(2 * Line, 0, 72 * 10 + 24).Should().BeTrue();
        page.HasDot(2 * Line, 0, 72 * 60 + 24).Should().BeTrue();
        page.Row(3 * Line, 0).Should().Be("....#", "the third tab is off the paper, so its character starts a line");
    }

    /// <summary>
    ///  A line has 80 characters, 132 compressed, or as many as <c>ESC Q</c> says, and the next one starts a line.
    /// </summary>
    /// <param name="codes">What comes before the characters.</param>
    /// <param name="count">How many characters fit.</param>
    /// <param name="width">How wide each is, in 1/720 inch.</param>
    [TestMethod]
    [DataRow("", 80, 72)]
    [DataRow("\u000F", 132, 42)]
    [DataRow("\u000E", 40, 144)]
    [DataRow("\eQ\u0014", 20, 72)]
    [DataRow("\eQ\u00FF", 80, 72)]
    public void FillsLines(string codes, int count, int width)
    {
        EpsonPage page = Print($"{codes}{new string('|', count)}\r\n\e@{codes}{new string('|', count + 1)}\n");
        int first = Enumerable.Range(0, 200).First(column => page.HasDot(0, 0, column));
        page.HasDot(0, 0, first + (width * (count - 1))).Should().BeTrue();
        page.HasDot(Line, 0, first + (width * (count - 1))).Should().BeTrue();
        page.HasDot(2 * Line, 0, codes == "\u000E" ? 24 : first).Should().BeTrue();
    }

    /// <summary>
    ///  <c>SO</c>'s wide characters are for one line, and one that wraps to the next isn't wide.
    /// </summary>
    [TestMethod]
    public void WideCharactersWrapToAPlainLine()
    {
        EpsonPage page = Print($"\u000E{new string('!', 40)}!!\n");
        page.Row(0, 0).Should().HaveLength((39 * 24) + 11);
        page.Row(Line, 0).Should().Be("....#...........#");
    }

    /// <summary>
    ///  Each change out of double strike is a step lower, and the line feed makes up for all of them, whatever comes
    ///  after the last.
    /// </summary>
    [TestMethod]
    public void LineFeedsMakeUpForDoubleStrikes()
    {
        EpsonPage page = Print("\eG!\eH!\eG!\eH!\n!\n");
        page.HasDot(0, 0, 24).Should().BeTrue();
        page.HasDot(1, 0, 72 + 24).Should().BeTrue();
        page.HasDot(2, 0, 144 + 24).Should().BeTrue();
        page.HasDot(2, 0, 216 + 24).Should().BeTrue();
        page.HasDot(3, 0, 216 + 24).Should().BeFalse();
        Print("!\eG \eH!\n").HasDot(1, 0, 144 + 24).Should().BeTrue("a blank is struck twice too");
        page.Row(Line, 0).Should().Be("....#");

        // A picture after the characters changes nothing, and what a feed is too short for is left to the next.
        page = Print("\eG!\eK\u0001\0\u0080\eH!\n");
        page.Row(0, 0).Should().Be("....#.......#");
        page.Row(1, 0).Should().Be("....#.............#");
        Print("\eG!\b!\b!\b\e3\u0002\n\eH\e2\n!\n").Row(2 + Line, 0).Should().Be("....#");
    }

    /// <summary>
    ///  The codes that the printer doesn't have print nothing in italics either, and the end of the compressed mode
    ///  prints the line, so that there is no character for DEL to take back.
    /// </summary>
    [TestMethod]
    public void PassesOverOtherCodes()
    {
        EpsonPage page = Print("\e4\u0001\u001A\u001F\u0011!\n\e5!\u0012\u007F!\n");
        page.Row(0, 0).Should().Be("......#");
        page.Row(Line, 0).Should().Be("....#...........#");
    }

    /// <summary>
    ///  The line spacings, which change nothing until the next feed; <c>ESC J</c> prints and feeds once, and leaves the
    ///  head where it is.
    /// </summary>
    [TestMethod]
    public void FeedsByItsSpacings()
    {
        EpsonPage page = Print("!\n\e0!\n\e1!\n\eA\u0005!\n\eA\u008C!\n\e3\u0064!\n\e2!\eJ\u000A!\r\n!\v!\n");
        int[] places = [0, 36, 63, 84, 99, 135, 235];
        foreach (int place in places)
        {
            page.Row(place, 0).Should().Be("....#", $"at {place}");
        }

        page.Row(245, 0).Should().Be("................#");
        page.Row(281, 0).Should().Be("....#");
        page.Row(317, 0).Should().Be("....#");
    }

    /// <summary>
    ///  A form feed goes to the top of the next form, whose length <c>ESC C</c> gives in lines or inches, from where
    ///  the paper is; <c>ESC @</c> makes that place the top, too.
    /// </summary>
    [TestMethod]
    public void FeedsForms()
    {
        EpsonPage page = Page("!\n\f!\n\eC\u0006!\f!\n\eC\0\u0001!\n\f!\n\e@!\n", 1);
        int[] places = [0, 36, 252, 288, 504, 540];
        foreach (int place in places)
        {
            page.Row(place, 0).Should().Be("....#", $"at {place}");
        }
    }

    /// <summary>
    ///  <c>ESC N</c> skips lines at each form's end, and <c>ESC O</c> stops it.
    /// </summary>
    [TestMethod]
    public void SkipsThePerforation()
    {
        EpsonPage page = Print("\eC\u0005\eN\u0002!\n!\n!\n!\n\eO!\n!\n!\n!\n!\n");
        page.Row(2 * Line, 0).Should().Be("....#");
        page.Row(3 * Line, 0).Should().BeEmpty();
        page.Row(4 * Line, 0).Should().BeEmpty();
        for (int line = 5; line < 11; line++)
        {
            page.Row(line * Line, 0).Should().Be("....#", $"on line {line}");
        }
    }

    /// <summary>
    ///  The treble clef of chapter 12's program, figure 12-6: three lines of 14 columns, 7 dots apart.
    /// </summary>
    [TestMethod]
    public void PrintsTheManualsClef()
    {
        byte[][] data =
        [
            [4, 4, 4, 4, 4, 61, 71, 70, 60, 4, 4, 4, 4, 4],
            [72, 79, 89, 107, 77, 73, 127, 89, 73, 79, 73, 73, 73, 73],
            [16, 112, 54, 17, 81, 17, 126, 16, 48, 80, 16, 16, 16, 16]
        ];

        List<byte> bytes = [0x1B, (byte)'A', 7];
        foreach (byte[] line in data)
        {
            bytes.AddRange([.. "         "u8, 0x1B, (byte)'K', 14, 0, .. line, 0x0D, 0x0A]);
        }

        EpsonPage page = Read(Send(new(TicksPerSecond, "a test"), [.. bytes, 0x1B, (byte)'2']), 0);
        IEnumerable<string> rows = Enumerable.Range(0, 21).Select(
            row => page.Row(21 * (row / 7), 1 + (row % 7), 480).PadRight(70, '.')[54..68]);

        rows.Should().Equal(
            "......##......",
            ".....#..#.....",
            ".....#..#.....",
            ".....#..#.....",
            "##############",
            "......##......",
            ".....##.......",
            "##############",
            "...#..#.......",
            "..#...##......",
            "##############",
            ".#..#.#..#....",
            ".#.#..#..#....",
            ".#############",
            ".#..#.#..#....",
            ".##...#.#.....",
            "##############",
            "......#.......",
            "..#...#.......",
            "..#...#.......",
            "...###........");
    }

    /// <summary>
    ///  Pictures have 60 or 120 dots to the inch, bit 7 the top pin's. What doesn't fit isn't printed, and the length's
    ///  high byte counts modulo 8.
    /// </summary>
    [TestMethod]
    public void PrintsPictures()
    {
        string wide = new('\u0080', 500);
        EpsonPage page = Print($"\eK\u0003\0\u0080\0\u0001\eL\u0003\u0008\u0080\u0080\u0080!\n!\eK\u00F4\u0001{wide}!\n");
        page.Row(0, 0).Should().Be("#.....###....#");
        page.Row(0, 7).Should().Be("....#");
        page.Row(Line, 0).Should().StartWith("....#.......#.#.#").And.HaveLength(959);
        page.Row(2 * Line, 0).Should().Be("....#", "the line was full");

        // Figure 14-6's way to more than 127 dots with seven bits.
        Print($"\e>\eK\u0002\0{wide[..130]}\e=\n").Row(0, 0).Should()
            .Be(string.Concat(Enumerable.Repeat("#.", 129)) + "#");
    }

    /// <summary>
    ///  <c>ESC &gt;</c> sets the eighth bit of what comes, <c>ESC =</c> clears it and <c>ESC #</c> leaves it, but a
    ///  list of tabs then isn't one (chapter 7).
    /// </summary>
    [TestMethod]
    public void ChangesTheEighthBit()
    {
        EpsonPage page = Print("\e>!\e#!\u00A1\e=\u00A1\r\n\e#\e>\e3\u0008\r\n!\eD!\r\n");
        page.Row(0, 0).Should().Be("......#.........#.............#.........#");
        page.Row(Line + 136, 0).Should().Be("......#...........#", "a line feed of 8 with the eighth bit is 136");
    }

    /// <summary>
    ///  With its switch for it on, the printer feeds the paper after a carriage return.
    /// </summary>
    [TestMethod]
    public void FeedsAfterReturnsWhenItsSwitchIsOn()
    {
        Mx80Printer printer = new(TicksPerSecond, "a test") { FeedsAfterReturn = true };
        EpsonPage page = Read(Send(printer, [.. "!\r!\r"u8]), 0);
        page.Row(0, 0).Should().Be("....#");
        page.Row(Line, 0).Should().Be("....#");
    }

    /// <summary>
    ///  The specifications' speeds: 80 characters a second and 200 ms for a line feed. In between, the printer is busy
    ///  with each character for a 4,000th of a second, and acknowledges it.
    /// </summary>
    [TestMethod]
    public void PrintsAtItsSpeed()
    {
        Time(new string('A', 80)).Should().BeInRange(0.02, 0.021);
        Time(new string('A', 80) + "\r").Should().BeInRange(1.01, 1.03);
        Time(new string('A', 80) + "\r\n").Should().BeInRange(1.21, 1.23);
        Time("\eG" + new string('A', 80) + "\r").Should().BeInRange(2, 2.05);
        Time("\eE" + new string('A', 80) + "\r").Should().BeInRange(2, 2.05);
        Time("\u000F" + new string('A', 132) + "\r").Should().BeInRange(1.93, 1.97);
        Time("\eU\u0001" + new string('A', 80) + "\r").Should().BeInRange(2, 2.05);
        Time(new string('A', 80) + "\r\n", isInstant: true).Should().BeLessThan(0.021);

        static double Time(string text, bool isInstant = false)
        {
            Mx80Printer printer = new(TicksPerSecond, "a test") { IsInstant = isInstant };
            long ticks = 0;
            foreach (char character in text)
            {
                printer.Strobe((byte)character);
                while ((printer.Lines & PrinterLines.Busy) != 0)
                {
                    printer.Advance(1);
                    ticks++;
                }
            }

            return (double)ticks / TicksPerSecond;
        }
    }

    /// <summary>
    ///  The printer is busy with a character, then acknowledges it for 5 us; one that comes while it is busy is lost.
    /// </summary>
    [TestMethod]
    public void AnswersOnItsLines()
    {
        Mx80Printer printer = new(TicksPerSecond, "a test");
        List<PrinterLines> changes = [];
        printer.LinesChanged = () => changes.Add(printer.Lines);
        printer.Lines.Should().Be(PrinterLines.Selected);
        printer.Strobe((byte)'!');
        printer.Strobe((byte)'A');
        printer.Advance(249);
        printer.Lines.Should().Be(PrinterLines.Selected | PrinterLines.Busy);
        printer.Advance(1);
        printer.Lines.Should().Be(PrinterLines.Selected | PrinterLines.Acknowledge);
        printer.Advance(4);
        printer.Lines.Should().Be(PrinterLines.Selected | PrinterLines.Acknowledge);
        printer.Advance(1);
        changes.Should().Equal(
            PrinterLines.Selected | PrinterLines.Busy,
            PrinterLines.Selected | PrinterLines.Acknowledge,
            PrinterLines.Selected);

        Read(Send(printer, "\n"u8), 0).Row(0, 0).Should().Be("....#");
    }

    /// <summary>
    ///  The PDF has the text behind the dots, in a font of its own, for each page that has some.
    /// </summary>
    [TestMethod]
    public void PutsTheTextBehindTheDots()
    {
        Mx80Printer printer = new(TicksPerSecond, "a test");
        Send(printer, [.. "\f\eEHI\eF THERE\n\eS"u8, 1, .. "\u000FLOW\eH\u0012\n"u8, 134, .. "\fMORE"u8]);
        string document = Encoding.Latin1.GetString(Pdf(printer));
        PdfPages.Read(Pdf(printer)).Should().HaveCount(3);
        document.Should().Contain("/Text 12 Tf 100 Tz 1 0 0 1 18 749 Tm <4849> Tj")
            .And.Contain("Tm <205448455245> Tj")
            .And.Contain("/Text 6 Tf 116.67 Tz 1 0 0 1 18 737 Tm <4C4F57> Tj")
            .And.Contain("<82> Tj")
            .And.Contain("<82> <250C>")
            .And.Contain("<4D4F5245> Tj");


        // A line over the edge between two sheets is text of the one that has most of it.
        printer = Send(
            new(TicksPerSecond, "a test"),
            [.. "\eJ\u001A"u8, .. Enumerable.Repeat((byte)'\n', 62), .. "OVER\n"u8]);

        Encoding.Latin1.GetString(Pdf(printer)).Should().Contain("1 0 0 1 18 788.33 Tm <4F564552> Tj");
        document.Split("/Subtype /Type3").Should().HaveCount(2, "the pages share the font");
    }

    private static byte[] Pdf(Mx80Printer printer) => printer.Device.TakeContents("PDF");

    // Prints, and reads the first page.
    private static EpsonPage Print(string text) => Page(text, 0);

    private static EpsonPage Page(string text, int number) =>
        Read(Send(new(TicksPerSecond, "a test"), Encoding.Latin1.GetBytes(text)), number);

    private static EpsonPage Read(Mx80Printer printer, int number) => new(PdfPages.Read(Pdf(printer))[number]);

    // Sends characters as a computer does, and then feeds the paper until the sheets are torn off.
    private static Mx80Printer Send(Mx80Printer printer, ReadOnlySpan<byte> bytes)
    {
        foreach (byte value in bytes)
        {
            Strobe(printer, value);
        }

        ReadOnlySpan<byte> end = [0x1B, 0x40, 0x0C];
        Strobe(printer, 0x0D);
        foreach (byte value in end)
        {
            Strobe(printer, value);
        }

        printer.Advance(TicksPerSecond);
        printer.Advance(TicksPerSecond);
        return printer;

        static void Strobe(Mx80Printer printer, byte value)
        {
            printer.Strobe(value);
            while (printer.Lines != PrinterLines.Selected)
            {
                printer.Advance(TicksPerSecond / 100);
            }
        }
    }
}
