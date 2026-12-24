// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A character as an ImageWriter prints it.
/// </summary>
/// <param name="Symbol">The character, in Unicode.</param>
/// <param name="Columns">
///  Its columns of dots from the left, bit 0 the top row: one for each wire, or two if <paramref name="IsFine"/>.
/// </param>
/// <param name="ColumnsPerCell">
///  How many columns a character of a fixed width takes; <see cref="StandardColumns"/> are a dot apart.
/// </param>
/// <param name="IsProportional">Whether it has a width of its own, and its columns are a dot apart.</param>
/// <param name="IsFine">Whether its rows are half as far apart as the wires, for two passes of the head.</param>
/// <param name="Face">The number of its font.</param>
internal readonly record struct ImageWriterGlyph(
    char Symbol,
    uint[] Columns,
    int ColumnsPerCell = ImageWriterGlyph.StandardColumns,
    bool IsProportional = false,
    bool IsFine = false,
    int Face = 0)
{
    /// <summary>
    ///  How many dots the pitches count for a character.
    /// </summary>
    internal const int StandardColumns = 8;
}
