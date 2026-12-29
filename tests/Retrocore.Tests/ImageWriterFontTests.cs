// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The ImageWriters' TrueType fonts: every mode has the dots that the printers' own pages have.
/// </summary>
[TestClass]
public class ImageWriterFontTests
{
    private const int Languages = 8;

    // The stylistic sets' names, and what turns each on. A released font's numbers never change.
    private static readonly (int Set, string Name, string Codes)[] s_modes =
    [
        (0, "Normal", "\eN"),
        (2, "Wide", "\eN\u000E"),
        (4, "Compressed", "\eQ"),
        (6, "Compressed Wide", "\eQ\u000E"),
        (8, "Superscript", "\eN\ex"),
        (9, "Subscript", "\eN\ey"),
        (10, "Compressed Superscript", "\eQ\ex"),
        (11, "Compressed Subscript", "\eQ\ey"),
        (12, "Slashed Zero", "\eN\eD\0\u0001"),
        (13, "Elite", "\eE"),
        (15, "Elite Wide", "\eE\u000E"),
        (17, "Elite Superscript", "\eE\ex"),
        (18, "Elite Subscript", "\eE\ey"),
        (20, "15 Pitch", "\eq")
    ];

    // The three switches that choose each of the charts' languages.
    private static readonly int[] s_languageSwitches = [0, 1, 3, 4, 5, 6, 7, 2];

    /// <summary>
    ///  Every character, in every mode, has its dots where the printer puts them, and so have the underline and the bold
    ///  characters.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <param name="face">Which of its fonts.</param>
    /// <param name="sets">The font's stylistic sets.</param>
    [TestMethod]
    [DataRow(ImageWriterModel.ImageWriter, 0, new[] { 2, 4, 6, 12, 13, 15, 20 })]
    [DataRow(ImageWriterModel.ImageWriter, 1, new[] { 2, 12, 13, 15 })]
    [DataRow(ImageWriterModel.ImageWriter2, 0, new[] { 4, 12, 13, 20 })]
    [DataRow(ImageWriterModel.ImageWriter2, 1, new[] { 2, 4, 6, 8, 9, 10, 11, 12, 13, 15, 17, 18, 20 })]
    [DataRow(ImageWriterModel.ImageWriter2, 2, new[] { 2, 8, 9, 12, 13, 15, 17, 18 })]
    [DataRow(ImageWriterModel.ImageWriter2, 3, new[] { 2, 4, 6, 12, 13, 15, 20 })]
    [DataRow(ImageWriterModel.ImageWriter2, 4, new[] { 2, 12, 13, 15 })]
    public void HasThePrintersDots(ImageWriterModel model, int face, int[] sets)
    {
        PrinterFont font = ImageWriter.Fonts(model)[face];
        (int Set, string Name, string Codes)[] modes = [.. s_modes.Where(mode => mode.Set == 0 || sets.Contains(mode.Set))];
        font.Modes.Select(mode => (mode.Set, mode.Name)).Should().Equal(modes.Skip(1).Select(mode => (mode.Set, mode.Name)));
        TrueTypeGlyphs regular = new(font.ToTrueType(isBold: false, isItalic: false));
        TrueTypeGlyphs bold = new(font.ToTrueType(isBold: true, isItalic: false));
        string quality = (model, face) switch
        {
            (ImageWriterModel.ImageWriter, _) => "",
            (_, 0) => "\ea1",
            (_, 1 or 2) => "\em",
            _ => "\eM"
        };

        foreach ((int set, _, string codes) in modes)
        {
            string start = quality + (font.IsProportional
                ? codes.Replace("\eN", "\ep", StringComparison.Ordinal).Replace("\eE", "\eP", StringComparison.Ordinal)
                : codes);

            string[] features = set == 0 ? [] : [$"ss{set:00}"];
            foreach (Rune[] line in font.Upright.Select(glyph => glyph.Character).Chunk(PrinterFontStrikes.LineLength))
            {
                string text = $"{start}{string.Concat(line.Select(character => Codes(character, model)))}";
                Compare(regular, features, line, text);
                Compare(regular, [.. features, "dlig"], line, $"\eX{text}");

                // The draft has no bold characters.
                if (font.IsBoldMade) { continue; }
                Compare(bold, features, line, $"\e!{text}");
                Compare(bold, [.. features, "dlig"], line, $"\e!\eX{text}");
            }
        }

        void Compare(TrueTypeGlyphs glyphs, string[] features, Rune[] line, string text) => PrinterFontStrikes.Compare(
            font,
            glyphs,
            features,
            line,
            take => ImageWriter.Create(model, feedsAfterReturn: false, take),
            $"{text}\r\n");
    }

