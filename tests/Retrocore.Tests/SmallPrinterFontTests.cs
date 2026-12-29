// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.Printers;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The TrueType fonts of the printers with a mode or two, Centronics', Radio Shack's and Commodore's: each has the dots
///  that the printer's own pages have.
/// </summary>
[TestClass]
public class SmallPrinterFontTests
{
    /// <summary>
    ///  The Centronics 779's characters are where the head puts them at both ends of its density knob, and so is a line
    ///  of <c>_</c> over them.
    /// </summary>
    [TestMethod]
    public void HasTheCentronics779sDots()
    {
        PrinterFont font = Centronics779Printer.Fonts[0];
        font.Modes.Select(mode => (mode.Set, mode.Name)).Should().Equal((4, "Compressed"));
        TrueTypeGlyphs glyphs = new(font.ToTrueType(isBold: false, isItalic: false));
        foreach (bool isCompressed in (ReadOnlySpan<bool>)[false, true])
        {
            string[] features = isCompressed ? ["ss04"] : [];
            double density = isCompressed ? Centronics779Printer.MostDensity : Centronics779Printer.LeastDensity;
            foreach (Rune[] line in Lines(font))
            {
                string text = $"{string.Concat(line)}\r";
                Compare(features, text);
                Compare([.. features, "dlig"], $"{text}{new string('_', line.Length)}\r");

                void Compare(string[] on, string printed) => PrinterFontStrikes.Compare(
                    font,
                    glyphs,
                    on,
                    line,
                    take => Centronics779Printer.Create(feedsAfterReturn: false, density, take),
                    $"{printed}\n");
            }
        }
    }

    /// <summary>
    ///  The DMP-100's characters are where the hammer puts them, as wide as usual and twice as wide, and so is its
    ///  underline.
    /// </summary>
    [TestMethod]
    public void HasTheDmp100sDots()
    {
        PrinterFont font = Dmp100Printer.Fonts[0];
        font.Modes.Select(mode => (mode.Set, mode.Name)).Should().Equal((2, "Wide"));
        TrueTypeGlyphs glyphs = new(font.ToTrueType(isBold: false, isItalic: false));
        foreach (bool isWide in (ReadOnlySpan<bool>)[false, true])
        {
            string[] features = isWide ? ["ss02"] : [];
            string wide = isWide ? "\u001F" : "";
            foreach (Rune[] line in Lines(font))
            {
                PrinterFontStrikes.Compare(font, glyphs, features, line, Dmp100Printer.Create, $"{wide}{string.Concat(line)}\r\n");
                PrinterFontStrikes.Compare(
                    font,
                    glyphs,
                    [.. features, "dlig"],
                    line,
                    Dmp100Printer.Create,
                    $"{wide}\u000F{string.Concat(line)}\r\n");
            }
        }
    }

    /// <summary>
    ///  The characters of both sets of Commodore's printers are where the head puts them, as wide as usual and twice as
    ///  wide.
    /// </summary>
    /// <param name="printer">The printer.</param>
    [TestMethod]
    [DataRow("mps801")]
    [DataRow("mps802")]
    [DataRow("mps803")]
    public void HasCommodoresDots(string printer)
    {
        (PrinterFont font, Func<Action<PrintedSheet>, IPagePrinter> create) = printer switch
        {
            "mps801" => (Mps801Model.Mps801.Font, take => Mps801Printer.Create(Mps801Model.Mps801, take)),
            "mps803" => (Mps801Model.Mps803.Font, take => Mps801Printer.Create(Mps801Model.Mps803, take)),
            _ => (Mps802Printer.Font, (Func<Action<PrintedSheet>, IPagePrinter>)Mps802Printer.Create)
        };

        font.Modes.Select(mode => (mode.Set, mode.Name)).Should().Equal((2, "Wide"));
        TrueTypeGlyphs glyphs = new(font.ToTrueType(isBold: false, isItalic: false));

        // The font has a character that is in both sets as the graphic one has it.
        Dictionary<Rune, string> codes = [];
        foreach (bool isBusiness in (ReadOnlySpan<bool>)[false, true])
        {
            for (int code = 0x20; code < 0xE0; code++)
            {
                if (!CommodoreCharacters.IsPrinted((byte)code)) { continue; }
                string set = isBusiness ? "\u0011" : "\u0091";
                codes.TryAdd(CommodoreCharacters.Unicode((byte)code, isBusiness), $"{set}{(char)code}");
            }
        }

        font.Upright.Select(glyph => glyph.Character).Should().BeEquivalentTo(codes.Keys);
        foreach (IGrouping<char, KeyValuePair<Rune, string>> set in codes.GroupBy(pair => pair.Value[0]))
        {
            foreach (KeyValuePair<Rune, string>[] line in set.Chunk(PrinterFontStrikes.LineLength))
            {
                string text = $"{set.Key}{string.Concat(line.Select(pair => pair.Value[1]))}\r";
                Rune[] characters = [.. line.Select(pair => pair.Key)];
                PrinterFontStrikes.Compare(font, glyphs, [], characters, create, text);
                PrinterFontStrikes.Compare(font, glyphs, ["ss02"], characters, create, $"\u000E{text}");
            }
        }
    }

    /// <summary>
    ///  None of them has accents to print over letters but the DMP-100, whose <c>`</c> fits over the small vowels, and
    ///  Commodore's have no underline.
    /// </summary>
    [TestMethod]
    public void HasWhatThePrintersHave()
    {
        Made(Centronics779Printer.Fonts[0]).Should().BeEmpty();
        Made(Mps801Model.Mps801.Font).Should().BeEmpty();
        Made(Dmp100Printer.Fonts[0]).Should().BeEquivalentTo("àèòùỳ");
        Mps801Model.Mps801.Font.HasUnderline.Should().BeFalse();

        static string Made(PrinterFont font) => string.Concat(PrintedAccents.Add(font, isItalic: false)
            .Select(glyph => glyph.Character)
            .Except(font.Upright.Select(glyph => glyph.Character)));
    }

    private static IEnumerable<Rune[]> Lines(PrinterFont font) =>
        font.Upright.Select(glyph => glyph.Character).Chunk(PrinterFontStrikes.LineLength);
}
