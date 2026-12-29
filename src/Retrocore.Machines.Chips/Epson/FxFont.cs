// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The characters of Epson's FX printers: those that the head prints in one pass, and those of near letter quality.
/// </summary>
/// <remarks>
///  <para>
///   The FX-80's characters and their widths are read from the charts of the <i>FX Series Printer User's Manual, Volume
///   2</i> (Epson America, 1984), appendix A, and are those of the printer's ROM, which nine of them were corrected by:
///   the <c>ø</c>, the <c>q</c>, and the slanted <c>ç</c>, <c>,</c>, <c>6</c>, <c>;</c>, <c>g</c>, <c>q</c> and
///   <c>y</c>. The manual's width for the upright <c>ì</c> is a misprint: 6 half dots, which is less than its dots take,
///   where the ROM has 8.
///  </para>
///  <para>
///   The FX-850's are what the LX-810, Epson's smaller printer of the same time, prints with its own ROM in MAME, which
///   ran as a program and whose code wasn't used. No ROM of the FX-850 is known. Its <i>User's Manual</i> (Seiko Epson,
///   1988) and <i>Product Information Guide</i> show all three faces, with these shapes, but have no charts of dots. The
///   manual lists the characters and their widths in appendix B. Where in its space an upright proportional character
///   starts is as in the ROM of the FX-870, its successor, whose widths are the same. Where slanted ones start, and how
///   wide the lines and signs are when they are slanted, isn't known.
///  </para>
///  <para>
///   A character of near letter quality has a column of dots every 1/240 inch, struck in two passes. A line or a block
///   has twelve rows, so that it reaches those of the next line.
///  </para>
/// </remarks>
internal static partial class FxFont
{
    /// <summary>
    ///  The zero with a slash through it, which the printers have as the code 127.
    /// </summary>
    internal const char SlashedZero = '\x7F';

    /// <summary>
    ///  The upper half of the FX-850's table for Epson Extended Graphics, from 128. It is that of the IBM PC, and ends
    ///  with a blank.
    /// </summary>
    internal const string ExtendedGraphics = "ÇüéâäàåçêëèïîìÄÅÉæÆôöòûùÿÖÜ¢£¥₧ƒáíóúñÑªº¿⌐¬½¼¡«»░▒▓│┤╡╢╖╕╣║╗╝╜╛┐"
        + "└┴┬├─┼╞╟╚╔╩╦╠═╬╧╨╤╥╙╘╒╓╫╪┘┌█▄▌▐▀αßΓπΣσµτΦΘΩδ∞φε∩≡±≥≤⌠⌡÷≈°∙·√ⁿ²■ ";

    // The characters from 0 to 31, for other languages.
    private const string International = "àèùòì°£¡¿Ññ¤₧Ååç§ßÆæØø¨ÄÖÜäöüÉé¥";

    // The codes that a language can have other characters for, and those of each language in the order of ESC R.
    private const string ReplacedCodes = "#$@[\\]^`{|}~";

    private const int CharacterHalfDots = 12;

    // The signs of the extended graphics from 240, but for the degree that the draft has.
    private const string Signs = "≡±≥≤⌠⌡÷≈∙·√ⁿ²■";

    // Lines and blocks, and the halves of an integral sign that is two lines high.
    private const char FirstLine = '\u2500';
    private const char LastBlock = '\u259F';
    private const string IntegralSign = "⌠⌡";

    // Near letter quality characters, but for lines, have three digits for a column, and lines have four.
    private const int DigitsPerDraftColumn = 2;
    private const int DigitsPerFineColumn = 3;
    private const int DigitsPerLineColumn = 4;
    // The characters whose space starts half a dot before their first dot in draft: the FX-80's slanted ones, by its ROM,
    // and the FX-850's upright ones, by the FX-870's.
    private const string EarlySlanted = "$>";
    private const string EarlyUpright = "*5K«»µτδ";

    private const string Blank = "AAAAAA";

    // For each of a Roman character's rows when it is small, those of its two passes that it is made of, with the second
    // pass's in the odd ones.
    private static readonly (int First, int Last)[] s_smallRomanRows =
        [(0, 0), (1, 2), (3, 3), (4, 5), (6, 6), (7, 8), (9, 10), (11, 11), (12, 13), (14, 14), (15, 16), (17, 17)];

