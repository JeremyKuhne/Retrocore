// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Devices;

/// <summary>
///  A sheet of a dot matrix printer's paper: the marks on it, in the order that they were made.
/// </summary>
/// <param name="format">What the sheet is.</param>
public sealed class PrintedSheet(PaperFormat format)
{
    private readonly List<PrinterStrike> _strikes = [];
    private readonly List<PrintedText> _text = [];

    /// <summary>
    ///  Gets what the sheet is.
    /// </summary>
    public PaperFormat Format { get; } = format;

    /// <summary>
    ///  Gets the head's strikes.
    /// </summary>
    public IReadOnlyList<PrinterStrike> Strikes => _strikes;

    /// <summary>
    ///  Gets the characters that the strikes print, for a printer that gives them.
    /// </summary>
    public IReadOnlyList<PrintedText> Text => _text;

    /// <summary>
    ///  Marks the sheet.
    /// </summary>
    /// <param name="strike">The pins that strike it.</param>
    internal void Add(PrinterStrike strike) => _strikes.Add(strike);

    /// <summary>
    ///  Says what strikes print.
    /// </summary>
    /// <param name="text">The character.</param>
    internal void Add(PrintedText text) => _text.Add(text);

    /// <summary>
    ///  Draws the sheet, as <see cref="PdfPageWriter"/> takes a page's image. What is off its edges isn't there.
    /// </summary>
    /// <returns>
    ///  The rows from the top, each starting on a byte, a pixel a bit, the leftmost the highest, 1 for ink.
    /// </returns>
    public byte[] Draw()
    {
        int height = Format.Height;
        int stride = (Format.Width + 7) / 8;
        byte[] pixels = new byte[stride * height];
        foreach (PrinterStrike strike in _strikes)
        {
            for (uint pins = strike.Pins; pins != 0; pins &= pins - 1)
            {
                int top = strike.Row + (BitOperations.TrailingZeroCount(pins) * Format.PinRows);
                for (int row = 0; row < Format.Dot.Count; row++)
                {
                    int y = top + row;
                    if (y < 0 || y >= height)
                    {
                        continue;
                    }

                    // The dot's row, moved to its place in three bytes.
                    int ink = Format.Dot[row] << (24 - PaperFormat.MaximumDotWidth) >> (strike.Column & 7);
                    int left = strike.Column >> 3;
                    for (int index = 0; index < 3; index++)
                    {
                        if (left + index >= 0 && left + index < stride)
                        {
                            pixels[(y * stride) + left + index] |= (byte)(ink >> (16 - (8 * index)));
                        }
                    }
                }
            }
        }

        return pixels;
    }
}
