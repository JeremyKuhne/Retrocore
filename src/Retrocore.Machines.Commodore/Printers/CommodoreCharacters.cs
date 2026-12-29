// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Commodore.Printers;

/// <summary>
///  The characters of one of Commodore's printers: PETSCII's two sets, the graphic one with upper case and pictures and
///  the business one with both cases.
/// </summary>
/// <remarks>
///  <para>
///   The codes <c>$60</c> to <c>$7F</c> print what <c>$C0</c> to <c>$DF</c> do, <c>$E0</c> to <c>$FE</c> what
///   <c>$A0</c> to <c>$BE</c> do, and <c>$FF</c> what <c>$DE</c> does, as the manuals' charts show.
///  </para>
///  <para>
///   In Unicode, the pictures are mostly box drawing, block elements and the Symbols for Legacy Computing block, which has
///   those of Commodore's computers that Unicode lacked.
///  </para>
/// </remarks>
/// <param name="graphic">
///  Each character's columns from the left, bit 0 the top row: <c>$20</c> to <c>$5F</c>, and then <c>$A0</c> to
///  <c>$DF</c>, of the graphic set.
/// </param>
/// <param name="business">
///  What the business set has instead: <c>$41</c> to <c>$5A</c>, <c>$A9</c>, <c>$BA</c>, <c>$DE</c> and <c>$DF</c>. Its
///  <c>$C1</c> to <c>$DA</c> are the graphic set's <c>$41</c> to <c>$5A</c>.
/// </param>
internal sealed class CommodoreCharacters(byte[][] graphic, byte[][] business)
{
    // The graphic set from $A0 on.
    private static readonly Rune[] s_pictures =
    [
        .. "\u00A0▌▄▔▁▏▒▕\U0001FB8F◤\U0001FB87├▗└┐▂".EnumerateRunes(),
        .. "┌┴┬┤▎▍\U0001FB88\U0001FB82\U0001FB83▃\U0001FB7F▖▝┘▘▚".EnumerateRunes(),
        .. "─♠\U0001FB72\U0001FB78\U0001FB77\U0001FB76\U0001FB7A\U0001FB71\U0001FB74╮╰╯\U0001FB7C╲╱\U0001FB7D".EnumerateRunes(),
        .. "\U0001FB7E●\U0001FB7B♥\U0001FB70╭╳○♣\U0001FB75♦┼\U0001FB8C│π◥".EnumerateRunes()
    ];

    /// <summary>
    ///  Gets how many columns a character has.
    /// </summary>
    internal int Width => graphic[0].Length;

    /// <summary>
    ///  Gets whether a code prints a character, and doesn't control the printer.
    /// </summary>
    /// <param name="code">The code.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsPrinted(byte code) => (code & 0x7F) >= 0x20;

    /// <summary>
    ///  Gets a character's columns from the left, bit 0 the top row.
    /// </summary>
    /// <param name="code">The code, one that <see cref="IsPrinted"/>.</param>
    /// <param name="isBusiness">Whether it is of the business set.</param>
    /// <returns>The columns.</returns>
    internal ReadOnlySpan<byte> Columns(byte code, bool isBusiness)
    {
        int place = Place(code);
        if (isBusiness)
        {
            switch (place)
            {
                case >= 0x41 and <= 0x5A: return business[place - 0x41];
                case >= 0xC1 and <= 0xDA: return graphic[place - 0xA0];
                case 0xA9: return business[26];
                case 0xBA: return business[27];
                case 0xDE: return business[28];
                case 0xDF: return business[29];
            }
        }

        return graphic[place < 0x60 ? place - 0x20 : place - 0x60];
    }

    /// <summary>
    ///  Gets a character in Unicode.
    /// </summary>
    /// <param name="code">The code, one that <see cref="IsPrinted"/>.</param>
    /// <param name="isBusiness">Whether it is of the business set.</param>
    /// <returns>The character.</returns>
    internal static Rune Unicode(byte code, bool isBusiness)
    {
        int place = Place(code);
        return (place, isBusiness) switch
        {
            (0x5C, _) => new('£'),
            (0x5E, _) => new('↑'),
            (0x5F, _) => new('←'),
            (>= 0x41 and <= 0x5A, true) => new(place + 0x20),
            (< 0x60, _) => new(place),
            (>= 0xC1 and <= 0xDA, true) => new(place - 0x80),
            (0xA9, true) => new(0x1FB99),
            (0xBA, true) => new('✓'),
            (0xDE, true) => new(0x1FB95),
            (0xDF, true) => new(0x1FB98),
            _ => s_pictures[place - 0xA0]
        };
    }

    /// <summary>
    ///  Makes a font of both sets.
    /// </summary>
    /// <param name="printer">The printer's name, without its maker's.</param>
    /// <param name="source">Where the dots are from.</param>
    /// <param name="dotsPerInch">How many of the characters' columns an inch has.</param>
    /// <param name="pinsPerInch">How many of their rows an inch has.</param>
    /// <returns>The font.</returns>
    internal PrinterFont ToFont(string printer, string source, int dotsPerInch, int pinsPerInch)
    {
        SortedDictionary<Rune, PrinterGlyph> glyphs = [];
        foreach (bool isBusiness in (ReadOnlySpan<bool>)[false, true])
        {
            for (int code = 0x20; code < 0xE0; code++)
            {
                if (!IsPrinted((byte)code)) { continue; }
                Rune character = Unicode((byte)code, isBusiness);
                List<uint> columns = [];
                foreach (byte pins in Columns((byte)code, isBusiness)) { columns.Add(pins); }
                glyphs.TryAdd(character, new(character, columns));
            }
        }

        PrinterGlyph[] all = [.. glyphs.Values];
        return new($"{printer} {PrinterFont.NaturalSize}pt", all, all)
        {
            Printer = $"Commodore {printer}",
            Source = source,
            ColumnsPerInch = dotsPerInch,
            PinsPerInch = pinsPerInch,
            DotMillimeters = Mps801Model.DotMillimeters,
            WideStep = 7200 / dotsPerInch,
            HasUnderline = false,
            IsBoldMade = true,
            Accents = [],
            Modes = [new("Wide", Set: 2) { IsWide = true }]
        };
    }

    // The code from $20 to $5F or from $A0 to $DF that prints the same.
    private static int Place(byte code) => code switch
    {
        0xFF => 0xDE,
        >= 0xE0 => code - 0x40,
        >= 0x60 and < 0x80 => code + 0x60,
        _ => code
    };
}
