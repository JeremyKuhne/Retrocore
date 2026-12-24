// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A page of a printer with nine pins, read by the places its dots go.
/// </summary>
/// <param name="sheet">The page from the file.</param>
/// <param name="stepsPerInch">The paper's steps to the inch: Epson's 216, or Star's 144.</param>
internal sealed class EpsonPage((string Paper, int Width, int Height, byte[] Dots) sheet, int stepsPerInch = 216)
{
    private const int ColumnsPerInch = 720;
    private const int DotWidth = 8;

    // The rows are as fine as the printer's paper needs.
    private readonly int _rowsPerInch = sheet.Height / 11;

    private readonly int _stride = (sheet.Width + 7) / 8;

    /// <summary>
    ///  Gets the paper's width and height in points.
    /// </summary>
    public string Paper => sheet.Paper;

    /// <summary>
    ///  Gets whether it has no dots.
    /// </summary>
    public bool IsBlank => !sheet.Dots.AsSpan().ContainsAnyExcept((byte)0);

    /// <summary>
    ///  Gets whether a dot is at a place.
    /// </summary>
    /// <param name="steps">How far the line is below the first one, in the paper's steps.</param>
    /// <param name="pin">The pin, from 0 for the head's top one.</param>
    /// <param name="column">The place from the left of the head's 8 inches, in 1/720 inch.</param>
    /// <returns>Whether there is one.</returns>
    public bool HasDot(int steps, int pin, int column)
    {
        int left = (ColumnsPerInch / 4) + column;
        int y = (_rowsPerInch / 2) + (steps * _rowsPerInch / stepsPerInch) + (pin * _rowsPerInch / 72) + 3;
        for (int x = left; x < left + DotWidth; x++)
        {
            if ((sheet.Dots[(y * _stride) + (x >> 3)] & (0x80 >> (x & 7))) == 0) { return false; }
        }

        return true;
    }

    /// <summary>
    ///  Gets a pin's row of dots in a line, a number sign for each, up to the last.
    /// </summary>
    /// <param name="steps">How far the line is below the first one, in the paper's steps.</param>
    /// <param name="pin">The pin, from 0 for the head's top one.</param>
    /// <param name="dots">The places for a dot in the 8-inch line; without it, two for each dot of a character.</param>
    /// <returns>The dots.</returns>
    public string Row(int steps, int pin, int dots = 960)
    {
        char[] text = new char[dots];
        for (int dot = 0; dot < dots; dot++)
        {
            text[dot] = HasDot(steps, pin, dot * 8 * ColumnsPerInch / dots) ? '#' : '.';
        }

        return new string(text).TrimEnd('.');
    }

    /// <summary>
    ///  Gets a character's nine rows at 10 to the inch, of nine places each.
    /// </summary>
    /// <param name="steps">How far its line is below the first one, in the paper's steps.</param>
    /// <param name="column">Its place in the line, from 0.</param>
    /// <returns>The rows, a number sign for a dot.</returns>
    public string[] Character(int steps, int column) =>
        [.. Enumerable.Range(0, 9).Select(pin => Row(steps, pin).PadRight(960, '.').Substring(12 * column, 9))];
}
