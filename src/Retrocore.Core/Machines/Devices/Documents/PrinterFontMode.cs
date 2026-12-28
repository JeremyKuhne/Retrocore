// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  One of the ways, other than its normal one, that a printer prints the characters of a <see cref="PrinterFont"/>.
/// </summary>
/// <param name="Name">What an app can call it.</param>
/// <param name="Set">
///  Which of the TrueType font's stylistic sets it is, from 1 to 20. Documents know the mode by this, so it stays as it is
///  once the font is released. A mode has the same number in the fonts of all printers that have it, so that text stays
///  in it when it is given another of the fonts.
/// </param>
public sealed record PrinterFontMode(string Name, int Set)
{
    /// <summary>
    ///  What <see cref="HalfDot"/> is at 10 characters to the inch.
    /// </summary>
    internal const int UsualHalfDot = 12;

    /// <summary>
    ///  Gets how the characters are printed when no mode is on.
    /// </summary>
    public static PrinterFontMode Normal { get; } = new("Normal", Set: 0);

    /// <summary>
    ///  Gets how wide half a dot is, in 1/1440 inch. The width of the characters follows it.
    /// </summary>
    public int HalfDot { get; init; } = UsualHalfDot;

    /// <summary>
    ///  Gets whether each dot is struck twice, side by side, and the characters are twice as wide.
    /// </summary>
    public bool IsWide { get; init; }

    /// <summary>
    ///  Gets whether the head strikes in two passes, the second below the first by a step of the paper.
    /// </summary>
    public bool IsDoubleStrike { get; init; }

    /// <summary>
    ///  Gets the pin, with the top one 0, that the characters' first row is on when they have half the height, or null
    ///  when they have all of it. Their even rows are then in the first pass and the odd ones in the second.
    /// </summary>
    public int? SmallPin { get; init; }

    /// <summary>
    ///  Gets the mode that emphasized characters are printed in instead, or null when they are printed in this one.
    /// </summary>
    public PrinterFontMode? WhenEmphasized { get; init; }

    /// <summary>
    ///  Gets whether the printer doesn't emphasize the characters in this mode, so that the bold font has them as the
    ///  other does.
    /// </summary>
    public bool IsNeverEmphasized { get; init; }

    /// <summary>
    ///  Gets the upright characters that the mode has other dots for: it then changes no others.
    /// </summary>
    public IReadOnlyList<PrinterGlyph> Upright { get; init; } = [];

    /// <summary>
    ///  Gets the slanted characters that the mode has other dots for.
    /// </summary>
    public IReadOnlyList<PrinterGlyph> Italic { get; init; } = [];

    /// <summary>
    ///  Gets whether it is one of the printer's modes alone, and not a mixture of them.
    /// </summary>
    internal bool IsSingle
    {
        get
        {
            int count = (HalfDot != UsualHalfDot ? 1 : 0) + (IsWide ? 1 : 0) + (Upright.Count + Italic.Count != 0 ? 1 : 0);
            return count + (IsDoubleStrike || SmallPin is not null ? 1 : 0) == 1;
        }
    }

    /// <summary>
    ///  Gets half a dot in units of the TrueType font.
    /// </summary>
    internal int HalfDotUnits => Scale(TrueTypeFont.UnitsPerInch / 120);

    /// <summary>
    ///  Gets how much wider or narrower than at 10 to the inch something is, without <see cref="IsWide"/>.
    /// </summary>
    /// <param name="width">How wide it is there.</param>
    /// <returns>How wide it is.</returns>
    internal int Scale(int width) => width * HalfDot / UsualHalfDot;
}
