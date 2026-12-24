// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  Sends a page printer's pages to its device's file as a PDF document (<see cref="PdfPageWriter"/>), which
///  starts again with each new file and after one that couldn't be written.
/// </summary>
/// <param name="device">The printer's device.</param>
public sealed class PdfPageOutput(OutputDevice device)
{
    private readonly PdfPageWriter _pages = new();

    private bool HasFailed => device.Media is { Warning: not null };

    /// <summary>
    ///  Adds a dot matrix printer's sheet as a page.
    /// </summary>
    /// <param name="sheet">The sheet.</param>
    public void AddSheet(PrintedSheet sheet)
    {
        ArgumentNullException.ThrowIfNull(sheet);
        PaperFormat format = sheet.Format;
        AddPage(sheet.Draw(), format.Width, format.Height, format.WidthPoints, format.HeightPoints);
    }

    /// <summary>
    ///  Adds a page.
    /// </summary>
    /// <param name="image">The page's dots, as <see cref="PdfPageWriter.WritePage"/> takes them.</param>
    /// <param name="width">The dots in a row.</param>
    /// <param name="height">The rows.</param>
    /// <param name="pageWidth">The paper's width in points, 72 to the inch.</param>
    /// <param name="pageHeight">The paper's height in points.</param>
    public void AddPage(ReadOnlySpan<byte> image, int width, int height, double pageWidth, double pageHeight)
    {
        if (device.Written == 0 && device.Held.IsEmpty)
        {
            _pages.StartDocument();
        }

        bool failedBefore = HasFailed;
        foreach (byte value in _pages.WritePage(image, width, height, pageWidth, pageHeight))
        {
            device.Send(value);
        }

        device.Flush();
        if (HasFailed && !failedBefore)
        {
            // Another file can't go on with this one's document, so it starts with the page that failed.
            _pages.StartDocument();
            device.Restart(_pages.WritePage(image, width, height, pageWidth, pageHeight));
        }
    }
}
