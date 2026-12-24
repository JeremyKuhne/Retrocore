// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The ImageWriter's commands, handshake and speed, by the dots on its pages: what the user's manual says of each.
/// </summary>
[TestClass]
public class ImageWriterTests
{
    private const char Escape = '\e';
    private const string Pica = "\eN";
    private const int SheetSteps = 11 * 144;

    /// <summary>
    ///  Each pitch has its own number of dots in the 8-inch line, 8 to a character, and the characters are the same.
    /// </summary>
    /// <param name="code">The pitch's code after <c>ESC</c>, or none for the one the printer starts with.</param>
    /// <param name="dots">The dots in the line.</param>
    [TestMethod]
    [DataRow("n", 576)]
    [DataRow("N", 640)]
    [DataRow("E", 768)]
    [DataRow("", 768)]
    [DataRow("e", 856)]
    [DataRow("q", 960)]
    [DataRow("Q", 1088)]
    public void PitchesSpaceTheDots(string code, int dots)
    {
        ImageWriterPage page = Print((code.Length == 0 ? "" : Escape + code) + "!  !\n");
        page.Row(0, 0, dots).Should().Be("...#.......................#");
        page.Row(0, 3, dots).Should().Be("...#.......................#");
        page.Row(0, 4, dots).Should().BeEmpty();
        page.Row(0, 6, dots).Should().Be("...#.......................#");
    }

    /// <summary>
    ///  The proportional pitches' characters have widths of their own, a dot between them unless <c>ESC s</c> says
    ///  otherwise, and <c>ESC 1</c> to <c>ESC 6</c> add more after one.
    /// </summary>
    /// <param name="code">The pitch's code.</param>
    /// <param name="dots">The dots in its line.</param>
    [TestMethod]
    [DataRow('p', 1152)]
    [DataRow('P', 1280)]
    public void ProportionalCharactersHaveTheirWidths(char code, int dots)
    {
        // The exclamation point is 7 dots wide with its dots in the fourth, and the I 9 wide with five dots at its top.
        ImageWriterPage page = Print($"\e{code}!!I!\n\es0!!\n\es9!!\e4!\n\eN\e4!\n");
        page.Starts(0, 0, dots).Should().Equal(3, 11, 17, 18, 19, 20, 21, 29);
        page.Starts(24, 0, dots).Should().Equal(3, 10);
        page.Starts(48, 0, dots).Should().StartWith([3, 19, 39]);

        // In a fixed pitch the code does nothing.
        page.Row(72, 0).Should().Be("...#");
    }

    /// <summary>
    ///  A character's columns of dots are the manual's charts', the language's own among them, and the zero has a slash
    ///  on demand.
    /// </summary>
    [TestMethod]
    public void CharactersAreTheCharts()
    {
        ImageWriterPage page = Print($"{Pica}Ag0#\eD\u0000\u00010\eD\u0004\0#\eD\u0003\0#\eZ\u0007\0#\n");
        string[] letter =
        [
            "...#....", "..#.#...", ".#...#..", "#.....#.", "#######.", "#.....#.", "#.....#.", "........", "........"
        ];

        page.Character(0, 0).Should().Equal(letter);
        letter =
        [
            "........", "........", "..####..", ".#....#.", ".#....#.", ".#....#.", "..#####.", "......#.", "..####.."
        ];

        page.Character(0, 1).Should().Equal(letter);
        page.Character(0, 2)[2].Should().Be(".#...#..");
        page.Character(0, 3)[0].Should().Be("..#..#..");
        page.Character(0, 4)[2].Should().Be(".#..##..", "the zero has a slash now");
        page.Character(0, 5)[0].Should().Be("..#..#..", "German has the American one");
        page.Character(0, 6)[0].Should().Be("...##...", "Spanish has the pound sign");
        page.Character(0, 7)[0].Should().Be("..#..#..");
    }

