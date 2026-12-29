// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The Microlines' TrueType fonts: every mode has the dots that the printers' own pages have.
/// </summary>
[TestClass]
public class MicrolineFontTests
{
    private const int LineLength = 32;

    // The code of the first of the block graphics, the blank one.
    private const int FirstGraphic = 0x80;

    // The font's units to an inch and in the radius of a dot, and how far below the top pin the baseline is.
    private const double UnitsPerInch = 12_960;
    private const int DotRadius = 99;
    private const int Baseline = 6 * 12_960 / 66;

    // The paper's grid: its columns to the inch, the rows that pins are apart, a line has and half a line has.
    private const int ColumnsPerInch = 600;
    private const int PinRows = 11;
    private const int LineRows = 120;
    private const int HalfLineRows = 60;

    // The stylistic sets' names, and what turns each on. A released font's numbers never change.
    private static readonly (int Set, string Name, string Codes)[] s_modes =
    [
        (2, "Wide", "\u001F"),
        (4, "Compressed", "\u001D"),
        (6, "Compressed Wide", "\u001D\u001F")
    ];

    /// <summary>
    ///  Every character, in every mode, has its dots where the printer puts them, and so has a line of <c>_</c> over it.
    /// </summary>
    /// <param name="printer">The printer.</param>
    [TestMethod]
    [DataRow("ml80")]
    [DataRow("ml82a")]
    [DataRow("ml83a")]
    public void HasThePrintersDots(string printer)
    {
        PrinterFont font = Font(printer);
        TrueTypeGlyphs glyphs = new(font.ToTrueType(isBold: false, isItalic: false));
        font.Modes.Select(mode => (mode.Set, mode.Name)).Should().Equal(
            s_modes.Take(printer == "ml80" ? 2 : 3).Select(mode => (mode.Set, mode.Name)));

        foreach ((int set, _, string codes) in s_modes.Take(font.Modes.Count).Prepend((0, "Normal", "")))
        {
            string[] features = set == 0 ? [] : [$"ss{set:00}"];
            foreach (Rune[] line in Lines(font))
            {
                Compare(printer, glyphs, features, codes, line, isUnderlined: false);
                if (Code(line[0]) >= FirstGraphic) { continue; }
                Compare(printer, glyphs, [.. features, "dlig"], codes, line, isUnderlined: true);
            }
        }
    }

    /// <summary>
    ///  The letters with accents are those that the printers' own fits over.
    /// </summary>
    /// <param name="printer">The printer.</param>
    [TestMethod]
    [DataRow("ml80")]
    [DataRow("ml82a")]
    public void HasThePrintersAccents(string printer)
    {
        PrinterFont font = Font(printer);
        IEnumerable<Rune> all = PrintedAccents.Add(font, isItalic: false).Select(glyph => glyph.Character);
        string.Concat(all.Except(font.Upright.Select(glyph => glyph.Character))).Should().BeEquivalentTo("àèòùỳ");
    }

    private static void Compare(
        string printer,
        TrueTypeGlyphs font,
        string[] features,
        string codes,
        Rune[] line,
        bool isUnderlined)
    {
        string text = string.Concat(line.Select(character => (char)Code(character)));
        string underline = isUnderlined ? $"\r{codes}{new string('_', line.Length)}" : "";
        PrintedSheet sheet = Print(printer, $"{codes}{text}{underline}\r\n");
        HashSet<(int Column, int Row)> actual = [];
        int left = printer == "ml83a" ? 126 : 156;
        foreach (PrinterStrike strike in sheet.Strikes)
        {
            for (int pin = 0; pin < 9; pin++)
            {
                if ((strike.Pins >> pin & 1) == 0) { continue; }
                actual.Add((strike.Column - left, strike.Row + (pin * PinRows) - (3 * LineRows)));
            }
        }

        HashSet<(int Column, int Row)> expected = [];
        int place = 0;
        foreach (Rune character in line)
        {
            (int width, List<(int X, int Y)> dots) = font.Read(character, features);
            foreach ((int x, int y) in dots)
            {
                expected.Add((place + Columns(x - DotRadius), Row(Baseline + DotRadius - y)));
            }

            place += Columns(width);
        }

        expected.SymmetricExceptWith(actual);
        expected.Should().BeEmpty($"of {printer}'s line {text} with {string.Join(' ', features)}");
    }

    private static int Columns(int units) => (int)Math.Round(units * ColumnsPerInch / UnitsPerInch);

    // The grid's rows for the pins are to the nearest one. The lower half of a graphic is half a line below the first
    // pin, where no other row is near.
    private static int Row(int units)
    {
        const double PinUnits = UnitsPerInch / 66;
        double pin = units / PinUnits;
        return Math.Abs(pin - Math.Round(pin)) < 0.1
            ? (int)Math.Round(pin) * PinRows
            : HalfLineRows + ((int)Math.Round((units - (UnitsPerInch / 12)) / PinUnits) * PinRows);
    }

    // The code that prints a character: the Microline 80's arrows and overline are in the places of others.
    private static int Code(Rune character)
    {
        const int FirstSextant = 0x1FB00;
        if (character.Value >= FirstSextant)
        {
            int blocks = character.Value - FirstSextant + 1;
            if (blocks >= 21) { blocks++; }
            if (blocks >= 42) { blocks++; }
            return FirstGraphic + blocks;
        }

        return character.Value switch
        {
            '▌' => FirstGraphic + 21,
            '▐' => FirstGraphic + 42,
            '█' => FirstGraphic + 63,
            '↑' => '[',
            '↓' => '\\',
            '←' => ']',
            '→' => '^',
            '‾' => '~',
            int code => code
        };
    }

    // A graphic makes the printer feed the line's paper itself, so those have lines of their own.
    private static IEnumerable<Rune[]> Lines(PrinterFont font) =>
        font.Upright
            .Select(glyph => glyph.Character)
            .OrderBy(Code)
            .GroupBy(character => Code(character) >= FirstGraphic)
            .SelectMany(group => group.Chunk(LineLength));

    private static PrinterFont Font(string printer) => printer switch
    {
        "ml80" => Microline80Printer.Fonts[0],
        "ml82a" => Microline82Printer.Fonts(MicrolineModel.Ml82A)[0],
        _ => Microline82Printer.Fonts(MicrolineModel.Ml83A)[0]
    };

    private static PrintedSheet Print(string printer, string text)
    {
        List<PrintedSheet> sheets = [];
        IPagePrinter paged = printer switch
        {
            "ml80" => Microline80Printer.Create(feedsAfterReturn: false, sheets.Add),
            "ml82a" => Microline82Printer.Create(MicrolineModel.Ml82A, feedsAfterReturn: false, sheets.Add),
            _ => Microline82Printer.Create(MicrolineModel.Ml83A, feedsAfterReturn: false, sheets.Add)
        };

        paged.Print(Encoding.Latin1.GetBytes(text));
        paged.TakePaper();
        return sheets[0];
    }
}
