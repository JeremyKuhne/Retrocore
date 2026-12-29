// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A character as the head of one of Epson's printers, or Star's, strikes it.
/// </summary>
/// <param name="unicode">The character, in Unicode, an italic one's upright.</param>
/// <param name="columns">Its columns of dots from the left, bit 0 the head's top pin.</param>
/// <param name="isItalic">Whether it is slanted.</param>
internal sealed class EpsonCharacter(char unicode, ushort[] columns, bool isItalic)
{
    /// <summary>
    ///  Gets the character, in Unicode, an italic one's upright.
    /// </summary>
    public char Unicode => unicode;

    /// <summary>
    ///  Gets its columns of dots from the left, bit 0 the head's top pin: half a dot apart, or a quarter of one with
    ///  <see cref="SecondColumns"/>.
    /// </summary>
    public ushort[] Columns => columns;

    /// <summary>
    ///  Gets what the head strikes in a second pass, 1/216 inch lower, for a character of near letter quality.
    /// </summary>
    public ushort[] SecondColumns { get; init; } = [];

    /// <summary>
    ///  Gets whether it is slanted.
    /// </summary>
    public bool IsItalic => isItalic;

    /// <summary>
    ///  Gets the half dot that its space starts at where characters have widths of their own.
    /// </summary>
    public int Start { get; init; }

    /// <summary>
    ///  Gets the width of its space there, in half dots.
    /// </summary>
    public int Width { get; init; } = 12;

    /// <summary>
    ///  Gets how many of the pins from the top it has no dots for because it hangs below the line, on a printer whose
    ///  small characters hang too.
    /// </summary>
    public int Drop { get; init; }

    /// <summary>
    ///  Gets its columns when it is half as high, with the even rows of the first pass and the odd ones of the second, or
    ///  none where they are every other row of its own.
    /// </summary>
    public ushort[] SmallColumns { get; init; } = [];

    /// <summary>
    ///  Gets whether it is a line or a block, which is as high as the lines are apart: it has twelve rows, and stays as it
    ///  is as a superscript or a subscript.
    /// </summary>
    public bool IsLineHigh { get; init; }

    /// <summary>
    ///  Gets whether it has no dots.
    /// </summary>
    public bool IsBlank =>
        !columns.AsSpan().ContainsAnyExcept((ushort)0) && !SecondColumns.AsSpan().ContainsAnyExcept((ushort)0);
}
