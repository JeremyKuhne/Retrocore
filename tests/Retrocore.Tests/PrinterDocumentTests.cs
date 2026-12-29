// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.IO.Compression;
using System.Text;
using System.Xml.Linq;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The documents that are made of a dot matrix printer's pages: Word's, with paragraphs or with the lines as printed,
///  and plain text.
/// </summary>
[TestClass]
public sealed class PrinterDocumentTests
{
    private const string Margin = "          ";

    /// <summary>
    ///  Lines that a program wrapped are a paragraph, with its first line's indent, and blank lines are space between
    ///  two.
    /// </summary>
    [TestMethod]
    public void MakesParagraphsOfWrappedLines()
    {
        WordText document = Flow(
            """
                      The first paragraph starts five places in and goes on for
                 more than two lines, so that it can be told that the program
                 wrapped it where the next word did not fit.

                 The second one has no indent. It has a well-known word at an
                 end, and a hyphenated one that is divided by a typographi-
                 cally wise program.
            """);

        document.Lines.Should().Equal(
            "The first paragraph starts five places in and goes on for more than two lines, so that it can be told that the program wrapped it where the next word did not fit.",
            "The second one has no indent. It has a well-known word at an end, and a hyphenated one that is divided by a typographi-cally wise program.");

        WordText.Setting(document.Paragraphs[0], "ind", "firstLine").Should().Be("720", "five places are half an inch");
        WordText.Setting(document.Paragraphs[1], "spacing", "before").Should().Be("240", "one line of six to the inch");
    }

    /// <summary>
    ///  Paragraphs whose lines were filled with blanks up to the right margin are justified, without those blanks.
    /// </summary>
    [TestMethod]
    public void JustifiesParagraphsThatWere()
    {
        WordText document = Flow(
            """
                 A   word  processor  puts  blanks  between  the   words   to
                 have  the  right margin as straight as the left one. It puts
                 more in some places than in others, and the last  line  that
                 it prints has none.
            """);

        document.Lines.Should().Equal(
            "A word processor puts blanks between the words to have the right margin as straight as the left one. It puts more in some places than in others, and the last line that it prints has none.");

        WordText.Setting(document.Paragraphs[0], "jc").Should().Be("both");
    }

    /// <summary>
    ///  Items of a list hang from their numbers.
    /// </summary>
    [TestMethod]
    public void HangsLists()
    {
        WordText document = Flow(
            """
                 1.  The first item is long enough to go on in the next line,
                     below its text.
                 2.  The second is not.
            """);

        document.Lines.Should().Equal(
            "1.  The first item is long enough to go on in the next line, below its text.",
            "2.  The second is not.");

        WordText.Setting(document.Paragraphs[0], "ind", "hanging").Should().Be("576", "four places");
    }

    /// <summary>
    ///  Short lines, listings, rows of dots and tables stay lines. A table's columns are at tabs, on the side where
    ///  they line up.
    /// </summary>
    [TestMethod]
    public void KeepsLinesThatWerentWrapped()
    {
        WordText document = Flow(
            """
            Mr. John Smith
            12 Long Street
            Springfield

            10 PRINT "THIS LINE OF THE PROGRAM IS A LONG ONE  AND GOES TO THE END"
            20 GOTO 10

            Introduction .................................................. 1
            The printer .................................................. 12

            January       120      1,204.50
            February       85        860.00
            March       1,301     13,020.75
            """);

        document.Lines.Should().Equal(
            "Mr. John Smith",
            "12 Long Street",
            "Springfield",
            "10 PRINT \"THIS LINE OF THE PROGRAM IS A LONG ONE  AND GOES TO THE END\"",
            "20 GOTO 10",
            "Introduction .................................................. 1",
            "The printer .................................................. 12",
            "January\t120\t1,204.50",
            "February\t85\t860.00",
            "March\t1,301\t13,020.75");

        XElement table = document.Find("January");
        table.Descendants().Where(tab => tab.Name.LocalName == "tab" && tab.Parent?.Name.LocalName == "tabs")
            .Select(tab => string.Join(' ', tab.Attributes().Select(attribute => attribute.Value)))
            .Should().Equal("right 2448", "right 4464");
    }

