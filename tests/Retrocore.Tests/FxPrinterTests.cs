// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The FX-80's, JX-80's and FX-850's commands, characters and speeds: what the manuals say of each, by the dots on
///  the pages and by the text of documents.
/// </summary>
[TestClass]
public class FxPrinterTests
{
    private const int TicksPerSecond = 1_000_000;

    // The paper's steps from a line to the next at 6 to the inch.
    private const int Line = 36;

    private const FxPrinterModel Fx80 = FxPrinterModel.Fx80;
    private const FxPrinterModel Jx80 = FxPrinterModel.Jx80;
    private const FxPrinterModel Fx850 = FxPrinterModel.Fx850;

    /// <summary>
    ///  Characters are as the charts of volume 2's appendix A have them, and the other languages' are the ones of table
    ///  6-2 and of the FX-850's chapter 3.
    /// </summary>
    [TestMethod]
    public void PrintsTheChartsCharacters()
    {
        Print(Fx80, "Ag\n").Character(0, 1).Should().Equal(
            ".........",
            ".........",
            ".#.#.#.#.",
            "#......#.",
            "#......#.",
            "#......#.",
            ".#.#.#.#.",
            ".......#.",
            "..#.#.#..");

        const string Codes = "#$@[\\]^`{|}~";
        string[] languages =
        [
            "#$@[\\]^`{|}~", "#$à°ç§^`éùè¨", "#$§ÄÖÜ^`äöüß", "£$@[\\]^`{|}~", "#$@ÆØÅ^`æøå~", "#¤ÉÄÖÅÜéäöåü",
            "#$@°\\é^ùàòèì", "₧$@¡Ñ¿^`¨ñ}~", "#$@[¥]^`{|}~", "#¤ÉÆØÅÜéæøåü", "#$ÉÆØÅÜéæøåü", "#$á¡Ñ¿é`íñóú",
            "#$á¡Ñ¿éüíñóú"
        ];

        for (int language = 0; language < languages.Length; language++)
        {
            string text = $"\eR{(char)language}{Codes}\r\n";
            Text(Fx850, text).Should().Be(languages[language], $"of {language}");
            Text(Fx80, text).Should().Be(language < 9 ? languages[language] : Codes, $"of {language}");
            Text(Jx80, text).Should().Be(language < 11 ? languages[language] : Codes, $"of {language}");
        }
    }

    /// <summary>
    ///  The codes of the control characters print the other languages' where they do nothing else: the lower ones after
    ///  <c>ESC I</c>, and the higher ones, slanted, after <c>ESC 6</c>. Otherwise the higher ones are control codes
    ///  too. <c>ESC t</c> has the higher half of the IBM PC's characters.
    /// </summary>
    [TestMethod]
    public void PrintsTheCodesOfControlCharacters()
    {
        Text(Fx80, "\eI1\u0001\u0002\u0007\u0010\u001F\eI0\u0001!\r\n").Should().Be("èù§¥!");
        Text(Fx80, "\u0080\u0081!\u008D\u008A\e6\u0080\u0081\u008D\u009F\e7\r\n").Should().Be("!\nàèÅ¥");
        Text(Fx850, "\et\u0001\e6\u0080\u009F\u00A0\u00C9\u00CD\u00FE\e7\u00E1\r\n").Should().Be("Çƒá╔═■ß");
        Text(Fx850, "\eI1\u0001\u0015!\et\u0001\u0015!\u00FF\u00A0!\r\n").Should().Be("!§! á!", "it has only that one");
        Text(Fx850, "a\u00FFb\e6\u0088!\r\n").Should().Be("a b!", "128 to 159 are control codes with italics");
        Text(Fx80, "\et\u0001\u00C1\r\n").Should().Be("A", "the FX-80 doesn't have the command");
    }

    /// <summary>
    ///  Every character has its dots in each typeface, none of them next to another that the same pin strikes in the
    ///  same pass, and the fonts have them all.
    /// </summary>
    [TestMethod]
    public void HasAllCharactersInEachTypeface()
    {
        char[] symbols =
        [
            .. Enumerable.Range(0, 128).Select(code => FxFont.Symbol(code, language: 0)), .. FxFont.ExtendedGraphics
        ];

        foreach (FxTypeface typeface in Enum.GetValues<FxTypeface>())
        {
            foreach (char symbol in symbols.Distinct())
            {
                foreach (bool isItalic in (bool[])[false, true])
                {
                    EpsonCharacter character = FxFont.Get(symbol, isItalic, typeface, isFx850: true);
                    character.IsBlank.Should().Be(symbol == ' ', $"of {symbol} in {typeface}");
                    (character.SecondColumns.Length != 0).Should().Be(typeface != FxTypeface.Draft);
                    character.Width.Should().BeInRange(5, 12);
                    IsApart(character.Columns).Should().BeTrue($"{symbol} in {typeface}");
                    IsApart(character.SecondColumns).Should().BeTrue($"{symbol} in {typeface}");
                }
            }
        }

        FxPrinter.Fonts(Fx850).Select(font => font.Family).Should().Equal(
            "FX-850 Draft 12pt",
            "FX-850 Draft Prop 12pt",
            "FX-850 Roman 12pt",
            "FX-850 Roman Prop 12pt",
            "FX-850 Sans Serif 12pt",
            "FX-850 Sans Serif Prop 12pt");

        // The older ones have only the draft, without the lines and signs of the FX-850's second table.
        PrinterFont draft = FxPrinter.Fonts(Fx80)[0];
        FxPrinter.Fonts(Fx80).Select(font => font.Family).Should().Equal("FX-80 12pt", "FX-80 Prop 12pt");
        FxPrinter.Fonts(FxPrinterModel.Jx80)[0].Family.Should().Be("JX-80 12pt");
        draft.Upright.Select(glyph => (char)glyph.Character.Value).Should().BeEquivalentTo(
            Enumerable.Range(0, 0x7F).Select(code => FxFont.Symbol(code, language: 0)).Distinct());

        foreach (PrinterFont font in FxPrinter.Fonts(Fx850))
        {
            font.Upright.Select(glyph => (char)glyph.Character.Value).Should().BeEquivalentTo(
                symbols.Where(symbol => symbol != FxFont.SlashedZero).Distinct());

            font.ToTrueType(isBold: false, isItalic: true).Length.Should().BeGreaterThan(10_000);
        }

        static bool IsApart(ushort[] columns) =>
            !columns.Zip(columns.Skip(1)).Any(pair => (pair.First & pair.Second) != 0);
    }

