// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The characters of Radio Shack's DMP-100: the 95 of ASCII, five dots wide and seven high.
/// </summary>
/// <remarks>
///  <para>
///   The <i>DMP-100 Operation Manual</i> lists the characters, and shows the dots of only the A, the B and the C
///   (figure 11). Seikosha, whose name is on the printer's circuit board (<i>DMP-100 Service Manual</i>, appendix A),
///   sold the same mechanism as its own GP-100, and the "GP-100 Character Composition" charts of the <i>Seikosha
///   GP-100A</i> manual (section 4-7), those for the USA, are what these are read from. Their A, B and C are the
///   DMP-100's. That the others are too is an assumption.
///  </para>
/// </remarks>
internal static partial class Dmp100Font
{
    private const byte First = 0x20;

    private static PrinterFont? s_font;

    /// <summary>
    ///  Gets the characters as a font.
    /// </summary>
    internal static PrinterFont Font
    {
        get
        {
            // The underline is right below the seven rows of the characters.
            return s_font ??= new($"DMP-100 {PrinterFont.NaturalSize}pt", Glyphs(), Glyphs())
            {
                Printer = "Radio Shack DMP-100",
                Source = "Dot charts of the Seikosha GP-100A manual, a printer with the same mechanism. The DMP-100's own manual shows only A, B and C.",
                PinsPerInch = Dmp100Paper.DotsPerInch,
                DotMillimeters = Dmp100Paper.DotMillimeters,
                UnderlineRow = 7,
                IsBoldMade = true,
                Accents = [.. Glyphs().Where(glyph => glyph.Character.Value == '`')],
                Modes = [new("Wide", Set: 2) { IsWide = true }]
            };

            // A font's columns are half a dot apart.
            static PrinterGlyph[] Glyphs() =>
            [
                .. s_columns.Select((columns, index) => new PrinterGlyph(
                    (char)(First + index),
                    [.. columns.SelectMany(dots => (uint[])[dots, 0])]))
            ];
        }
    }

    /// <summary>
    ///  Gets a character's columns of dots.
    /// </summary>
    /// <param name="code">The code that prints it, from 32 to 127.</param>
    /// <returns>Its five columns from the left, bit 0 the top dot; none for 127, which is a blank.</returns>
    internal static ReadOnlySpan<byte> Columns(byte code) =>
        code - First < s_columns.Length ? s_columns[code - First] : [];
}
