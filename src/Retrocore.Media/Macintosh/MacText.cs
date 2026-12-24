// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Macintosh;

/// <summary>
///  The Macintosh's character set and times, as its volumes have them.
/// </summary>
public static class MacText
{
    // The characters from $80, in the U.S. system's fonts.
    private const string High =
        "ÄÅÇÉÑÖÜáàâäãåçéèêëíìîïñóòôöõúùûü†°¢£§•¶ß®©™´¨≠ÆØ∞±≤≥¥µ∂∑∏π∫ªºΩæø"
            + "¿¡¬√ƒ≈∆«»…\u00A0ÀÃÕŒœ–—“”‘’÷◊ÿŸ⁄¤‹›ﬁﬂ‡·‚„‰ÂÊÁËÈÍÎÏÌÓÔ\uF8FFÒÚÛÙıˆ˜¯˘˙˚¸˝˛ˇ";

    private static readonly DateTime s_start = new(1904, 1, 1);

    // The characters from $80 that sort with a plain letter or mark, as the ROM's RelString has them (CharacterOrder in
    // PlusRom.Utilities.asm): the plain one's code in the high byte, and in the low one which of its forms it is.
    private static readonly Dictionary<byte, int> s_places = new()
    {
        [0x80] = 0x4108, [0x81] = 0x410C, [0x82] = 0x4310, [0x83] = 0x4502, [0x84] = 0x4E0A, [0x85] = 0x4F08,
        [0x86] = 0x5508, [0x87] = 0x4182, [0x89] = 0x4186, [0x8F] = 0x4584, [0x90] = 0x4586, [0x91] = 0x4588,
        [0x92] = 0x4982, [0x93] = 0x4984, [0x94] = 0x4986, [0x95] = 0x4988, [0x97] = 0x4F82, [0x98] = 0x4F84,
        [0x99] = 0x4F86, [0x9C] = 0x5582, [0x9D] = 0x5584, [0x9E] = 0x5586, [0xA7] = 0x5382, [0xAE] = 0x4114,
        [0xAF] = 0x4F0E, [0xBB] = 0x4192, [0xBC] = 0x4F92, [0xC7] = 0x2206, [0xC8] = 0x2208, [0xCA] = 0x2000,
        [0xCB] = 0x4104, [0xCC] = 0x410A, [0xCD] = 0x4F0A, [0xCE] = 0x4F14, [0xD2] = 0x2202, [0xD3] = 0x2204,
        [0xD4] = 0x2702, [0xD5] = 0x2704, [0xD8] = 0x5988
    };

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
    ///  Gives text the Macintosh's codes.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The codes, or null when it has a character that the Macintosh lacks.</returns>
    public static byte[]? Write(ReadOnlySpan<char> text)
    {
        byte[] codes = new byte[text.Length];
        for (int index = 0; index < codes.Length; index++)
        {
            if (Code(text[index]) is not { } code) { return null; }
            codes[index] = code;
        }

        return codes;
    }

    /// <summary>
    ///  Gets a character's code.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>The code, or null when the Macintosh lacks it.</returns>
    public static byte? Code(char character) => character < 0x80
        ? (byte)character
        : High.IndexOf(character) is int place and >= 0 ? (byte)(0x80 + place) : null;

    /// <summary>
    ///  Compares two names as the File Manager does, which takes capitals and small letters for the same, but not those
    ///  with a mark that has no capital in its first character set.
    /// </summary>
    /// <param name="first">One name's codes.</param>
    /// <param name="second">The other's.</param>
    /// <returns>Below 0 when the first comes first, 0 when they are the same, or above 0.</returns>
    public static int Compare(ReadOnlySpan<byte> first, ReadOnlySpan<byte> second)
    {
        for (int index = 0; index < Math.Min(first.Length, second.Length); index++)
        {
            int difference = Place(first[index]) - Place(second[index]);
            if (difference != 0) { return difference; }
        }

        return first.Length - second.Length;
    }

    // Where a character sorts, in any case.
    private static int Place(byte code)
    {
        byte capital = Capital(code);
        return capital == '`' ? 0x4180 : s_places.TryGetValue(capital, out int place) ? place : capital << 8;
    }

    private static byte Capital(byte code) => code switch
    {
        >= (byte)'a' and <= (byte)'z' => (byte)(code - 0x20),
        0x88 => 0xCB,
        0x8A => 0x80,
        0x8B => 0xCC,
        0x8C => 0x81,
        0x8D => 0x82,
        0x8E => 0x83,
        0x96 => 0x84,
        0x9A => 0x85,
        0x9B => 0xCD,
        0x9F => 0x86,
        0xBE => 0xAE,
        0xBF => 0xAF,
        0xCF => 0xCE,
        _ => code
    };

    /// <summary>
    ///  Gives a time as the Macintosh's clock has it.
    /// </summary>
    /// <param name="time">The time.</param>
    /// <returns>The seconds since the start of 1904, as near as they go.</returns>
    public static uint WriteTime(DateTime time) => (uint)Math.Clamp((time - s_start).TotalSeconds, 1, uint.MaxValue);

    /// <summary>
    ///  Reads a time.
    /// </summary>
    /// <param name="seconds">The seconds since the start of 1904.</param>
    /// <returns>The time, or null for 0, which says none.</returns>
    public static DateTime? ReadTime(uint seconds) => seconds == 0 ? null : s_start.AddSeconds(seconds);
}
