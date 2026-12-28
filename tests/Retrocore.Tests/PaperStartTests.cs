// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  Where a printer's pages start, and its paper moved to the next one by its owner.
/// </summary>
[TestClass]
public class PaperStartTests
{
    private const long TicksPerSecond = 1000;

    /// <summary>
    ///  Gets the printers' names.
    /// </summary>
    public static IEnumerable<object[]> Printers =>
        from model in PrinterModel.All where model.Fonts.Count > 0 select new object[] { model.Id };

    /// <summary>
    ///  Each printer starts its pages at the perforation when it is told to, the next ones too, and only goes on to
    ///  another sheet when something is on the one at its head.
    /// </summary>
    /// <param name="id">The printer.</param>
    [TestMethod]
    [DynamicData(nameof(Printers))]
    public void EachPrinterStartsPagesWhereItIsTold(string id)
    {
        PrinterModel model = PrinterModel.Find(id) ?? throw new AssertFailedException();
        List<PrintedSheet> sheets = [];
        PrinterSwitches switches = new(FeedsAfterReturn: true, IsInstant: true, KeepsLines: false, Density: 10, StartsAtPerforation: false);
        IPagePrinter printer = model.Create(switches, sheets.Add);
        long margin = printer.HeadPosition;
        margin.Should().BePositive();

        printer.StartNextPage();
        printer.HeadPosition.Should().Be(margin, "the paper is at the start of a page");
        printer.StartsAtPerforation = true;
        printer.HeadPosition.Should().Be(0, "paper that nothing is on moves at once");
        printer.StartsAtPerforation = false;
        printer.HeadPosition.Should().Be(margin);
        printer.StartsAtPerforation = true;

        // A line that is only gathered is printed on its own page, and the next page starts with the next one.
        printer.Print("A"u8);
        printer.StartNextPage();
        printer.HeadPosition.Should().Be(printer.Paper.SheetSteps);
        printer.StartNextPage();
        printer.HeadPosition.Should().Be(printer.Paper.SheetSteps, "nothing is on this sheet");
        printer.Print("B\r"u8);
        printer.TakePaper();
        printer.HeadPosition.Should().Be(0, "new paper starts there too");
        sheets.Should().HaveCount(2);
        sheets.Should().AllSatisfy(sheet =>
        {
            PaperFormat format = sheet.Format;
            sheet.Text.Should().NotBeEmpty();
            int top = sheet.Text.Min(text => text.Row);
            top.Should().Be(sheet.FirstRow);
            if (id == "centronics779")
            {
                top.Should().Be(0, "its paper only moves by whole lines");
            }
            else
            {
                // The eighth pin, or the last of a head that has seven, is within half a step of the perforation.
                int pins = id is "mps801" or "mps803" or "dmp100" or "ml80" ? 7 : 8;
                int step = format.RowsPerInch / format.StepsPerInch;
                (top + ((pins - 1) * format.PinRows)).Should().BeInRange(-step / 2, step / 2);
            }
        });
    }

