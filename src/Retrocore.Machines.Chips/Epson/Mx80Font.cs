// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices.Documents;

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

    private static PrinterFont? s_font;

    /// <summary>
    ///  Gets the characters as a font.
    /// </summary>
    internal static PrinterFont Font => s_font ??= new(
        "Retrocore MX-80",
        [.. Glyphs(First, Italic)],
        [.. Glyphs(Italic, Last + 1)]);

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

    private static IEnumerable<PrinterGlyph> Glyphs(int first, int end)
    {
        for (int character = first; character < end; character++)
        {
            if (s_characters[character - First] is { Length: > 0 } columns)
            {
                yield return new(Unicode((byte)character), columns);
            }
        }
    }
}
