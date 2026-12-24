// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  Lays a document out with every line where it was printed.
/// </summary>
internal static class PrintedLayout
{
    /// <summary>
    ///  Lays pages out.
    /// </summary>
    /// <param name="format">The paper.</param>
    /// <param name="pages">The pages.</param>
    /// <returns>The document.</returns>
    internal static DocumentLayout Lay(PaperFormat format, IReadOnlyList<PrintedPage> pages)
    {
        // Pages start with the highest line that any has.
        int top = pages.Where(page => page.Lines.Count != 0)
            .Select(page => page.Lines[0].Top(format))
            .DefaultIfEmpty(format.RowsPerInch / 2)
            .Min();

        List<DocumentParagraph> paragraphs = [];
        foreach (PrintedPage page in pages)
        {
            int first = paragraphs.Count;

            // Lines further apart than usual have space between them, which a page's last one doesn't need below it.
            int pitch = Math.Min(LinePitch([page]), format.RowsPerInch / 6);
            int row = top - pitch;
            foreach (PrintedLine line in page.Lines)
            {
                AddLine(line, line.Row - row, pitch);
                row = line.Row;
            }

            // A page of pictures alone has a line to hold them.
            if (paragraphs.Count == first) { paragraphs.Add(New(pitch)); }
            paragraphs[first].StartsPage = first != 0;
            paragraphs[first].IsPlacedOnPage = true;
            paragraphs[first].Behind.AddRange(page.Pictures.Select(picture => (picture, picture.Row)));
        }

        return new(format, format.LeftEdge, format.Width - format.LeftEdge, top, format.Height, paragraphs);

        DocumentParagraph New(int height) => new()
        {
            Left = format.LeftEdge,
            First = format.LeftEdge,
            Right = format.Width,
            LineHeight = height,
            IsLineExact = true
        };

        void AddLine(PrintedLine line, int rows, int pitch)
        {
            // Empty paragraphs are the blank lines, if there is a whole number of them. Characters twice as high take
            // the last one's space.
            if (rows > 0 && rows % pitch == 0)
            {
                int height = Math.Min(rows / pitch, line.IsTall ? 2 : 1);
                for (int blank = rows / pitch; blank > height; blank--)
                {
                    paragraphs.Add(New(pitch));
                }

                rows = height * pitch;
            }

            DocumentParagraph paragraph = New(rows > 0 ? Math.Min(rows, pitch) : pitch);
            paragraph.SpaceBefore = Math.Max(0, rows - paragraph.LineHeight);
            paragraph.AddPlaced(line.Characters, format.LeftEdge);
            paragraphs.Add(paragraph);
        }
    }

    /// <summary>
    ///  Gets the rows that most lines are from the ones above.
    /// </summary>
    /// <param name="pages">The pages.</param>
    /// <returns>The rows; those of 6 lines to the inch when there are too few lines to tell.</returns>
    internal static int LinePitch(IReadOnlyList<PrintedPage> pages)
    {
        Dictionary<int, int> counts = [];
        foreach (PrintedPage page in pages)
        {
            for (int index = 1; index < page.Lines.Count; index++)
            {
                int rows = page.Lines[index].Row - page.Lines[index - 1].Row;
                if (rows <= page.Format.RowsPerInch / 2) { counts[rows] = counts.GetValueOrDefault(rows) + 1; }
            }
        }

        // Two lines or three with a blank one between them don't say that every other line is blank.
        int usual = pages[0].Format.RowsPerInch / 6;
        (int most, int count) = counts.Count == 0 ? new(usual, 0) : counts.MaxBy(rows => (rows.Value, -rows.Key));
        return count < 3 && most % usual == 0 ? usual : most;
    }
}
