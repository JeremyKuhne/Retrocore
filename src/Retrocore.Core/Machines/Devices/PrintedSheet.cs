// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using System.Runtime.InteropServices;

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
    public byte[] Draw() => Draw(_strikes, left: 0, top: 0, Format.Width, Format.Height);

    /// <summary>
    ///  Draws some of the dots, on a part of the sheet.
    /// </summary>
    /// <param name="strikes">The strikes to draw.</param>
    /// <param name="left">The part's first column.</param>
    /// <param name="top">Its first row.</param>
    /// <param name="width">How many columns it has.</param>
    /// <param name="height">How many rows it has.</param>
    /// <returns>Its rows from the top, as <see cref="Draw()"/> gives the sheet's.</returns>
    internal byte[] Draw(IEnumerable<PrinterStrike> strikes, int left, int top, int width, int height)
    {
        int stride = Stride(width);
        byte[] pixels = new byte[stride * height];
        foreach (PrinterStrike strike in strikes) { Stamp(pixels, stride, Format, strike, left, top); }
        return pixels;
    }

    /// <summary>
    ///  Gets how many bytes a row of pixels has.
    /// </summary>
    /// <param name="width">How many pixels.</param>
    /// <returns>The bytes.</returns>
    internal static int Stride(int width) => (width + 7) / 8;

    /// <summary>
    ///  Gets the strikes from one on.
    /// </summary>
    /// <param name="index">The strike's number.</param>
    /// <returns>The strikes, until the next is added.</returns>
    internal ReadOnlySpan<PrinterStrike> StrikesFrom(int index) => CollectionsMarshal.AsSpan(_strikes)[index..];

    /// <summary>
    ///  Draws a strike's dots, on a part of a sheet.
    /// </summary>
    /// <param name="pixels">The part's rows, as <see cref="Draw()"/> gives a sheet's.</param>
    /// <param name="stride">How many bytes each has.</param>
    /// <param name="format">What the sheet is.</param>
    /// <param name="strike">The strike.</param>
    /// <param name="left">The part's first column.</param>
    /// <param name="top">Its first row.</param>
    internal static void Stamp(Span<byte> pixels, int stride, PaperFormat format, PrinterStrike strike, int left, int top)
    {
        int column = strike.Column - left;
        int height = pixels.Length / stride;
        for (uint pins = strike.Pins; pins != 0; pins &= pins - 1)
        {
            int first = strike.Row - top + (BitOperations.TrailingZeroCount(pins) * format.PinRows);
            for (int row = 0; row < format.Dot.Count; row++)
            {
                int y = first + row;
                if (y < 0 || y >= height)
                {
                    continue;
                }

                // The dot's row, moved to its place in three bytes.
                int ink = format.Dot[row] << (24 - PaperFormat.MaximumDotWidth) >> (column & 7);
                int start = column >> 3;
                for (int index = 0; index < 3; index++)
                {
                    if (start + index >= 0 && start + index < stride)
                    {
                        pixels[(y * stride) + start + index] |= (byte)(ink >> (16 - (8 * index)));
                    }
                }
            }
        }
    }
}
