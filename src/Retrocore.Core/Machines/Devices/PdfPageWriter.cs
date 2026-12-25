// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.IO.Compression;

namespace Retrocore.Machines.Devices;

/// <summary>
///  Writes a page printer's pages as a PDF document that is whole after each page: each one is added at the end, as an
///  incremental update (ISO 32000-1, section 7.5.6), so the pages before it stay as they are in the file.
/// </summary>
public sealed class PdfPageWriter
{
    private const int CatalogObject = 1;
    private const int PagesObject = 2;
    private const int FirstPageObject = 3;

    private readonly List<string> _pages;
    private long _length;
    private long _lastTable;
    private int _nextObject = FirstPageObject;
    private int _textFont;

    /// <summary>
    ///  Creates the writer of a new document.
    /// </summary>
    public PdfPageWriter() => _pages = [];

    private PdfPageWriter(PdfPageWriter other)
    {
        _pages = [.. other._pages];
        _length = other._length;
        _lastTable = other._lastTable;
        _nextObject = other._nextObject;
        _textFont = other._textFont;
    }

    /// <summary>
    ///  Gets another writer that goes on with the same document, for pages that may not stay in it.
    /// </summary>
    /// <returns>The writer.</returns>
    internal PdfPageWriter Copy() => new(this);

    /// <summary>
    ///  Starts a new document: the next page is its first.
    /// </summary>
    public void StartDocument()
    {
        _length = 0;
        _lastTable = 0;
        _nextObject = FirstPageObject;
        _textFont = 0;
        _pages.Clear();
    }

    /// <summary>
    ///  Gets the bytes that add a page to the document.
    /// </summary>
    /// <param name="image">
    ///  The page's dots: rows from the top, each starting on a byte, a dot a bit, the leftmost the highest, 1 for black.
    /// </param>
    /// <param name="width">The dots in a row.</param>
    /// <param name="height">The rows.</param>
    /// <param name="pageWidth">The paper's width in points, 72 to the inch.</param>
    /// <param name="pageHeight">The paper's height in points.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="ArgumentException">The image isn't as large as its width and height say.</exception>
    public byte[] WritePage(ReadOnlySpan<byte> image, int width, int height, double pageWidth, double pageHeight) =>
        WritePage(image, isInks: false, width, height, pageWidth, pageHeight, text: null);

    /// <summary>
    ///  Gets the bytes that add a dot matrix printer's sheet to the document as a page. Its characters are behind the
    ///  dots, unseen, for a reader to find and copy.
    /// </summary>
    /// <param name="sheet">The sheet.</param>
    /// <returns>The bytes.</returns>
    public byte[] WritePage(PrintedSheet sheet)
    {
        ArgumentNullException.ThrowIfNull(sheet);
        PaperFormat format = sheet.Format;
        return WritePage(
            sheet.HasColor ? sheet.DrawInks() : sheet.Draw(),
            sheet.HasColor,
            format.Width,
            format.Height,
            format.WidthPoints,
            format.HeightPoints,
            sheet.Text.Count == 0 ? null : PdfText.Show(sheet));
    }

    // An image of inks is as PrintedSheet draws them, and another has a bit for each dot.
    private byte[] WritePage(
        ReadOnlySpan<byte> image,
        bool isInks,
        int width,
        int height,
        double pageWidth,
        double pageHeight,
        string? text)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(width, 1);
        ArgumentOutOfRangeException.ThrowIfLessThan(height, 1);
        if (image.Length != (isInks ? (width + 1) / 2 : (width + 7) / 8) * height)
        {
            throw new ArgumentException($"{width} x {height} dots don't take {image.Length} bytes.", nameof(image));
        }

        using MemoryStream output = new();
        int page = _nextObject;
        _nextObject += 3;
        _pages.Add($"{page} 0 R");
        string size = string.Create(CultureInfo.InvariantCulture, $"{pageWidth:0.###} {pageHeight:0.###}");
        string matrix = string.Create(CultureInfo.InvariantCulture, $"{pageWidth:0.###} 0 0 {pageHeight:0.###}");
        long catalogAt = 0;
        if (_pages.Count == 1)
        {
            // The second line's four bytes past 7F say that the file is binary.
            Write(output, "%PDF-1.4\n%");
            output.Write([0xE2, 0xE3, 0xCF, 0xD3, (byte)'\n']);
            catalogAt = Position(output);
            Write(output, $"{CatalogObject} 0 obj\n<< /Type /Catalog /Pages {PagesObject} 0 R >>\nendobj\n");
        }

