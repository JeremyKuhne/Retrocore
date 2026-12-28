// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The page of text that a PC's display adapter shows, as the processor sees it: a character and its attribute in each
///  two bytes.
/// </summary>
/// <param name="Window">The address of the adapter's memory.</param>
/// <param name="WindowSize">The bytes of it, a power of 2, which the page goes round in.</param>
/// <param name="Start">The first character's place, counted in characters.</param>
/// <param name="Pitch">The characters from a row to the next.</param>
/// <param name="Columns">The characters shown of a row.</param>
/// <param name="Rows">The rows.</param>
/// <param name="IsShown">Whether the picture is on.</param>
internal readonly record struct PcTextPage(
    uint Window,
    int WindowSize,
    int Start,
    int Pitch,
    int Columns,
    int Rows,
    bool IsShown)
{
    /// <summary>
    ///  Reads the page.
    /// </summary>
    /// <param name="peek">Reads a byte of the processor's memory.</param>
    /// <returns>The rows, with spaces for the characters that aren't ASCII.</returns>
    internal string[] Read(Func<uint, byte> peek)
    {
        string[] rows = new string[Rows];
        char[] text = new char[Columns];
        for (int row = 0; row < rows.Length; row++)
        {
            for (int column = 0; column < text.Length; column++)
            {
                int address = (Start + (row * Pitch) + column) * 2;
                byte code = peek(Window + (uint)(address & (WindowSize - 1)));
                text[column] = code is >= 0x20 and < 0x7F ? (char)code : ' ';
            }

            rows[row] = new(text);
        }

        return rows;
    }
}