    /// <summary>
    ///  The first of elite, proportional, emphasized and compressed sets the FX-80's pitch (figure 4-3), and the FX-850
    ///  can have elite compressed. Expanded doubles them all.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <param name="codes">What comes before the characters.</param>
    /// <param name="width">How wide each is, in 1/720 inch.</param>
    [TestMethod]
    [DataRow(Fx80, "", 72)]
    [DataRow(Fx80, "\eM", 60)]
    [DataRow(Fx80, "\eM\eP", 72)]
    [DataRow(Fx80, "\u000F", 42)]
    [DataRow(Fx80, "\u000F\u0012", 72)]
    [DataRow(Fx80, "\eM\u000F", 60)]
    [DataRow(Fx80, "\eM\eE", 60)]
    [DataRow(Fx80, "\eM\ep1", 60)]
    [DataRow(Fx80, "\u000F\eE", 72)]
    [DataRow(Fx80, "\ep1", 30)]
    [DataRow(Fx80, "\ep\u0001\u000F", 30)]
    [DataRow(Fx80, "\ep1\ep0", 72)]
    [DataRow(Fx80, "\u000E", 144)]
    [DataRow(Fx80, "\eM\eW1", 120)]
    [DataRow(Fx80, "\u000E\eW0", 72)]
    [DataRow(Fx80, "\e!\u0001", 60)]
    [DataRow(Fx80, "\e!\u0004", 42)]
    [DataRow(Fx80, "\e!\u0002", 72)]
    [DataRow(Fx80, "\e!\u0024\e!\0", 72)]
    [DataRow(Fx850, "\eM\u000F", 36)]
    [DataRow(Fx850, "\eM\e\u000F", 36)]
    [DataRow(Fx850, "\u000F\eE", 42)]
    [DataRow(Fx850, "\eM\ep1", 30)]
    [DataRow(Fx850, "\e!\u0002", 30)]
    [DataRow(Fx850, "\e \u0006", 108)]
    [DataRow(Fx850, "\ex1\eM", 60)]
    [DataRow(Fx850, "\u000F\ew1", 72)]
    public void HasItsPitches(FxPrinterModel model, string codes, int width)
    {
        // The FX-850's bar is broken in the middle, which is there when it is twice as high.
        char bar = codes.Contains('w', StringComparison.Ordinal) ? 'l' : '|';
        EpsonPage page = Print(model, $"\n{codes}{new string(bar, 3)}\n");
        int first = Enumerable.Range(0, 200).First(column => page.HasDot(Line, 2, column));
        page.HasDot(Line, 2, first + width).Should().BeTrue();
        page.HasDot(Line, 2, first + (2 * width)).Should().BeTrue();
        page.HasDot(Line, 2, first + (width / 2)).Should().BeFalse();
    }

    /// <summary>
    ///  Characters can be struck twice, 1/216 inch lower, and are emphasized half a dot to the right. The paper is back
    ///  on the line afterwards. Elite ones aren't emphasized on the FX-80, and proportional ones always are, once.
    /// </summary>
    [TestMethod]
    public void StrikesAsItsModesSay()
    {
        EpsonPage page = Print(Fx80, "\eG!\eH!\n\eE!\eF\n\eM\eE!\eF\eP\n\eG\ep1!\n");
        page.Row(0, 0).Should().Be("....#...........#");
        page.Row(1, 0).Should().Be("....#");
        page.Row(Line, 0).Should().Be("....##");
        page.HasDot(2 * Line, 0, 20).Should().BeTrue();
        page.HasDot(2 * Line, 0, 25).Should().BeFalse();
        page.Row(3 * Line, 0).Should().Be("##", "a proportional character starts with its dots");
        page.Row((3 * Line) + 1, 0).Should().BeEmpty();
        Print(Fx850, "\ep1!\n").Row(0, 0).Should().Be("#");
    }

