// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The FX-80's and the FX-850's TrueType fonts: every mode has the dots that the printer's own pages have.
/// </summary>
[TestClass]
public class FxFontTests
{
    private const int TicksPerSecond = 1_000_000;

    // The languages of ESC R that together have all the printer's characters beyond ASCII.
    private const int Languages = 9;

    // The numbers of the stylistic sets, their names and what turns each on. A released font's never change, as documents
    // have the numbers, and the MX-80's modes have that font's. The slashed zero is a switch that the emulated printer
    // lacks.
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
        (12, "Slashed Zero", ""),
        (13, "Elite", "\eM"),
        (14, "Elite Double Strike", "\eM\eG"),
        (15, "Elite Wide", "\eM\eW\u0001"),
        (16, "Elite Wide Double Strike", "\eM\eW\u0001\eG"),
        (17, "Elite Superscript", "\eM\eS\0"),
        (18, "Elite Subscript", "\eM\eS\u0001"),
        (19, "Elite Compressed", "\eM\u000F")
    ];

    /// <summary>
    ///  Every character, in every mode, bold and slanted and underlined, has its dots where the printer puts them.
    /// </summary>
    /// <param name="isProportional">Whether the font is the one with a width for each character.</param>
    /// <param name="isBold">Whether the font is the bold one, which is the printer's emphasized.</param>
    /// <param name="isItalic">Whether the font is the slanted one.</param>
    [TestMethod]
    [DataRow(false, false, false)]
    [DataRow(false, true, false)]
    [DataRow(false, false, true)]
    [DataRow(false, true, true)]
    [DataRow(true, false, false)]
    [DataRow(true, true, false)]
    [DataRow(true, false, true)]
    [DataRow(true, true, true)]
    public void HasThePrintersDots(bool isProportional, bool isBold, bool isItalic)
    {
        PrinterFont font = Font(FxPrinterModel.Fx80, isProportional);
        TrueTypeGlyphs glyphs = new(font.ToTrueType(isBold, isItalic));
        List<(char Character, string Codes)> characters = Characters(font);
        string style = (isProportional ? "\ep\u0001" : "") + (isBold ? "\eE" : "") + (isItalic ? "\e4" : "");
        Compare("", []);
        foreach (PrinterFontMode mode in font.Modes)
        {
            string codes = s_modes.Single(known => known.Set == mode.Set).Codes;
            if (codes.Length != 0) { Compare(codes, [$"ss{mode.Set:00}"]); }
        }

        void Compare(string codes, string[] features)
        {
            PrinterFontPages.Compare(glyphs, features, Printer(FxPrinterModel.Fx80), style + codes, characters);
            PrinterFontPages.Compare(
                glyphs,
                [.. features, "dlig"],
                Printer(FxPrinterModel.Fx80),
                $"{style}{codes}\e-\u0001",
                characters);
        }
    }

    /// <summary>
    ///  Every character of the FX-850's faces, in every mode, bold and slanted and underlined, has its dots where the
    ///  printer puts them.
    /// </summary>
    /// <param name="face">The face, by its <see cref="FxTypeface"/>.</param>
    /// <param name="isProportional">Whether the font is the one with a width for each character.</param>
    [TestMethod]
    [DataRow(0, false)]
    [DataRow(0, true)]
    [DataRow(1, false)]
    [DataRow(1, true)]
    [DataRow(2, false)]
    [DataRow(2, true)]
    public void HasTheFx850sDots(int face, bool isProportional)
    {
        FxTypeface typeface = (FxTypeface)face;
        PrinterFont font = FxPrinter.Fonts(FxPrinterModel.Fx850)[FxFont.Face(typeface, isProportional)];
        List<(char Character, string Codes)> characters = Characters(font);
        string quality = typeface switch
        {
            FxTypeface.Roman => "\ex\u0001\ek\0",
            FxTypeface.SansSerif => "\ex\u0001\ek\u0001",
            _ => "\ex\0"
        };

        for (int style = 0; style < 4; style++)
        {
            bool isBold = (style & 1) != 0;
            bool isItalic = (style & 2) != 0;
            TrueTypeGlyphs glyphs = new(font.ToTrueType(isBold, isItalic));
            string on = quality + (isProportional ? "\ep\u0001" : "") + (isBold ? "\eE" : "") + (isItalic ? "\e4" : "");
            Compare(on, []);
            foreach (PrinterFontMode mode in font.Modes)
            {
                string codes = s_modes.Single(known => known.Set == mode.Set).Codes;
                if (codes.Length != 0) { Compare(on + codes, [$"ss{mode.Set:00}"]); }
            }

            void Compare(string codes, string[] features)
            {
                PrinterFontPages.Compare(glyphs, features, Printer(FxPrinterModel.Fx850), codes, characters);
                PrinterFontPages.Compare(
                    glyphs,
                    [.. features, "dlig"],
                    Printer(FxPrinterModel.Fx850),
                    $"{codes}\e-\u0001",
                    characters);
            }
        }
    }

    /// <summary>
    ///  The FX-850's fonts have the modes that the printer mixes, by the FX-80's numbers.
    /// </summary>
    [TestMethod]
    public void NamesTheFx850sModes()
    {
        foreach (PrinterFont font in FxPrinter.Fonts(FxPrinterModel.Fx850))
        {
            int[] sets = (font.IsFine, font.IsProportional) switch
            {
                (false, false) => [.. Enumerable.Range(1, 19)],
                (false, true) => [1, 2, 3, 8, 9, 12],
                (true, false) => [2, 4, 6, 8, 9, 10, 11, 12, 13, 15, 17, 18, 19],
                (true, true) => [2, 8, 9, 12]
            };

            font.Modes.Select(mode => (mode.Set, mode.Name)).Should()
                .Equal(sets.Select(set => (set, s_modes.Single(known => known.Set == set).Name)), font.Family);
        }
    }

    /// <summary>
    ///  The fonts are named by the printer, and the modes have their names and numbers.
    /// </summary>
    [TestMethod]
    public void NamesItsModes()
    {
        FxPrinter.Fonts(FxPrinterModel.Fx80).Select(font => font.Family).Should().Equal("FX-80 12pt", "FX-80 Prop 12pt");
        FxPrinter.Fonts(FxPrinterModel.Fx80)[1].FullName.Should().Be("FX-80 Proportional 12pt");
        FxPrinter.Fonts(FxPrinterModel.Jx80).Select(font => font.Family).Should().Equal("JX-80 12pt", "JX-80 Prop 12pt");
        PrinterFont font = Font(FxPrinterModel.Fx80, isProportional: false);
        font.Modes.Select(mode => (mode.Set, mode.Name)).Should().Equal(s_modes.SkipLast(1).Select(mode => (mode.Set, mode.Name)));
        font.Modes.Should().HaveCountLessThanOrEqualTo(20, "Word has no more sets");
        TrueTypeGlyphs glyphs = new(font.ToTrueType(isBold: false, isItalic: false));
        foreach ((int set, string name, _) in s_modes.SkipLast(1)) { glyphs.SetName($"ss{set:00}").Should().Be(name); }

        PrinterFont proportional = Font(FxPrinterModel.Fx80, isProportional: true);
        proportional.Modes.Select(mode => mode.Set).Should().Equal(2, 12);
        foreach (PrinterFont other in (PrinterFont[])[font, proportional])
        {
            foreach (bool isItalic in (bool[])[false, true])
            {
                glyphs = new(other.ToTrueType(isBold: false, isItalic));
                glyphs.SetName("ss12").Should().Be("Slashed Zero");
                glyphs.Read('0', "ss12").Dots.Should().NotEqual(glyphs.Read('0').Dots);
                glyphs.Read('0', "ss12").Width.Should().Be(glyphs.Read('0').Width);
                glyphs.Read('O', "ss12").Dots.Should().Equal(glyphs.Read('O').Dots);
            }
        }
    }

    /// <summary>
    ///  A mode has the same number in every printer's font, so that text stays in it when its font is changed.
    /// </summary>
    [TestMethod]
    public void ModesHaveTheMx80sNumbers()
    {
        IEnumerable<(int, string)> modes = Font(FxPrinterModel.Fx80, isProportional: false).Modes.Select(mode => (mode.Set, mode.Name));
        modes.Should().Contain(Mx80Font.Font.Modes.Select(mode => (mode.Set, mode.Name)));
    }

    /// <summary>
    ///  A proportional letter has its accent in the same place as one that isn't proportional.
    /// </summary>
    /// <param name="isItalic">Whether the letters are the slanted ones.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ProportionalAccentsAreInPlace(bool isItalic)
    {
        PrinterFont font = Font(FxPrinterModel.Fx80, isProportional: true);
        HashSet<Rune> own = [.. font.Upright.Select(glyph => glyph.Character)];
        PrinterFont fixedWidth = Font(FxPrinterModel.Fx80, isProportional: false);
        Dictionary<Rune, PrinterGlyph> usual = PrintedAccents.Add(fixedWidth, isItalic).ToDictionary(glyph => glyph.Character);
        PrinterGlyph[] made = [.. PrintedAccents.Add(font, isItalic).Where(glyph => !own.Contains(glyph.Character))];
        made.Should().HaveCount(7);
        foreach (PrinterGlyph glyph in made)
        {
            glyph.Columns.Should().Equal(usual[glyph.Character].Columns.Skip(glyph.Start), $"of {glyph.Character}");
        }
    }

    // Each character with the codes that print it: one of another language in that, and a letter that the printer makes
    // of its accents with a backspace, which goes back by a whole space and so only does where all are as wide.
    private static List<(char Character, string Codes)> Characters(PrinterFont font)
    {
        Dictionary<char, string> codes = [];
        bool isFx850 = font.Printer.EndsWith("850", StringComparison.Ordinal);
        for (int language = 0; language < (isFx850 ? FxFont.Languages : Languages); language++)
        {
            for (int code = ' '; code <= '~'; code++)
            {
                codes.TryAdd(FxFont.Symbol(code, language), language == 0 ? $"{(char)code}" : $"\eR{(char)language}{(char)code}\eR\0");
            }
        }

        // The FX-850's others are those of the IBM PC, from 128.
        for (int code = 0; isFx850 && code < FxFont.ExtendedGraphics.Length; code++)
        {
            codes.TryAdd(FxFont.ExtendedGraphics[code], $"\e6\et\u0001{(char)(0x80 + code)}\et\0");
        }

        codes.Keys.Should().BeEquivalentTo(font.Upright.Select(glyph => (char)glyph.Character.Value));
        foreach (PrinterGlyph glyph in font.IsProportional ? [] : PrintedAccents.Add(font, isItalic: false))
        {
            char letter = (char)glyph.Character.Value;
            if (codes.ContainsKey(letter)) { continue; }
            string parts = letter.ToString().Normalize(NormalizationForm.FormD);
            char accent = parts[1] switch { '\u0300' => '`', '\u0301' => '\'', _ => '¨' };
            codes.Add(letter, $"{parts[0]}\b{codes[accent]}");
        }

        return [.. codes.Select(pair => (pair.Key, pair.Value))];
    }

    private static PrinterFont Font(FxPrinterModel model, bool isProportional) =>
        FxPrinter.Fonts(model)[FxFont.Face(FxTypeface.Draft, isProportional)];

    private static FxPrinter Printer(FxPrinterModel model) => new(model, TicksPerSecond, "a test") { IsInstant = true };
}
