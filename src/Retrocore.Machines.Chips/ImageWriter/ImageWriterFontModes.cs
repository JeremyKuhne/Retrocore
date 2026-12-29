// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The ways that the ImageWriters print their characters, for the stylistic sets of their fonts, and what else those
///  have in common.
/// </summary>
/// <remarks>
///  <para>
///   Of the pitches other than 10 characters to the inch, the fonts have 12, 15 and 17, and of the proportional ones
///   both. Word stretches or narrows characters for 9 and 13.4, as it has 20 sets and the others are taken.
///  </para>
/// </remarks>
internal static class ImageWriterFontModes
{
    // How many places for dots a line has at the pitch that is the font's own.
    private const double PicaDots = 640;
    private const double ProportionalDots = 1152;

    /// <summary>
    ///  Gets the modes of a font.
    /// </summary>
    /// <param name="slashedZero">The zero with a slash.</param>
    /// <param name="isProportional">Whether each character has a width of its own.</param>
    /// <param name="hasWide">Whether the printer makes the characters twice as wide.</param>
    /// <param name="hasSmall">Whether it makes them half as high.</param>
    /// <returns>The modes, by their sets.</returns>
    internal static PrinterFontMode[] Create(PrinterGlyph slashedZero, bool isProportional, bool hasWide, bool hasSmall)
    {
        const int AboveSet = 8;
        const int BelowSet = 9;
        PrinterFontMode wide = new("Wide", Set: 2) { IsWide = true };
        PrinterFontMode above = Small("Superscript", AboveSet, wire: 0);
        PrinterFontMode below = Small("Subscript", BelowSet, ImageWriter.SubscriptWire);
        List<PrinterFontMode> modes =
        [
            new("Slashed Zero", Set: 12) { Upright = [slashedZero], Italic = [slashedZero] },
            Narrow("Elite", PrinterFontMode.Normal, set: 13, isProportional ? 1280 : 768)
        ];

        if (hasWide) { modes.AddRange([wide, Narrow("Elite", wide, set: 15, isProportional ? 1280 : 768)]); }
        if (hasSmall)
        {
            modes.AddRange(
            [
                above,
                below,
                Narrow("Elite", above, set: 17, isProportional ? 1280 : 768),
                Narrow("Elite", below, set: 18, isProportional ? 1280 : 768)
            ]);
        }

        if (!isProportional)
        {
            const int CompressedDots = 1088;
            modes.Add(Narrow("Compressed", PrinterFontMode.Normal, set: 4, CompressedDots));
            modes.Add(Narrow("15 Pitch", PrinterFontMode.Normal, set: 20, dotsPerLine: 960));
            if (hasWide) { modes.Add(Narrow("Compressed", wide, set: 6, CompressedDots)); }
            if (hasSmall)
            {
                modes.Add(Narrow("Compressed", above, set: 10, CompressedDots));
                modes.Add(Narrow("Compressed", below, set: 11, CompressedDots));
            }
        }

        return [.. modes.OrderBy(mode => mode.Set)];

        static PrinterFontMode Small(string name, int set, int wire) =>
            new(name, set) { SmallPin = wire };

        PrinterFontMode Narrow(string name, PrinterFontMode full, int set, int dotsPerLine) => full with
        {
            Name = full == PrinterFontMode.Normal ? name : $"{name} {full.Name}",
            Set = set,
            HalfDot = PrinterFontMode.Normal.HalfDot * (isProportional ? ProportionalDots : PicaDots) / dotsPerLine
        };
    }

    /// <summary>
    ///  Gets the accents that a font has over the letters that the printer has none for, where the printer has them over
    ///  the <c>u</c>.
    /// </summary>
    /// <param name="glyphs">The printer's characters.</param>
    /// <param name="rows">How many of the top rows of dots the accents are in, above the small letters.</param>
    /// <returns>The accents.</returns>
    internal static PrinterGlyph[] Accents(IReadOnlyList<PrinterGlyph> glyphs, int rows)
    {
        return [Over('ù', '`'), Over('ü', '¨')];

        PrinterGlyph Over(char letter, char accent)
        {
            IReadOnlyList<uint> columns = glyphs.First(glyph => glyph.Character == new Rune(letter)).Columns;
            return new(accent, [.. columns.Select(column => column & ((1u << rows) - 1))]);
        }
    }
}
