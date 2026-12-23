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
    ///  An image is as many bytes as its rows take.
    /// </summary>
    [TestMethod]
    public void TheImageFitsItsSize()
    {
        Action wrong = () => new PdfPageWriter().WritePage([1, 2, 3], 9, 1, 100, 100);
        wrong.Should().Throw<ArgumentException>().WithMessage("9 x 1 dots*3 bytes*");
    }
}
