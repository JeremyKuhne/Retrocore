// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  PETSCII's letters, digits and marks as characters here.
/// </summary>
/// <remarks>
///  <para>
///   A Commodore shows its text in one of two character sets. In the one it starts with, <c>$41</c> is A and the shifted
///   letters from <c>$C1</c> are graphics; in the other <c>$41</c> is a, and <c>$C1</c> is A. Nothing in a file says which
///   it is for, so one with shifted letters is taken to be for the second. A tab is kept as what it is elsewhere.
///  </para>
/// </remarks>
internal static class PetsciiText
{
    /// <summary>
    ///  Gets whether text has letters of both cases.
    /// </summary>
    /// <param name="text">The text, as a file has it.</param>
    /// <returns>Whether it has shifted letters.</returns>
    internal static bool IsCased(ReadOnlySpan<byte> text) => text.ContainsAnyInRange((byte)0xC1, (byte)0xDA);

    /// <summary>
    ///  Gets the character that a byte is.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <param name="cased">Whether it is of the set with small letters.</param>
    /// <returns>The character, or null for a graphic or a control code.</returns>
    internal static char? Shown(byte value, bool cased) => value switch
    {
        >= 0x41 and <= 0x5A => (char)(cased ? value + 0x20 : value),
        >= 0xC1 and <= 0xDA => (char)(value - 0x80),
        0x5C => '£',
        0x09 => '\t',
        0x5E => '↑',
        0x5F => '←',
        >= 0x20 and < 0x5E => (char)value,
        _ => null
    };

    /// <summary>
    ///  Gets the byte for a character.
    /// </summary>
    /// <param name="character">The character. A small letter is taken as a capital in the set that has none.</param>
    /// <param name="cased">Whether it is for the set with small letters.</param>
    /// <returns>The byte, or null when PETSCII does not have the character.</returns>
    internal static byte? Stored(char character, bool cased) => character switch
    {
        >= 'a' and <= 'z' => (byte)(character - 0x20),
        >= 'A' and <= 'Z' => (byte)(cased ? character + 0x80 : character),
        '£' => 0x5C,
        '\t' => 0x09,
        '↑' or '^' => 0x5E,
        '←' => 0x5F,
        '\\' => null,
        >= ' ' and < '^' => (byte)character,
        _ => null
    };
}
