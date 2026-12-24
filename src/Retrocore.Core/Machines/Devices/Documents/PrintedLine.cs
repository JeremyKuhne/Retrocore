// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Text;

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A line of characters on a sheet, with what was printed over it made into styles.
/// </summary>
/// <remarks>
///  <para>
///   Programs print a line again to make it bold, and print hyphens, slashes and lines over characters. Of two
///   characters in one place, the same one twice is bold, or has the color of both when the inks differ, one with
///   <c>_</c> is underlined, and one with <c>-</c>, <c>/</c> or <c>X</c> is struck through. An accent goes on its
///   letter. Any others follow each other, so that none is lost.
///  </para>
///  <para>
///   Blanks aren't characters of the line, unless they are underlined: where the others are says how much space is
///   between them, whether a program sent blanks, tabs or dots of a picture to get there.
///  </para>
/// </remarks>
internal sealed class PrintedLine
{
    private static readonly Rune s_blank = new(' ');

    private readonly List<PrintedText> _characters;
    private List<List<PrintedText>>? _fields;

    private PrintedLine(int row, List<PrintedText> characters)
    {
        Row = row;
        _characters = characters;
        CharacterWidth = characters.CountBy(character => character.Pitch).MaxBy(width => width.Value).Key;
    }

    /// <summary>
    ///  Gets the row of the head's top pin.
    /// </summary>
    public int Row { get; }

    /// <summary>
    ///  Gets whether it has characters twice as high, which reach a line's height above it.
    /// </summary>
    public bool IsTall => _characters.Any(character => (character.Styles & PrintedStyles.Tall) != 0);

    /// <summary>
    ///  Gets the row where its highest characters start.
    /// </summary>
    /// <param name="format">The paper.</param>
    /// <returns>The row, on the paper.</returns>
    public int Top(PaperFormat format) => Math.Max(0, Row - (IsTall ? format.RowsPerInch / 6 : 0));

    /// <summary>
    ///  Gets the characters from the left.
    /// </summary>
    public IReadOnlyList<PrintedText> Characters => _characters;

    /// <summary>
    ///  Gets the width that most of the characters have, in columns.
    /// </summary>
    public int CharacterWidth { get; }

    /// <summary>
    ///  Gets the column where the first character starts.
    /// </summary>
    public int Start => _characters[0].Column;

    /// <summary>
    ///  Gets the column where the last character ends.
    /// </summary>
    public int End => _characters[^1].Column + _characters[^1].Width;

    /// <summary>
    ///  Gets what two blanks or more divide the line into. Two after the end of a sentence don't.
    /// </summary>
    public List<List<PrintedText>> Fields => _fields ??= ReadFields();

    /// <summary>
    ///  Reads a sheet's lines.
    /// </summary>
    /// <param name="sheet">The sheet.</param>
    /// <returns>Its lines from the top, without blank ones.</returns>
    internal static List<PrintedLine> Read(PrintedSheet sheet)
    {
        // Two passes over a line can be some of the paper's steps apart, but less than three of the head's pins.
        int nearRows = 3 * sheet.Format.PinRows;
        List<PrintedLine> lines = [];
        List<PrintedText> gathered = [];
        int row = 0;
        foreach (PrintedText text in sheet.Text.OrderBy(text => text.Row))
        {
            if (gathered.Count != 0 && text.Row - row >= nearRows) { End(); }
            if (gathered.Count == 0) { row = text.Row; }
            gathered.Add(text);
        }

        End();
        return lines;

        void End()
        {
            List<PrintedText> characters = Combine(gathered);
            if (characters.Count != 0) { lines.Add(new(row, characters)); }
            gathered.Clear();
        }
    }

    private List<List<PrintedText>> ReadFields()
    {
        List<List<PrintedText>> fields = [[]];
        foreach (PrintedText character in _characters)
        {
            if (fields[^1] is [.., { } last])
            {
                int gap = character.Column - last.Column - last.Width;
                int most = last.Character.Value is '.' or '!' or '?' or ':' ? 5 : 3;
                if (2 * gap > most * character.Pitch) { fields.Add([]); }
            }

            fields[^1].Add(character);
        }

        return fields;
    }

    // Makes one character of those in the same place, and leaves out blanks.
    private static List<PrintedText> Combine(List<PrintedText> printed)
    {
        List<PrintedText> characters = [];
        foreach (PrintedText text in printed.OrderBy(text => text.Column))
        {
            PrintedText next = text.Character.Value == '\u00A0' ? text with { Character = s_blank } : text;
            if (next.Character == s_blank && (next.Styles & (PrintedStyles.Underline | PrintedStyles.Reversed)) == 0)
            {
                continue;
            }

            if (characters.Count != 0 && next.Column - characters[^1].Column < Math.Min(next.Width, characters[^1].Width) / 3)
            {
                if (Combine(characters[^1], next) is { } both)
                {
                    CollectionsMarshal.AsSpan(characters)[^1] = both;
                    continue;
                }
            }

            characters.Add(next);
        }

        return characters;
    }

    private static PrintedText? Combine(PrintedText first, PrintedText second)
    {
        PrintedStyles styles = first.Styles | second.Styles;
        if (first.Character == second.Character)
        {
            // Another ink over it makes another color, and not a darker one.
            if (first.Ink != second.Ink) { return first with { Styles = styles, Ink = first.Ink | second.Ink }; }
            return first with { Styles = first.Character.Value is ' ' or '_' ? styles : styles | PrintedStyles.Bold };
        }

        // A second pass has the letter again, and then its accent.
        if (PrintedAccents.IsPartOf(first.Character, second.Character))
        {
            return first with { Styles = styles | PrintedStyles.Bold };
        }

        // What is on top of a blank is as if it were alone. The other way around is the same to look at.
        if (first.Character == s_blank) { return second with { Styles = styles }; }
        if (second.Character == s_blank) { return first with { Styles = styles }; }
        return Over(first, second.Character, styles) ?? Over(second, first.Character, styles);
    }

    private static PrintedText? Over(PrintedText text, Rune mark, PrintedStyles styles)
    {
        if (mark.Value == '_') { return text with { Styles = styles | PrintedStyles.Underline }; }
        if (PrintedAccents.Compose(text.Character, mark) is { } composed)
        {
            return text with { Character = composed, Styles = styles };
        }

        return mark.Value is '-' or '/' or 'X' or 'x' && Rune.IsLetterOrDigit(text.Character)
            ? text with { Styles = styles | PrintedStyles.Strikethrough }
            : null;
    }
}
