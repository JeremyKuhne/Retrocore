// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  The Gemini-10X's commands, speed and lines, by the dots on its pages: what Star's manual says of each and shows of
///  it, and where it isn't an Epson.
/// </summary>
[TestClass]
public class GeminiPrinterTests
{
    private const int TicksPerSecond = 1_000_000;

    // The paper's steps from a line to the next at 6 to the inch.
    private const int Line = 24;

    /// <summary>
    ///  Characters are as the charts of appendix K have them, and one to draw with takes the space to the next.
    /// </summary>
    [TestMethod]
    public void PrintsTheChartsCharacters()
    {
        EpsonPage page = Print("Ag\u00C3\u00EF\u00EF\n");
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

        page.Character(0, 2)[2].Should().Be("#.#.#.#.#", "the pound sign's bar");
        page.Row(0, 5).Should().EndWith("#.#.#.#.#.#.#.#.#.#.#.#").And.HaveLength((5 * 12) - 1);
        page.Row(0, 6).Should().NotEndWith("#.#.#.#.#.#");
    }

    /// <summary>
    ///  The charts have the characters from 32 to 126, upright and in italics, and from 160 to 254. No dot is half a
    ///  dot beside another, which the head can't strike, in those or in any country's.
    /// </summary>
    [TestMethod]
    public void HasTheChartsCodes()
    {
        for (int country = 0; country < 8; country++)
        {
            List<int> codes = [];
            for (int code = 0; code < 256; code++)
            {
                if (GeminiFont.Character((byte)code, country, isItalic: country == 0)?.Columns is not { } columns)
                {
                    continue;
                }

                codes.Add(code);
                columns.Length.Should().Be(code >= 224 ? 11 : 9);
                for (int column = 1; column < columns.Length; column++)
                {
                    (columns[column] & columns[column - 1]).Should().Be(0, $"of character {code}");
                }
            }

            codes.Should().Equal([.. Enumerable.Range(32, 95), .. Enumerable.Range(160, 95)]);
        }
    }

    /// <summary>
    ///  Each country has the characters that appendix J means, and the special ones those of appendix I.
    /// </summary>
    [TestMethod]
    public void KnowsItsCharacters()
    {
        string[] countries =
        [
            "#@[\\]^`{|}~", "£@[\\]^`{|}~", "#§ÄÖÜ^`äöüß", "#@ÆØÅ^`æøå~",
            "£à°ç§^`éùè¨", "#ÉÄÖÅÜéäöåü", "#§°çé^ùàòèì", "#@¡Ñ¿^`¨ñ}~"
        ];

        for (int country = 0; country < countries.Length; country++)
        {
            string.Concat("#@[\\]^`{|}~".Select(code => Unicode(code, country))).Should().Be(countries[country]);
        }

        string.Concat("\u00A0\u00A4\u00B4\u00BB\u00C5\u00CD\u00D0\u00D4\u00DF\u00E1\u00EF\u00F0\u00FA\u00FE".Select(
            code => Unicode(code, country: 2))).Should().Be("╯↑℃πμ\uE001¥¢ƒ▘█┌┼◣");

        static char? Unicode(char code, int country) =>
            GeminiFont.Character((byte)code, country, isItalic: false)?.Unicode;
    }

    /// <summary>
    ///  <c>ESC 7</c> takes a country's characters. Those are upright in italics as well.
    /// </summary>
    [TestMethod]
    public void PrintsOtherCountriesCharacters()
    {
        EpsonPage page = Print("\e7\u0001#\e7\0#\n\e4\e7\u0004#A\n");
        page.Character(0, 0)[2].Should().Be("#.#.#.#.#");
        page.Character(0, 0).Should().NotEqual(page.Character(0, 1));
        page.Character(Line, 0).Should().Equal(page.Character(0, 0));
        page.Character(Line, 1).Should().NotEqual(Print("A\n").Character(0, 0));
    }

