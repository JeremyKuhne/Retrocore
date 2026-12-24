// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;
using Touki.Text;

namespace Retrocore.Machines.Devices;

/// <summary>
///  The text behind a printed page's dots in a PDF document: characters that a reader finds and copies, in a font whose
///  glyphs are blank.
/// </summary>
/// <remarks>
///  <para>
///   The font is a Type 3 one (ISO 32000-1, section 9.6.5), which needs no font program. Its codes are those of Latin-1,
///   with the line drawing characters in the place of the controls from <c>$80</c>, and its <c>ToUnicode</c> map
///   (section 9.10.3) says so.
///  </para>
/// </remarks>
internal static class PdfText
{
    /// <summary>
    ///  The font's name in a page's resources.
    /// </summary>
    internal const string FontName = "Text";

    private const string LineCharacters = "─│┌┐└┘├┤┬┴┼";
    private const int FirstLineCode = 0x80;

    // The font's size on a line of whole characters, in points, and how much of it each character is wide.
    private const int Size = 12;
    private const double CharacterWidth = 0.6;

    // The head's pins above a line's baseline, and those of the small characters.
    private const int PinsAbove = 7;
    private const int SmallPinsAbove = 4;

    /// <summary>
    ///  Gets the page contents that place a sheet's characters where they are printed.
    /// </summary>
    /// <param name="sheet">The sheet.</param>
    /// <returns>The operators.</returns>
    internal static string Show(PrintedSheet sheet)
    {
        PaperFormat format = sheet.Format;
        using ValueStringBuilder contents = new(stackalloc char[512], CultureInfo.InvariantCulture);
        contents.Append("BT\n");
        PrintedText? last = null;
        foreach (PrintedText text in sheet.Text)
        {
            if (Code(text.Character) is not { } code)
            {
                continue;
            }

            if (last is not { } before
                || text != before with { Column = before.Column + before.Width, Character = text.Character })
            {
                const PrintedStyles Small = PrintedStyles.Superscript | PrintedStyles.Subscript | PrintedStyles.Short;
                bool isSmall = (text.Styles & Small) != 0;
                int pins = (text.Styles & PrintedStyles.Superscript) != 0 ? SmallPinsAbove : PinsAbove;
                double size = isSmall ? Size / 2 : Size;
                double left = text.Column * 72.0 / format.ColumnsPerInch;
                double top = (text.Row + (pins * format.PinRows)) * 72.0 / format.RowsPerInch;
                double width = text.Width * 72.0 / format.ColumnsPerInch;
                if (last is not null) { contents.Append("> Tj\n"); }
                contents.Append($"/{FontName} {size:0.##} Tf ");
                contents.Append($"{100 * width / (size * CharacterWidth):0.##} Tz ");
                contents.Append($"1 0 0 1 {left:0.##} {format.HeightPoints - top:0.##} Tm <");
            }

            contents.Append($"{code:X2}");
            last = text;
        }

        contents.Append(last is null ? "ET\n" : "> Tj\nET\n");
        return contents.ToString();
    }

    /// <summary>
    ///  Gets the font's objects.
    /// </summary>
    /// <param name="first">The first one's number; the others follow.</param>
    /// <returns>What each of them is, the font first.</returns>
    internal static string[] FontObjects(int first)
    {
        string widths = string.Join(' ', Enumerable.Repeat((int)(1000 * CharacterWidth), 256));
        string blanks = string.Join(' ', Enumerable.Repeat("/blank", 256));
        string metrics = $"/FontBBox [0 -250 600 750] /FontMatrix [0.001 0 0 0.001 0 0] /Widths [{widths}]";
        string glyphs = $"/CharProcs << /blank {first + 1} 0 R >> /FirstChar 0 /LastChar 255 /Resources << >>";
        string codes = $"/Encoding << /Type /Encoding /Differences [0 {blanks}] >> /ToUnicode {first + 2} 0 R";
        string font = $"<< /Type /Font /Subtype /Type3 {metrics}\n{glyphs}\n{codes} >>";
        string blank = Stream("600 0 d0");
        return [font, blank, Stream(UnicodeMap())];
    }

    private static string Stream(string data) => $"<< /Length {data.Length} >>\nstream\n{data}\nendstream";

    private static string UnicodeMap()
    {
        using ValueStringBuilder lines = new(stackalloc char[256], CultureInfo.InvariantCulture);
        for (int index = 0; index < LineCharacters.Length; index++)
        {
            lines.Append($"<{FirstLineCode + index:X2}> <{(int)LineCharacters[index]:X4}>\n");
        }

        string characters = lines.ToString();
        return $"""
            /CIDInit /ProcSet findresource begin 12 dict begin begincmap
            /CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def
            /CMapName /Text def /CMapType 2 def
            1 begincodespacerange <00> <FF> endcodespacerange
            2 beginbfrange
            <20> <7E> <0020>
            <A0> <FF> <00A0>
            endbfrange
            {LineCharacters.Length} beginbfchar
            {characters}endbfchar
            endcmap CMapName currentdict /CMap defineresource pop end end
            """;
    }

    // The font's code for a character, or null for one that it doesn't have.
    private static int? Code(Rune character)
    {
        int value = character.Value;
        int line = character.IsBmp ? LineCharacters.IndexOf((char)value) : -1;
        if (line >= 0)
        {
            return FirstLineCode + line;
        }

        return value is (>= ' ' and <= '~') or (>= '\u00A0' and <= '\u00FF') ? value : null;
    }
}
