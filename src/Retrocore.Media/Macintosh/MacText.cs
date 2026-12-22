// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Macintosh;

/// <summary>
///  The Macintosh's character set and times, as its volumes have them.
/// </summary>
internal static class MacText
{
    // The characters from $80, in the U.S. system's fonts.
    private const string High =
        "ÄÅÇÉÑÖÜáàâäãåçéèêëíìîïñóòôöõúùûü†°¢£§•¶ß®©™´¨≠ÆØ∞±≤≥¥µ∂∑∏π∫ªºΩæø"
            + "¿¡¬√ƒ≈∆«»…\u00A0ÀÃÕŒœ–—“”‘’÷◊ÿŸ⁄¤‹›ﬁﬂ‡·‚„‰ÂÊÁËÈÍÎÏÌÓÔ\uF8FFÒÚÛÙıˆ˜¯˘˙˚¸˝˛ˇ";

    private static readonly DateTime s_start = new(1904, 1, 1);

    /// <summary>
    ///  Reads characters.
    /// </summary>
    /// <param name="bytes">The characters' codes.</param>
    /// <returns>The text.</returns>
    public static string Read(ReadOnlySpan<byte> bytes) => string.Create(bytes.Length, bytes, (text, codes) =>
    {
        for (int index = 0; index < text.Length; index++)
        {
            text[index] = codes[index] < 0x80 ? (char)codes[index] : High[codes[index] - 0x80];
        }
    });

    /// <summary>
    ///  Reads a string that starts with its length, a byte.
    /// </summary>
    /// <param name="bytes">The string, and what follows it.</param>
    /// <param name="most">The most characters it can have.</param>
    /// <returns>The text, cut where the bytes end.</returns>
    public static string ReadString(ReadOnlySpan<byte> bytes, int most) => bytes.Length == 0
        ? ""
        : Read(bytes.Slice(1, Math.Min(Math.Min(bytes[0], most), bytes.Length - 1)));

    /// <summary>
    ///  Reads a time.
    /// </summary>
    /// <param name="seconds">The seconds since the start of 1904.</param>
    /// <returns>The time, or null for 0, which says none.</returns>
    public static DateTime? ReadTime(uint seconds) => seconds == 0 ? null : s_start.AddSeconds(seconds);
}
