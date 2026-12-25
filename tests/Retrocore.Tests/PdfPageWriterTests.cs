// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  The PDF documents that a page printer's pages go into.
/// </summary>
[TestClass]
public class PdfPageWriterTests
{
    /// <summary>
    ///  The document can be read after each page, with every page so far in it.
    /// </summary>
    [TestMethod]
    public void TheDocumentIsWholeAfterEachPage()
    {
        PdfPageWriter writer = new();
        using MemoryStream file = new();
        byte[][] images = [[0x80, 0x00, 0x01, 0x80], [0xFF], [0x12, 0x34, 0x56]];
        (int Width, int Height)[] sizes = [(9, 2), (8, 1), (5, 3)];
        for (int page = 0; page < images.Length; page++)
        {
            file.Write(writer.WritePage(images[page], sizes[page].Width, sizes[page].Height, 612, 792.5));
            var pages = PdfPages.Read(file.ToArray());
            pages.Should().HaveCount(page + 1);
            for (int index = 0; index <= page; index++)
            {
                pages[index].Paper.Should().Be("612 792.5");
                pages[index].Width.Should().Be(sizes[index].Width);
                pages[index].Height.Should().Be(sizes[index].Height);
                pages[index].Dots.Should().Equal(images[index]);
            }
        }

        // A new document starts from its own beginning.
        writer.StartDocument();
        PdfPages.Read(writer.WritePage([1], 8, 1, 100, 100)).Should().ContainSingle();
    }

    /// <summary>
    ///  A sheet with colors has a byte for each pixel, the inks that are there, also when it is an odd number wide.
    /// </summary>
    [TestMethod]
    public void EachColoredPixelHasAByte()
    {
        PaperFormat format = new()
        {
            WidthPoints = 72,
            HeightPoints = 72,
            ColumnsPerInch = 9,
            RowsPerInch = 3,
            StepsPerInch = 3,
            LeftEdge = 0,
            PinRows = 1,
            Dot = [0xE000]
        };

        // The first two overlap, and the last is cut off by the sheet's edge.
        PrintedSheet sheet = new(format);
        sheet.Add(new PrinterStrike(1, 1, 1, Ink: PrinterInk.Cyan));
        sheet.Add(new PrinterStrike(3, 1, 1, Ink: PrinterInk.Yellow));
        sheet.Add(new PrinterStrike(8, 2, 1, Ink: PrinterInk.Magenta));
        (_, int width, int height, byte[] pixels) = PdfPages.Read(new PdfPageWriter().WritePage(sheet)).Should().ContainSingle().Which;
        (width, height).Should().Be((9, 3));
        pixels.Should().Equal(
            0, 0, 0, 0, 0, 0, 0, 0, 0,
            0, 4, 4, 5, 1, 1, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0, 2);
    }

    /// <summary>
    ///  An image is as many bytes as its rows take.
    /// </summary>
    [TestMethod]
    public void TheImageFitsItsSize()
    {
        Action wrong = () => new PdfPageWriter().WritePage([1, 2, 3], 9, 1, 100, 100);
        wrong.Should().Throw<ArgumentException>().WithMessage("9 x 1 dots*3 bytes*");
    }
}