    /// <summary>
    ///  Pitches are 10, 12 and 17.14 characters to the inch and half as many, and only pica is emphasized.
    /// </summary>
    /// <param name="codes">What comes before the characters.</param>
    /// <param name="width">How wide each is, in 1/720 inch.</param>
    [TestMethod]
    [DataRow("", 72)]
    [DataRow("\eB\u0002", 60)]
    [DataRow("\eB\u0003", 42)]
    [DataRow("\eB3", 42)]
    [DataRow("\u000F", 42)]
    [DataRow("\e\u000F", 42)]
    [DataRow("\u000F\u0012", 72)]
    [DataRow("\eB\u0002\eB\u0001", 72)]
    [DataRow("\u000E", 144)]
    [DataRow("\e\u000E", 144)]
    [DataRow("\eB\u0002\eW\u0001", 120)]
    [DataRow("\u000F\u000E", 84)]
    [DataRow("\u000E\u0014", 72)]
    [DataRow("\u000E\eW\0", 72)]
    [DataRow("\u008E\u0094", 72)]
    [DataRow("\u000F\eE", 42)]
    [DataRow("\u000F\e@", 72)]
    public void HasItsPitches(string codes, int width)
    {
        EpsonPage page = Print($"{codes}|||\n");
        int first = Enumerable.Range(0, 200).First(column => page.HasDot(0, 0, column));
        page.HasDot(0, 0, first + width).Should().BeTrue();
        page.HasDot(0, 0, first + (2 * width)).Should().BeTrue();
        page.HasDot(0, 0, first + (width / 2)).Should().BeFalse();
    }

    /// <summary>
    ///  Wide characters strike each dot twice, side by side; emphasized ones again half a dot to the right, though not
    ///  in elite; double strike half a dot lower.
    /// </summary>
    [TestMethod]
    public void StrikesAsItsModesSay()
    {
        EpsonPage page = Print("\u000E!\n\eE!\eF\n\eG!\eH\n\eE\eB\u0002!\n");
        page.Row(0, 0).Should().Be("........#.#");
        page.Row(Line, 0).Should().Be("....##");
        page.Row(2 * Line, 0).Should().Be("....#");
        page.HasDot((2 * Line) + 1, 0, 24).Should().BeTrue("the second pass is half a dot lower");
        page.HasDot(3 * Line, 0, 20).Should().BeTrue("the line feed makes up for the step");
        page.HasDot(3 * Line, 0, 25).Should().BeFalse("elite isn't emphasized");
    }

    /// <summary>
    ///  A superscript has the odd rows in the first pass and the even ones half a dot lower; a subscript is three pins
    ///  below it, and one that hangs below the line two more.
    /// </summary>
    [TestMethod]
    public void PrintsSmallCharacters()
    {
        const string Bar = "#.#.#.#.#";
        EpsonPage page = Print("\eS\0E\n\eS\u0001E\n\eS\u0001g\n\eS\0g\n");
        page.Character(0, 0)[0].Should().Be(Bar);
        page.Character(0, 0)[3].Should().Be(Bar);
        page.Character(1, 0)[1].Should().Be("#.#.#.#..", "the fourth row is the second pass's second");
        page.Character(Line, 0)[3].Should().Be(Bar);
        page.Character(Line, 0)[6].Should().Be(Bar);
        page.Character(2 * Line, 0)[4].Should().Be(".........");
        page.Character(2 * Line, 0)[5].Should().Be(".#.#.#.#.");
        page.Character(2 * Line, 0)[8].Should().Be("..#.#.#..");
        page.Character(3 * Line, 0)[2].Should().Be(".#.#.#.#.");
    }

    /// <summary>
    ///  <c>ESC S</c> does nothing to wide or emphasized characters, not even strike them twice (figure 5-2). <c>ESC
    ///  T</c> leaves the double strike on, until <c>ESC H</c>.
    /// </summary>
    [TestMethod]
    public void SmallCharactersArentWideOrEmphasized()
    {
        EpsonPage page = Print("\eE\eS\0E\eF\n\u000E\eS\0E\n\eS\0\eTE\eHE\n");
        page.Row(0, 6).Should().Be("##########");
        page.HasDot(1, 6, 0).Should().BeFalse();
        page.Row(Line, 6).Should().NotBeEmpty();
        page.HasDot(Line + 1, 6, 0).Should().BeFalse();
        page.HasDot(2 * Line, 6, 0).Should().BeTrue();
        page.HasDot((2 * Line) + 1, 6, 0).Should().BeTrue();
        page.HasDot((2 * Line) + 1, 6, 72).Should().BeTrue("the paper stays a step further on");
        page.HasDot((2 * Line) + 2, 6, 72).Should().BeFalse();
    }

    /// <summary>
    ///  The underline goes under blanks too, at the ends of a line as well, but not under a tab.
    /// </summary>
    [TestMethod]
    public void Underlines()
    {
        EpsonPage page = Print("\e-\u0001\eb\u0001A \n\e-1A\tB\n");
        page.Row(0, 8).Should().Be(string.Concat(Enumerable.Repeat("#.", 18)).TrimEnd('.'));
        page.Row(Line, 8).Should().StartWith("#.#.#.#.#.#" + new string('.', 97) + "#.").And.HaveLength(119);
    }

