// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  What the ImageWriter II has that the first one doesn't, by the dots on its pages: what the <i>Technical Reference
///  Manual</i> says of each. The rest is in <see cref="ImageWriterTests"/>.
/// </summary>
[TestClass]
public class ImageWriter2Tests
{
    private const string Pica = "\eN";
    private const int SheetSteps = 11 * 144;

    // The row of the first line, an inch down.
    private const int Top = 432;

    /// <summary>
    ///  Each quality has characters of its own: 12 columns of dots in the draft, 8 in the correspondence quality and 16
    ///  in the near letter quality, whose rows are half as far apart.
    /// </summary>
    /// <param name="code">What selects it.</param>
    /// <param name="quality">The quality.</param>
    [TestMethod]
    [DataRow("", 0)]
    [DataRow("\ea0", 1)]
    [DataRow("\em", 1)]
    [DataRow("\ea2", 2)]
    [DataRow("\eM", 2)]
    [DataRow("\eM\ea1", 0)]
    public void QualitiesHaveTheirCharacters(string code, int quality)
    {
        PrintedSheet sheet = Print($"{Pica}{code}Rg\n");
        List<(int, int)> expected = [];
        for (int character = 0; character < 2; character++)
        {
            ImageWriterGlyph glyph = ImageWriter2Font.Get("Rg"[character], (ImageWriterQuality)quality, isProportional: false, slashedZero: false);
            glyph.ColumnsPerCell.Should().Be(quality switch { 0 => 12, 1 => 8, _ => 16 });
            for (int column = 0; column < glyph.Columns.Length; column++)
            {
                for (int row = 0; row < 18; row++)
                {
                    // A character is a tenth of an inch wide, of 432 columns.
                    int x = (int)(((character * glyph.ColumnsPerCell) + column) * 43.2m / glyph.ColumnsPerCell);
                    if ((glyph.Columns[column] & (1 << row)) != 0) { expected.Add((x, glyph.IsFine ? row : 2 * row)); }
                }
            }
        }

        Dots(sheet).Should().BeEquivalentTo(expected);
        sheet.Text.Select(text => ((char)text.Character.Value, text.Face)).Should().Equal(('R', FaceOf()), ('g', FaceOf()));

        int FaceOf() => ImageWriter2Font.Face((ImageWriterQuality)quality, isProportional: false);
    }

    /// <summary>
    ///  Every font has all languages' characters and MouseText but the proportional ones, which have no MouseText. All
    ///  have dots but the blank, in as many columns as they say. In the draft, no two dots of a row are side by side.
    /// </summary>
    [TestMethod]
    public void FontsAreWhole()
    {
        foreach (PrinterFont font in ImageWriter.Fonts(ImageWriterModel.ImageWriter2))
        {
            string characters = string.Concat(font.Upright.Select(glyph => glyph.Character));
            for (int language = 0; language < ImageWriter2Font.Languages; language++)
            {
                for (byte code = 0x20; code < 0x7F; code++)
                {
                    characters.Should().Contain(ImageWriterFont.Symbol(code, language).ToString(), font.Family);
                }
            }

            ImageWriter2Font.MouseText.All(characters.Contains).Should().Be(!font.IsProportional);
            foreach (PrinterGlyph glyph in font.Upright)
            {
                glyph.Columns.Any(column => column != 0).Should().Be(glyph.Character.Value != ' ', $"{glyph.Character} of {font.Family}");
                glyph.Columns.Should().AllSatisfy(column => column.Should().BeLessThan(font.IsFine ? 1u << 18 : 1u << 9));
                if (font.ColumnsPerInch == 120)
                {
                    glyph.Columns.Zip(glyph.Columns.Skip(1), (left, right) => left & right).Should().AllBeEquivalentTo(0u);
                }
            }
        }
    }