    /// <summary>
    ///  Superscripts are on pins 1 to 5 and subscripts on 5 to 9, in two passes, in the expanded and emphasized modes
    ///  too, but not proportional on the FX-80.
    /// </summary>
    [TestMethod]
    public void PrintsSmallCharacters()
    {
        EpsonPage page = Print(Fx80, "\eS0E\eS\u0001E\eTE\n\eS0\u000EE\n\eS0\ep1E\ep0\n");
        const string Bar = "#.#.#.#.#";
        page.Character(0, 0)[3].Should().Be(Bar);
        page.Character(0, 0)[4].Should().Be(".........");
        page.Character(0, 1)[7].Should().Be(Bar);
        page.Character(0, 2)[6].Should().Be(Bar);
        page.Row(Line, 3).Should().Be(string.Concat(Enumerable.Repeat("#.#.", 4)) + "#.#");
        page.Row(2 * Line, 6).Should().NotBeEmpty();
    }

    /// <summary>
    ///  The underline has blanks too, those at the ends of the line, but not the way to a tab. The FX-80's is a dot
    ///  lower than its head reaches.
    /// </summary>
    [TestMethod]
    public void Underlines()
    {
        const string Text = "\e-1 A \t \e-0B\n";
        string start = string.Concat(Enumerable.Repeat("#.", 18));
        string underline = $"{start}{new string('.', 60)}#.#.#.#.#.#";

        EpsonPage page = Print(Fx80, Text);
        page.Row(3, 8).Should().Be(underline);
        page.Row(0, 8).Should().BeEmpty();
        page.Row(0, 6).Should().EndWith("#");
        Print(Fx850, Text).Row(0, 8).Should().Be(underline);
    }

    /// <summary>
    ///  Near letter quality has twice as many columns, in two passes, with serifs or without. It isn't struck twice
    ///  more, and what it has no form for is the draft's.
    /// </summary>
    [TestMethod]
    public void PrintsNearLetterQuality()
    {
        EpsonPage page = Print(Fx850, "\ex1l\n\ek1l\n\eGl\eH\n\et\u0001\u00CD\n\ex0l\n");

        // Half dots are 6 of the page's columns, and these are 3 wide.
        Columns(0, 3).Should().Equal(12);
        Columns(1, 3).Should().Equal(12);
        Columns(Line, 3).Should().Equal(8);
        Columns(Line + 1, 3).Should().Equal(8);
        Columns(2 * Line, 3).Should().Equal(8);
        Columns((2 * Line) + 2, 3).Should().BeEmpty();
        Columns(3 * Line, 4).Should().Equal(Enumerable.Range(0, 23));
        Columns((3 * Line) + 1, 4).Should().Equal(Enumerable.Range(1, 21));
        page.Row(4 * Line, 3).Should().Be("....#");
        Print(Fx80, "\ex1l\n").Row(0, 3).Should().Be("....#..........#", "the FX-80 prints the 1");

        int[] Columns(int steps, int pin) =>
            [.. Enumerable.Range(0, 24).Where(column => page.HasDot(steps, pin, 3 * column))];
    }

    /// <summary>
    ///  Characters twice as high have each row twice, upward from where the others stand, and are never small.
    /// </summary>
    [TestMethod]
    public void PrintsTallCharacters()
    {
        EpsonPage page = Print(Fx850, "\n\ew1\eS0l\ew0\eTl\n");
        const int Rise = Line - 21;
        Print(Fx850, "\ew1l\nl\n").HasDot(Rise - Line, 0, 24).Should().BeFalse("nothing is above the first line");
        Print(Fx850, $"\eC\u0002\ew1{new string('\n', 2)}l\n").HasDot((2 * Line) - 21, 0, 24).Should().BeTrue("a later page has");
        Enumerable.Range(0, 14).Should().OnlyContain(row => page.HasDot(Rise + (3 * row), 0, 24));
        page.HasDot(Rise - 3, 0, 24).Should().BeFalse();
        page.HasDot(Rise + 42, 0, 24).Should().BeFalse();
        page.Character(Line, 1)[6].Should().Be("..#.#.#..");
    }

    /// <summary>
    ///  Lines and blocks reach those of the next line, as superscripts and subscripts too.
    /// </summary>
    /// <param name="codes">What comes before the line.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow("\ex1")]
    [DataRow("\eS0")]
    [DataRow("\ex1\eS1")]
    public void LinesReachTheNextLine(string codes)
    {
        EpsonPage page = Print(Fx850, $"\et\u0001{codes}\u00B3\n");
        Enumerable.Range(0, 12).Should().OnlyContain(row => page.HasDot(3 * row, 0, 24));
    }

