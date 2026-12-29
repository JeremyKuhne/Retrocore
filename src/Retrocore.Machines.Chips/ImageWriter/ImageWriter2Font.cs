// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The ImageWriter II's own characters: for each <see cref="ImageWriterQuality"/> those of the fixed pitches, with all
///  languages' letters and MouseText, and the proportional ones, which the draft doesn't have.
/// </summary>
/// <remarks>
///  <para>
///   Read from the charts of the <i>Apple ImageWriter II Technical Reference Manual</i> (Addison-Wesley, 1986),
///   appendix C. The numbers there say that the proportional <c>G</c> and <c>H</c> are 15 and 16 dots wide, but both of
///   their charts are a dot narrower, as the first ImageWriter's manual says that it has them, and so are these. So
///   is the <c>ù</c>, which the charts number 12 or 13. Two dots of the charts that are stray ones aren't here: beside
///   the French draft grave accent and at the foot of the near letter quality <c>Ñ</c>.
///  </para>
///  <para>
///   The manual has no chart of the zero with a slash. It is the Danish <c>Ø</c> here, which is drawn as one.
///  </para>
/// </remarks>
internal static partial class ImageWriter2Font
{
    /// <summary>
    ///  How many languages' characters there are.
    /// </summary>
    internal const int Languages = 8;

    /// <summary>
    ///  What the MouseText codes from <c>$C0</c> to <c>$DF</c> print, as near as Unicode's first plane has it; the
    ///  first is Apple's own code for its mark.
    /// </summary>
    internal const string MouseText = "\uF8FF⌘↖⌛✓✔↵≡←…↓↑▔↲█◀▶▼▲─└→▒░⊏⊐▕◆═╬▣▏";

    private const char SlashedZero = 'Ø';
    private const int DigitsPerColumn = 3;

    // The characters of each face, once something asks for them.
    private static readonly Dictionary<char, uint[]>?[] s_characters = new Dictionary<char, uint[]>?[5];

    private static IReadOnlyList<PrinterFont>? s_fonts;

    /// <summary>
    ///  Gets the characters as fonts, by <see cref="Face"/>. Word takes no name longer than 31 characters,
    ///  so the correspondence is <c>Corr</c> there and the printer <c>ImageWriter 2</c>.
    /// </summary>
    internal static IReadOnlyList<PrinterFont> Fonts => s_fonts ??=
    [
        Font("Draft", 0, isProportional: false, columnsPerInch: 120),
        Font("Correspondence", 1, isProportional: false, columnsPerInch: 80),
        Font("Correspondence", 2, isProportional: true, columnsPerInch: 144),
        Font("NLQ", 3, isProportional: false, columnsPerInch: 160, isFine: true),
        Font("NLQ", 4, isProportional: true, columnsPerInch: 144, isFine: true)
    ];

    /// <summary>
    ///  Gets a character.
    /// </summary>
    /// <param name="symbol">The character, in Unicode.</param>
    /// <param name="quality">How it is printed. There is no proportional draft.</param>
    /// <param name="isProportional">Whether it is for a proportional pitch, which MouseText isn't.</param>
    /// <param name="slashedZero">Whether the zero has a slash.</param>
    /// <returns>The character.</returns>
    internal static ImageWriterGlyph Get(char symbol, ImageWriterQuality quality, bool isProportional, bool slashedZero)
    {
        bool isFine = quality == ImageWriterQuality.NearLetter;
        isProportional &= !MouseText.Contains(symbol);
        int face = Face(quality, isProportional);
        uint[] columns = Characters(face)[symbol == '0' && slashedZero ? SlashedZero : symbol];
        int columnsPerCell = quality == ImageWriterQuality.Draft ? 12 : isFine ? 16 : ImageWriterGlyph.StandardColumns;
        return new(symbol, columns, columnsPerCell, isProportional, isFine, face);
    }

    /// <summary>
    ///  Gets the number of a font in <see cref="Fonts"/>.
    /// </summary>
    /// <param name="quality">How it is printed.</param>
    /// <param name="isProportional">Whether each character has a width of its own.</param>
    /// <returns>The number.</returns>
    internal static int Face(ImageWriterQuality quality, bool isProportional) => quality switch
    {
        ImageWriterQuality.Draft => 0,
        ImageWriterQuality.Correspondence => isProportional ? 2 : 1,
        _ => isProportional ? 4 : 3
    };

    private static PrinterFont Font(
        string name,
        int face,
        bool isProportional,
        int columnsPerInch,
        bool isFine = false)
    {
        PrinterGlyph[] glyphs =
        [
            .. Characters(face).Select(character => isProportional
                ? new PrinterGlyph(character.Key, character.Value, character.Value.Length)
                : new PrinterGlyph(character.Key, character.Value))
        ];

        // The draft falls back on the correspondence for what it hasn't, and the near letter quality does for small ones.
        const int Draft = 0;
        const int AccentRows = 2;
        bool isDraft = face == Draft;
        int step = 7200 / columnsPerInch;
        uint[] zero = Characters(face)[SlashedZero];
        string shortName = name == "Correspondence" ? "Corr" : name;
        return new($"ImageWriter 2 {shortName}{(isProportional ? " Prop" : "")} {PrinterFont.NaturalSize}pt", glyphs, glyphs)
        {
            Printer = "Apple ImageWriter II",
            Face = name,
            Source = "Dot charts of the Apple ImageWriter II Technical Reference Manual (1986), appendix C.",
            IsFine = isFine,
            IsProportional = isProportional,
            ColumnsPerInch = columnsPerInch,
            WidthsPerInch = isProportional ? columnsPerInch : 120,
            StepsPerInch = ImageWriterPaper.StepsPerInch,
            DotMillimeters = ImageWriterPaper.SecondDotMillimeters,

            // The draft has no two dots side by side.
            UnderlineStep = isDraft ? 2 * step : step,
            WideStep = step,
            BoldStep = isProportional ? step : 7200 / 160,
            IsBoldMade = isDraft,
            Accents = ImageWriterFontModes.Accents(glyphs, isFine ? 2 * AccentRows : AccentRows),
            Modes = ImageWriterFontModes.Create(
                isProportional ? new('0', zero, zero.Length) : new('0', zero),
                isProportional,
                hasWide: !isDraft,
                hasSmall: !isDraft && !isFine)
        };
    }

    // The tables have each column as the three digits of base 64 that its 18 rows are.
    private static Dictionary<char, uint[]> Characters(int face)
    {
        return s_characters[face] ??= Table().ToDictionary(
            character => character.Key,
            character => DotColumns.Decode(character.Value, DigitsPerColumn));

        Dictionary<char, string> Table() => face switch
        {
            0 => s_draft,
            1 => s_correspondence,
            2 => s_correspondenceProportional,
            3 => s_quality,
            _ => s_qualityProportional
        };
    }
}
