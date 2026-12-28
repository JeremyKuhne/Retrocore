// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The characters of Okidata's Microline printers: ASCII, with a slash through the zero.
/// </summary>
/// <remarks>
///  <para>
///   The Microline 82A's and 83A's are read from the dot charts of the <i>Microline 82A Maintenance Manual</i> (Oki
///   Electric, M-520117), figure E-1, pages 175, 177 and 179: the set for the USA. Their nine pins have room for tails
///   below the line, two dots long on lines 1/6 inch apart and one dot on lines 1/8 inch apart.
///  </para>
///  <para>
///   The Microline 80's manual has no charts. Its capital letters and digits are read from a page that one printed in
///   1980, scanned at 600 dots to the inch. The others are from the charts of Oki's <i>Microline 82A/83A Character
///   Generator Programming</i> (M-520146), figures 26 to 29, whose capitals are the ones on that page but for a dot
///   here and there, with the forms for seven pins where there are any.
///  </para>
/// </remarks>
internal static partial class MicrolineFont
{
    private const char First = ' ';
    private const char Last = '~';

    private const string NinePinSource = "Dot charts of the Microline 82A Maintenance Manual (M-520117), figure E-1.";

    private static PrinterFont? s_font;
    private static PrinterFont? s_wideFont;
    private static PrinterFont? s_sevenPinFont;

    /// <summary>
    ///  Gets the characters of the Microline 82A as a font.
    /// </summary>
    internal static PrinterFont Font => s_font ??= Make("Microline 82A", Character, NinePinSource);

    /// <summary>
    ///  Gets the characters of the Microline 83A, which are the 82A's, as a font.
    /// </summary>
    internal static PrinterFont WideFont => s_wideFont ??= Make("Microline 83A", Character, NinePinSource);

    /// <summary>
    ///  Gets the characters of the Microline 80 as a font.
    /// </summary>
    internal static PrinterFont SevenPinFont => s_sevenPinFont ??= Make(
        "Microline 80",
        SevenPinCharacter,
        "A page printed in 1980, and dot charts of Microline 82A/83A Character Generator Programming (M-520146).");

    /// <summary>
    ///  Gets a character of the Microline 82A and 83A.
    /// </summary>
    /// <param name="code">The code that prints it.</param>
    /// <returns>The character, or null for a code without one.</returns>
    internal static PrinterGlyph? Character(byte code) =>
        (char)code is >= First and <= Last ? new((char)code, s_characters[code - First]) : null;

    /// <summary>
    ///  Gets a character of the Microline 82A and 83A for lines 1/8 inch apart.
    /// </summary>
    /// <param name="code">The code that prints it.</param>
    /// <returns>The character, or null for a code without one.</returns>
    internal static PrinterGlyph? ShortCharacter(byte code) =>
        s_shortTails.TryGetValue((char)code, out uint[]? columns)
            ? new((char)code, columns)
            : Character(code);

    /// <summary>
    ///  Gets a character of the Microline 80.
    /// </summary>
    /// <param name="code">The code that prints it.</param>
    /// <returns>The character, or null for a code without one.</returns>
    internal static PrinterGlyph? SevenPinCharacter(byte code) =>
        s_sevenPins.TryGetValue((char)code, out uint[]? columns)
            ? new(SevenPinUnicode((char)code), columns)
            : Character(code);

    private static char SevenPinUnicode(char code) => code switch
    {
        '[' => '↑',
        '\\' => '↓',
        ']' => '←',
        '^' => '→',
        '~' => '‾',
        _ => code
    };

    private static PrinterFont Make(string printer, Func<byte, PrinterGlyph?> character, string source)
    {
        List<PrinterGlyph> glyphs = [];
        for (int code = First; code <= Last; code++)
        {
            if (character((byte)code) is { } glyph) { glyphs.Add(glyph); }
        }

        return new($"{printer} {PrinterFont.NaturalSize}pt", [.. glyphs.OrderBy(glyph => glyph.Character)], [])
        {
            Printer = $"Okidata {printer}",
            Source = source,
            PinsPerInch = MicrolinePaper.PinsPerInch,
            DotMillimeters = MicrolinePaper.DotMillimeters
        };
    }
}
