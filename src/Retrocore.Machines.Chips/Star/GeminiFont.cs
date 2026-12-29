// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The characters of Star's Gemini-10X: the 95 of ASCII, upright and in italics, those that other countries have in
///  their places, 64 symbols, and blocks and lines to draw with.
/// </summary>
/// <remarks>
///  <para>
///   Read from the charts of the <i>Gemini-10X/15X User's Manual</i> (Star Micronics, 1983), appendix K, by the codes
///   of appendix I. A character has eleven places for a dot in a row, half a dot apart, of which the first nine can
///   have one; one to draw with has them in all eleven, and is six pins high.
///  </para>
///  <para>
///   Appendix J says which characters each country has, but there are no charts of those that have no code of their
///   own, such as the <c>Ñ</c>. They are from the charts of the printer's successor, in the <i>SG-10/15 User's
///   Manual</i> (Star Micronics, 1984), and so is the <c>ù</c>: the manual calls the character 220 that, but its chart
///   has a <c>ú</c>. The printer has none of them in italics: the specifications count
///   88, which is eleven for each of eight countries.
///  </para>
///  <para>
///   Where appendix J prints a plain <c>a</c> for Sweden's <c>ä</c>, a phi for Denmark's <c>Ø</c> and <c>ø</c> and a
///   beta for Germany's <c>ß</c>, the characters here are the letters, as in the SG-10's charts.
///  </para>
/// </remarks>
internal static partial class GeminiFont
{
    private const int First = 0x20;
    private const int FirstSpecial = 0xA0;

    // What the characters from 160 on are. Unicode has none for the T with a small x, nor for the x, the N and the n
    // with a bar above; they are at the start of its private use area.
    private const string Symbols = "╯╮╰╭↑↓←→○△▽▷◁◇◆□\uE000Åφθ℃℉Ω℧Σσ∞π±Ɔ×÷";
    private const string Letters = "Āàç£āμ°’†§Ē©¼\uE001½‖¥ÄÖÜ¢\uE002äöüβēéúè\uE003ƒ";
    private const string Drawing = " ▘▖▝▗▚▞▀▄▌▐▛▜▙▟█┌─┐┬├│└┘┴┤┼◤◢◥◣";
    private const string Specials = $"{Symbols}{Letters}{Drawing}";

    // The places in ASCII where other countries have characters of their own, and what is there in the USA, England,
    // Germany, Denmark, France, Sweden, Italy and Spain.
    private const string CountryPlaces = "#@[\\]^`{|}~";

    private static readonly string[] s_countries =
    [
        CountryPlaces,
        "£@[\\]^`{|}~",
        "#§ÄÖÜ^`äöüß",
        "#@ÆØÅ^`æøå~",
        "£à°ç§^`éùè¨",
        "#ÉÄÖÅÜéäöåü",
        "#§°çé^ùàòèì",
        "#@¡Ñ¿^`¨ñ}~"
    ];

    private static Dictionary<char, EpsonCharacter>? s_byUnicode;
    private static PrinterFont? s_font;

    // The upright ones.
    private static Dictionary<char, EpsonCharacter> Characters => s_byUnicode ??= ByUnicode();

    /// <summary>
    ///  Gets the characters as a font. The slanted ones have the symbols and the countries' letters upright beside them,
    ///  as the printer prints those in italics too. The only accent of its own that fits over a letter without touching
    ///  it is Spain's <c>¨</c>.
    /// </summary>
    internal static PrinterFont Font => s_font ??= new(
        $"Gemini-10X {PrinterFont.NaturalSize}pt",
        [.. Characters.Values.OrderBy(character => character.Unicode).Select(Glyph)],
        [.. s_italicCharacters.Concat(Characters.Values.Where(character => character.Unicode >= FirstSpecial)).Select(Glyph)])
    {
        Printer = "Star Gemini-10X",
        Source = "Dot charts of the Gemini-10X/15X User's Manual (1983), appendix K, and for some countries' letters of the SG-10/15 User's Manual (1984).",
        StepsPerInch = GeminiPrinter.Format.StepsPerInch,
        Accents = [Glyph(Characters['¨'])],
        Modes = EpsonFontModes.CreateGemini()
    };

    /// <summary>
    ///  Gets a character.
    /// </summary>
    /// <param name="code">The code that prints it.</param>
    /// <param name="country">The number of the country whose characters are in place of some of ASCII's.</param>
    /// <param name="isItalic">Whether it is slanted, where the printer has it so.</param>
    /// <returns>The character, or null for a code without one.</returns>
    internal static EpsonCharacter? Character(byte code, int country, bool isItalic)
    {
        if (code >= FirstSpecial)
        {
            int special = code - FirstSpecial;
            return special < s_specialCharacters.Length ? s_specialCharacters[special] : null;
        }

        int index = code - First;
        if (index < 0 || index >= s_uprightCharacters.Length)
        {
            return null;
        }

        int place = CountryPlaces.IndexOf((char)code);
        if (place >= 0 && s_countries[country][place] is var character && character != code)
        {
            return Characters[character];
        }

        return isItalic ? s_italicCharacters[index] : s_uprightCharacters[index];
    }

    // A character that hangs below the line has no dots for the two top pins.
    private static EpsonCharacter Create(char unicode, ushort[] columns, bool isItalic)
    {
        int pins = columns.Aggregate(0, (all, column) => all | column);
        return new(unicode, columns, isItalic) { Drop = (pins & 3) == 0 && (pins & 0x180) != 0 ? 2 : 0 };
    }

    private static Dictionary<char, EpsonCharacter> ByUnicode()
    {
        Dictionary<char, EpsonCharacter> characters = [];
        foreach (EpsonCharacter character in (EpsonCharacter[])
            [.. s_uprightCharacters, .. s_specialCharacters, .. s_internationalCharacters])
        {
            // The blank to draw with is one more space.
            characters.TryAdd(character.Unicode, character);
        }

        return characters;
    }

    private static PrinterGlyph Glyph(EpsonCharacter character) =>
        new(character.Unicode, [.. character.Columns.Select(pins => (uint)pins)]) { Drop = character.Drop };
}