    /// <summary>
    ///  The draft and the near letter quality print what they don't have in the correspondence quality, and go on when
    ///  it is over.
    /// </summary>
    /// <param name="start">What starts it.</param>
    /// <param name="end">What ends it.</param>
    /// <param name="isDraftOnly">Whether the near letter quality has it.</param>
    [TestMethod]
    [DataRow("\e!", "\e\"", true)]
    [DataRow("\u000E", "\u000F", true)]
    [DataRow("\ew", "\eW", false)]
    [DataRow("\ex", "\ez", false)]
    [DataRow("\ey", "\ez", false)]
    [DataRow("\e'", "\e$", false)]
    public void QualitiesGiveWay(string start, string end, bool isDraftOnly)
    {
        Faces("\ea1").Should().Equal(0, 1, 0);
        Faces("\ea2").Should().Equal(3, isDraftOnly ? 3 : 1, 3);
        Faces("\ea0").Should().Equal(1, 1, 1);

        IEnumerable<int> Faces(string quality) => Print($"{quality}A{start}A{end}A\n").Text.Select(text => text.Face);
    }

    /// <summary>
    ///  The proportional pitches have characters of their own in both better qualities, and no space between them unless
    ///  <c>ESC s</c> adds it. MouseText has the fixed ones there, too.
    /// </summary>
    [TestMethod]
    public void ProportionalPitchesHaveTheirCharacters()
    {
        PrintedSheet sheet = Print("\epi\eMi\es3i\ep\e&A\n");
        sheet.Text.Select(text => text.Face).Should().Equal(2, 4, 4, 3);
        int width = 3 * ImageWriter2Font.Get('i', ImageWriterQuality.Correspondence, isProportional: true, slashedZero: false).Columns.Length;
        sheet.Text.Select(text => text.Width).Take(3).Should().Equal(width, width, width + 9);
    }

    /// <summary>
    ///  Text of half the height prints in two passes with half as much between its rows: from wire 4 on above the
    ///  line, with the top ones as a superscript and from the fifth on as a subscript. The underline is wire 7's or 9's.
    /// </summary>
    [TestMethod]
    public void SmallTextIsHalfAsHigh()
    {
        // The I has dots in its rows 1 to 7.
        Heights("\ewI\n").Should().Equal(6, 7, 8, 9, 10, 11, 12);
        Heights("\exI\n").Should().Equal(0, 1, 2, 3, 4, 5, 6);
        Heights("\eyI\n").Should().Equal(8, 9, 10, 11, 12, 13, 14);
        Heights("\ew\eX \n").Should().Equal(12);
        Heights("\ew\ex\eX \n").Should().Equal(16);
        Print("\ewA\exA\ez\eWA\n").Text.Select(text => text.Styles).Should()
            .Equal(PrintedStyles.Short, PrintedStyles.Superscript, PrintedStyles.None);

        static IEnumerable<int> Heights(string text) => Dots(Print(text)).Select(dot => dot.Y).Distinct().Order();
    }

    /// <summary>
    ///  MouseText has the codes from $C0 on once the eighth bit counts, or after <c>ESC &amp;</c> those of the capital
    ///  letters, up to <c>ESC $</c>.
    /// </summary>
    [TestMethod]
    public void MouseTextHasTwoPlaces()
    {
        const string Characters = "a\u00C1";
        Words(Print($"{Characters}\eZ\0 {Characters}\eD\0 \n")).Should().Be("aAa⌘");
        Words(Print("\e&@AZ_`a\e$A\n")).Should().Be("\uF8FF⌘▕▏`aA");
        Dots(Print("\e&A\n")).Should().NotBeEquivalentTo(Dots(Print("A\n")));
    }

    /// <summary>
    ///  The switches choose the language, with Danish where the first printer has the American one, and the slashed zero.
    /// </summary>
    [TestMethod]
    public void SwitchesChooseTheLanguage()
    {
        string[] pounds = ["#", "£", "#", "£", "#", "#", "£", "£"];
        string[] brackets = ["[", "°", "Æ", "[", "Ä", "Ä", "°", "¡"];
        for (int language = 0; language < 8; language++)
        {
            Words(Print($"\eZ\u0007\0\eD{(char)language}\0#[\n")).Should().Be(pounds[language] + brackets[language]);
        }

        Dots(Print("\eD\0\u00010\n")).Count.Should().BeGreaterThan(Dots(Print("0\n")).Count);
    }

