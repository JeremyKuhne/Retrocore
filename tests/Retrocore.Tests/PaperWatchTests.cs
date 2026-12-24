// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  A printer's paper as somebody looks at it, and the picture of a sheet.
/// </summary>
[TestClass]
public class PaperWatchTests
{
    private const long TicksPerSecond = 1000;

    /// <summary>
    ///  Somebody who starts to look sees the sheets that came out before, those that come out later, the one in the
    ///  printer, and the head's place. A new job starts with new paper.
    /// </summary>
    [TestMethod]
    public void WatchHasTheJobsSheets()
    {
        FxPrinter printer = new(FxPrinterModel.Fx80, TicksPerSecond, "a test") { IsInstant = true };
        PrinterJob job = (PrinterJob)(printer.Device.Job ?? throw new AssertFailedException());
        Send("ONE\r\n\f");
        printer.Advance(2 * TicksPerSecond);
        PaperWatch watch = job.Watch();
        PaperWatch gone = job.Watch();
        gone.Stop();
        watch.Sheets.Should().HaveCount(2);
        Words(0).Should().Be("ONE");
        watch.Sheets[1].Should().BeNull("nothing is on it yet");
        int step = watch.Paper.StepsPerInch / 6;
        watch.HeadPosition.Should().Be(watch.Paper.SheetSteps + (watch.Paper.StepsPerInch / 2));

        Send("TWO\r\n");
        Words(1).Should().Be("TWO");
        watch.HeadPosition.Should().Be(watch.Paper.SheetSteps + (watch.Paper.StepsPerInch / 2) + step);
        PrintedSheet? second = watch.Sheets[1];
        Send("\fTHREE\r\n");
        printer.Advance(2 * TicksPerSecond);
        watch.Sheets.Should().HaveCount(3);
        watch.Sheets[1].Should().BeSameAs(second);
        Words(2).Should().Be("THREE");
        gone.Sheets.Should().HaveCountLessThan(3);

        job.End();
        watch.Sheets.Should().Equal([null]);
        watch.HeadPosition.Should().Be(watch.Paper.StepsPerInch / 2);

        string Words(int sheet) => string.Concat((watch.Sheets[sheet]?.Text ?? []).Select(text => text.Character));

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
    ///  A sheet's picture has the ink of its dots, whether it is drawn at once or as it is printed, and says which rows
    ///  changed.
    /// </summary>
    [TestMethod]
    public void PictureTakesNewStrikes()
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = FxPrinter.Create(FxPrinterModel.Fx80, feedsAfterReturn: true, sheets.Add);
        printer.Print("FIRST LINE\r"u8);
        PrintedSheet sheet = printer.LoadedSheets[0] ?? throw new AssertFailedException();
        SheetPicture live = new(printer.Paper);
        live.Draw(sheet: null).Should().Be((0, 0));
        (int row, int count) = live.Draw(sheet);
        (row, count).Should().Be((81, 16), "the pins are from 1/2 inch down, at 648 rows to the inch");
        live.Draw(sheet).Should().Be((0, 0));
        printer.Print("SECOND LINE\r"u8);
        (row, count) = live.Draw(sheet);
        (row, count).Should().Be((108, 16));

        SheetPicture whole = new(printer.Paper);
        whole.Draw(sheet);
        whole.Ink.SequenceEqual(live.Ink).Should().BeTrue();
        byte[] dots = sheet.Draw();
        int stride = (printer.Paper.Width + 7) / 8;
        byte[] expected = new byte[whole.Ink.Length];
        for (int y = 0; y < whole.Height; y++)
        {
            for (int x = 0; x < whole.Width; x++)
            {
                int ink = 0;
                for (int pixel = 0; pixel < 16; pixel++)
                {
                    int column = (x * SheetPicture.CellSize) + (pixel % 4);
                    int line = (y * SheetPicture.CellSize) + (pixel / 4);
                    ink += dots[(line * stride) + (column / 8)] >> (7 - (column % 8)) & 1;
                }

                expected[(y * whole.Width) + x] = (byte)(ink * 255 / 16);
            }
        }

        whole.Ink.SequenceEqual(expected).Should().BeTrue();

        live.Draw(sheet: null).Should().Be((0, live.Height), "another sheet starts again");
        live.Ink.ContainsAnyExcept((byte)0).Should().BeFalse();
    }

    /// <summary>
    ///  A sheet in more than black has the color of each place's ink, whether it is drawn at once or as it is printed.
    /// </summary>
    [TestMethod]
    public void PictureHasTheRibbonsColors()
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter printer = ImageWriter.Create(ImageWriterModel.ImageWriter2, feedsAfterReturn: true, sheets.Add);
        printer.Print("\eV0020\u007F\r"u8);
        PrintedSheet sheet = printer.LoadedSheets[0] ?? throw new AssertFailedException();
        SheetPicture live = new(printer.Paper);
        live.Draw(sheet);
        live.Colors.IsEmpty.Should().BeTrue();
        printer.Print("\eK1\eV0020\u007F\r\eK5\eV0020\u007F\r"u8);
        live.Draw(sheet);

        // An inch down and a quarter in, and a sixth further down for each line; a place is 4 of 432 to the inch.
        Color(108).Should().Be((0, 0, 0));
        Color(108 + 18).Should().Be(PrinterInks.Color(PrinterInk.Yellow));
        Color(108 + 36).Should().Be(PrinterInks.Color(PrinterInk.Yellow | PrinterInk.Cyan));
        SheetPicture whole = new(printer.Paper);
        whole.Draw(sheet);
        whole.Colors.SequenceEqual(live.Colors).Should().BeTrue();
        whole.Ink.SequenceEqual(live.Ink).Should().BeTrue();
        live.Draw(sheet: null);
        live.Colors.IsEmpty.Should().BeTrue();

        (byte, byte, byte) Color(int row)
        {
            uint color = live.Colors[((row + 2) * live.Width) + 27 + 3];
            return ((byte)(color >> 16), (byte)(color >> 8), (byte)color);
        }
    }
}