    /// <summary>
    ///  The line of dots that The Print Shop tests the paper's position with, a byte's last pin, is at the perforation, as
    ///  its manual wants it. Paper that is printed on stays where it is when the setting changes.
    /// </summary>
    [TestMethod]
    public void TheLastPinOfAByteIsAtThePerforation()
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = FxPrinter.Create(FxPrinterModel.Jx80, feedsAfterReturn: false, sheets.Add);
        printer.StartsAtPerforation = true;
        printer.Print([0x1B, (byte)'K', 1, 0, 0x01, (byte)'\r']);
        printer.StartsAtPerforation = false;
        printer.Print([0x1B, (byte)'K', 1, 0, 0x01, (byte)'\r']);
        printer.TakePaper();
        sheets.Should().ContainSingle();
        sheets[0].Strikes.Should().HaveCount(2);
        sheets[0].Strikes.Select(strike => strike.Row + (System.Numerics.BitOperations.Log2(strike.Pins) * printer.Paper.PinRows))
            .Should().AllBeEquivalentTo(0);
    }

    /// <summary>
    ///  Paper that was only fed goes back to the start of its page, and a page that ran over onto the next sheet has that
    ///  one passed over too.
    /// </summary>
    [TestMethod]
    public void OnlyPrintedSheetsArePassed()
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = FxPrinter.Create(FxPrinterModel.Jx80, feedsAfterReturn: true, sheets.Add);
        long margin = printer.HeadPosition;
        printer.Print("\r\r\r"u8);
        printer.HeadPosition.Should().BeGreaterThan(margin);
        printer.StartNextPage();
        printer.HeadPosition.Should().Be(margin);

        for (int line = 0; line < 65; line++) { printer.Print("A\r"u8); }
        long sheet = printer.Paper.SheetSteps;
        printer.StartNextPage();
        printer.TakePaper();
        sheets.Should().HaveCount(2, "the last lines ran over onto the second");

        // The page is the printer's too: a form feed goes on from its start.
        printer.Print("A\r\r\r"u8);
        printer.StartNextPage();
        printer.HeadPosition.Should().Be(sheet + margin);
        printer.Print("A\f"u8);
        printer.HeadPosition.Should().Be(sheet + margin, "the first sheet is torn off, and the paper is on the third");
    }

    /// <summary>
    ///  A file has the pages as they came out, though they are printed again for it: with the paper moved, and started
    ///  elsewhere, where its owner did that, also after a job that ended.
    /// </summary>
    [TestMethod]
    public void AFileHasThePaperAsItWasMoved()
    {
        FxPrinter printer = new(FxPrinterModel.Jx80, TicksPerSecond, "a test")
        {
            IsInstant = true,
            StartsAtPerforation = true
        };

        PrinterJob job = (PrinterJob)(printer.Device.Job ?? throw new AssertFailedException());
        Send("GONE\r\n");
        job.StartNextPage();
        Send("GONE TOO\r\n");
        job.End();

        Send("ONE\r\n");
        MediaActions.Device(printer.Device, "nextPage", []);
        printer.StartsAtPerforation = false;
        Send("TWO\r\n");
        MediaActions.Device(printer.Device, "nextPage", []);
        Send("THREE\r\n");
        printer.Advance(3 * TicksPerSecond);

        PaperWatch watch = job.Watch();
        watch.Sheets.Should().HaveCount(3);
        Tops().Should().Equal(-7 * watch.Paper.PinRows, watch.Paper.FirstRow, watch.Paper.FirstRow);
        PdfPages.Read(job.Save("pdf")).Should().HaveCount(2, "the third is still in the printer");
        System.Text.Encoding.UTF8.GetString(job.Save("txt")).Should().Contain("ONE").And.Contain("TWO").And.NotContain("GONE");

        IEnumerable<int> Tops() => watch.Sheets.Select(sheet => sheet?.Text.Min(text => text.Row) ?? -1);

        void Send(string text)
        {
            foreach (char character in text)
            {
                printer.Strobe((byte)character);
                while ((printer.Lines & PrinterLines.Busy) != 0) { printer.Advance(1); }
            }
        }
    }

    /// <summary>
    ///  A line whose dots are all at the bottom of one sheet is that sheet's text too, though the next one is near.
    /// </summary>
    [TestMethod]
    public void TextIsOnTheSheetThatHasItsDots()
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = FxPrinter.Create(FxPrinterModel.Jx80, feedsAfterReturn: true, sheets.Add);
        printer.StartsAtPerforation = true;

        // Lines of 10/72 inch, of which the last is 6/216 inch above the next sheet.
        printer.Print([0x1B, (byte)'A', 10]);
        for (int line = 0; line < 80; line++) { printer.Print("A\r"u8); }
        printer.TakePaper();
        sheets.Should().ContainSingle().Which.Text.Should().HaveCount(80);
    }

    /// <summary>
    ///  A line that reaches back over the edge isn't on a sheet that had come out, in a file that is named later too.
    /// </summary>
    [TestMethod]
    public void AFileNamedLaterHasNothingOnASheetThatWasOut()
    {
        FxPrinter printer = new(FxPrinterModel.Jx80, TicksPerSecond, "a test")
        {
            IsInstant = true,
            StartsAtPerforation = true
        };

        PrinterJob job = (PrinterJob)(printer.Device.Job ?? throw new AssertFailedException());
        PaperWatch early = job.Watch();
        Send("A\r\n\f");
        printer.Advance(3 * TicksPerSecond);
        Send("B\r\n");
        PaperWatch late = job.Watch();
        int strikes = early.Sheets[0]?.Strikes.Count ?? 0;
        strikes.Should().BePositive();
        (late.Sheets[0]?.Strikes.Count).Should().Be(strikes);

        void Send(string text)
        {
            foreach (char character in text)
            {
                printer.Strobe((byte)character);
                while ((printer.Lines & PrinterLines.Busy) != 0) { printer.Advance(1); }
            }
        }
    }

    /// <summary>
    ///  A sheet that the head reached with none of the pins that struck is blank, and a page starts on it.
    /// </summary>
    [TestMethod]
    public void ASheetOnlyTheHeadReachedIsBlank()
    {
        PaperFormat format = FxPrinter.Create(FxPrinterModel.Jx80, feedsAfterReturn: true, static _ => { }).Paper;
        PrinterPaper paper = new(format, format.StepsPerInch / 2, pins: 9, static _ => { });
        paper.Feed((int)format.SheetSteps - (format.StepsPerInch / 2) - (8 * format.StepsPerInch / 72));
        paper.Strike(0, 0x01);
        paper.Feed(30);
        paper.FeedToNextSheet();
        paper.Position.Should().Be(format.SheetSteps + (format.StepsPerInch / 2));
        paper.Strike(0, 0x01);
        paper.FeedToNextSheet();
        paper.Position.Should().Be((2 * format.SheetSteps) + (format.StepsPerInch / 2));
    }

    /// <summary>
    ///  A text file has the blank lines that a program leaves at the top of a page itself.
    /// </summary>
    /// <param name="startsAtPerforation">Whether the page starts at the perforation.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ATextFileKeepsTheProgramsOwnMargin(bool startsAtPerforation)
    {
        PrinterModel model = PrinterModel.Find("jx80") ?? throw new AssertFailedException();
        byte[] text = PrinterJob.Convert("\r\r\r\r\r\rA\r"u8, "txt", model.Fonts, keepsLines: true, Create);
        System.Text.Encoding.UTF8.GetString(text).Should().StartWith("\n\n\n\n\n\nA\n");

        IPagePrinter Create(Action<PrintedSheet> takeSheet)
        {
            IPagePrinter printer = FxPrinter.Create(FxPrinterModel.Jx80, feedsAfterReturn: true, takeSheet);
            printer.StartsAtPerforation = startsAtPerforation;
            return printer;
        }
    }

    /// <summary>
    ///  A sheet that has only blanks from before the pages started elsewhere has its first line where they start now.
    /// </summary>
    [TestMethod]
    public void ASheetWithBlanksStartsWherePagesDoNow()
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = FxPrinter.Create(FxPrinterModel.Jx80, feedsAfterReturn: true, sheets.Add);
        printer.Print(" \r"u8);
        printer.StartsAtPerforation = true;
        printer.StartNextPage();
        printer.HeadPosition.Should().Be(0);
        printer.Print("A\r"u8);
        printer.TakePaper();
        sheets.Should().ContainSingle().Which.FirstRow.Should().Be(-7 * printer.Paper.PinRows);
    }

    /// <summary>
    ///  A setting that changes on a printed page leaves the program's own form feeds where they were, until the owner
    ///  starts a page or loads paper.
    /// </summary>
    /// <param name="startsAtPerforation">Whether pages start at the perforation after the change.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AProgramsFormFeedKeepsTheOldStart(bool startsAtPerforation)
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = FxPrinter.Create(FxPrinterModel.Jx80, feedsAfterReturn: true, sheets.Add);
        printer.StartsAtPerforation = !startsAtPerforation;
        printer.Print("A\r"u8);
        printer.StartsAtPerforation = startsAtPerforation;
        printer.Print("\f\r\r\r\r\r\rB\r"u8);
        printer.StartNextPage();
        printer.Print("C\r"u8);
        printer.TakePaper();
        printer.Print("D\r"u8);
        printer.TakePaper();
        sheets.Should().HaveCount(4);

        // Six lines are an inch.
        int[] rows = [.. sheets.Select(sheet => sheet.Text.Min(text => text.Row) - sheet.FirstRow)];
        rows.Should().Equal(0, printer.Paper.RowsPerInch, 0, 0);
        sheets[1].FirstRow.Should().Be(sheets[0].FirstRow);
        sheets[2].FirstRow.Should().NotBe(sheets[0].FirstRow);
        sheets[3].FirstRow.Should().Be(sheets[2].FirstRow);
    }

    /// <summary>
    ///  Only a dot matrix printer has paper to move, and says so.
    /// </summary>
    [TestMethod]
    public void OnlyAPagePrinterHasANextPage()
    {
        ParallelPort port = new(TicksPerSecond, "a test");
        Operations(port.Device).Should().NotContain("nextPage");
        Action move = () => MediaActions.Device(port.Device, "nextPage", []);
        move.Should().Throw<ArgumentException>().WithMessage("*does not support nextPage*");
        port.Connect(new Mx80Printer(TicksPerSecond, "a test"));
        Operations(port.Device).Should().Contain("nextPage");
        move.Should().NotThrow();

        static IEnumerable<string?> Operations(IDevice device) =>
            (DeviceJson.Write(device)["operations"] as JsonArray ?? []).Select(operation => (string?)operation);
    }

    /// <summary>
    ///  The launch's option says where pages start, and so does the command that prints a saved file.
    /// </summary>
    [TestMethod]
    public void TheOptionSaysWherePagesStart()
    {
        LaunchPrinter.Switches([]).StartsAtPerforation.Should().BeFalse();
        LaunchPrinter.Switches(new() { ["printerPaper"] = "margin" }).StartsAtPerforation.Should().BeFalse();
        Action refused = () => LaunchPrinter.Switches(new() { ["printerPaper"] = "top" });
        refused.Should().Throw<ArgumentException>().WithMessage("printerPaper must be margin or perforation.");
        ParallelPort port = new(TicksPerSecond, "a test");
        LaunchPrinter.Connect(new() { ["printer"] = "jx80", ["printerPaper"] = "perforation" }, port);
        port.Printer.Should().BeAssignableTo<IPagePrinter>().Which.HeadPosition.Should().Be(0);

        // 66 lines from the margin run onto a second sheet, and from the perforation they fill one.
        string folder = Directory.CreateTempSubdirectory("retrocore-paper-").FullName;
        try
        {
            string raw = Path.Join(folder, "a.prn");
            string pdf = Path.Join(folder, "a.pdf");
            File.WriteAllText(raw, string.Concat(Enumerable.Repeat("LINE\r\n", 66)));
            PrintCommand.Run([raw, pdf, "--printer", "jx80"]).Should().Be(0);
            PdfPages.Read(File.ReadAllBytes(pdf)).Should().HaveCount(2);
            PrintCommand.Run([raw, pdf, "--printer", "jx80", "--paper", "perforation"]).Should().Be(0);
            PdfPages.Read(File.ReadAllBytes(pdf)).Should().HaveCount(1);
            PrintCommand.Run([raw, pdf, "--paper", "top"]).Should().Be(2);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