    /// <summary>
    ///  Boldface strikes each dot again half a dot on, an underline is the bottom wire's, under spaces too, and
    ///  <c>CONTROL-N</c> doubles the columns.
    /// </summary>
    [TestMethod]
    public void StylesChangeTheDots()
    {
        ImageWriterPage page = Print($"{Pica}\e!!\e\"!\n\eX! \eY!\n\u000E!\u000F!\n");
        page.Starts(0, 0, 1280).Should().Equal(6, 7, 22);
        page.Row(24, 0).Should().Be("...#...............#");
        page.Row(24, 8).Should().Be("################");
        page.Row(48, 0).Should().Be("......##...........#");
    }

    /// <summary>
    ///  A line feed goes down 1/6 inch, or what <c>ESC B</c> or <c>ESC T</c> says, or up after <c>ESC r</c>, and to the
    ///  margin unless <c>ESC l1</c> has it stay. A carriage return only goes to the margin, or down too when that is on.
    /// </summary>
    [TestMethod]
    public void LineFeedsMoveThePaper()
    {
        ImageWriterPage page = Print($"{Pica}.\r.\n\eB.\n\eT07.\n.\er\n\ef\eT72 \e\u0031.\n\eA\el1.\n.\el0\n.\n");
        page.Starts(0, 5).Should().Equal(3, 4);
        page.Starts(24, 5).Should().Equal(3, 4);
        page.Starts(24 + 18, 5).Should().Equal([3, 4, 11, 12], "the line went back up to this one");
        page.Starts(24 + 18 + 7, 5).Should().Equal(3, 4);
        int last = 24 + 18 + 72;
        page.Starts(last, 5).Should().Equal(3, 4);
        page.Starts(last + 24, 5).Should().Equal(11, 12);
        page.Starts(last + 48, 5).Should().Equal(3, 4);

        page = Print($"{Pica}\eT00.\n.\n\u001F2.\eD\u0080\0\r.\eZ\u0080\0\r .\n");
        page.Starts(24, 5).Should().Equal([3, 4], "00 isn't a distance");
        page.Starts(96, 5).Should().Equal(3, 4);
        page.Starts(120, 5).Should().Equal(3, 4, 11, 12);
    }

    /// <summary>
    ///  Margins and tabs count characters, from 0 and from 1. They stay where they are on the paper when the pitch
    ///  changes. A list with a mistake in it sets nothing.
    /// </summary>
    [TestMethod]
    public void MarginsAndTabsAreOnThePaper()
    {
        ImageWriterPage page = Print($"{Pica}\eL002!\n\e(004,  8.\eu006\eQ\t!\eN\t!\t!\t!\n");
        page.Starts(0, 0).Should().Equal(16 + 3);
        page.Starts(24, 0, 1088).Should().Contain(((16 + 24) * 1088 / 640) + 3);
        page.Starts(24, 0).Should().EndWith([16 + 40 + 3, 16 + 56 + 3, 16 + 64 + 3], "the fourth has no tab to go to");

        page = Print($"{Pica}\e(002,004,006.\e)004.\t!\t!\n\e(003,x\e(01.\t!\n\e0\t!\n\eL 1!\n");
        page.Starts(0, 0).Should().Equal(8 + 3, 40 + 3);
        page.Starts(24, 0).Should().Equal([8 + 3], "neither wrong list set a tab, and the one at 8 is still there");
        page.Row(48, 0).Should().StartWith("...#");
    }

    /// <summary>
    ///  A picture's columns have their top dot in bit 0. A column repeats, a dot has a place, and a character repeats.
    /// </summary>
    [TestMethod]
    public void PicturesAreColumnsOfDots()
    {
        const string First = "\eG0004\u0001\u0002\u0080\u00FF\eF0010\eV0003\u0003\eg001\u0001\0\0\0\0\0\0\u0001\n";
        const string Second = "\eS   1\u0001\eR003!\eR00x!\n";
        ImageWriterPage page = Print(Pica + First + Second);
        page.Row(0, 0).Should().Be("#..#......####......#");
        page.Row(0, 1).Should().Be(".#.#......###");
        page.Row(0, 7).Should().Be("..##");
        page.Row(0, 8).Should().BeEmpty();

        // A number that isn't one leaves its command out, with what it takes.
        page.Row(24, 0).Should().Be("#...#.......#.......#");
    }