    /// <summary>
    ///  Each color of <c>ESC K</c> is one of the ribbon's four inks or two of them, for text and pictures, until another
    ///  or the reset.
    /// </summary>
    [TestMethod]
    public void RibbonHasFourInks()
    {
        PrinterInk[] inks =
        [
            PrinterInk.Black,
            PrinterInk.Yellow,
            PrinterInk.Magenta,
            PrinterInk.Cyan,
            PrinterInk.Yellow | PrinterInk.Magenta,
            PrinterInk.Yellow | PrinterInk.Cyan,
            PrinterInk.Magenta | PrinterInk.Cyan
        ];

        PrintedSheet sheet = Print("A\eK1A\eK2A\eK3A\eK4A\eK5A\eK6A\eK7A\ecA\n");
        sheet.HasColor.Should().BeTrue();
        sheet.Text.Select(text => text.Ink).Should().Equal([.. inks, inks[6], inks[0]]);
        sheet = Print("\eK4\eG0001\u0001\eK0\eG0001\u0001\n");
        sheet.Strikes.Select(strike => (strike.Ink, strike.IsPicture)).Should().BeEquivalentTo([(inks[4], true), (inks[0], true)]);

        // What is printed over something else mixes with it.
        sheet = Print("\eK1\eG0001\u0001\r\eK3\eG0001\u0001\n");
        PaperFormat format = sheet.Format;
        byte[] dots = sheet.DrawInks();
        int place = ((format.RowsPerInch + 2) * ((format.Width + 1) / 2)) + ((format.LeftEdge + 2) / 2);
        dots[place].Should().Be(0x55, "yellow and cyan are green");
        Print("A\eK0A\n").HasColor.Should().BeFalse();
    }

    /// <summary>
    ///  The files have the colors: the PDF as an image of the inks' colors, the Word document as the text's. A black
    ///  page is as before.
    /// </summary>
    [TestMethod]
    public void DocumentsHaveTheColors()
    {
        const string Text = "Black \eK4orange\eK0\n";
        string pdf = Encoding.Latin1.GetString(Convert("pdf", Text));
        pdf.Should().Contain("/Indexed /DeviceRGB").And.Contain("/BitsPerComponent 8");
        Encoding.Latin1.GetString(Convert("pdf", "Black\n")).Should().NotContain("/Indexed");
        WordText document = new(Convert("docx", $"\eM{Text}"));
        document.Lines.Should().Equal("Black orange");
        document.Paragraphs[0].ToString().Should().Contain("w:color");
        Encoding.UTF8.GetString(Convert("txt", Text)).Should().StartWith("Black orange\n", "its first line is an inch down");

        // A picture's dots are in the inks' colors, too.
        byte[] file = Convert("docx", "\eK6\eV0060\u007F\n");
        byte[] picture = WordText.Bytes(file, "word/media/image1.png");
        picture[24].Should().Be(4, "it has four bits for each dot");
        Encoding.Latin1.GetString(picture).Should().Contain("PLTE");

        static byte[] Convert(string format, string text) => PrinterJob.Convert(
            Encoding.Latin1.GetBytes(text),
            format,
            ImageWriter.Fonts(ImageWriterModel.ImageWriter2),
            keepsLines: false,
            takeSheet => ImageWriter.Create(ImageWriterModel.ImageWriter2, feedsAfterReturn: false, takeSheet));
    }

    /// <summary>
    ///  <c>ESC ?</c> has it say what it is, once it gets there; the first printer says nothing.
    /// </summary>
    [TestMethod]
    public void SaysWhatItIs()
    {
        Answer(ImageWriterModel.ImageWriter2).Should().Be("IW10C");
        Answer(ImageWriterModel.ImageWriter).Should().BeEmpty();

        static string Answer(ImageWriterModel model)
        {
            StringBuilder answer = new();
            ImageWriter printer = new(ticksPerSecond: 1000, model);
            printer.AnswerTo(value => answer.Append((char)value));
            Send(printer, "!\n\e?");
            printer.Advance(1);
            answer.Length.Should().Be(0, "it is still printing");
            printer.Advance(1000);
            return answer.ToString();
        }
    }

