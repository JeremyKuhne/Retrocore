// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The Gemini-10X's TrueType fonts: every mode has the dots that the printer's own pages have.
/// </summary>
[TestClass]
public class GeminiFontTests
{
    private const int TicksPerSecond = 1_000_000;

    // The numbers and names of the stylistic sets, and what turns each on. A released font's numbers never change, as
    // documents have them. The 12th is Epson's zero with a slash, which this printer hasn't.
    private static readonly (int Set, string Name, string Codes)[] s_modes =
    [
        (1, "Double Strike", "\eG"),
        (2, "Wide", "\eW\u0001"),
        (3, "Wide Double Strike", "\eW\u0001\eG"),
        (4, "Compressed", "\u000F"),
        (5, "Compressed Double Strike", "\u000F\eG"),
        (6, "Compressed Wide", "\u000F\eW\u0001"),
        (7, "Compressed Wide Double Strike", "\u000F\eW\u0001\eG"),
        (8, "Superscript", "\eS\0"),
        (9, "Subscript", "\eS\u0001"),
        (10, "Compressed Superscript", "\u000F\eS\0"),
        (11, "Compressed Subscript", "\u000F\eS\u0001"),
        (13, "Elite", "\eB\u0002"),
        (14, "Elite Double Strike", "\eB\u0002\eG"),
        (15, "Elite Wide", "\eB\u0002\eW\u0001"),
        (16, "Elite Wide Double Strike", "\eB\u0002\eW\u0001\eG"),
        (17, "Elite Superscript", "\eB\u0002\eS\0"),
        (18, "Elite Subscript", "\eB\u0002\eS\u0001")
    ];

    /// <summary>
    ///  Every character, in every mode, bold and slanted and underlined, has its dots where the printer puts them.
    /// </summary>
    /// <param name="isBold">Whether the font is the bold one, which is the printer's emphasized.</param>
    /// <param name="isItalic">Whether the font is the slanted one.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(true, false)]
    [DataRow(false, true)]
    [DataRow(true, true)]
    public void HasThePrintersDots(bool isBold, bool isItalic)
    {
        TrueTypeGlyphs font = Font(isBold, isItalic);
        string style = (isItalic ? "\e4" : "") + (isBold ? "\eE" : "");
        foreach ((int set, _, string mode) in s_modes.Prepend((0, "Normal", "")))
        {
            string[] features = set == 0 ? [] : [Tag(set)];

            // Emphasized small characters are the full ones struck twice, which ESC S does nothing for.
            string codes = isBold && set is 8 or 9 ? "\eG" : mode;
            Compare(font, style + codes, features);
            Compare(font, style + codes + "\e-\u0001", [.. features, "dlig"]);
        }
    }

    /// <summary>
    ///  Each mode has its name and number.
    /// </summary>
    [TestMethod]
    public void NamesItsModes()
    {
        GeminiFont.Font.Modes.Select(mode => (mode.Set, mode.Name)).Should().Equal(s_modes.Select(mode => (mode.Set, mode.Name)));
        TrueTypeGlyphs font = Font(isBold: false, isItalic: false);
        (font.Name(1), font.Name(2)).Should().Be(("Gemini-10X 12pt", "Regular"));
        foreach ((int set, string name, _) in s_modes) { font.SetName(Tag(set)).Should().Be(name); }
    }

    /// <summary>
    ///  The letters with accents that the printer hasn't are those that its own accent fits over.
    /// </summary>
    /// <param name="isItalic">Whether the letters are the slanted ones.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void HasThePrintersAccents(bool isItalic)
    {
        IReadOnlyList<PrinterGlyph> own = isItalic ? GeminiFont.Font.Italic : GeminiFont.Font.Upright;
        IEnumerable<Rune> all = PrintedAccents.Add(GeminiFont.Font, isItalic).Select(glyph => glyph.Character);
        string.Concat(all.Except(own.Select(glyph => glyph.Character))).Should().BeEquivalentTo("ëÿ");
        own.Count.Should().Be(GeminiFont.Font.Upright.Count);

        // A small y hangs down, and its accent doesn't.
        TrueTypeGlyphs font = Font(isBold: false, isItalic);
        (int X, int Y)[] plain = [.. font.Read('y', "ss08").Dots];
        (int X, int Y)[] accented = [.. font.Read('ÿ', "ss08").Dots];
        accented.Should().Contain(plain);
        accented.Except(plain).Should().HaveCount(2).And.OnlyContain(dot => dot.Y > plain.Max(other => other.Y));
    }

    private static void Compare(TrueTypeGlyphs font, string codes, string[] features)
    {
        // The paper moves between a letter and its accent if they are struck twice.
        bool isTwice = codes.Contains("\eG", StringComparison.Ordinal) || codes.Contains("\eS", StringComparison.Ordinal);
        GeminiPrinter printer = new(TicksPerSecond, "a test") { IsInstant = true };
        PrinterFontPages.Compare(font, features, printer, codes, Characters(hasLetters: !isTwice), GeminiPrinter.Format);
    }

    // Each character with the codes that print it: one of a country's is between that country's number and the USA's.
    // A line's blanks before its first character have no underline, so the blank isn't the first.
    private static List<(char Character, string Codes)> Characters(bool hasLetters)
    {
        List<(char Character, string Codes)> characters = [];
        for (int country = 0; country < 8; country++)
        {
            for (int code = '!'; code < 0xFF; code++)
            {
                if (GeminiFont.Character((byte)code, country, isItalic: false) is { } character
                    && character.Unicode != ' '
                    && !characters.Any(other => other.Character == character.Unicode))
                {
                    characters.Add((character.Unicode, InCountry(country, (char)code)));
                }
            }
        }

        characters.Insert(1, (' ', " "));
        if (hasLetters)
        {
            characters.Add(('ë', $"e\b{InCountry(country: 7, '{')}"));
            characters.Add(('ÿ', $"y\b{InCountry(country: 7, '{')}"));
        }

        return characters;
    }

    private static string InCountry(int country, char code) => country == 0 ? $"{code}" : $"\e7{(char)country}{code}\e7\0";

    private static TrueTypeGlyphs Font(bool isBold, bool isItalic) => new(GeminiFont.Font.ToTrueType(isBold, isItalic));

    private static string Tag(int set) => $"ss{set:00}";
}