    /// <summary>
    ///  A line ends at the right margin and starts at the left one, which count columns of the pitch they are set in.
    ///  Both lose what is gathered and set the tabs to every 8 columns; ones that are too close are passed over.
    /// </summary>
    [TestMethod]
    public void HasMargins()
    {
        Text(Fx80, $"lost\eQ\u0014{new string('a', 21)}\r\n").Should().Be($"{new string('a', 20)}\na");
        EpsonPage page = Print(Fx80, "\el\u0005!\t!\n\eM\el\u000A!\n\eP\eQ\u000B!\n\el\u004F!\n");
        page.Row(0, 0).Should().Be(new string('.', 64) + "#" + new string('.', 95) + "#");
        page.HasDot(Line, 0, 600 + 20).Should().BeTrue();
        page.HasDot(2 * Line, 0, 600 + 24).Should().BeTrue("two columns apart are too few from 10 elite ones");
        page.HasDot(3 * Line, 0, 600 + 24).Should().BeTrue();

        // Margins that can't be are left out, and pictures end at the right one.
        Text(Fx80, $"\u000F\eQ\u0001{new string('x', 133)}\r\n").Should().Be($"{new string('x', 132)}\nx");
        string picture = $"\eQ\u0002\eK\u0050\0{new string('\u0080', 80)}\n";
        Print(Fx850, picture).Row(0, 0).Should().HaveLength(23);
    }

    /// <summary>
    ///  The FX-80 has 132 compressed characters in a line until a margin has it take 137; the FX-850 has 137, and 160
    ///  with elite.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <param name="codes">What comes before the characters.</param>
    /// <param name="count">How many characters fit.</param>
    [TestMethod]
    [DataRow(Fx80, "", 80)]
    [DataRow(Fx80, "\eM", 96)]
    [DataRow(Fx80, "\u000F", 132)]
    [DataRow(Fx80, "\u000F\eQ\u0089", 137)]
    [DataRow(Fx850, "\u000F", 137)]
    [DataRow(Fx850, "\u000F\eM", 160)]
    public void FillsLines(FxPrinterModel model, string codes, int count) =>
        Text(model, $"{codes}{new string('x', count + 1)}\r\n").Should().Be($"{new string('x', count)}\nx");

    /// <summary>
    ///  Horizontal tabs stay where they are when the pitch changes. A list of them ends with a number that isn't
    ///  greater.
    /// </summary>
    [TestMethod]
    public void Tabulates()
    {
        EpsonPage page = Print(Fx80, "\t!\eM\t!\eP\n\eD\u0004\u0008\u0008\t!\eM\t!\t!\n");
        page.HasDot(0, 0, (72 * 8) + 24).Should().BeTrue();
        page.HasDot(0, 0, (72 * 16) + 20).Should().BeTrue();
        page.HasDot(Line, 0, (72 * 4) + 24).Should().BeTrue();
        page.HasDot(Line, 0, (72 * 8) + 20).Should().BeTrue();
        page.HasDot(Line, 0, (72 * 8) + 60 + 20).Should().BeTrue("there is no third tab");
        Print(Fx80, "\eW1\t\eW0!\n").HasDot(0, 0, (72 * 16) + 24).Should().BeTrue("the printer's own change in double width");
    }

    /// <summary>
    ///  Vertical tabs are places on the page, in eight channels. Past the last one a tab goes to the next page. The
    ///  FX-80 has some to start with, and with none in the channel stays on the line, where the FX-850 feeds one.
    /// </summary>
    [TestMethod]
    public void TabulatesVertically()
    {
        EpsonPage page = Print(
            Fx80,
            "!\v!\r\eB\u0004\u0008\0\eb\u0002\u0006\0\v!\e/\u0002\e0\v!\e2\e/\u0003\v!\eC\u000A\e/\0\v\v\v!\n");

        int[] lines = [0, 2, 4, 6];
        foreach (int line in lines)
        {
            page.HasDot(line * Line, 0, 24).Should().BeTrue($"on line {line}");
        }

        page.HasDot(16 * Line, 0, 24).Should().BeTrue("a page of ten lines started on line 6");
        Print(Fx850, "!\v!\n").HasDot(Line, 0, 24).Should().BeTrue("the FX-850 has no tabs of its own");
        Print(Fx80, "!\v!\n").HasDot(2 * Line, 0, 24).Should().BeTrue("the FX-80 has one at every other line");
        Print(Fx80, "\eB\0!\v!\n").HasDot(Line, 0, 24).Should().BeFalse("none are left");
    }

    /// <summary>
    ///  The FX-80 turns the paper back, without going back to the left.
    /// </summary>
    [TestMethod]
    public void FeedsBack()
    {
        EpsonPage page = Print(Fx80, "\n!\ej\u0024!\eJ\u0014!\n");
        page.Row(Line, 0).Should().Be("....#");
        page.Row(0, 0).Should().Be("................#");
        page.Row(20, 0).Should().Be("............................#");
    }

