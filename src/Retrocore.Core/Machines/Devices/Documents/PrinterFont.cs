// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A dot matrix printer's characters, as a font for the documents made of its pages.
/// </summary>
/// <param name="Family">The font's name.</param>
/// <param name="Upright">Its characters.</param>
/// <param name="Italic">Its slanted ones.</param>
/// <remarks>
///  <para>
///   A character's space is twelve half dots, a tenth of an inch, wide, unless the font is proportional and each has
///   its own.
///  </para>
/// </remarks>
public sealed record PrinterFont(string Family, IReadOnlyList<PrinterGlyph> Upright, IReadOnlyList<PrinterGlyph> Italic)
{
    /// <summary>
    ///  Gets whether the characters are printed in two passes, the second 1/216 inch lower, with columns a quarter of a
    ///  dot apart.
    /// </summary>
    public bool IsFine { get; init; }

    /// <summary>
    ///  Gets whether each character has a width of its own.
    /// </summary>
    public bool IsProportional { get; init; }

    /// <summary>
    ///  Gets how many of the characters' columns an inch has: half a dot each at 60 dots to the inch, and a quarter of
    ///  one in a font that <see cref="IsFine"/>, unless the printer's are others.
    /// </summary>
    public int ColumnsPerInch
    {
        get => field == 0 ? (IsFine ? 240 : 120) : field;
        init;
    }

    /// <summary>
    ///  Gets how many of the head's pins an inch has.
    /// </summary>
    public int PinsPerInch { get; init; } = 72;

    /// <summary>
    ///  Makes a TrueType font file.
    /// </summary>
    /// <param name="isBold">Whether each dot is struck again half a dot to the right, as emphasized ones are.</param>
    /// <param name="isItalic">Whether it has the slanted characters.</param>
    /// <returns>The file.</returns>
    public byte[] ToTrueType(bool isBold, bool isItalic) => TrueTypeFont.Write(this, isBold, isItalic);
}
