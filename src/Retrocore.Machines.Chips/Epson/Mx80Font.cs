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
    private const int FirstAccent = 130;
    private const int LastAccent = 132;

    // What the characters from 129 to 159 are; the control codes are among them.
    private const string Symbols = "£¨´`§┌\0\0\0\0\0\0\0\0\0\0\0\0\0\0┐├┤┬└┘\0│─┴┼";

    private static PrinterFont? s_font;

    /// <summary>
    ///  Gets the characters as a font. The slanted ones have the symbols and lines upright beside them, as the printer
    ///  prints those in italics too.
    /// </summary>
    internal static PrinterFont Font => s_font ??= new(
        $"MX-80 {PrinterFont.NaturalSize}pt",
        [.. Glyphs(First, Italic)],
        [.. Glyphs(Italic, Last + 1), .. Glyphs(FirstSymbol, Italic)])
    {
        Printer = "Epson MX-80",
        Source = "Dot charts of the MX Printer Manual: Graftrax Plus (1982), appendix F.",
        Accents = [.. Glyphs(FirstAccent, LastAccent + 1)],
        Modes = EpsonFontModes.Create(s_slashedZero, s_italicSlashedZero, hasElite: false, emphasizesSmall: false)
    };

    /// <summary>
    ///  Gets a character.
    /// </summary>
    /// <param name="code">The code that prints it.</param>
    /// <returns>The character, or null for a code without one.</returns>
    internal static EpsonCharacter? Character(byte code) =>
        code is >= First and <= Last ? s_struck[code - First] : null;

    private static EpsonCharacter? Character(ushort[]? columns, int index)
    {
        int code = First + index;
        return columns is null ? null : new(Unicode(code), columns, isItalic: code >= Italic);
    }

    private static char Unicode(int code) => code switch
    {
        >= Italic => (char)(code & 0x7F),
        >= FirstSymbol => Symbols[code - FirstSymbol],
        _ => (char)code
    };

    private static IEnumerable<PrinterGlyph> Glyphs(int first, int end)
    {
        for (int code = first; code < end; code++)
        {
            if (s_struck[code - First] is { } character)
            {
                yield return new(character.Unicode, [.. character.Columns.Select(pins => (uint)pins)]);
            }
        }
    }
}