    private static readonly string[] s_languages =
    [
        "#$@[\\]^`{|}~",
        "#$à°ç§^`éùè¨",
        "#$§ÄÖÜ^`äöüß",
        "£$@[\\]^`{|}~",
        "#$@ÆØÅ^`æøå~",
        "#¤ÉÄÖÅÜéäöåü",
        "#$@°\\é^ùàòèì",
        "₧$@¡Ñ¿^`¨ñ}~",
        "#$@[¥]^`{|}~",
        "#¤ÉÆØÅÜéæøåü",
        "#$ÉÆØÅÜéæøåü",
        "#$á¡Ñ¿é`íñóú",
        "#$á¡Ñ¿éüíñóú"
    ];

    private static readonly IReadOnlyList<PrinterFont>?[] s_fonts = new IReadOnlyList<PrinterFont>?[3];
    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter>? s_draftCharacters;
    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter>? s_fx850DraftCharacters;
    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter>? s_romanCharacters;
    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter>? s_sansSerifCharacters;

    /// <summary>
    ///  Gets a printer's characters as fonts: for each <see cref="FxTypeface"/> that it has one with spaces all as wide,
    ///  and one with a width for each character, which is proportionally spaced. Word takes no name longer than 31
    ///  characters.
    /// </summary>
    /// <param name="model">The printer. Only the FX-850 has faces besides the draft.</param>
    /// <returns>The fonts.</returns>
    internal static IReadOnlyList<PrinterFont> Fonts(FxPrinterModel model) => s_fonts[(int)model] ??=
    [
        .. from typeface in model == FxPrinterModel.Fx850 ? Enum.GetValues<FxTypeface>() : [FxTypeface.Draft]
           from isProportional in (bool[])[false, true]
           select Font(model, typeface, isProportional)
    ];

    /// <summary>
    ///  Gets the number of a font in <see cref="Fonts"/>.
    /// </summary>
    /// <param name="typeface">Its letters.</param>
    /// <param name="isProportional">Whether each character has a width of its own.</param>
    /// <returns>The number.</returns>
    internal static int Face(FxTypeface typeface, bool isProportional) => (2 * (int)typeface) + (isProportional ? 1 : 0);

    /// <summary>
    ///  Gets how many languages <c>ESC R</c> has.
    /// </summary>
    internal static int Languages => s_languages.Length;

    /// <summary>
    ///  Gets the character that a code from 0 to 127 prints.
    /// </summary>
    /// <param name="code">The code.</param>
    /// <param name="language">Which language's characters are printed.</param>
    /// <returns>The character, in Unicode, or <see cref="SlashedZero"/>.</returns>
    internal static char Symbol(int code, int language)
    {
        if (code < International.Length)
        {
            return International[code];
        }

        int replaced = ReplacedCodes.IndexOf((char)code);
        return replaced < 0 ? (char)code : s_languages[language][replaced];
    }

    /// <summary>
    ///  Gets the code from 0 to 31 that a character of another language has.
    /// </summary>
    /// <param name="symbol">The character, in Unicode.</param>
    /// <returns>The code.</returns>
    internal static int InternationalCode(char symbol) => International.IndexOf(symbol);

    /// <summary>
    ///  Gets a character.
    /// </summary>
    /// <param name="symbol">The character, in Unicode, or <see cref="SlashedZero"/>.</param>
    /// <param name="isItalic">Whether to have it slanted, if it can be.</param>
    /// <param name="typeface">Its shape.</param>
    /// <param name="isFx850">Whether the printer is the FX-850, whose draft characters aren't the older ones'.</param>
    /// <returns>The character.</returns>
    internal static EpsonCharacter Get(char symbol, bool isItalic, FxTypeface typeface, bool isFx850)
    {
        Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> characters = Characters(typeface, isFx850);
        return isItalic && characters.TryGetValue((symbol, true), out EpsonCharacter? character)
            ? character
            : characters[(symbol, false)];
    }

