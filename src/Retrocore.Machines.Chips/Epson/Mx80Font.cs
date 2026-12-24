// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The characters of Epson's MX-80 with Graftrax Plus: the 95 of ASCII, the same ones in italics 128 higher, five
///  symbols for other languages and eleven to draw lines with.
/// </summary>
/// <remarks>
///  <para>
///   Read from the charts of the <i>MX Printer Manual: Graftrax Plus</i> (Epson America, 1982), appendix F. Each
///   character has twelve places for a dot in a row, of which the first nine can have one.
///  </para>
/// </remarks>
internal static partial class Mx80Font
{
    private const int First = 0x20;
    private const int Last = 0xFE;
    private const int Italic = 0xA0;
    private const int FirstSymbol = 129;

    // What the characters from 129 to 159 are; the control codes are among them.
    private const string Symbols = "£¨´`§┌\0\0\0\0\0\0\0\0\0\0\0\0\0\0┐├┤┬└┘\0│─┴┼";

    /// <summary>
    ///  Gets a character's dots.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>
    ///  Its columns of dots from the left, bit 0 the head's top pin, or nothing for a code without a character.
    /// </returns>
    internal static ReadOnlySpan<ushort> Columns(byte character) =>
        character is >= First and <= Last ? s_characters[character - First] : [];

    /// <summary>
    ///  Gets a character in Unicode.
    /// </summary>
    /// <param name="character">A character that has dots.</param>
    /// <returns>The Unicode character, an italic one's upright.</returns>
    internal static char Unicode(byte character) => character switch
    {
        >= Italic => (char)(character & 0x7F),
        >= FirstSymbol => Symbols[character - FirstSymbol],
        _ => (char)character
    };
}
