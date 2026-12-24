// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Commodore.Printers;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The MPS-801's and MPS-803's commands, speed and lines, as their manuals tell of them.
/// </summary>
[TestClass]
public class Mps801PrinterTests
{
    // A line of text, and one of a picture on each printer, in 1/144 inch.
    private const int Line = 24;
    private const int Picture801 = 16;
    private const int Picture803 = 14;

    /// <summary>
    ///  A character has five dots and a blank, seven rows high, 80 to a line of 480 dots; the 81st goes to the next line.
    /// </summary>
    [TestMethod]
    public void PrintsEightyCharactersALine()
    {
        CommodorePage page = Print($"{new string('H', 81)}{{13}}");
        page.Lines.Should().Equal(new string('H', 80), "H");
        page.Places.Should().Equal(0, Line);
        page.Dots(0, 0, 7, 7).Should().Equal(
            "#...#.#",
            "#...#.#",
            "#...#.#",
            "#####.#",
            "#...#.#",
            "#...#.#",
            "#...#.#");

        page.Width(0).Should().Be((0, 479));
        page.Width(Line).Should().Be((0, 5));
    }

    /// <summary>
    ///  Secondary address 7 prints the business set, and CHR$(17) and CHR$(145) change the set to the end of the line.
    /// </summary>
    [TestMethod]
    public void HasTwoSets()
    {
        CommodorePage page = CommodorePage.Print(
            Mps801,
            60,
            (0, CommodorePage.Codes("AB{193}{17}AB{193}{145}AB{13}AB{13}")),
            (7, CommodorePage.Codes("AB{193}{145}AB{17}AB{13}AB{13}")))[0];

        page.Lines.Should().Equal("AB♠abAAB", "AB", "abAABab", "ab");
    }

    /// <summary>
    ///  CHR$(14) prints twice as wide, 40 to a line, until CHR$(15).
    /// </summary>
    [TestMethod]
    public void PrintsTwiceAsWide()
    {
        CommodorePage page = Print("{14}I{15}I{13}{14}" + new string('X', 41) + "{13}");
        page.Dots(0, 0, 18, 1).Should().Equal("..######.....###..");
        page.Lines[1].Should().HaveLength(40);
        page.Lines[2].Should().Be("X", "it stays wide on the next line");
        page.Width(2 * Line).End.Should().Be(10);
    }

    /// <summary>
    ///  CHR$(18) prints white on black until CHR$(146) or the line's end.
    /// </summary>
    [TestMethod]
    public void PrintsReversed()
    {
        CommodorePage page = Print("{18}H{146}H{18}H{13}H{13}");
        page.Dots(0, 0, 12, 2).Should().Equal(".###.##...#.", ".###.##...#.");
        page.Text.Select(text => text.Styles).Should().Equal(
            PrintedStyles.Reversed,
            PrintedStyles.None,
            PrintedStyles.Reversed,
            PrintedStyles.None);
    }

    /// <summary>
    ///  After a quotation mark codes that do something print as reversed characters, up to the next one or the line's
    ///  end, as a listing shows them.
    /// </summary>
    [TestMethod]
    public void ShowsCodesInQuotes()
    {
        CommodorePage page = Print("\"{147}{17}\"{14}A{13}\"{13}{14}A{13}");
        page.Text.Take(5).Select(text => (text.Character.ToString(), text.Styles)).Should().Equal(
            ("\"", PrintedStyles.None),
            ("♥", PrintedStyles.Reversed),
            ("Q", PrintedStyles.Reversed),
            ("\"", PrintedStyles.None),
            ("A", PrintedStyles.None));

        page.Text[4].Width.Should().Be(2 * page.Text[0].Width);
    }

    /// <summary>
    ///  CHR$(16) goes to a character's place, given as two digits, and CHR$(27)CHR$(16) to a dot's, in two bytes.
    /// </summary>
    [TestMethod]
    public void GoesToAPlace()
    {
        CommodorePage page = Print("{16}10H{27}{16}{1}{44}H{13}");
        page.Dots(0, 0, 66, 1)[0].TrimEnd('.').Should().Be($"{new string('.', 60)}#...#");
        page.Dots(0, 300, 6, 1).Should().Equal("#...#.");
        page.Width(0).Should().Be((60, 305));
    }

    /// <summary>
    ///  A picture's bytes are columns, their lowest bit the top dot, in lines that touch; CHR$(26) repeats one.
    /// </summary>
    /// <param name="is803">Whether it is the MPS-803.</param>
    /// <param name="line">How far the lines are apart, in 1/144 inch.</param>
    [TestMethod]
    [DataRow(false, Picture801)]
    [DataRow(true, Picture803)]
    public void PrintsPictures(bool is803, int line)
    {
        CommodorePage page = Print("{8}{129}{130}{26}{3}{255}{13}{26}{0}{193}{13}{15}A{13}A{13}", is803);
        page.Places.Should().Equal(0, line, 2 * line, (2 * line) + Line);
        page.Dots(0, 0, 6, 7).Should().Equal(
            "#.###.",
            ".####.",
            "..###.",
            "..###.",
            "..###.",
            "..###.",
            "..###.");

        page.Width(line).Should().Be((0, 256));
        page.Lines.Should().Equal("A", "A");
    }