    /// <summary>
    ///  Volume 1's letters of chapter 15, printed where the programs do, in seven bits: the lower eight pins. Codes
    ///  that aren't defined are blanks, <c>ESC :</c> brings the printer's own back, and <c>ESC @</c> clears them.
    /// </summary>
    [TestMethod]
    public void PrintsCharactersThatProgramsMake()
    {
        string letter = $"\u000B{Latin([62, 65, 8, 65, 8, 65, 28, 65, 34, 0, 0])}";
        EpsonPage page = Print(Fx80, $"\e&\0EE{letter}\e%\u0001\0EPE\n\e:\0\0\0PE\n\e&\0EE{letter}E\e%\0\0E\n\e@E\n");
        string[] made =
        [
            ".........",
            ".........",
            ".#.#.#.#.",
            "#.......#",
            "#.....#..",
            "#.#.#.#..",
            "#.....#..",
            "#.......#",
            ".#.#.#.#."
        ];

        page.Character(0, 0).Should().Equal(made);
        page.Character(0, 1).Should().OnlyContain(row => row == ".........");
        page.Character(0, 2).Should().Equal(made);
        string[] own = page.Character(Line, 1);
        own[0].Should().Be("#.#.#.#.#");
        page.Character(Line, 0)[3].Should().Be("#.#.#.#..");
        page.Character(2 * Line, 0).Should().Equal(made);
        page.Character(2 * Line, 1).Should().Equal(own);
        page.Character(3 * Line, 0).Should().Equal(own);

        // The attribute 137 is the columns 0 to 9 of the head's top pins, and the FX-850 takes one number after %.
        page = Print(Fx850, $"\e&\0EE\u0089{letter[1..]}\e%\u0001\ep1EE\n\ex1E\n");
        page.Row(0, 1).Should().Be(".#.#.#.#...#.#.#.#");
        page.Row(Line, 1).Should().Be(".#.#.#.#");
        page.Row(Line + 1, 1).Should().Be(".#.#.#.#");

        // The FX-850 keeps them when it is initialized. ESC > sets the highest bit of their codes, and
        // on the FX-80 of their dots.
        string narrow = $"\e&\0EE\u000B{new string('\0', 11)}\e#\e%\u0001\0";
        Print(Fx850, $"\e>{narrow}\u00C5\n").Row(0, 0).Should().BeEmpty();
        Print(Fx80, $"\e>{narrow}\u00C5\n").Row(0, 0).Should().Be("#.#.#.#.#.#");
        Print(Fx850, $"\e&\0EE{letter}\e@\e%\u0001E\n").Character(0, 0).Should().Equal(made);

        // On the FX-80 another language's character is where the USA has the code from 0 to 31: the Spanish ¿ at 8.
        page = Print(Fx80, $"\e&\0\u0008\u0008{letter}\eR\u0007\e%\u0001\0]\eR\0]\n");
        page.Character(0, 0).Should().Equal(made);
        page.Character(0, 1).Should().OnlyContain(row => row == ".........");

        // ESC 4 slants a program's characters, and those that were copied are the printer's own.
        page = Print(Fx80, $"\e:\0\0\0\e&\0EE{letter}\e%\u0001\0\e4EP\e%\0\0P\n");
        page.Row(0, 2).Should().StartWith("...#.#.#.#");
        page.Character(0, 1).Should().Equal(page.Character(0, 2));
        page = Print(Fx850, "\e:\0\u0001\0\ex1\e%\u0001A\e%\0\ek1A\ek0A\n");
        page.Character(0, 0).Should().Equal(page.Character(0, 1)).And.NotEqual(page.Character(0, 2));

        // Of a proportional one the columns from its start to its end are printed. Dots side by side both are in near
        // letter quality.
        string full = new('\u0080', 11);
        page = Print(Fx80, $"\e&\0EE\u00A6{full}\e%\u0001\0E\n\ep1E\n");
        page.Row(0, 0).Should().Be("#.#.#.#.#.#");
        page.Row(Line, 0).Should().Be("######", "from 2 to 6, and emphasized");
        Print(Fx850, $"\e&\0EE\u008B{full}\e%\u0001\ex1E\n").Row(0, 0).Should().Be(new string('#', 11));
    }

    /// <summary>
    ///  The densities of <c>ESC *</c> (table 11-1), which <c>ESC ?</c> gives the older commands; two dots side by side
    ///  aren't both printed at the faster double density and at the quadruple one.
    /// </summary>
    [TestMethod]
    public void PrintsPictures()
    {
        int[] steps = [12, 6, 6, 3, 9, 10, 8, 5];
        for (int density = 0; density < steps.Length; density++)
        {
            foreach (FxPrinterModel model in (FxPrinterModel[])[Fx80, Fx850])
            {
                EpsonPage page = Print(model, $"\e*{(char)density}\u0003\0\u0080\u0080\u0080\n");
                bool isApart = density is 2 or 3;
                bool isThere = density < 7 || model == Fx850;
                page.HasDot(0, 0, 0).Should().Be(isThere);
                page.HasDot(0, 0, 2 * steps[density]).Should().Be(isThere, $"of density {density}");
                if (density is 0 or 4 or 5) { page.HasDot(0, 0, steps[density]).Should().BeTrue(); }
                if (isApart)
                {
                    Print(model, $"\e*{(char)density}\u0002\0\u0080\u0080\n").HasDot(0, 0, steps[density]).Should().BeFalse();
                }
            }
        }

        EpsonPage nine = Print(Fx80, "\e^\0\u0002\0\u0080\u007F\u0001\u0080!\n\e?K\u0001\eK\u0003\0\u0080\0\u0001!\n");
        nine.Row(0, 0).Should().Be("#.......#");
        nine.Row(0, 7).Should().Be("..#");
        nine.Row(0, 8).Should().Be("..#");
        nine.Row(Line, 0).Should().Be("#......#");
        nine.Row(Line, 7).Should().Be("..#");
        Print(Fx850, "\e^\0\u0001\0\0\u0001!\n").Row(0, 8).Should().StartWith("#");
        Print(Fx80, "\e*\u0009\u0002\0AB!\n").Row(0, 0).Should().Be("....#", "no density takes its columns too");
    }