    /// <summary>
    ///  Has a draft character struck twice, as the printer makes one that it has no better form of.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>The character with the dots of the second pass.</returns>
    internal static EpsonCharacter Enhance(EpsonCharacter character)
    {
        ushort[] columns = new ushort[2 * character.Columns.Length];
        for (int column = 0; column < character.Columns.Length; column++)
        {
            columns[2 * column] = character.Columns[column];
        }

        return new(character.Unicode, columns, character.IsItalic)
        {
            SecondColumns = columns,
            Start = character.Start,
            Width = character.Width
        };
    }

    /// <summary>
    ///  Slants a draft character that isn't slanted yet.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>The slanted character.</returns>
    internal static EpsonCharacter Italicize(EpsonCharacter character) => character.IsItalic
        ? character
        : new(character.Unicode, Slant(character.Columns), isItalic: true)
        {
            Start = character.Start,
            Width = character.Width
        };

    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> Characters(FxTypeface typeface, bool isFx850) =>
        typeface switch
        {
            FxTypeface.Roman => s_romanCharacters ??= CreateQuality(s_roman, s_romanItalic, SmallRoman),

            // The small ones of this face have every other row of the first pass.
            FxTypeface.SansSerif => s_sansSerifCharacters ??= CreateQuality(s_sansSerif, s_sansSerifItalic, columns => Pass(columns, 0)),
            _ when isFx850 => s_fx850DraftCharacters ??= CreateFx850Draft(),
            _ => s_draftCharacters ??= CreateDraft()
        };

    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> CreateDraft()
    {
        Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> characters = [];
        for (int code = 0; code < s_draft.Length; code++)
        {
            char symbol = Symbol(code & 0x7F, language: 0);
            ReadOnlySpan<ushort> dots = s_draft[code];
            bool isItalic = code >= 0x80;
            string early = isItalic ? EarlySlanted : "";
            characters.Add((symbol, isItalic), Draft(symbol, dots[1..].ToArray(), isItalic, dots[0], early));
        }

        return characters;
    }

    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> CreateFx850Draft() => Create(
        s_fx850Draft,
        s_fx850DraftItalic,
        (symbol, digits, isItalic, width) => Draft(
            symbol,
            [.. DotColumns.Decode(digits, DigitsPerDraftColumn).Select(column => (ushort)column)],
            isItalic,
            width,
            isItalic ? "" : EarlyUpright));

    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> CreateQuality(
        Dictionary<char, string> upright,
        Dictionary<char, string> italic,
        Func<uint[], ushort[]> small)
    {
        Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> characters =
            Create(upright, italic, (symbol, digits, isItalic, width) =>
            {
                uint[] columns = DotColumns.Decode(digits, DigitsPerFineColumn);
                return Quality(symbol, columns, isItalic, width, small(columns));
            });

        foreach ((char symbol, string digits) in s_fineLines)
        {
            uint[] columns = DotColumns.Decode(digits, DigitsPerLineColumn);
            characters.Add((symbol, false), Quality(symbol, columns, isItalic: false, Widths(symbol).Width, small: []));
        }

        return characters;
    }

    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> Create(
        Dictionary<char, string> upright,
        Dictionary<char, string> italic,
        Func<char, string, bool, int, EpsonCharacter> create)
    {
        Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> characters = [];
        foreach (bool isItalic in (bool[])[false, true])
        {
            foreach ((char symbol, string digits) in isItalic ? italic : upright)
            {
                (int width, int italicWidth) = Widths(symbol);
                characters.Add((symbol, isItalic), create(symbol, digits, isItalic, isItalic ? italicWidth : width));
            }

            characters.Add((' ', isItalic), create(' ', Blank, isItalic, isItalic ? Widths(' ').ItalicWidth : Widths(' ').Width));
        }

        return characters;
    }

    private static EpsonCharacter Draft(char symbol, ushort[] columns, bool isItalic, int width, string early) =>
        new(Unicode(symbol), columns, isItalic)
        {
            Start = IsLineHigh(symbol) || early.Contains(symbol) ? 0 : FirstDot(columns),
            Width = width,
            IsLineHigh = IsLineHigh(symbol)
        };