    /// <summary>
    ///  A form feed goes to the next top of form, which is where the paper was at the start or at <c>ESC v</c>, and
    ///  <c>ESC H</c> says how far apart they are. In reverse it goes back up here, of which the manual
    ///  says nothing.
    /// </summary>
    [TestMethod]
    public void FormFeedsGoToTheTop()
    {
        Lines(".\f.\n").Should().Equal(0, SheetSteps);
        Lines("\eH0144\n.\f.\f.\n").Should().Equal(24, 144, 288);
        Lines("\eH 144\n\n\ev.\f.\n").Should().Equal(48, 48 + 144);
        Lines("\eH0144\f\n\n\er\f\ef.\n").Should().Equal(144);
        Lines("\eH0144\n\ec.\f.\n").Should().Equal(24, SheetSteps);

        // A page length that a reset makes shorter than how far down the paper is.
        string far = $"\eT99{new string('\n', 17)}";
        Lines($"\eH3000{far}\ec\f.\n").Should().Equal(2 * SheetSteps);
    }

    /// <summary>
    ///  With the switch open, the paper goes past the perforation: the page's last half inch and the next one's first.
    /// </summary>
    [TestMethod]
    public void SkipsThePerforation()
    {
        const string Page = ".\n.\n.\n.\n.\n.\n.\n.\n.\n.\n";
        Lines($"\eH0288{Page}").Should().Equal(Enumerable.Range(0, 10).Select(line => line * 24L));
        Lines($"\eH0288\eZ\0\u0004{Page}").Should().Equal(0, 24, 48, 72, 96, 120, 288, 312, 336, 360);
    }

    /// <summary>
    ///  With the switch for the commands that print open, only a carriage return does, and a feed counts only right after
    ///  one.
    /// </summary>
    [TestMethod]
    public void OnlyAReturnPrints()
    {
        PrintedSheet sheet = Print("\eZ@\0.\n.\f.\u001F3.\r\n.\r\n\n.\r");
        Dots(sheet).Select(dot => dot.Y).Distinct().Order().Should().HaveCount(3 * Dots(Print(".\n")).Select(dot => dot.Y).Distinct().Count());
        sheet.Text.Select(text => text.Row).Should().Equal(Top, Top, Top, Top, Top + 72, Top + 144);
    }

    /// <summary>
    ///  <c>DC3</c> deselects it only with the switch open. A vertical tab and the first printer's forms do nothing.
    /// </summary>
    [TestMethod]
    public void OtherCodesAreTheFirstPrinters()
    {
        Words(Print("A\u0013B\eZ\u0010\0\u0013C\u0011D\n")).Should().Be("ABD");
        Words(Print("A\u000BB\u001DC\u001FAD\n")).Should().Be("ABCD");
        Print("A\u000BB\n").Text.Select(text => text.Row).Distinct().Should().ContainSingle();
    }

    /// <summary>
    ///  Setting the custom characters' width erases them and has the eighth bit count; <c>ESC '</c> has those with it,
    ///  too. They stay through a reset.
    /// </summary>
    [TestMethod]
    public void CustomCharactersHaveTheEighthBit()
    {
        const string Load = "\e-\eIAB\u0001\u0001\u00C1B\u0002\u0002\u0004";
        Heights($"{Load}\e'A\u00C1\n").Should().Equal(0, 2);
        Heights($"{Load}\e*A\n").Should().Equal(2);
        Heights($"{Load}\ec\e'A\n").Should().Equal(0);
        Dots(Print($"{Load}\e+\e'A\n")).Should().BeEmpty();

        static IEnumerable<int> Heights(string text) => Dots(Print(text)).Select(dot => dot.Y).Distinct().Order();
    }

    /// <summary>
    ///  Double width has each of a picture's columns twice. Tabs and margins count 16 dots in a proportional pitch.
    /// </summary>
    [TestMethod]
    public void WidthsAndPlaces()
    {
        Dots(Print("\ep\u000E\eG0002\u0001\u0002\n")).Should().Equal((0, 0), (3, 0), (6, 2), (9, 2));
        Dots(Print("\ep\eu003\eL001\r\eG0001\u0001\t\eG0001\u0001\n")).Should().Equal((16 * 3, 0), (2 * 16 * 3, 0));
    }

