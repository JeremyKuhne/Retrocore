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
///   The draft characters and the widths of proportional ones are read from the charts of the <i>FX Series Printer
///   User's Manual, Volume 2</i> (Epson America, 1984), appendix A. Its width for the upright <c>ì</c> is a misprint: 6
///   half dots, which is less than its dots take, where the italic one has 8.
///  </para>
///  <para>
///   The FX-850's further characters and its two faces of near letter quality are drawn for Retrocore. Its manual
///   (Seiko Epson, 1988) says which characters there are and how wide, in appendix B, and shows the faces in chapter 3,
///   but has no charts of dots. A character of these faces has a column of dots every 1/240 inch, struck in two passes.
///   The slanted ones are made from the upright ones, and characters that only the draft has, lines and blocks, are
///   struck twice.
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

    private const int Base64DigitsPerColumn = 3;
    private const int CharacterHalfDots = 12;

    // The signs of the extended graphics from 240, but for the degree that the draft has.
    private const string Signs = "≡±≥≤⌠⌡÷≈∙·√ⁿ²■";

    // Lines and blocks.
    private const char FirstLine = '\u2500';
    private const char LastBlock = '\u259F';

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
    /// <returns>The character.</returns>
    internal static EpsonCharacter Get(char symbol, bool isItalic, FxTypeface typeface)
    {
        Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> characters = Characters(typeface);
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

    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> Characters(FxTypeface typeface) => typeface switch
    {
        FxTypeface.Roman => s_romanCharacters ??= CreateQuality(s_roman),
        FxTypeface.SansSerif => s_sansSerifCharacters ??= CreateQuality(s_sansSerif),
        _ => s_draftCharacters ??= CreateDraft()
    };

    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> CreateDraft()
    {
        Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> characters = [];
        for (int code = 0; code < s_draft.Length; code++)
        {
            char symbol = Symbol(code & 0x7F, language: 0);
            ReadOnlySpan<ushort> dots = s_draft[code];
            Add(symbol, dots[1..].ToArray(), isItalic: code >= 0x80, dots[0]);
        }

        foreach ((char symbol, ushort[] columns) in s_graphics)
        {
            (int width, int italicWidth) = GraphicsWidth(symbol);
            Add(symbol, columns, isItalic: false, width);
            if (italicWidth != 0) { Add(symbol, Slant(columns), isItalic: true, italicWidth); }
        }

        return characters;

        void Add(char symbol, ushort[] columns, bool isItalic, int width)
        {
            char unicode = symbol == SlashedZero ? '0' : symbol;
            characters.Add((symbol, isItalic), new(unicode, columns, isItalic)
            {
                Start = symbol is >= FirstLine and <= LastBlock ? 0 : FirstDot(columns),
                Width = width
            });
        }
    }

    private static Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> CreateQuality(Dictionary<char, string> drawn)
    {
        Dictionary<(char Symbol, bool IsItalic), EpsonCharacter> characters = [];
        foreach (((char Symbol, bool IsItalic) key, EpsonCharacter draft) in Characters(FxTypeface.Draft))
        {
            characters.Add(key, drawn.TryGetValue(key.Symbol, out string? digits)
                ? Quality(DotColumns.Decode(digits, Base64DigitsPerColumn), draft)
                : Enhance(draft));
        }

        return characters;
    }

    // A column of these has two bits for each pin, for what it strikes in the first pass and in the second.
    private static EpsonCharacter Quality(uint[] columns, EpsonCharacter draft)
    {
        if (draft.IsItalic) { columns = SlantQuality(columns); }
        int first = columns.AsSpan().IndexOfAnyExcept(0u);
        int ink = columns.AsSpan().LastIndexOfAnyExcept(0u) - first;

        // A dot is about three columns wide. What the dots leave of the space goes to either side.
        int left = Math.Max(0, ((2 * draft.Width) - ink - 3) / 2);
        return new(draft.Unicode, Pass(0), draft.IsItalic)
        {
            SecondColumns = Pass(1),
            Start = (first - left) / 2,
            Width = draft.Width
        };

        ushort[] Pass(int pass)
        {
            ushort[] pins = new ushort[columns.Length];
            for (int column = 0; column < columns.Length; column++)
            {
                for (int pin = 0; pin < EpsonPaper.Pins; pin++)
                {
                    if ((columns[column] >> ((2 * pin) + pass) & 1) != 0) { pins[column] |= (ushort)(1 << pin); }
                }
            }

            return pins;
        }
    }

    // How wide the FX-850's manual has them when they are proportional (B-3 to B-5), upright and slanted. It has no
    // slanted lines, blocks and signs.
    private static (int Width, int ItalicWidth) GraphicsWidth(char symbol) => symbol switch
    {
        'í' or 'ï' => (8, 10),
        'î' => (10, 11),
        'Γ' or 'Σ' or 'Φ' or '∩' or 'ô' or 'ó' => (10, 12),
        'ε' => (10, 10),
        '¢' or 'û' or 'ú' => (11, 11),
        'σ' or 'µ' or 'ƒ' => (11, 12),
        'ë' or 'ÿ' or 'á' or 'ª' or 'δ' => (12, 11),
        _ when Signs.Contains(symbol) => (11, 0),
        >= FirstLine and <= LastBlock => (12, 0),
        _ => (12, 12)
    };

    // The lines of dots move right by half a dot for every three of them.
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

    // The same by 1/240 inch for every 6 of the paper's steps, of which there are 3 between two pins.
    private static uint[] SlantQuality(uint[] columns)
    {
        uint[] slanted = new uint[columns.Length + 4];
        for (int column = 0; column < columns.Length; column++)
        {
            for (int bit = 0; bit < 2 * EpsonPaper.Pins; bit++)
            {
                int steps = (3 * (bit / 2)) + (bit % 2);
                slanted[column + ((28 - steps) / 6)] |= columns[column] & (1u << bit);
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
        ILookup<bool, PrinterGlyph> glyphs = Characters(typeface)
            .Where(pair => pair.Key.Symbol != SlashedZero && (model == FxPrinterModel.Fx850 || IsOfFx80(pair.Key.Symbol)))
            .OrderBy(pair => pair.Key.Symbol)
            .ToLookup(pair => pair.Key.IsItalic, pair => Glyph(pair.Value, isFine: typeface != FxTypeface.Draft, isProportional));

        bool isFx850 = model == FxPrinterModel.Fx850;
        bool isFine = typeface != FxTypeface.Draft;

        // The FX-850's lines, blocks and signs are upright among slanted characters.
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
            Source = isFine
                ? "Drawn for Retrocore. The FX-850 User's Manual (1988) shows the face and lists its characters, but has no dot charts."
                : isFx850
                    ? "Dot charts of the FX Series Printer User's Manual, Volume 2 (1984). The FX-850's further characters are drawn for Retrocore."
                    : "Dot charts of the FX Series Printer User's Manual, Volume 2 (1984), appendix A.",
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

        PrinterGlyph Zero(bool isItalic) =>
            Glyph(Characters(typeface)[(SlashedZero, isItalic)], isFine, isProportional);

        PrinterGlyph Accent(char sign, char accent) =>
            Glyph(Characters(typeface)[(sign, false)], isFine, isProportional) with { Character = new(accent) };
    }

    private static PrinterGlyph Glyph(EpsonCharacter character, bool isFine, bool isProportional)
    {
        ushort[] columns = character.Columns;
        int start = isProportional ? character.Start * (isFine ? 2 : 1) : 0;
        uint[] pins = new uint[columns.Length - start];
        for (int column = Math.Max(0, start); column < columns.Length; column++)
        {
            uint dots = 0;
            for (int pin = 0; pin < EpsonPaper.Pins; pin++)
            {
                uint first = (uint)columns[column] >> pin & 1;
                dots |= isFine
                    ? (first | ((uint)character.SecondColumns[column] >> pin & 1) << 1) << (2 * pin)
                    : first << pin;
            }

            pins[column - start] = dots;
        }

        return new(character.Unicode, pins, isProportional ? character.Width : CharacterHalfDots) { Start = start };
    }
}
