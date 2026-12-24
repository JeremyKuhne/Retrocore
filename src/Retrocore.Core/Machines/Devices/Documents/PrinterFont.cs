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
///   A character's space is twelve half dots, a tenth of an inch, wide and the pins are 1/72 inch apart, as on Epson's
///   printers with nine.
///  </para>
/// </remarks>
public sealed record PrinterFont(string Family, IReadOnlyList<PrinterGlyph> Upright, IReadOnlyList<PrinterGlyph> Italic)
{
    /// <summary>
    ///  Makes a TrueType font file.
    /// </summary>
    /// <param name="isBold">Whether each dot is struck again half a dot to the right, as emphasized ones are.</param>
    /// <param name="isItalic">Whether it has the slanted characters.</param>
    /// <returns>The file.</returns>
    public byte[] ToTrueType(bool isBold, bool isItalic) => TrueTypeFont.Write(this, isBold, isItalic);
}