    /// <summary>
    ///  A line in the middle of the paragraphs' margins is centred, and one that ends at the right one is aligned
    ///  there.
    /// </summary>
    [TestMethod]
    public void AlignsHeadings()
    {
        WordText document = Flow(
            """
                                         THE TITLES

                                                                May 1, 1983

                 This paragraph has the margins that the lines above it are
                 in the middle of or at the end of. It takes a few lines to
                 say so, and all are about as long as sixty characters are.
            """);

        WordText.Setting(document.Find("THE"), "jc").Should().Be("center");
        WordText.Setting(document.Find("May"), "jc").Should().Be("right");
        WordText.Setting(document.Find("This"), "jc").Should().BeNull();
    }

    /// <summary>
    ///  The printer's modes are the characters' styles, and so is what a program printed over them.
    /// </summary>
    [TestMethod]
    public void HasTheStyles()
    {
        Styled("A \eEbold word\eF, \e4italic\e5, \e-\u0001lined out\e-\0").Should()
            .Be("A {b:bold word}, {i:italic}, {rStyle=MX80Underline:lined out}");

        Styled("H\eS\u00012\eT\eHO, \u000Ewide\u0014 one").Should()
            .Be("H{rStyle=MX80Subscript:2}O, {rStyle=MX80Wide:wide} one");

        Styled("Twice as bold\rTwice").Should().Be("{b:Twice} as bold");
        Styled("Under it\r_____").Should().Be("{rStyle=MX80Underline:Under} it");
        Styled("Out with it\r---").Should().Be("{strike:Out} with it");
        Styled("caf\b'e, na\b\"ive").Should().NotContain("é", "the accent is on the f and the a");
        Styled("cafe\b', nai\b\"ve").Should().Be("café, naïve");
        Styled("cafe\b'\rcafe\b'").Should().Be("{b:café}");

        static string Styled(string text) => WordText.Styled(new WordText(Print(text, "docx")).Paragraphs[0]);
    }

    /// <summary>
    ///  Text that fills a page goes on in the next one; after a page that ended early, a page starts.
    /// </summary>
    [TestMethod]
    public void BreaksPagesWhereTheyEndedEarly()
    {
        string line = "A line of a paragraph that goes on for more than one page as\r\n";
        string text = $"Alone\r\n\f{string.Concat(Enumerable.Repeat(line, 70))}\fThe end\r\n";
        WordText document = new(Print(text, "docx"));
        document.Lines.Should().HaveCount(3);
        Breaks("Alone").Should().BeFalse();
        Breaks("A line").Should().BeTrue();
        Breaks("The end").Should().BeTrue();
        bool Breaks(string start) => document.Find(start).ToString().Contains("pageBreakBefore", StringComparison.Ordinal);
    }

    /// <summary>
    ///  Lines of a picture's dots are one picture, where it was printed. One with text on it is behind the text.
    /// </summary>
    [TestMethod]
    public void HasPictures()
    {
        string dots = new('\u00FF', 60);
        string bar = Margin + "\eK\u003C\0" + dots + "\r\n";
        byte[] file = Print("Above\r\n\eA\b" + bar + bar + "\e2\r\nBelow\r\n", "docx");
        WordText document = new(file);
        document.Lines.Should().Equal("Above", "", "Below");
        document.Paragraphs[1].ToString().Should().Contain("cx=\"919480\"", "from the first of sixty dots 1/60 inch apart to the end of the last")
            .And.Contain("wp:inline");

        Encoding.Latin1.GetString(WordText.Bytes(file, "word/media/image1.png")).Should().StartWith("\u0089PNG");

        file = Print("\eK\u003C\0" + dots + "\rOn it\r\n", "docx");
        WordText.Part(file, "word/document.xml").Should().Contain("behindDoc=\"1\"");
        new WordText(file).Lines.Should().Contain("On it");

        // All the lines on a picture stay where they are, whatever they would be without it.
        string line = "A line of text that is long enough for the next one to go on  it";
        string over = string.Concat(Enumerable.Repeat($"\eK\u003C\0{dots}\r{line}\r\n", 3));
        new WordText(Print(over, "docx")).Lines.Should().Equal(line, line, line);
    }