    /// <summary>
    ///  The manual's own example of a custom character, a plus-or-minus sign on the ampersand, and one of 16 dots on the
    ///  bottom eight wires, whose width a reset leaves as it is.
    /// </summary>
    [TestMethod]
    public void CustomCharactersPrintAsTheManualsExample()
    {
        // Its columns are given as binary numbers: 0, 48, 48, 7E, 48, 48 and 0.
        const string Sign = "\e-\eI&G\0HH~HH\0\u0004&\e'&A\e$&\n";
        string wide = $"\e+\ec{Pica}\eIBp{new string('\u0081', 16)}\u0004\e'B\e$!\n";
        ImageWriterPage page = Print(Pica + Sign + wide);
        page.Character(0, 1)[1].Should().StartWith("...#...");
        page.Row(0, 3)[8..15].Should().Be(".#####.");
        page.Row(0, 6)[8..15].Should().Be(".#####.");
        page.Character(0, 0).Should().Equal(Print($"{Pica}&\n").Character(0, 0));
        page.Row(24, 1).Should().Be($"{new string('#', 16)}...#");
        page.Row(24, 8).Should().Be(new string('#', 16));

        // The font of the characters from $A0 on takes those 128 lower. The other has them with the eighth bit.
        page = Print($"{Pica}\eI\u00A1B\u0001\u0001\u0004\e*!\e$A\e'\eZ\0 \u00A1\n");
        page.Row(0, 0).Should().Be("##...#....##");
    }

    /// <summary>
    ///  Without a line feed at the line's end, more characters print over it from the margin; with it, below.
    /// </summary>
    [TestMethod]
    public void AFullLinePrints()
    {
        string line = new('!', 80);
        ImageWriterPage page = Print($"{Pica}{line}  !\n");
        page.Starts(0, 0).Should().HaveCount(80);
        page.Row(24, 0).Should().BeEmpty();
        page = Print($"{Pica}\eD \0{line}  !\n");
        page.Starts(0, 0).Should().HaveCount(80);
        page.Starts(24, 0).Should().Equal(19);

        // 80 characters and their end are one line.
        page = Print($"{Pica}\eD \0{line}\r\n!\n");
        page.Starts(24, 0).Should().Equal(3);
    }

    /// <summary>
    ///  No program's input takes the head past the line's end, whose dots are left out: neither a character that is wider
    ///  than the margin leaves room for, nor the proportional pitches' extra dots, however many.
    /// </summary>
    [TestMethod]
    public void TheHeadStaysOnTheLine()
    {
        // A custom character of 16 dots, twice as wide in headlines, where 8 fit, down to the sheet's last row.
        string dots = new('\u007F', 16);
        string wide = $"{Pica}\e+\eIAP{dots}\u0004\eL079\u000E\e'A\eT05\nA";
        ImageWriterPage page = Print($"{wide}{string.Concat(Enumerable.Repeat("\nA", 350))}\n");
        page.Starts(0, 0).Should().Equal(Enumerable.Range(632, 8), "79 characters of 8 dots, and the line's last 8");
        page.Starts(5, 0).Should().Equal(Enumerable.Range(632, 8));

        page = Print($"\ep{string.Concat(Enumerable.Repeat("\e6", 20_000))}!\n");
        page.Starts(0, 0, 1152).Should().Equal([3], "it is on the next line, which the full one has no line feed for");
    }

    /// <summary>
    ///  Every character has dots but the space, in each language and both kinds of pitch, and the grave accents are the
    ///  same in all but the Italian, whose place has a u with one.
    /// </summary>
    [TestMethod]
    public void EveryCharacterHasDots()
    {
        foreach (bool proportional in (ReadOnlySpan<bool>)[false, true])
        {
            for (int language = 0; language < ImageWriterFont.Languages; language++)
            {
                for (byte character = 0x21; character < 0x7F; character++)
                {
                    ImageWriterFont.Columns(character, proportional, language, slashedZero: false).ToArray()
                        .Should().Contain(column => column != 0, $"{(char)character} in language {language} has dots");
                }

                uint[] accent = [.. ImageWriterFont.Columns((byte)'`', proportional, language, slashedZero: false)];
                uint[] american = [.. ImageWriterFont.Columns((byte)'`', proportional, 0, slashedZero: false)];
                accent.SequenceEqual(american).Should().Be(language != 1);
            }
        }
    }

