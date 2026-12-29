// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  Letters that a program prints an accent over, with a backspace or a second pass.
/// </summary>
internal static class PrintedAccents
{
    // The signs of ASCII that stand for one.
    private const string Signs = "`'^~\",";

    // The letters that a font has a printer's own accents over. The i isn't one: its dot would be among them.
    private const string Vowels = "aeouy";

    /// <summary>
    ///  Gets the letter that two characters in one place make.
    /// </summary>
    /// <param name="letter">The letter.</param>
    /// <param name="sign">What is printed over it.</param>
    /// <returns>The letter with its accent, or null when they don't make one.</returns>
    internal static Rune? Compose(Rune letter, Rune sign)
    {
        char accent = sign.Value switch
        {
            '`' => '\u0300',
            '\'' or '\u00B4' => '\u0301',
            '^' => '\u0302',
            '~' => '\u0303',
            '"' or '\u00A8' => '\u0308',
            ',' => '\u0327',
            _ => '\0'
        };

        return accent != '\0' && Rune.IsLetter(letter) && letter.IsBmp && $"{letter}{accent}".Normalize() is [char composed]
            ? new Rune(composed)
            : null;
    }

    /// <summary>
    ///  Gets whether a character is printed again over a letter with an accent: the letter or the sign.
    /// </summary>
    /// <param name="composed">The letter with its accent.</param>
    /// <param name="character">The character.</param>
    /// <returns>Whether it is one that made it.</returns>
    internal static bool IsPartOf(Rune composed, Rune character)
    {
        return composed.IsBmp
            && composed.ToString().Normalize(NormalizationForm.FormD) is [char first, _]
            && (character.Value == first || Compose(new Rune(first), character) == composed);
    }

    /// <summary>
    ///  Adds the letters with accents that a printer's characters make.
    /// </summary>
    /// <param name="font">The font that has the characters.</param>
    /// <param name="isItalic">Whether they are the slanted ones.</param>
    /// <returns>Those and the letters with accents that aren't among them, by their Unicode.</returns>
    internal static PrinterGlyph[] Add(PrinterFont font, bool isItalic)
    {
        IReadOnlyList<PrinterGlyph> glyphs = isItalic ? font.Italic : font.Upright;
        SortedDictionary<Rune, PrinterGlyph> all = [];
        foreach (PrinterGlyph glyph in glyphs) { all.TryAdd(glyph.Character, glyph); }
        PrinterGlyph[] accents = font.Accents is { } own
            ? [.. own]
            : [.. Signs.Select(sign => new Rune(sign)).Where(all.ContainsKey).Select(sign => all[sign])];

        foreach (PrinterGlyph over in accents)
        {
            foreach (PrinterGlyph letter in glyphs)
            {
                if ((font.Accents is null || Vowels.Contains(letter.Character.ToString(), StringComparison.Ordinal))
                    && Compose(letter.Character, over.Character) is { } composed)
                {
                    int shift = Math.Max(0, over.Start - letter.Start);
                    int count = Math.Max(letter.Columns.Count, over.Columns.Count + shift);
                    uint[] columns = new uint[count];
                    for (int column = 0; column < count; column++)
                    {
                        columns[column] = letter.Columns.ElementAtOrDefault(column)
                            | over.Columns.ElementAtOrDefault(column - shift);
                    }

                    PrinterGlyph made = letter with { Character = composed, Columns = columns };
                    if (letter.Drop != 0)
                    {
                        // A small letter hangs down by its drop, and its accent doesn't. A pin is two rows of it.
                        uint[] small = new uint[count];
                        for (int column = 0; column < count; column++)
                        {
                            small[column] = (letter.Columns.ElementAtOrDefault(column) << letter.Drop)
                                | over.Columns.ElementAtOrDefault(column - shift);
                        }

                        made = made with { Drop = 0, SmallColumns = small };
                    }

                    all.TryAdd(composed, made);
                }
            }
        }

        return [.. all.Values];
    }
}