    /// <summary>
    ///  The layout as printed has a paragraph for each line, at its place.
    /// </summary>
    [TestMethod]
    public void KeepsTheLinesAsPrinted()
    {
        string text = Lines(
            """
              A paragraph of two lines, which is long enough for them to be
            wrapped where they are.

            Below
            """);

        WordText document = new(Print(text, "docx", keepsLines: true));
        document.Lines.Should().Equal(
            "  A paragraph of two lines, which is long enough for them to be",
            "wrapped where they are.",
            "",
            "Below");

        // A page that starts lower than another has blank lines at its top.
        document = new(Print("One\r\n\f\r\n\r\nTwo\r\n", "docx", keepsLines: true));
        document.Lines.Should().Equal("One", "", "", "Two");

        // Lines two apart have space between them, and are no higher than others.
        document = new(Print(string.Concat(Enumerable.Repeat("Line\r\n\r\n", 5)), "docx", keepsLines: true));
        foreach (XElement line in document.Paragraphs)
        {
            WordText.Setting(line, "spacing", "line").Should().Be("240", "a sixth of an inch");
        }
    }

    /// <summary>
    ///  Plain text has the lines where they were printed, and a form feed after each page.
    /// </summary>
    [TestMethod]
    public void WritesPlainText()
    {
        string text = "Name\t\eEValue\eF\r\n\r\n  cafe\b'\r\n\f\r\nLast";
        Encoding.UTF8.GetString(Print(text, "txt")).Should().Be("Name    Value\n\n  café\n\f\nLast\n\f");
    }

    /// <summary>
    ///  The document has the printer's characters as fonts, each hidden with its key, which are whole TrueType files.
    /// </summary>
    [TestMethod]
    public void EmbedsTheFonts()
    {
        byte[] file = Print("Plain \eEbold\eF \e4slanted\e5\r\n", "docx");
        XDocument table = XDocument.Parse(WordText.Part(file, "word/fontTable.xml"));
        table.ToString().Should().Contain("w:name=\"MX-80 12pt\"");
        byte[][] fonts = Fonts(file);
        fonts.Should().HaveCount(3);
        foreach (byte[] bytes in fonts)
        {
            bytes.AsSpan(0, 4).ToArray().Should().Equal(0, 1, 0, 0);
            int tables = bytes[5];
            int profile = Enumerable.Range(0, tables).Select(index => 12 + (16 * index)).First(
                entry => bytes.AsSpan(entry, 4).SequenceEqual("maxp"u8));

            bytes[profile + 15].Should().Be(32, "the table's version 1.0 has 32 bytes");
            Sum(bytes).Should().Be(0xB1B0AFBA, "the file's checksum is as the head table's adjustment makes it");
        }
    }

    /// <summary>
    ///  Text in one of the printer's modes has the named style that turns the font's set on, with the head's own
    ///  underline, and is bold and slanted as in any document.
    /// </summary>
    [TestMethod]
    public void ModesAreTheFontsOwn()
    {
        const string Text = "Plain \eEbold\eF \u000Fsmall\u0012 \eW\u0001wide\eW\0 \eGtwice\eH \e-\u0001line\e-\0 "
            + "\u000F\e-\u0001both\e-\0\u0012 \eS\0up\eT\r\n";

        byte[] file = Print(Text, "docx", keepsLines: true);
        XNamespace word = "http://schemas.openxmlformats.org/wordprocessingml/2006/main";
        XNamespace word2010 = "http://schemas.microsoft.com/office/word/2010/wordml";
        Dictionary<string, XElement> runs = new WordText(file).Paragraphs[0].Elements(word + "r")
            .GroupBy(run => run.Value.Trim())
            .ToDictionary(group => group.Key, group => group.First());

        Style("Plain").Should().BeNull();
        Style("bold").Should().BeNull();
        runs["bold"].Descendants(word + "b").Should().ContainSingle();
        Style("small").Should().Be("MX80Compressed");
        Style("wide").Should().Be("MX80Wide");
        Style("twice").Should().Be("MX80DoubleStrike");
        Style("line").Should().Be("MX80Underline");
        Style("both").Should().Be("MX80CompressedUnderline");
        Style("up").Should().Be("MX80Superscript");
        runs.Values.SelectMany(run => run.Descendants(word + "w").Concat(run.Descendants(word + "u"))).Should().BeEmpty();

        XDocument styles = XDocument.Parse(WordText.Part(file, "word/styles.xml"));
        XElement both = styles.Descendants(word + "style").Single(style => style.Attribute(word + "styleId")?.Value == "MX80CompressedUnderline");
        both.Element(word + "name")?.Attribute(word + "val")?.Value.Should().Be("MX-80 Compressed Underline");
        both.Descendants(word2010 + "styleSet").Single().Attribute(word2010 + "id")?.Value.Should().Be("4");
        both.Descendants(word2010 + "ligatures").Single().Attribute(word2010 + "val")?.Value.Should().Be("historicalDiscretional");

        string? Style(string text) => runs[text].Descendants(word + "rStyle").SingleOrDefault()?.Attribute(word + "val")?.Value;
    }