    /// <summary>
    ///  Tabs and margins count columns from 1: a line between margins at 10 and 70 has 61 characters, as the Delta's
    ///  manual says. A margin is for the lines after the next carriage return, and stays where it is when the pitch
    ///  changes.
    /// </summary>
    [TestMethod]
    public void CountsColumnsFromOne()
    {
        EpsonPage page = Print("\t!\t!\r\n\eD\u0005\u000F\0\t!\t!\r\n");
        page.HasDot(0, 0, (9 * 72) + 24).Should().BeTrue();
        page.HasDot(0, 0, (19 * 72) + 24).Should().BeTrue();
        page.HasDot(Line, 0, (4 * 72) + 24).Should().BeTrue();
        page.HasDot(Line, 0, (14 * 72) + 24).Should().BeTrue();

        page = Print($"\eM\u000A\eQ\u0046\r{new string('!', 62)}\r\n\u000F!\r\n");
        page.Row(0, 0).Should().StartWith(new string('.', (9 * 12) + 4) + "#").And.HaveLength((69 * 12) + 5);
        page.Row(Line, 0).Should().HaveLength((9 * 12) + 5);
        page.HasDot(2 * Line, 0, (9 * 72) + 14).Should().BeTrue();
    }

    /// <summary>
    ///  A list of tabs ends at the first that isn't further on than the one before it, whatever it is.
    /// </summary>
    [TestMethod]
    public void EndsAListOfTabs()
    {
        EpsonPage page = Print("\eD\u0005\u0003\t!\t!\n");
        page.Row(0, 0).Should().Be(new string('.', (4 * 12) + 4) + "#...........#");
    }

    /// <summary>
    ///  A line has 80, 96 or 136 characters, and the next one starts a line.
    /// </summary>
    /// <param name="codes">What comes before the characters.</param>
    /// <param name="count">How many characters fit.</param>
    /// <param name="width">How wide each is, in 1/720 inch.</param>
    [TestMethod]
    [DataRow("", 80, 72)]
    [DataRow("\eB\u0002", 96, 60)]
    [DataRow("\eB\u0003", 136, 42)]
    [DataRow("\eQ\u0014", 20, 72)]
    [DataRow("\eQ\u00FF", 80, 72)]
    public void FillsLines(string codes, int count, int width)
    {
        EpsonPage page = Print($"{codes}{new string('|', count)}\r\n{new string('|', count + 1)}\n");
        int first = Enumerable.Range(0, 200).First(column => page.HasDot(0, 0, column));
        page.HasDot(0, 0, first + (width * (count - 1))).Should().BeTrue();
        page.HasDot(Line, 0, first + (width * (count - 1))).Should().BeTrue();
        page.HasDot(2 * Line, 0, first).Should().BeTrue();
    }

    /// <summary>
    ///  A backspace goes back by a character, <c>ESC b</c> on by some, and DEL takes back a character that isn't
    ///  printed.
    /// </summary>
    [TestMethod]
    public void MovesTheHead()
    {
        EpsonPage page = Print("!\b\eb\u0002!\nAB\u007F!\u007F\u007F!\n");
        page.Row(0, 0).Should().Be("....#.......................#");
        page.Row(Line, 0).Should().Be("....#");
        Print($"{new string('!', 79)}\eb\u0003!\n").Row(Line, 0).Should().Be(new string('.', 28) + "#", "like blanks");
    }

    /// <summary>
    ///  The line spacings are in 1/72 and 1/144 inch, not in Epson's 1/216. <c>ESC J</c> and <c>ESC a</c> feed once,
    ///  and only <c>ESC a</c> leaves the head where it is.
    /// </summary>
    [TestMethod]
    public void FeedsByItsSpacings()
    {
        EpsonPage page = Print("!\n\e0!\n\e1!\n\eA\u0006!\n\e3\u0064!\n\e2!\eJ\u000A!\ea\u0003!\r\n!\n");
        int[] places = [0, 24, 42, 56, 68, 168];
        foreach (int place in places)
        {
            page.Row(place, 0).Should().Be("....#", $"at {place}");
        }

        page.Row(178, 0).Should().Be("....#");
        page.Row(178 + (3 * Line), 0).Should().Be("................#");
        page.Row(178 + (4 * Line), 0).Should().Be("....#");
    }