    /// <summary>
    ///  What a program sends goes at the printer's own speed, with 90 characters in the buffer: a line of 80 takes the
    ///  MPS-801 1.6 seconds at 50 characters a second, and its carriage 0.32, and the paper 0.2.
    /// </summary>
    /// <param name="is803">Whether it is the MPS-803.</param>
    /// <param name="microseconds">How long a line takes.</param>
    [TestMethod]
    [DataRow(false, 2_120_000)]
    [DataRow(true, 1_583_333)]
    public void PrintsAtItsOwnSpeed(bool is803, int microseconds)
    {
        Mps801Printer printer = new(is803 ? Mps801Model.Mps803 : Mps801Model.Mps801);
        for (int line = 0; line < 2; line++)
        {
            for (int column = 0; column < 80; column++) { printer.Receive((byte)'M'); }
            printer.Receive(13);
        }

        // The first line prints, and the second is in the buffer, which has room for nine more.
        for (int count = 0; count < 8; count++) { printer.Receive((byte)'M'); }
        printer.IsReady.Should().BeTrue();
        printer.Receive((byte)'M');
        printer.IsReady.Should().BeFalse();

        int time = 0;
        while (!printer.IsReady)
        {
            printer.StepCycle();
            time++;
        }

        time.Should().BeCloseTo(microseconds, 10_000);
    }

    /// <summary>
    ///  A page has 11 inches, the first line half an inch below its edge.
    /// </summary>
    [TestMethod]
    public void GoesToTheNextPage()
    {
        CommodorePage[] pages = CommodorePage.Print(
            Mps801,
            60,
            (0, [.. Enumerable.Range(0, 70).SelectMany(line => CommodorePage.Codes($"{line}{{13}}"))]));

        pages.Should().HaveCount(2);
        pages[0].Lines.Should().HaveCount(63);
        pages[1].Lines[0].Should().Be("63");
    }

    /// <summary>
    ///  The file of what was sent prints the same again, with the secondary addresses and a reset.
    /// </summary>
    [TestMethod]
    public void PrintsWhatWasSentAgain()
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = Mps801Printer.Create(Mps801Model.Mps801, sheets.Add);
        printer.Print([(byte)'A', 31, 0x67, (byte)'A', 13, 14, 31, 0, (byte)'A', 13, 31, 31, (byte)'B', 13]);
        printer.TakePaper();
        CommodorePage page = new(sheets[0], 60);
        page.Lines.Should().Equal("Aa", "A", "B");
        page.Width(Line).Should().Be((0, 5), "a reset ends wide characters");
    }

    /// <summary>
    ///  A reset is nothing to save, but what was printed before it is.
    /// </summary>
    [TestMethod]
    public void HasNothingToSaveAfterAReset()
    {
        Mps801Printer printer = new(Mps801Model.Mps801);
        printer.Reset();
        printer.Reset();
        printer.Device.Held.Length.Should().Be(0);
        printer.Receive((byte)'A');
        printer.Reset();
        printer.Device.Held.Length.Should().Be(3);
    }

    /// <summary>
    ///  Text and Word documents have the pictures as Unicode's characters, also those beyond 16 bits, and reversed ones
    ///  as white on black, blanks among them.
    /// </summary>
    [TestMethod]
    public void WritesItsPicturesAsText()
    {
        byte[] sent = CommodorePage.Codes("{176}{192}{174}{194}{13}{18}A B{146}C{13}");
        Encoding.UTF8.GetString(Document("txt")).Should().StartWith("┌─┐\U0001FB72\nA BC\n");
        WordText document = new(Document("docx"));
        document.Lines.Should().Equal("┌─┐\U0001FB72", "A BC");
        WordText.Styled(document.Paragraphs[1]).Should().Be("{color,shd:A B}C");

        byte[] Document(string format) => PrinterJob.Convert(
            sent,
            format,
            [Mps801Model.Mps801.Font],
            keepsLines: false,
            Mps801);
    }

    private static CommodorePage Print(string text, bool is803 = false) => CommodorePage.Print(
        is803 ? sheet => Mps801Printer.Create(Mps801Model.Mps803, sheet) : Mps801,
        60,
        (0, CommodorePage.Codes(text)))[0];

    private static IPagePrinter Mps801(Action<PrintedSheet> takeSheet) =>
        Mps801Printer.Create(Mps801Model.Mps801, takeSheet);
}