    /// <summary>
    ///  The FX-850's lines can be in the middle, at the right or at both margins, with a word that doesn't fit on the
    ///  next one. The last one of a paragraph stays as it is when it is short.
    /// </summary>
    [TestMethod]
    public void Justifies()
    {
        EpsonPage page = Print(Fx850, "\eQ\u0014\ea1| |\n\ea2|  \n\ea3|| || || || || || || ||\n|\n");
        Characters(0).Should().Equal(8.5, 10.5);
        Characters(1).Should().Equal(19);
        Characters(2).Should().Equal(0, 1, 3, 4, 6, 7, 9, 10, 12, 13, 15, 16, 18, 19);
        Characters(3).Should().Equal(0, 1);
        Characters(4).Should().Equal(0);

        // One less has the seventh go to the next line, and the others apart.
        page = Print(Fx850, "\eQ\u0013\ea3|| || || || || || ||\n");
        Characters(0).Should().Equal(0, 1, 3.4, 4.4, 6.8, 7.8, 10.2, 11.2, 13.6, 14.6, 17, 18);
        Characters(1).Should().Equal(0, 1);
        page = Print(Fx850, "\eQ\u0014\ea1|||\b\b\b!\n");
        Characters(0).Should().Equal(8.5, 9.5, 10.5);

        double[] Characters(int line) =>
        [
            .. Enumerable.Range(0, 1440).Where(column => page.HasDot(line * Line, 2, column + 24))
                .Select(column => Math.Round(column / 72d, 1))
        ];
    }

    /// <summary>
    ///  <c>ESC $</c> goes to a place from the left margin in 1/60 inch, and <c>ESC \</c> by some of 1/120 inch either
    ///  way, but not out of the margins.
    /// </summary>
    [TestMethod]
    public void GoesToPlaces()
    {
        EpsonPage page = Print(Fx850, "\el\u0002\e$\u003C\0!\e\\\u00E8\u00FF!\e\\\0\u00F0!\e$\0\u0008!\n");
        page.HasDot(0, 0, 144 + 720 + 24).Should().BeTrue();
        page.HasDot(0, 0, 144 + 720 - 72 + 24).Should().BeTrue();
        page.HasDot(0, 0, 144 + 720 + 72 + 24).Should().BeTrue("the last two were past the margins");
    }

    /// <summary>
    ///  Characters can be taken back, one or the line; the printer can be told to pass over what comes until
    ///  <c>DC1</c>; a backspace goes back by a character of the pitch.
    /// </summary>
    [TestMethod]
    public void TakesCharactersBack()
    {
        Text(Fx80, "ab\u007Fc\u0018d\u0013lost\r\n\u0011e\r\n").Should().Be("de");
        EpsonPage page = Print(Fx80, "0\b/\u000Fx\b\b\b\b!\n");
        page.Character(0, 0)[3].Should().Contain("#");
        page.HasDot(0, 0, 14).Should().BeTrue("the head doesn't go past the margin");
        Text(Fx80, "\e>a\u0013b\u0011\e#c\r\n").Should().Be("ac");
        Print(Fx80, "\t!\e4a\u0018\e5!\n").Row(0, 0).Should().EndWith("#...........#", "ESC 4 prints what is there");
        Print(Fx850, "\t!\e4a\u0018\e5!\n").Row(0, 0).Should().Be("....#", "ESC/P goes to the margin");
        Print(Fx80, "a\e<!\n").HasDot(0, 0, 24).Should().BeTrue("ESC < goes back to the margin");
    }

    /// <summary>
    ///  Double width doubles the space between characters too, and <c>ESC !</c> ends the one that is for a line.
    ///  <c>ESC C</c> ends the skip over the perforation.
    /// </summary>
    [TestMethod]
    public void EndsModesWithOthers()
    {
        Print(Fx850, "\e \u0006\eW1 !\n").HasDot(0, 0, (2 * (72 + 36)) + 48).Should().BeTrue();
        Print(Fx80, "\u000E\e!\0 !\n").HasDot(0, 0, 72 + 24).Should().BeTrue();
        string lines = $"\eN\u0005\eC\u000A{new string('\n', 6)}!\n";
        Print(Fx80, lines).HasDot(6 * Line, 0, 24).Should().BeTrue();

        // What a command doesn't take changes nothing: here lines 5 to 9 of 10 stay blank, by line feeds and tabs.
        lines = $"\eC\u000A\eN\u0005\eN\u000A\eC\0\0{new string('\n', 5)}!\n";
        Print(Fx80, lines).HasDot(10 * Line, 0, 24).Should().BeTrue();
        Print(Fx850, "\eB\u0006\0\eC\u000A\eN\u0005\v!\n").HasDot(10 * Line, 0, 24).Should().BeTrue();
        Print(Fx80, "\eA\u0064\n!\n").HasDot(85 * 3, 0, 24).Should().BeTrue("85/72 inch is the most");
        Print(Fx80, "\e>\eD\0\e#!\t!\n").Row(0, 0).Should().Be("....#...........#", "128 ends the tabs");
        Print(Fx850, "\e\\\u003C\0\e-1\e\\\u003C\0\n").Row(0, 8).Should().StartWith(new string('.', 60) + "#.#");
        Text(Fx850, "\e-1Name:\e\\\u0078\0x\u007F\u007Fy\r\n").Should().Be("Name:          y");
    }