    /// <summary>
    ///  Its specifications' speeds: 250, 180 and 45 characters a second in draft, correspondence and near letter quality,
    ///  half of it in boldface, a pass for each ink, and 24 line feeds a second.
    /// </summary>
    [TestMethod]
    public void PrintsAtItsSpeed()
    {
        const int TicksPerSecond = 100_000;
        const int Pause = TicksPerSecond / 15;
        const string Line = "MMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMM\r";
        ImageWriter printer = new(TicksPerSecond, ImageWriterModel.ImageWriter2);
        Send(printer, Pica);
        TimeOf(new string('\n', 48)).Should().BeCloseTo(2 * TicksPerSecond, 2500);
        Text(Line).Should().BeCloseTo(80 * TicksPerSecond / 250, 500);
        Text($"\em{Line}").Should().BeCloseTo(80 * TicksPerSecond / 180, 500);
        Text($"\e!{Line}").Should().BeCloseTo(80 * TicksPerSecond / 90, 1000);
        Text($"\e\"\eK4{Line}").Should().BeCloseTo(80 * TicksPerSecond / 90, 1000);
        Text($"\eK0\eM{Line}").Should().BeCloseTo(80 * TicksPerSecond / 45, 2000);

        int Text(string text) => TimeOf(text) - Pause;

        int TimeOf(string text)
        {
            // What it says once it is done with the text.
            bool isDone = false;
            printer.AnswerTo(_ => isDone = true);
            Send(printer, $"{text}\e?");
            int time = 0;
            for (; !isDone; time += 100) { printer.Advance(100); }
            return time;
        }
    }

    /// <summary>
    ///  Its buffer is of 2K, with the first printer's handshake.
    /// </summary>
    [TestMethod]
    public void BufferIsTwiceAsLarge()
    {
        ImageWriter printer = new(ticksPerSecond: 1000, ImageWriterModel.ImageWriter2);
        Send(printer, new string(' ', ImageWriter.BufferSize2 - 30));
        printer.IsReady.Should().BeTrue();
        Send(printer, " ");
        printer.IsReady.Should().BeFalse();
        printer.Advance(1);
        printer.IsReady.Should().BeTrue();
        printer.Device.Info.Name.Should().Be("ImageWriter II");
    }

    // The steps down from the first line that there are dots at the foot of, on any sheet.
    private static IEnumerable<long> Lines(string text)
    {
        List<PrintedSheet> sheets = Sheets(text);
        return sheets.SelectMany((sheet, index) =>
            sheet.Text.Select(mark => ((long)index * SheetSteps) + (mark.Row / 3) - 144)).Distinct();
    }

    private static string Words(PrintedSheet sheet) => string.Concat(sheet.Text.Select(text => text.Character));

    // The dots' places: columns of 1/432 inch from the head's leftmost one, and steps of 1/144 inch from the first
    // line's top wire.
    private static List<(int X, int Y)> Dots(PrintedSheet sheet) =>
    [
        .. sheet.Strikes.SelectMany(strike => Enumerable.Range(0, 9)
            .Where(pin => (strike.Pins & (1 << pin)) != 0)
            .Select(pin => (strike.Column - 108, (strike.Row / 3) - 144 + (2 * pin))))
    ];

    private static PrintedSheet Print(string text) => Sheets(text) is [var first, ..] ? first : new(ImageWriterPaper.Format(ImageWriterModel.ImageWriter2));

    private static List<PrintedSheet> Sheets(string text)
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = ImageWriter.Create(ImageWriterModel.ImageWriter2, feedsAfterReturn: false, sheets.Add);
        printer.Print(Encoding.Latin1.GetBytes(text));
        printer.TakePaper();
        return sheets;
    }

    private static void Send(ImageWriter printer, string text)
    {
        foreach (byte value in Encoding.Latin1.GetBytes(text)) { printer.Receive(value); }
    }
}