    /// <summary>
    ///  A document has what its text uses of the fonts, or the complete ones. What it has is as in the complete ones,
    ///  under the same numbers.
    /// </summary>
    [TestMethod]
    public void EmbedsWhatIsUsedOrAll()
    {
        const string Text = "Plain \u000Fsmall\u0012 \e4slanted\e5\r\n";
        byte[][] used = Fonts(Print(Text, "docx"));
        used.Should().HaveCount(2);
        TrueTypeGlyphs regular = new(used[0]);
        TrueTypeGlyphs complete = new(Mx80Font.Font.ToTrueType(isBold: false, isItalic: false));
        regular.SetName("ss04").Should().Be("Compressed");
        ((Action)(() => regular.SetName("ss01"))).Should().Throw<InvalidOperationException>();
        foreach (char character in "small")
        {
            regular.Read(character).Dots.Should().Equal(complete.Read(character).Dots);
            regular.Read(character, "ss04").Should().BeEquivalentTo(complete.Read(character, "ss04"));
        }

        byte[][] all = Fonts(PrinterJob.Convert(
            Encoding.Latin1.GetBytes(Text),
            "docx",
            Mx80Printer.Fonts,
            keepsLines: false,
            takeSheet => Mx80Printer.Create(feedsAfterReturn: false, takeSheet),
            embedsCompleteFonts: true));

        all.Should().HaveCount(4);
        all[0].Should().Equal(Mx80Font.Font.ToTrueType(isBold: false, isItalic: false));
        all[3].Should().Equal(Mx80Font.Font.ToTrueType(isBold: true, isItalic: true));
        used.Sum(font => font.Length).Should().BeLessThan(all.Sum(font => font.Length) / 5);
    }

    /// <summary>
    ///  A font with only one of its modes has that mode's dots as the complete one does, for every printer's font.
    /// </summary>
    [TestMethod]
    public void AModeAloneIsAsInTheCompleteFont()
    {
        foreach (PrinterFont font in PrinterModel.All.SelectMany(model => model.Fonts))
        {
            foreach (bool isBold in (ReadOnlySpan<bool>)[false, true])
            {
                TrueTypeGlyphs complete = new(font.ToTrueType(isBold, isItalic: false));
                for (int index = 0; index < font.Modes.Count; index++)
                {
                    TrueTypeGlyphs alone = new(TrueTypeFont.Write(font, isBold, isItalic: false, new(1u << index, HasUnderline: false)));
                    string set = $"ss{font.Modes[index].Set:00}";
                    char letter = font.Modes[index].Upright.Count == 0 ? 'G' : (char)font.Modes[index].Upright[0].Character.Value;
                    alone.Read(letter, set).Should().BeEquivalentTo(complete.Read(letter, set), $"it is {font.Name}'s {set}");
                }
            }
        }
    }