    /// <summary>
    ///  The speeds: 160 characters a second and 150 ms a line for the FX-80; 220, or 45 of near letter quality, and 53
    ///  ms for the FX-850.
    /// </summary>
    [TestMethod]
    public void PrintsAtItsSpeed()
    {
        string line = new('A', 80);
        Time(Fx80, line + "\r").Should().BeInRange(0.51, 0.53);
        Time(Fx80, line + "\r\n").Should().BeInRange(0.66, 0.68);
        Time(Fx80, $"\eE{line}\r").Should().BeInRange(1.01, 1.03);
        Time(Fx80, $"\eG{line}\r").Should().BeInRange(1.01, 1.04);
        Time(Fx80, $"\es1{line}\r").Should().BeInRange(1.01, 1.03);
        Time(Fx80, $"\e-1{new string(' ', 80)}\r").Should().BeInRange(1.01, 1.05, "the underline has its own pass");
        Time(Jx80, line + "\r").Should().BeInRange(0.51, 0.53);
        Time(Jx80, $"\er\u0004{line}\r").Should().BeInRange(0.51, 0.53);
        Time(Jx80, $"\er\u0006{line}\r").Should().BeInRange(1.01, 1.03, "green is yellow and cyan");
        Time(Jx80, $"{line[40..]}\er\u0003{line[40..]}\r").Should().BeInRange(1.52, 1.54);
        Time(Jx80, $"\er\u0003{line[40..]}\er\u0001{line[40..]}\r").Should().BeInRange(1.01, 1.03, "magenta is in both");
        Time(Jx80, $"{line[1..]}\er\u0001 \r").Should().BeInRange(0.51, 0.53, "a blank has no ink");
        Time(Fx850, line + "\r").Should().BeInRange(0.37, 0.39);
        Time(Fx850, line + "\r\n").Should().BeInRange(0.42, 0.45);
        Time(Fx850, $"\ex1{line}\r").Should().BeInRange(1.78, 1.82);
        string picture = new('\u0080', 480);
        Time(Fx80, $"\eK\u00E0\u0001{picture}\r").Should().BeInRange(0.61, 0.63);
        Time(Fx80, $"\eL\u00E0\u0001{picture}\r").Should().BeInRange(0.61, 0.63);
        Time(Fx80, $"\e*\u0005\u00E0\u0001{picture}\r").Should().BeInRange(0.67, 0.69);

        static double Time(FxPrinterModel model, string text)
        {
            FxPrinter printer = new(model, TicksPerSecond, "a test");
            long ticks = 0;
            foreach (byte value in Encoding.Latin1.GetBytes(text))
            {
                printer.Strobe(value);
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
    ///  The JX-80's <c>ESC r</c> has the quick reference card's seven colors, each one of the ribbon's four inks or two
    ///  of them, for text and pictures, until another or the reset. An unknown one changes nothing.
    /// </summary>
    [TestMethod]
    public void RibbonHasFourInks()
    {
        PrinterInk[] inks =
        [
            PrinterInk.Black,
            PrinterInk.Magenta,
            PrinterInk.Cyan,
            PrinterInk.Magenta | PrinterInk.Cyan,
            PrinterInk.Yellow,
            PrinterInk.Yellow | PrinterInk.Magenta,
            PrinterInk.Yellow | PrinterInk.Cyan
        ];

        string colors = string.Concat(Enumerable.Range(0, 7).Select(color => $"\er{(char)color}A"));
        PrintedSheet sheet = Sheet(Jx80, $"{colors}\er\u0007A\n\e@A\n");
        sheet.Text.Select(text => text.Ink).Should().Equal([.. inks, inks[6], inks[0]]);

        // Each kind of dots is in its color, and the lightest ink is on the paper first.
        sheet = Sheet(Jx80, "\eK\u0001\0\u0001\er\u0005\eK\u0001\0\u0001\n");
        sheet.Strikes.Select(strike => (strike.Ink, strike.IsPicture)).Should().Equal((inks[5], true), (inks[0], true));
        foreach (string styles in (string[])["\e-1", "\eS0", "\eG", "\eE\eW1"])
        {
            sheet = Sheet(Jx80, $"\er\u0003{styles}A\n");
            sheet.Strikes.Should().NotBeEmpty().And.OnlyContain(strike => strike.Ink == inks[3]);
        }

        // What is printed over something else mixes with it.
        sheet = Sheet(Jx80, "\er\u0004\eK\u0001\0\u0080\r\er\u0002\eK\u0001\0\u0080\n");
        PaperFormat format = sheet.Format;
        byte[] dots = sheet.DrawInks();
        int place = ((sheet.Strikes.First().Row + 2) * ((format.Width + 1) / 2)) + ((format.LeftEdge + 2) / 2);
        dots[place].Should().Be(0x55, "yellow and cyan are green");
    }

    /// <summary>
    ///  Only the JX-80 has colors. The files of what it prints have them.
    /// </summary>
    [TestMethod]
    public void DocumentsHaveTheColors()
    {
        const string Colored = "Black \er\u0005orange\er\0\r\n";
        Sheet(Jx80, "\er\0Black\n").HasColor.Should().BeFalse();
        Sheet(Fx80, Colored).HasColor.Should().BeFalse();
        Sheet(Fx850, Colored).HasColor.Should().BeFalse();
        Text(Jx80, Colored).Should().Be("Black orange");
        Latin(Convert("pdf")).Should().Contain("/Indexed /DeviceRGB");
        WordText.Part(Convert("docx"), "word/document.xml").Should().MatchRegex("<w:color [^>]*/>.*orange");

        static byte[] Convert(string format) => PrinterJob.Convert(
            Encoding.Latin1.GetBytes(Colored),
            format,
            FxPrinter.Fonts(Fx850),
            keepsLines: false,
            takeSheet => FxPrinter.Create(Jx80, feedsAfterReturn: false, takeSheet));
    }

    /// <summary>
    ///  Word documents have each typeface that is used, embedded, the one that most of the text is in as their own;
    ///  characters twice as high are of twice the size.
    /// </summary>
    [TestMethod]
    public void WordDocumentsHaveTheTypefaces()
    {
        byte[] document = PrinterJob.Convert(
            Encoding.Latin1.GetBytes("\ex1Quality text\r\n\n\ek1\ep1Other\ep0\r\n\n\ew1Tall\ew0\r\n\n\ex0draft\r\n"),
            "docx",
            FxPrinter.Fonts(Fx850),
            keepsLines: false,
            takeSheet => FxPrinter.Create(Fx850, feedsAfterReturn: false, takeSheet));

        WordText.Part(document, "word/styles.xml").Should().Contain("w:ascii=\"FX-850 Roman 12pt\"");
        string text = WordText.Part(document, "word/document.xml");
        text.Should().Contain("w:ascii=\"FX-850 Sans Serif Prop 12pt\"").And.Contain("w:ascii=\"FX-850 Draft 12pt\"");
        text.Should().MatchRegex("<w:w w:val=\"50\" /><w:sz w:val=\"48\" />.*Tall");
        string fonts = WordText.Part(document, "word/fontTable.xml");
        fonts.Split("<w:embedRegular").Should().HaveCount(5);

        // Twice as high, one after a blank line and one at a page's top have the space above that they reach into, a
        // line of 24 points. A flowing line's height is in 240ths of its characters'.
        TallLine(keepsLines: true).Split("w:before=\"0\" w:after=\"0\" w:line=\"480\" w:lineRule=\"exact\"").Should().HaveCount(3);
        TallLine(keepsLines: false).Should().MatchRegex("w:before=\"0\" w:after=\"0\" w:line=\"240\" w:lineRule=\"auto\" /><[^T]*Tall<");

        static string TallLine(bool keepsLines) => WordText.Part(
            PrinterJob.Convert(
                Encoding.Latin1.GetBytes("Text\r\n\n\ew1Tall\r\n\fTall\r\n"),
                "docx",
                FxPrinter.Fonts(Fx850),
                keepsLines,
                takeSheet => FxPrinter.Create(Fx850, feedsAfterReturn: false, takeSheet)),
            "word/document.xml");
    }

    private static string Latin(byte[] bytes) => Encoding.Latin1.GetString(bytes);

    // The page's text without the blank lines at its end.
    private static string Text(FxPrinterModel model, string text)
    {
        byte[] document = PrinterJob.Convert(
            Encoding.Latin1.GetBytes(text),
            "txt",
            FxPrinter.Fonts(model),
            keepsLines: false,
            takeSheet => FxPrinter.Create(model, feedsAfterReturn: false, takeSheet));

        return Encoding.UTF8.GetString(document).TrimStart('\uFEFF').ReplaceLineEndings("\n").TrimEnd('\n', '\f');
    }

    private static PrintedSheet Sheet(FxPrinterModel model, string text)
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = FxPrinter.Create(model, feedsAfterReturn: false, sheets.Add);
        printer.Print(Encoding.Latin1.GetBytes(text));
        printer.TakePaper();
        return sheets.Should().ContainSingle().Which;
    }

    private static EpsonPage Print(FxPrinterModel model, string text)
    {
        FxPrinter printer = new(model, TicksPerSecond, "a test") { IsInstant = true };
        foreach (byte value in (byte[])[.. Encoding.Latin1.GetBytes(text), 0x0D, 0x1B, (byte)'@', 0x0C])
        {
            printer.Strobe(value);
            while (printer.Lines != PrinterLines.Selected)
            {
                printer.Advance(TicksPerSecond / 1000);
            }
        }

        // The page is torn off once the printer is idle.
        printer.Advance(TicksPerSecond);
        printer.Advance(TicksPerSecond);
        return new(PdfPages.Read(printer.Device.TakeContents("PDF"))[0]);
    }
}