    // A column of these has two bits for each pin, for what it strikes in the first pass and in the second.
    private static EpsonCharacter Quality(char symbol, uint[] columns, bool isItalic, int width, ushort[] small)
    {
        int first = Math.Max(0, columns.AsSpan().IndexOfAnyExcept(0u));
        int ink = columns.AsSpan().LastIndexOfAnyExcept(0u) - first;

        // An upright one starts where it does in draft, but none of its dots are left out. For a slanted one, what the
        // dots leave of the space goes to either side. A dot is about three columns wide.
        int left = Math.Max(0, ((2 * width) - ink - 3) / 2);
        int start = isItalic
            ? (first - left) / 2
            : Math.Min(Characters(FxTypeface.Draft, isFx850: true)[(symbol, false)].Start, first / 2);

        return new(Unicode(symbol), Pass(columns, 0), isItalic)
        {
            SecondColumns = Pass(columns, 1),
            SmallColumns = small,
            Start = IsLineHigh(symbol) || ink < 0 ? 0 : start,
            Width = width,
            IsLineHigh = IsLineHigh(symbol)
        };
    }

    // What the pins strike in one of the two passes.
    private static ushort[] Pass(uint[] columns, int pass) =>
        [.. columns.Select(column => (ushort)DotColumns.EveryOther(column >> pass))];

    // Of two dots side by side in a row, which a pin can't strike, the second is left out.
    private static ushort[] SmallRoman(uint[] columns)
    {
        ushort[] small = new ushort[columns.Length];
        int last = 0;
        for (int column = 0; column < columns.Length; column++)
        {
            int rows = 0;
            for (int row = 0; row < s_smallRomanRows.Length; row++)
            {
                (int first, int end) = s_smallRomanRows[row];
                if ((columns[column] >> first & ((1u << (end - first + 1)) - 1)) != 0) { rows |= 1 << row; }
            }

            last = rows & ~last;
            small[column] = (ushort)last;
        }

        return small;
    }

    private static char Unicode(char symbol) => symbol == SlashedZero ? '0' : symbol;

    private static bool IsLineHigh(char symbol) =>
        symbol is >= FirstLine and <= LastBlock || IntegralSign.Contains(symbol);

    // The characters that the FX-80 has too are as wide on both.
    private static (int Width, int ItalicWidth) Widths(char symbol)
    {
        int code = symbol is >= ' ' and <= SlashedZero ? symbol : InternationalCode(symbol);
        return code >= 0 ? (s_draft[code][0], s_draft[0x80 | code][0]) : GraphicsWidth(symbol);
    }

    // How wide the FX-850's manual has them when they are proportional (B-3 to B-5), upright and slanted. It has no
    // others for slanted signs.
    private static (int Width, int ItalicWidth) GraphicsWidth(char symbol) => symbol switch
    {
        'í' or 'ï' => (8, 10),
        'î' => (10, 11),
        'Γ' or 'Σ' or 'Φ' or '∩' or 'ô' or 'ó' => (10, 12),
        'ε' => (10, 10),
        '¢' or 'û' or 'ú' => (11, 11),
        'σ' or 'µ' or 'ƒ' => (11, 12),
        'ë' or 'ÿ' or 'á' or 'ª' or 'δ' => (12, 11),
        _ when Signs.Contains(symbol) => (11, 11),
        _ => (12, 12)
    };

    // A program's characters are slanted so: the lines of dots move right by half a dot for every three of them.
    private static ushort[] Slant(ushort[] columns)
    {
        ushort[] slanted = new ushort[columns.Length + 2];
        for (int column = 0; column < columns.Length; column++)
        {
            for (int pin = 0; pin < EpsonPaper.Pins; pin++)
            {
                int shift = (EpsonPaper.Pins - 1 - pin) / 3;
                slanted[column + shift] |= (ushort)(columns[column] & (1 << pin));
            }
        }

        return slanted;
    }

    // The FX-80 and the JX-80 have ASCII and what International lists.
    private static bool IsOfFx80(char symbol) => symbol is >= ' ' and <= '~' || International.Contains(symbol);

    private static int FirstDot(ushort[] columns) => Math.Max(0, columns.AsSpan().IndexOfAnyExcept((ushort)0));

