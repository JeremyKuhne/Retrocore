// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The ImageWriter's own characters: 95 in each of its two kinds of pitch, the zero with a slash, and the ten that
///  each language has its own of.
/// </summary>
/// <remarks>
///  <para>
///   Read from the charts of the <i>Apple ImageWriter User's Manual, Part I: Reference</i> (030-0730-B), appendix D.
///   A fixed-width character is 8 dots wide, the last of them blank but in the backslash and the underscore.
///   A proportional one has its own width, up to 17 dots half as far apart, which leaves out the space that follows it.
///  </para>
/// </remarks>
internal static partial class ImageWriterFont
{
    /// <summary>
    ///  How many languages' characters there are.
    /// </summary>
    internal const int Languages = 7;

    private const string ChartSource = "Dot charts of the Apple ImageWriter User's Manual, Part I (030-0730-B), appendix D.";
    private const string NationalSymbols = "#@[\\]`{|}~";

    // What each language has for those: American, Italian, British, German, Swedish, French, Spanish and, on the
    // ImageWriter II only, Danish.
    private static readonly string[] s_languages =
    [
        "#@[\\]`{|}~",
        "£§°çéùàòèì",
        "£@[\\]`{|}~",
        "#§ÄÖÜ`äöüß",
        "#@ÄÖÅ`äöå~",
        "£à°ç§`éùè¨",
        "£§¡Ñ¿`°ñç~",
        "#@ÆØÅ`æøå~"
    ];

    private static IReadOnlyList<PrinterFont>? s_fonts;

    /// <summary>
    ///  Gets the characters as fonts: those of the fixed pitches, and the proportional ones.
    /// </summary>
    internal static IReadOnlyList<PrinterFont> Fonts => s_fonts ??= [FixedFont(), ProportionalFont()];

    /// <summary>
    ///  Gets what a code prints.
    /// </summary>
    /// <param name="code">The code, from the space, $20, to the tilde, $7E.</param>
    /// <param name="language">
    ///  The language, in the charts' order: American, Italian, British, German, Swedish, French, Spanish and Danish.
    /// </param>
    /// <returns>The character, in Unicode.</returns>
    internal static char Symbol(byte code, int language)
    {
        int symbol = NationalSymbols.IndexOf((char)code);
        return symbol >= 0 ? s_languages[language][symbol] : (char)code;
    }

    /// <summary>
    ///  Gets a character's dots.
    /// </summary>
    /// <param name="character">The character, from the space, $20, to the tilde, $7E.</param>
    /// <param name="proportional">Whether it is for a proportional pitch.</param>
    /// <param name="language">
    ///  The language, in the charts' order: American, Italian, British, German, Swedish, French and Spanish.
    /// </param>
    /// <param name="slashedZero">Whether the zero has a slash.</param>
    /// <returns>Its columns of dots from the left, bit 0 the head's top wire.</returns>
    internal static uint[] Columns(byte character, bool proportional, int language, bool slashedZero)
    {
        uint[][] characters = proportional ? s_proportional : s_fixed;
        if (character == '0' && slashedZero)
        {
            return characters[^1];
        }

        int symbol = NationalSymbols.IndexOf((char)character);
        return symbol >= 0
            ? (proportional ? s_proportionalNational : s_fixedNational)[(language * NationalSymbols.Length) + symbol]
            : characters[character - ' '];
    }

    private static PrinterFont FixedFont()
    {
        List<PrinterGlyph> glyphs = Glyphs(proportional: false);
        return new($"ImageWriter {PrinterFont.NaturalSize}pt", glyphs, glyphs)
        {
            Printer = "Apple ImageWriter",
            Source = ChartSource,
            ColumnsPerInch = 80,
            StepsPerInch = ImageWriterPaper.StepsPerInch
        };
    }

    private static PrinterFont ProportionalFont()
    {
        List<PrinterGlyph> glyphs = Glyphs(proportional: true);
        return new($"ImageWriter Prop {PrinterFont.NaturalSize}pt", glyphs, glyphs)
        {
            Printer = "Apple ImageWriter",
            Source = ChartSource,
            IsProportional = true,
            ColumnsPerInch = 144,
            WidthsPerInch = 144,
            StepsPerInch = ImageWriterPaper.StepsPerInch
        };
    }

    private static List<PrinterGlyph> Glyphs(bool proportional)
    {
        List<PrinterGlyph> glyphs = [];
        HashSet<char> symbols = [];
        for (int language = 0; language < Languages; language++)
        {
            for (byte code = 0x20; code < 0x7F; code++)
            {
                char symbol = Symbol(code, language);
                if (symbols.Add(symbol))
                {
                    uint[] columns = Columns(code, proportional, language, slashedZero: false);
                    glyphs.Add(proportional ? new(symbol, columns, columns.Length) : new(symbol, columns));
                }
            }
        }

        return glyphs;
    }
}