    /// <summary>
    ///  A vertical tab goes to a line that counts from 1 (<c>ESC P</c>'s example prints on lines 15 and 30), and after
    ///  the last one to the first on the next page.
    /// </summary>
    [TestMethod]
    public void TabulatesDownThePage()
    {
        EpsonPage page = Print("\v!\v!\n");
        page.Row(5 * Line, 0).Should().Be("....#");
        page.Row(11 * Line, 0).Should().Be("....#");
        page = Print("\eC\u0028\eP\u000F\u001E\0\v1\v2\v!\n");
        page.Character(14 * Line, 0).Should().Equal(Print("1\n").Character(0, 0));
        page.Character(29 * Line, 0).Should().Equal(Print("2\n").Character(0, 0));
        page.Row((40 + 14) * Line, 0).Should().Be("....#");

        // A page too short for any tab is only one page, and a header can be below the first tab, or on it.
        Print("\eC\u0006\eN\u0001\v!\n").Row(6 * Line, 0).Should().Be("....#");
        Print("\eC\u0014\eR\u0008\f\v\v\v!\n").Row((40 + 11) * Line, 0).Should().Be("....#");
        Print("\eC\u0014\eR\u0005\f\v\v\v!\n").Row((40 + 5) * Line, 0).Should().Be("....#");
    }

    /// <summary>
    ///  The manual's page of 64 lines at 8 to the inch: the first an inch down, and 2 inches free at the end. <c>ESC
    ///  O</c> ends both. The lines are 1/8 inch apart though that comes after the page's length, but not when it comes
    ///  after the paper has moved.
    /// </summary>
    [TestMethod]
    public void HasHeadersAndSkips()
    {
        string setup = "\eC\u0058\e0\eR\u0008\eN\u0010\f";
        string lines = string.Concat(Enumerable.Repeat("!\n", 66));
        EpsonPage page = Page($"{setup}{lines}", 1);
        page.Row(7 * 18, 0).Should().BeEmpty();
        page.Row(8 * 18, 0).Should().Be("....#");
        page.Row(71 * 18, 0).Should().Be("....#");
        page.Row(72 * 18, 0).Should().BeEmpty();
        Page($"{setup}{lines}", 2).Row(8 * 18, 0).Should().Be("....#");
        Page($"{setup}\eO\f!\n", 2).Row(0, 0).Should().Be("....#");
        Print("\eC\u000A!\n\e0!\n\f!\n").Row(10 * Line, 0).Should().Be("....#");
    }

    /// <summary>
    ///  Pictures are of 60, 120 and 240 dots to the inch, bit 7 the top pin. <c>ESC y</c> prints every dot.
    /// </summary>
    [TestMethod]
    public void PrintsPictures()
    {
        const string Coarse = "\eK\u0002\0\u0080\u0081\n";
        const string Fine = "\eL\u0002\0\u0080\u0080\n\ey\u0002\0\u0080\u0080\n\ez\u0003\0\u0080\0\u0080\n";
        EpsonPage page = Print($"{Coarse}{Fine}");
        page.Row(0, 0).Should().Be("#.#");
        page.Row(0, 7).Should().Be("..#");
        page.Row(Line, 0).Should().Be("##");
        page.Row(2 * Line, 0).Should().Be("##");
        page.Row(3 * Line, 0).Should().Be("##", "two columns of 1/240 inch are one of 1/120");
    }

    /// <summary>
    ///  Defined characters (chapter 8's paragraph sign) are for the whole line that <c>ESC $</c> comes in, one that
    ///  isn't defined prints nothing, and <c>ESC *</c> 0 copies the printer's own. A drop is two pins.
    /// </summary>
    [TestMethod]
    public void PrintsDefinedCharacters()
    {
        const string Paragraph = "\u0006\u0009\0\u0009\u0076\u0009\0\u007F\0";
        const string Define = $"\e*\u0001@\0{Paragraph}";
        const string DefineLower = $"\e*\u0001&\u0001{Paragraph}";
        EpsonPage page = Print($"{Define}A@\e$\u0001@\nA@\e$\0\n\e*\0{DefineLower}\e$\u0001A&\n");
        page.Character(0, 0).Should().OnlyContain(row => row == ".........");
        GeminiPrinter printer = new(TicksPerSecond, "a test");
        printer.Print(Encoding.Latin1.GetBytes($"{Define}\e$\u0001A@\r"));
        PrintedText[] text = [.. printer.LoadedSheets.SelectMany(sheet => sheet?.Text ?? [])];
        text.Select(entry => (char)entry.Character.Value).Should().Equal(' ', '@');
        page.Character(0, 1)[0].Should().Be(".#.#.#.#.");
        page.Character(0, 1)[1].Should().Be("#...#..#.");
        page.Character(0, 2).Should().Equal(page.Character(0, 1));
        page.Character(Line, 0)[0].Should().Be("...#.#...");
        page.Character(Line, 1)[0].Should().Be("..#.#.#..");
        page.Character(2 * Line, 0)[0].Should().Be("...#.#...");
        page.Character(2 * Line, 1)[2].Should().Be(".#.#.#.#.");
    }

