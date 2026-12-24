// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  What a sheet has for a document: its lines of characters and its pictures.
/// </summary>
/// <param name="Format">The paper.</param>
/// <param name="Lines">The lines, from the top.</param>
/// <param name="Pictures">The pictures, from the top.</param>
internal sealed record PrintedPage(
    PaperFormat Format,
    IReadOnlyList<PrintedLine> Lines,
    IReadOnlyList<PrintedPicture> Pictures)
{
    /// <summary>
    ///  Gets whether nothing is on it.
    /// </summary>
    public bool IsBlank => Lines.Count == 0 && Pictures.Count == 0;

    /// <summary>
    ///  Reads a sheet.
    /// </summary>
    /// <param name="sheet">The sheet.</param>
    /// <returns>What is on it.</returns>
    internal static PrintedPage Read(PrintedSheet sheet) =>
        new(sheet.Format, PrintedLine.Read(sheet), ReadPictures(sheet));

    // The lines of dots that a program sends for a picture touch each other, or nearly.
    private static List<PrintedPicture> ReadPictures(PrintedSheet sheet)
    {
        PaperFormat format = sheet.Format;
        List<PrintedPicture> pictures = [];
        List<PrinterStrike> gathered = [];
        int bottom = 0;
        foreach (PrinterStrike strike in sheet.Strikes.Where(strike => strike.IsPicture).OrderBy(Top))
        {
            if (gathered.Count != 0 && Top(strike) > bottom + (2 * format.PinRows)) { End(); }
            int last = strike.Row + (BitOperations.Log2(strike.Pins) * format.PinRows) + format.Dot.Count;
            bottom = gathered.Count == 0 ? last : Math.Max(bottom, last);
            gathered.Add(strike);
        }

        End();
        return pictures;

        int Top(PrinterStrike strike) => strike.Row + (BitOperations.TrailingZeroCount(strike.Pins) * format.PinRows);

        void End()
        {
            int left = gathered.Count == 0 ? 0 : gathered.Min(strike => strike.Column);
            int top = gathered.Count == 0 ? 0 : Math.Max(0, gathered.Min(Top));
            int width = gathered.Count == 0 ? 0 : gathered.Max(strike => strike.Column) + PaperFormat.MaximumDotWidth - left;
            int height = Math.Min(bottom, format.Height) - top;
            if (width > 0 && height > 0)
            {
                byte[] image = gathered.Any(strike => strike.Ink != PrinterInk.Black)
                    ? PngImage.WriteInks(sheet.DrawInks(gathered, left, top, width, height), width, height)
                    : PngImage.Write(sheet.Draw(gathered, left, top, width, height), width, height);

                pictures.Add(new(left, top, width, height, image));
            }

            gathered.Clear();
        }
    }
}
