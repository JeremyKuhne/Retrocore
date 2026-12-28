// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The MX-80's TrueType fonts: every mode has the dots that the printer's own pages have.
/// </summary>
[TestClass]
public class Mx80FontTests
{
    private const int TicksPerSecond = 1_000_000;
    private const int LineLength = 32;

    // A page's columns and rows to the inch, and the font's units in each.
    private const int ColumnsPerInch = 720;
    private const int RowsPerInch = 648;
    private const int UnitsPerPlace = 9;
    private const int UnitsPerRow = 20;
    private const int Baseline = 6 * 180;
    private const int DotRadius = 82;

    // The names and what turns each on, in the order of the stylistic sets. A released font's order never changes, as
    // documents have the numbers. The last is a switch of the printer that the emulated one lacks.
    private static readonly (string Name, string Codes)[] s_modes =
    [
        ("Double Strike", "\eG"),
        ("Wide", "\eW\u0001"),
        ("Wide Double Strike", "\eW\u0001\eG"),
        ("Compressed", "\u000F"),
        ("Compressed Double Strike", "\u000F\eG"),
        ("Compressed Wide", "\u000F\eW\u0001"),
        ("Compressed Wide Double Strike", "\u000F\eW\u0001\eG"),
        ("Superscript", "\eS\0"),
        ("Subscript", "\eS\u0001"),
        ("Compressed Superscript", "\u000F\eS\0"),
        ("Compressed Subscript", "\u000F\eS\u0001"),
        ("Slashed Zero", "")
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
        string style = (isBold ? "\eE" : "") + (isItalic ? "\e4" : "");
        for (int set = 0; set < s_modes.Length; set++)
        {
            string codes = style + (set == 0 ? "" : s_modes[set - 1].Codes);
            string[] features = set == 0 ? [] : [Tag(set)];
            Compare(font, codes, features);
            Compare(font, codes + "\e-\u0001", [.. features, "dlig"]);
            foreach (string letter in (ReadOnlySpan<string>)["áa´", "ýy´", "ëe¨", "üu¨"])
            {
                font.Read(letter[0], features).Dots.Should().BeEquivalentTo(
                    font.Read(letter[1], features).Dots.Union(font.Read(letter[2], features).Dots));
            }
        }
    }

    /// <summary>
    ///  Each mode has its name and number, and the zero with a slash changes nothing else.
    /// </summary>
    [TestMethod]
    public void NamesItsModes()
    {
        Mx80Font.Font.Modes.Select(mode => mode.Name).Should().Equal(s_modes.Select(mode => mode.Name));
        TrueTypeGlyphs font = Font(isBold: false, isItalic: false);
        (font.Name(1), font.Name(2)).Should().Be(("MX-80 12pt", "Regular"));
        font.Name(6).Should().Be("MX-80-12pt-Regular");
        font.Name(8).Should().Be("Retrocore");
        for (int set = 1; set <= s_modes.Length; set++) { font.SetName(Tag(set)).Should().Be(s_modes[set - 1].Name); }

        string slashed = Tag(s_modes.Length);
        font.Read('0', slashed).Dots.Should().NotEqual(font.Read('0').Dots);
        font.Read('O', slashed).Dots.Should().Equal(font.Read('O').Dots);
    }

    /// <summary>
    ///  The letters with accents are those that the printer's own accents fit over.
    /// </summary>
    [TestMethod]
    public void HasThePrintersAccents()
    {
        IEnumerable<Rune> all = PrintedAccents.Add(Mx80Font.Font, isItalic: false).Select(glyph => glyph.Character);
        string.Concat(all.Except(Mx80Font.Font.Upright.Select(glyph => glyph.Character))).Should().BeEquivalentTo("àáäèéëòóöùúüýÿỳ");
    }

