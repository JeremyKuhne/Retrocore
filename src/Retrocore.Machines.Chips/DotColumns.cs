// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Works on the columns of dots that a printer's characters are.
/// </summary>
internal static class DotColumns
{
    /// <summary>
    ///  Reads columns that are written as the digits of base 64, as the tables of characters have them.
    /// </summary>
    /// <param name="digits">Their digits, the highest first.</param>
    /// <param name="digitsPerColumn">How many each has.</param>
    /// <returns>The columns.</returns>
    internal static uint[] Decode(string digits, int digitsPerColumn)
    {
        uint[] columns = new uint[digits.Length / digitsPerColumn];
        for (int index = 0; index < digits.Length; index++)
        {
            char digit = digits[index];
            int value = digit switch
            {
                >= 'a' => digit - 'a' + 26,
                >= 'A' => digit - 'A',
                >= '0' => digit - '0' + 52,
                '+' => 62,
                _ => 63
            };

            ref uint column = ref columns[index / digitsPerColumn];
            column = (column << 6) | (uint)value;
        }

        return columns;
    }

    /// <summary>
    ///  Gets the rows of a character that one pass of the head prints, when its rows are half as far apart as the pins.
    /// </summary>
    /// <param name="rows">The character's rows in a column, bit 0 the first that the pass prints.</param>
    /// <returns>The first, third, fifth and so on, by the pins that strike them.</returns>
    internal static uint EveryOther(uint rows)
    {
        uint pins = 0;
        for (int pin = 0; rows != 0; pin++, rows >>= 2)
        {
            pins |= (rows & 1) << pin;
        }

        return pins;
    }
}
