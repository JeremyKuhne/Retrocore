// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A character of a <see cref="PrinterFont"/>.
/// </summary>
/// <param name="Character">The character, in Unicode.</param>
/// <param name="Columns">
///  Its columns of dots from the left, as far apart as <see cref="PrinterFont.ColumnsPerInch"/> says. Bit 0 is the head's
///  top pin. In a fine font there are two bits for each pin, for what the head strikes in its first pass and in the
///  second.
/// </param>
/// <param name="Width">
///  The width of its space, which counts half dots but in a font with another <see cref="PrinterFont.WidthsPerInch"/>.
/// </param>
public readonly record struct PrinterGlyph(Rune Character, IReadOnlyList<uint> Columns, int Width = 12)
{
    /// <summary>
    ///  Creates a character that one UTF-16 unit has.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <param name="columns">Its <see cref="Columns"/>.</param>
    /// <param name="width">Its <see cref="Width"/>.</param>
    public PrinterGlyph(char character, IReadOnlyList<uint> columns, int width = 12)
        : this(new Rune(character), columns, width)
    {
    }

    /// <summary>
    ///  Gets how many blank columns the printer's chart has before the first of <see cref="Columns"/>, which a
    ///  proportional font leaves out. An accent goes over a letter where the chart has the two.
    /// </summary>
    public int Start { get; init; }
}