    /// <summary>
    ///  The manual's example of vertical tabs: 12 lines from top to top, with the tabs B to E and the bottom at line 10,
    ///  after which the text goes on at the next top.
    /// </summary>
    [TestMethod]
    public void VerticalTabsAreTheManualsExample()
    {
        const string Form = "\u001DA@@@B@D@@@J@L@@@P@C@@@@@A@\u001E";
        const string Next = "\u001F";
        const string First = $"{Next}C!{Next}B !{Next}E  !\n   !\n    !";
        ImageWriterPage page = Print($"{Pica}{Form}{First}{Next}A{Next}B     !{Next}F      !\n\u001D0");
        int[] lines = [.. Enumerable.Range(0, 40).Where(line => page.Row(line * 24, 0).Length != 0)];

        // From line 1 to 4, 6 and 9 for the tabs, 10, and the next form's line 1. From its bottom a tab goes to the next
        // top, and there one that no line has goes to the bottom.
        lines.Should().Equal(3, 5, 8, 9, 12, 24, 33);
        page.Starts(12 * 24, 0).Should().Equal(32 + 3);

        // The 0 in place of a form has a tab B on every sixth line, and ESC v takes the paper's place for the top.
        page = Print($"{Pica}{Form}\n\n\u001D0{Next}B!\n\n\ev{Next}B!{Next}B!\n");
        lines = [.. Enumerable.Range(0, 40).Where(line => page.Row(line * 24, 0).Length != 0)];
        lines.Should().Equal(8, 16, 22);
    }

    /// <summary>
    ///  <c>ESC c</c> prints the line and restores the settings, <c>CONTROL-X</c> takes the line back, a backspace prints
    ///  over the last character, and a command the printer doesn't have goes with its character.
    /// </summary>
    [TestMethod]
    public void OtherCommands()
    {
        ImageWriterPage page = Print($"{Pica}!!\u0018 !\b.\n\eX\eL009!\ec!\r\eN !\e?.\n");
        page.Row(0, 0).Should().Be("...........#");
        page.Row(0, 6).Should().Be("...........##");
        page.Starts(24, 0, 768).Should().Contain(3, "it starts with elite, at the paper's left");
        page.Starts(24, 0).Should().Equal([11, 72 + 3], "the first of the line had a margin");

        // The eighth bit of text is only looked at with the switch, and then such characters print nothing.
        page = Print($"{Pica}\u00A1\eZ\0 \u00A1!\eD\0 \u00A1\n");
        page.Starts(0, 0).Should().Equal(3, 11, 19);
    }

    /// <summary>
    ///  DTR goes off with fewer than 30 characters free in the 1K buffer and comes back with 100. The buffer drops what
    ///  is over. A <c>DC3</c> deselects the printer, which then waits for a <c>DC1</c>.
    /// </summary>
    [TestMethod]
    public void HandshakeFollowsTheBuffer()
    {
        const int TicksPerSecond = 100_000;
        ImageWriter printer = new(TicksPerSecond);
        List<bool> changes = [];
        printer.ReadyChanged = () => changes.Add(printer.IsReady);

        // A line that keeps it busy for a while, and then what fills the buffer.
        Send(printer, $"{Pica}{new string('!', 80)}\n");
        printer.Advance(1);
        Send(printer, new string(' ', 994));
        printer.IsReady.Should().BeTrue();
        Send(printer, " ");
        printer.IsReady.Should().BeFalse();
        Send(printer, $"{new string(' ', 29)}!");
        printer.Advance(TicksPerSecond / 2);
        printer.IsReady.Should().BeFalse("the head is still on its way");
        printer.Advance(TicksPerSecond / 2);
        printer.IsReady.Should().BeTrue();
        changes.Should().Equal(false, true);

        Send(printer, "\u0013!");
        printer.Advance(TicksPerSecond);
        printer.IsReady.Should().BeFalse();
        Send(printer, "!!\u0011");
        printer.Advance(TicksPerSecond);
        printer.IsReady.Should().BeTrue();
        Send(printer, "\r.\f");
        Run(printer, TicksPerSecond);
        ImageWriterPage page = ImageWriterPage.Read(printer, 0);
        page.Row(24, 0).Should().BeEmpty("the last character didn't fit in the buffer, and the others were passed over");
    }

