// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The ImageWriter's own characters: 95 in each of its two kinds of pitch, the zero with a slash, and the ten that
///  each language has its own of.
/// </summary>
/// <remarks>
///  <para>
///   Read from the charts of the <i>Apple ImageWriter User's Manual, Part I: Reference</i> (030-0730-B), appendix D.
///   A fixed-width character is 8 dots wide, the last of them blank but in the backslash and the underscore.
///   A proportional one has its own width, up to 17 dots half as far apart, which leaves out the space that follows it.
///  </para>
/// </remarks>
internal static partial class ImageWriterFont
{
    /// <summary>
    ///  How many languages' characters there are.
    /// </summary>
    internal const int Languages = 7;

    private const string NationalSymbols = "#@[\\]`{|}~";

    /// <summary>
    ///  Gets a character's dots.
    /// </summary>
    /// <param name="character">The character, from the space, $20, to the tilde, $7E.</param>
    /// <param name="proportional">Whether it is for a proportional pitch.</param>
    /// <param name="language">
    ///  The language, in the charts' order: American, Italian, British, German, Swedish, French and Spanish.
    /// </param>
    /// <param name="slashedZero">Whether the zero has a slash.</param>
    /// <returns>Its columns of dots from the left, bit 0 the head's top wire.</returns>
    internal static ReadOnlySpan<ushort> Columns(byte character, bool proportional, int language, bool slashedZero)
    {
        ushort[][] characters = proportional ? s_proportional : s_fixed;
        if (character == '0' && slashedZero)
        {
            return characters[^1];
        }

        int symbol = NationalSymbols.IndexOf((char)character);
        return symbol >= 0
            ? (proportional ? s_proportionalNational : s_fixedNational)[(language * NationalSymbols.Length) + symbol]
            : characters[character - ' '];
    }
}
