// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  What a TrueType font has of a printer's modes, besides its characters as they are printed without any.
/// </summary>
/// <param name="Modes">A bit for each of <see cref="PrinterFont.Modes"/>, the lowest for the first.</param>
/// <param name="HasUnderline">Whether it has the head's own underline.</param>
internal readonly record struct PrinterFontParts(uint Modes, bool HasUnderline)
{
    /// <summary>
    ///  Gets all that a font can have.
    /// </summary>
    public static PrinterFontParts All { get; } = new(uint.MaxValue, HasUnderline: true);

    /// <summary>
    ///  Gets whether it has one of the modes.
    /// </summary>
    /// <param name="index">The mode's place among <see cref="PrinterFont.Modes"/>.</param>
    /// <returns>Whether it does.</returns>
    public bool HasMode(int index) => (Modes >> index & 1) != 0;

    /// <summary>
    ///  Gets what two have together.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>Both.</returns>
    public PrinterFontParts With(PrinterFontParts other) =>
        new(Modes | other.Modes, HasUnderline || other.HasUnderline);
}