    // Prints all characters, and compares each line but its last character, as the underline ends with that one's dots.
    private static void Compare(TrueTypeGlyphs font, string codes, string[] features)
    {
        // The paper moves between a letter and its accent if they are struck twice.
        bool isTwice = codes.Contains("\eG", StringComparison.Ordinal) || codes.Contains("\eS", StringComparison.Ordinal);
        List<(char Character, string Codes)> printed = Characters(hasLetters: !isTwice);
        List<string> text = [codes];
        for (int index = 0; index < printed.Count; index++)
        {
            text.Add(printed[index].Codes);
            if (index % LineLength == LineLength - 1 || index == printed.Count - 1) { text.Add("A\n"); }
        }

        (_, int width, int height, byte[] page) = Print(string.Concat(text));
        (width, height).Should().Be((ColumnsPerInch * 17 / 2, RowsPerInch * 11));
        int stride = (width + 7) / 8;
        for (int line = 0; line * LineLength < printed.Count; line++)
        {
            HashSet<(int X, int Y)> expected = [];
            int place = 0;
            int end = 0;
            foreach ((char character, _) in printed.Skip(line * LineLength).Take(LineLength).Append(('A', "")))
            {
                (int advance, List<(int X, int Y)> dots) = font.Read(character, features);
                foreach ((int x, int y) in dots)
                {
                    AddDot(expected, (place + ((x - DotRadius) / UnitsPerPlace)) / 2, (Baseline + DotRadius - y) / UnitsPerRow);
                }

                end = place / 2;
                place += advance / UnitsPerPlace;
            }

            // What a line's last character prints is left out, on the page as in the font.
            int top = (RowsPerInch / 2) + (line * RowsPerInch / 6);
            HashSet<(int X, int Y)> actual = [];
            for (int y = 0; y < RowsPerInch / 6; y++)
            {
                for (int x = 0; x < end; x++)
                {
                    int column = (ColumnsPerInch / 4) + x;
                    int pixels = page[((top + y) * stride) + (column >> 3)];
                    if ((pixels & (0x80 >> (column & 7))) != 0) { actual.Add((x, y)); }
                }
            }

            expected.RemoveWhere(dot => dot.X >= end);
            expected.SymmetricExceptWith(actual);
            expected.Should().BeEmpty($"of line {line} with {string.Join(' ', features)}");
        }
    }

    // A dot as the printer's pages have it, by its left edge and its top.
    private static void AddDot(HashSet<(int X, int Y)> page, int left, int top)
    {
        IReadOnlyList<ushort> rows = EpsonPaper.Format.Dot;
        for (int row = 0; row < rows.Count; row++)
        {
            for (int column = 0; column < 16; column++)
            {
                if ((rows[row] & (0x8000 >> column)) != 0) { page.Add((left + column, top + row)); }
            }
        }
    }

    // Each character with the codes that print it: a letter with an accent is the letter, a backspace and the accent.
    // A line's blanks before its first character have no underline, so the blank isn't the first. The printer has a
    // second grave accent, to go over letters, and the font's own is that of ASCII.
    private static List<(char Character, string Codes)> Characters(bool hasLetters)
    {
        List<(char Character, string Codes)> characters = [];
        for (int code = '!'; code < 160; code++)
        {
            if (Mx80Font.Character((byte)code) is { } character && !characters.Any(other => other.Character == character.Unicode))
            {
                characters.Add((character.Unicode, $"{(char)code}"));
            }
        }

        characters.Insert(1, (' ', " "));
        foreach (char letter in hasLetters ? "àáäèéëòóöùúüýÿỳ" : "")
        {
            string parts = letter.ToString().Normalize(NormalizationForm.FormD);
            char accent = parts[1] switch { '\u0300' => '\u0084', '\u0301' => '\u0083', _ => '\u0082' };
            characters.Add((letter, $"{parts[0]}\b{accent}"));
        }

        return characters;
    }

    private static (string Paper, int Width, int Height, byte[] Dots) Print(string text)
    {
        Mx80Printer printer = new(TicksPerSecond, "a test") { IsInstant = true };
        foreach (byte value in Encoding.Latin1.GetBytes($"{text}\r\e@\f"))
        {
            printer.Strobe(value);
            while (printer.Lines != PrinterLines.Selected) { printer.Advance(TicksPerSecond / 100); }
        }

        printer.Advance(TicksPerSecond);
        printer.Advance(TicksPerSecond);
        return PdfPages.Read(printer.Device.TakeContents("PDF"))[0];
    }

    private static TrueTypeGlyphs Font(bool isBold, bool isItalic) => new(Mx80Font.Font.ToTrueType(isBold, isItalic));

    private static string Tag(int set) => $"ss{set:00}";
}