    /// <summary>
    ///  The only letters that are made of others are the two that the printers' accents fit over and no language has, and
    ///  their accents are where the printers have them over the <c>u</c>.
    /// </summary>
    /// <param name="model">The printer.</param>
    /// <param name="face">Which of its fonts.</param>
    [TestMethod]
    [DataRow(ImageWriterModel.ImageWriter, 0)]
    [DataRow(ImageWriterModel.ImageWriter, 1)]
    [DataRow(ImageWriterModel.ImageWriter2, 0)]
    [DataRow(ImageWriterModel.ImageWriter2, 1)]
    [DataRow(ImageWriterModel.ImageWriter2, 2)]
    [DataRow(ImageWriterModel.ImageWriter2, 3)]
    [DataRow(ImageWriterModel.ImageWriter2, 4)]
    public void HasThePrintersAccents(ImageWriterModel model, int face)
    {
        PrinterFont font = ImageWriter.Fonts(model)[face];
        Dictionary<Rune, PrinterGlyph> all = PrintedAccents.Add(font, isItalic: false).ToDictionary(glyph => glyph.Character);
        string.Concat(all.Keys.Except(font.Upright.Select(glyph => glyph.Character))).Should().BeEquivalentTo("ëÿỳ");
        uint top = font.IsFine ? 0xFu : 3;
        Top('ë').Should().Equal(Top('ü'));
        Top('ÿ').Should().Equal(Top('ü'));
        Top('ỳ').Should().Equal(Top('ù'));

        IEnumerable<uint> Top(char letter) => all[new(letter)].Columns.Select(column => column & top);
    }

    /// <summary>
    ///  A line of a Word document is one piece of text, though the printer's columns are too coarse for its characters to
    ///  be equally wide.
    /// </summary>
    /// <param name="codes">What turns the mode on.</param>
    /// <param name="style">The mode's style, or nothing for plain text.</param>
    [TestMethod]
    [DataRow("\eN", "")]
    [DataRow("\eQ", "ImageWriterCompressed")]
    [DataRow("\eN\u000E", "ImageWriterWide")]
    public void WordHasWholeLines(string codes, string style)
    {
        const string Text = "The quick brown fox jumps";
        byte[] file = PrinterJob.Convert(
            Encoding.Latin1.GetBytes($"{codes}{Text}\r\n"),
            "docx",
            ImageWriter.Fonts(ImageWriterModel.ImageWriter),
            keepsLines: true,
            take => ImageWriter.Create(ImageWriterModel.ImageWriter, feedsAfterReturn: false, take));

        string document = WordText.Part(file, "word/document.xml");
        document.Should().Contain($">{Text}</w:t>");
        if (style.Length != 0) { document.Should().Contain($"w:val=\"{style}\""); }
    }

    // What prints a character: MouseText in the place of capital letters, and others in the language that has them.
    private static string Codes(Rune character, ImageWriterModel model)
    {
        int mouse = ImageWriter2Font.MouseText.IndexOf((char)character.Value);
        if (mouse >= 0) { return $"\e&{(char)('@' + mouse)}\e$"; }
        for (int language = 0; language < Languages; language++)
        {
            for (byte code = 0x20; code < 0x7F; code++)
            {
                if (ImageWriterFont.Symbol(code, language) != character.Value) { continue; }
                int switches = model == ImageWriterModel.ImageWriter && language == 2 ? 3 : s_languageSwitches[language];
                return $"\eZ\u0007\0\eD{(char)switches}\0{(char)code}";
            }
        }

        throw new ArgumentOutOfRangeException(nameof(character));
    }
}