    private static PrinterFont Font(FxPrinterModel model, FxTypeface typeface, bool isProportional)
    {
        string printer = FxPrinter.Name(model);
        string face = typeface == FxTypeface.SansSerif ? "Sans Serif" : typeface.ToString();
        ILookup<bool, PrinterGlyph> glyphs = Characters(typeface, model == FxPrinterModel.Fx850)
            .Where(pair => pair.Key.Symbol != SlashedZero && (model == FxPrinterModel.Fx850 || IsOfFx80(pair.Key.Symbol)))
            .OrderBy(pair => pair.Key.Symbol)
            .ToLookup(pair => pair.Key.IsItalic, pair => Glyph(pair.Value, isFine: typeface != FxTypeface.Draft, isProportional));

        bool isFx850 = model == FxPrinterModel.Fx850;
        bool isFine = typeface != FxTypeface.Draft;

        // The FX-850's lines and blocks are upright among slanted characters.
        IEnumerable<PrinterGlyph> italic = glyphs[key: true]
            .Concat(glyphs[key: false].ExceptBy(glyphs[key: true].Select(glyph => glyph.Character), glyph => glyph.Character))
            .OrderBy(glyph => glyph.Character);

        string name = printer["Epson ".Length..];
        PrinterGlyph zero = Zero(isItalic: false);
        PrinterGlyph italicZero = Zero(isItalic: true);
        PrinterFont font = new(
            $"{name}{(isFx850 ? $" {face}" : "")}{(isProportional ? " Prop" : "")} {PrinterFont.NaturalSize}pt",
            [.. glyphs[key: false]],
            [.. italic])
        {
            Printer = printer,
            Face = face,
            Source = isFx850
                ? "As the LX-810, Epson's printer of the same time, prints them with its ROM. The FX-850's manuals (1988) show the same shapes, but no dots, and list the characters and widths."
                : "The printer's ROM, and the dot charts of the FX Series Printer User's Manual, Volume 2 (1984), appendix A.",
            IsFine = isFine,
            IsProportional = isProportional
        };

        if (isFx850)
        {
            // It has the letters with accents that the IBM PC has. Its apostrophe is upright in near letter quality, and
            // makes no more of them.
            return font with
            {
                Accents = [],
                Modes = EpsonFontModes.CreateFx850(zero, italicZero, isProportional, isFine)
            };
        }

        return font with
        {
            // The pass that underlines is a pin lower than the head reaches.
            UnderlineRow = EpsonPaper.Pins,
            IsEmphasized = isProportional,
            Accents = [Accent('`', '`'), Accent('\'', '\u00B4'), Accent('\u00A8', '\u00A8')],
            Modes = isProportional
                ? EpsonFontModes.CreateProportional(zero, italicZero)
                : EpsonFontModes.Create(zero.Columns, italicZero.Columns, hasElite: true, emphasizesSmall: true)
        };

        PrinterGlyph Zero(bool isItalic) => Glyph(Get(SlashedZero, isItalic, typeface, isFx850), isFine, isProportional);

        PrinterGlyph Accent(char sign, char accent) =>
            Glyph(Get(sign, isItalic: false, typeface, isFx850), isFine, isProportional) with
            {
                Character = new(accent)
            };
    }

    private static PrinterGlyph Glyph(EpsonCharacter character, bool isFine, bool isProportional)
    {
        ushort[] columns = character.Columns;
        int start = isProportional ? character.Start * (isFine ? 2 : 1) : 0;
        uint[] pins = new uint[Math.Max(0, columns.Length - start)];
        uint[]? small = character.SmallColumns.Length == 0 ? null : new uint[pins.Length];
        for (int column = Math.Max(0, start); column < columns.Length; column++)
        {
            uint dots = 0;
            for (int pin = 0; pin < 16; pin++)
            {
                uint first = (uint)columns[column] >> pin & 1;
                dots |= isFine
                    ? (first | ((uint)character.SecondColumns[column] >> pin & 1) << 1) << (2 * pin)
                    : first << pin;
            }

            pins[column - start] = dots;
            small?[column - start] = character.SmallColumns[column];
        }

        return new(character.Unicode, pins, isProportional ? character.Width : CharacterHalfDots)
        {
            Start = start,
            SmallColumns = small,
            IsLineHigh = character.IsLineHigh
        };
    }
}