    /// <summary>
    ///  A macro is up to 16 codes to the next <c>RS</c>, which <c>ESC !</c> runs without a number after it, and which
    ///  doesn't run itself. It is still there after <c>ESC @</c>.
    /// </summary>
    [TestMethod]
    public void RunsItsMacro()
    {
        EpsonPage page = Print("\e+!\e!!\n\u001E\e@\e!!\n\e+\u001E\e!!\n\e+0123456789ABCDEFGH\u001E\e!\n");
        page.Row(0, 0).Should().Be("....#...........#");
        page.Row(Line, 0).Should().Be("....#");
        page.Row(2 * Line, 0).Should().Be("....#");
        EpsonPage first = Print("0123456789ABCDEF\n");
        for (int pin = 0; pin < 7; pin++) { page.Row(3 * Line, pin).Should().Be(first.Row(0, pin)); }
    }

    /// <summary>
    ///  After <c>DC3</c> nothing is printed until <c>DC1</c>. <c>ESC =</c> clears the eighth bit, and <c>ESC &gt;</c>,
    ///  which needs a switch, doesn't set it.
    /// </summary>
    [TestMethod]
    public void MindsWhatItIsSent()
    {
        EpsonPage page = Print("!\u0013!!\n\u0011!\n\e=\u00A1\e#\u00A1\n\e>!\n");
        page.Row(0, 0).Should().Be("....#...........#");
        page.Row(Line, 0).Should().Be("....#.......#.#.#");
        page.Row(2 * Line, 0).Should().Be("....#");
    }

    /// <summary>
    ///  A line of 80 characters takes two thirds of a second and a feed a tenth; pictures and <c>ESC U</c> print one
    ///  way, so the head goes back first; and emphasized characters take twice as long.
    /// </summary>
    [TestMethod]
    public void TakesItsTime()
    {
        string line = new('A', 80);
        Time($"{line}\n").Should().BeApproximately(TicksPerSecond * ((8 / 12.0) + 0.1), TicksPerSecond / 50);
        Time($"\eE{line}\n").Should().BeApproximately(TicksPerSecond * ((16 / 12.0) + 0.1), TicksPerSecond / 50);
        Time($"\eU\u0001{line}\n").Should().BeApproximately(TicksPerSecond * ((16 / 12.0) + 0.1), TicksPerSecond / 50);
        Time($"\eK\u00E0\u0001{new string('\u0080', 480)}\n").Should()
            .BeApproximately(TicksPerSecond * ((16 / 12.0) + 0.1), TicksPerSecond / 10);

        static double Time(string text)
        {
            GeminiPrinter printer = new(TicksPerSecond, "a test");
            long ticks = 0;
            foreach (byte value in Encoding.Latin1.GetBytes(text))
            {
                printer.Strobe(value);
                while (printer.Lines != PrinterLines.Selected)
                {
                    printer.Advance(10);
                    ticks += 10;
                }
            }

            return ticks;
        }
    }

    // Prints, and reads the first page.
    private static EpsonPage Print(string text) => Page(text, 0);

    private static EpsonPage Page(string text, int number)
    {
        GeminiPrinter printer = new(TicksPerSecond, "a test") { IsInstant = true };
        printer.Device.Info.Name.Should().Be("Star Gemini-10X");
        foreach (byte value in (byte[])[.. Encoding.Latin1.GetBytes(text), 0x0D, 0x1B, 0x40, 0x0C])
        {
            printer.Strobe(value);
            while (printer.Lines != PrinterLines.Selected)
            {
                printer.Advance(TicksPerSecond / 100);
            }
        }

        printer.Advance(TicksPerSecond);
        printer.Advance(TicksPerSecond);
        return new(PdfPages.Read(printer.Device.TakeContents("PDF"))[number], stepsPerInch: 144);
    }
}