        long pagesAt = Position(output);
        string kids = string.Join(' ', _pages);
        Write(output, $"{PagesObject} 0 obj\n<< /Type /Pages /Count {_pages.Count} /Kids [{kids}] >>\nendobj\n");

        List<long> fontAt = [];
        if (text is not null && _textFont == 0)
        {
            // The first page with text brings the font, whose objects follow the page's.
            _textFont = _nextObject;
            foreach (string item in PdfText.FontObjects(_textFont))
            {
                fontAt.Add(Position(output));
                Write(output, $"{_nextObject++} 0 obj\n{item}\nendobj\n");
            }
        }

        string font = text is null ? "" : $"/Font << /{PdfText.FontName} {_textFont} 0 R >> ";
        long pageAt = Position(output);
        Write(output, $"{page} 0 obj\n<< /Type /Page /Parent {PagesObject} 0 R /MediaBox [0 0 {size}] ");
        Write(output, $"/Contents {page + 1} 0 R /Resources << /XObject << /Page {page + 2} 0 R >> {font}>> >>\nendobj\n");

        long contentsAt = Position(output);
        string contents = $"{text}q {matrix} 0 0 cm /Page Do Q";
        Write(output, $"{page + 1} 0 obj\n<< /Length {contents.Length} >>\nstream\n{contents}\nendstream\nendobj\n");

        long imageAt = Position(output);
        byte[] packed = Compress(isInks ? Widen(image, width) : image);
        Write(output, $"{page + 2} 0 obj\n<< /Type /XObject /Subtype /Image /Width {width} /Height {height} ");
        Write(output, isInks
            ? $"/ColorSpace [/Indexed /DeviceRGB {PrinterInks.Count - 1} <{System.Convert.ToHexString(PrinterInks.Palette)}>] /BitsPerComponent 8 "
            : "/ColorSpace /DeviceGray /BitsPerComponent 1 /Decode [1 0] ");

        Write(output, "/Filter /FlateDecode ");
        Write(output, $"/Length {packed.Length} >>\nstream\n");
        output.Write(packed);
        Write(output, "\nendstream\nendobj\n");

        long tableAt = Position(output);
        if (_pages.Count == 1)
        {
            Write(output, $"xref\n0 {_nextObject}\n0000000000 65535 f \n");
            WriteEntry(output, catalogAt);
            WriteEntry(output, pagesAt);
        }
        else
        {
            Write(output, $"xref\n{PagesObject} 1\n");
            WriteEntry(output, pagesAt);
            Write(output, $"{page} {_nextObject - page}\n");
        }

        WriteEntry(output, pageAt);
        WriteEntry(output, contentsAt);
        WriteEntry(output, imageAt);
        fontAt.ForEach(offset => WriteEntry(output, offset));
        string previous = _pages.Count == 1 ? "" : $" /Prev {_lastTable}";
        Write(output, $"trailer\n<< /Size {_nextObject} /Root {CatalogObject} 0 R{previous} >>\n");
        Write(output, $"startxref\n{tableAt}\n%%EOF\n");

        _lastTable = tableAt;
        _length += output.Length;
        return output.ToArray();
    }

    private long Position(MemoryStream output) => _length + output.Position;

    // Gives each pixel of an image of inks a byte. Four bits would do, but Acrobat Reader takes seconds to start printing a
    // sheet of them, and has been seen not to.
    private static byte[] Widen(ReadOnlySpan<byte> inks, int width)
    {
        int stride = (width + 1) / 2;
        byte[] pixels = new byte[inks.Length / stride * width];
        for (int index = 0; index < pixels.Length; index++)
        {
            (int row, int column) = Math.DivRem(index, width);
            byte pair = inks[(row * stride) + (column >> 1)];
            pixels[index] = (byte)((column & 1) == 0 ? pair >> 4 : pair & 0x0F);
        }

        return pixels;
    }

    private static byte[] Compress(ReadOnlySpan<byte> data)
    {
        using MemoryStream packed = new();
        using (ZLibStream stream = new(packed, CompressionLevel.Optimal, leaveOpen: true))
        {
            stream.Write(data);
        }

        return packed.ToArray();
    }

    private static void WriteEntry(MemoryStream output, long offset) =>
        Write(output, string.Create(CultureInfo.InvariantCulture, $"{offset:D10} 00000 n \n"));

    private static void Write(MemoryStream output, string text) =>
        output.Write(System.Text.Encoding.ASCII.GetBytes(text));
}