    /// <summary>
    ///  The specifications' speeds: 120 characters a second at 10 to the inch, 72 full lines a minute, 10 line feeds a
    ///  second. A command that repeats keeps to them too.
    /// </summary>
    [TestMethod]
    public void PrintsAtItsSpeed()
    {
        const int TicksPerSecond = 100_000;
        ImageWriter printer = new(TicksPerSecond);
        Send(printer, Pica);
        TimeOf(new string('\n', 40)).Should().BeInRange(395, 405);
        TimeOf($"\eX{string.Concat(Enumerable.Repeat($"{new string(' ', 80)}\n", 6))}").Should().BeInRange(495, 505);

        // Lines of 8 dots, each with a line feed: 1249 of them, which finish 19 sheets, the first after 17.
        Send(printer, "\eD \0\eL079\eV9999\u0001");
        printer.Advance(1);
        printer.HeadPosition.Should().BeLessThan(SheetSteps);
        Run(printer, TicksPerSecond);
        PdfPages.Read(printer.Device.TakeContents("PDF")).Should().HaveCount(3, "there were 30 seconds for it");

        // In hundredths of a second, up to when it takes a character after them.
        int TimeOf(string text)
        {
            Send(printer, $"{text}\u0013");
            int time = 0;
            while (printer.IsReady)
            {
                printer.Advance(TicksPerSecond / 100);
                time++;
            }

            Send(printer, "\u0011");
            printer.Advance(1);
            return time;
        }
    }

    /// <summary>
    ///  A sheet comes out once the paper has passed it and the printer is idle, or prints on the next one; the paper goes
    ///  back to it before that. Each starts at the same place, and one that nothing is on comes out blank.
    /// </summary>
    [TestMethod]
    public void SheetsComeOutWhole()
    {
        const int TicksPerSecond = 100_000;
        ImageWriter printer = new(TicksPerSecond);
        Send(printer, $"{Pica}!\f\er\n\n\n\n\ef.\n\n\n\n\ev");
        Run(printer, TicksPerSecond);
        printer.HeadPosition.Should().Be(SheetSteps / 22, "the first sheet is out, and the head at the next one's first line");
        List<(string Paper, int Width, int Height, byte[] Dots)> pages = PdfPages.Read(printer.Device.TakeContents("PDF"));
        pages.Should().ContainSingle();
        (pages[0].Paper, pages[0].Width, pages[0].Height).Should().Be(("612 792", 3672, 4752));

        ImageWriterPage.Read(printer, 0).Row(0, 0).Should().Be("...#");
        ImageWriterPage.Read(printer, 0).Row(62 * 24, 5).Should().Be("...##", "four lines up is on the first sheet again");
        Send(printer, "!\f\f\n!\f");
        Run(printer, TicksPerSecond);
        PdfPages.Read(printer.Device.TakeContents("PDF")).Should().HaveCount(4);
        ImageWriterPage.Read(printer, 1).Row(0, 0).Should().Be("...#");
        ImageWriterPage.Read(printer, 2).IsBlank.Should().BeTrue();
        ImageWriterPage.Read(printer, 3).Row(24, 0).Should().Be("...#");
    }

    private static void Send(ImageWriter printer, string text)
    {
        foreach (byte value in Encoding.Latin1.GetBytes(text))
        {
            printer.Receive(value);
        }
    }

    private static void Run(ImageWriter printer, int ticksPerSecond)
    {
        for (int tenths = 0; tenths < 300; tenths++)
        {
            printer.Advance(ticksPerSecond / 10);
        }
    }

    // Prints a page, a character at a time so that the buffer takes it all.
    private static ImageWriterPage Print(string text)
    {
        ImageWriter printer = new(ticksPerSecond: 1);
        foreach (char character in $"{text}\f")
        {
            printer.Receive((byte)character);
            printer.Advance(10);
        }

        printer.Advance(10);
        return ImageWriterPage.Read(printer, 0);
    }
}