    /// <summary>
    ///  Word narrows the characters of a density that the Centronics 779's font has no mode for, however near it is to
    ///  one.
    /// </summary>
    /// <param name="density">The characters to the inch.</param>
    /// <param name="percent">How wide they are, of the font's own.</param>
    [TestMethod]
    [DataRow(10.4, 96)]
    [DataRow(12, 83)]
    [DataRow(15.7, 64)]
    public void WordNarrowsOtherDensities(double density, int percent)
    {
        byte[] file = PrinterJob.Convert(
            "NARROW\r\n"u8.ToArray(),
            "docx",
            Centronics779Printer.Fonts,
            keepsLines: true,
            take => Centronics779Printer.Create(feedsAfterReturn: false, density, take));

        WordText.Part(file, "word/document.xml").Should().Contain($"<w:w w:val=\"{percent}\" />");
    }

    /// <summary>
    ///  The FX-80's elite and compressed characters are its font's own, and its proportional ones, which the printer
    ///  always emphasizes, aren't bold.
    /// </summary>
    [TestMethod]
    public void TheFx80sModesAreItsFonts()
    {
        byte[] file = PrinterJob.Convert(
            Encoding.Latin1.GetBytes("\eMelite\eP \ep\u0001own widths\ep\0\r\n"),
            "docx",
            FxPrinter.Fonts(FxPrinterModel.Fx80),
            keepsLines: true,
            takeSheet => FxPrinter.Create(FxPrinterModel.Fx80, feedsAfterReturn: false, takeSheet));

        string document = WordText.Part(file, "word/document.xml");
        document.Should().Contain("w:val=\"FX80Elite\"").And.Contain("w:val=\"FX80PropText\"").And.NotContain("<w:b />").And.NotContain("<w:w ");
        WordText.Part(file, "word/fontTable.xml").Should().Contain("FX-80 12pt").And.Contain("FX-80 Prop 12pt");
        Fonts(file).Should().HaveCount(2);
    }

    /// <summary>
    ///  A line that isn't ended is printed too, and a file of nothing is a document.
    /// </summary>
    [TestMethod]
    public void PrintsTheLastLine()
    {
        new WordText(Print("No end", "docx")).Lines.Should().Equal("No end");
        new WordText(Print("", "docx")).Lines.Should().Equal("");
        Print("As it is\e", "prn").Should().Equal("As it is\e"u8.ToArray());
        using ZipArchive archive = new(new MemoryStream(Print("", "docx", keepsLines: true)));
        archive.GetEntry("[Content_Types].xml").Should().NotBeNull();
    }

    // ECMA-376 part 4, 2.8.1: the first 32 bytes are exclusive-ored with the key's, the last first.
    private static byte[][] Fonts(byte[] file)
    {
        XDocument table = XDocument.Parse(WordText.Part(file, "word/fontTable.xml"));
        string[] keys = [.. table.Descendants().Attributes().Where(key => key.Name.LocalName == "fontKey").Select(key => key.Value)];
        byte[][] fonts = new byte[keys.Length][];
        for (int font = 0; font < keys.Length; font++)
        {
            fonts[font] = WordText.Bytes(file, string.Create(CultureInfo.InvariantCulture, $"word/fonts/font{font + 1}.odttf"));
            byte[] key = Convert.FromHexString(keys[font].Trim('{', '}').Replace("-", "", StringComparison.Ordinal));
            for (int index = 0; index < 32; index++) { fonts[font][index] ^= key[15 - (index % 16)]; }
        }

        return fonts;
    }

    private static uint Sum(byte[] bytes)
    {
        uint sum = 0;
        for (int index = 0; index < bytes.Length; index++) { sum += (uint)bytes[index] << (8 * (3 - (index % 4))); }
        return sum;
    }

    private static WordText Flow(string text) => new(Print(Lines(text), "docx"));

    private static string Lines(string text) => text.ReplaceLineEndings("\r\n") + "\r\n";

    private static byte[] Print(string text, string format, bool keepsLines = false) => PrinterJob.Convert(
        Encoding.Latin1.GetBytes(text),
        format,
        Mx80Printer.Fonts,
        keepsLines,
        takeSheet => Mx80Printer.Create(feedsAfterReturn: false, takeSheet));
}
