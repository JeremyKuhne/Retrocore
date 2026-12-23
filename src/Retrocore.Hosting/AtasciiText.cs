// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  ATASCII, the Atari 8-bit computers' characters, as characters here.
/// </summary>
/// <remarks>
///  <para>
///   Most are ASCII's. A line ends with <c>$9B</c>, a tab is <c>$7F</c>, and there is a diamond and a spade for the grave
///   accent and the left brace. <c>$7D</c> clears the screen and <c>$7E</c> is a backspace, and those below a space are
///   graphics. The top bit shows a character in inverse video. (<em>Mapping the Atari</em>, appendix 10.)
///  </para>
///  <para>
///   Text that came from another computer as it was has ASCII's line ends, and no <c>$9B</c>.
///  </para>
/// </remarks>
internal static class AtasciiText
{
    /// <summary>
    ///  What ends a line.
    /// </summary>
    internal const byte LineEnd = 0x9B;

    private const byte Tab = 0x7F;
    private const byte Inverse = 0x80;

    /// <summary>
    ///  Gets whether text on an Atari's disk is ASCII from another computer.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>Whether it has only ASCII's line ends.</returns>
    internal static bool IsAscii(ReadOnlySpan<byte> text) => !text.Contains(LineEnd) && text.ContainsAny((byte)'\r', (byte)'\n');

    /// <summary>
    ///  Gets the character that a byte is.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <returns>The character, or null for a graphic, a control code or one in inverse video.</returns>
    internal static char? Shown(byte value) => value switch
    {
        (byte)'`' => '♦',
        (byte)'{' => '♠',
        Tab => '\t',
        >= 0x20 and < 0x7D => (char)value,
        _ => null
    };

    /// <summary>
    ///  Gets the character that a byte is in inverse video.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <returns>The character as it is otherwise, or null when the byte is not one in inverse video.</returns>
    internal static char? ShownInverse(byte value) =>
        value is >= Inverse + 0x20 and < Inverse + Tab ? Shown((byte)(value - Inverse)) : null;

    /// <summary>
    ///  Gets the byte for a character.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>The byte, or null when ATASCII does not have the character.</returns>
    internal static byte? Stored(char character) => character switch
    {
        '♦' => (byte)'`',
        '♠' => (byte)'{',
        '\t' => Tab,
        '`' or '{' => null,
        >= ' ' and < '}' => (byte)character,
        _ => null
    };
}
