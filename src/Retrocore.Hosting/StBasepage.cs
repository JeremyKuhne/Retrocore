// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The page GEMDOS puts before a program's text to describe the program: where its segments are, and its command
///  line (Atari's <em>GEMDOS Reference Manual</em>, "Basepage").
/// </summary>
internal static class StBasepage
{
    /// <summary>
    ///  Its length. The program's text follows.
    /// </summary>
    internal const uint Length = 0x100;

    /// <summary>
    ///  The most characters of a command line, whose length is in its first byte.
    /// </summary>
    internal const int LongestCommandLine = 125;

    private const uint TextStart = 0x08;
    private const uint TextSize = 0x0C;
    private const uint DataSize = 0x14;
    private const uint BssSize = 0x1C;
    private const uint CommandLine = 0x80;

    /// <summary>
    ///  Gets whether an address has the basepage of a program whose text is at another.
    /// </summary>
    /// <param name="peek">Reads memory.</param>
    /// <param name="address">The basepage's address.</param>
    /// <param name="text">The text's address.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsOf(Func<uint, byte> peek, uint address, uint text) =>
        (address & 1) == 0 && address + Length == text && Long(peek, address + TextStart) == text;

    /// <summary>
    ///  Gets whether a basepage has the lengths of a program's segments.
    /// </summary>
    /// <param name="peek">Reads memory.</param>
    /// <param name="address">The basepage's address.</param>
    /// <param name="program">The program.</param>
    /// <returns>Whether it does.</returns>
    internal static bool Describes(Func<uint, byte> peek, uint address, StProgram program) =>
        TextLength(peek, address) == program.TextLength
            && Long(peek, address + DataSize) == program.DataLength
            && Long(peek, address + BssSize) == program.BssLength;

    /// <summary>
    ///  Gets the length of a basepage's text segment.
    /// </summary>
    /// <param name="peek">Reads memory.</param>
    /// <param name="address">The basepage's address.</param>
    /// <returns>The length.</returns>
    internal static uint TextLength(Func<uint, byte> peek, uint address) => Long(peek, address + TextSize);

    /// <summary>
    ///  Writes a command line, its length first and a zero after it.
    /// </summary>
    /// <param name="poke">Writes memory.</param>
    /// <param name="address">The basepage's address.</param>
    /// <param name="text">The characters, up to <see cref="LongestCommandLine"/>.</param>
    internal static void SetCommandLine(Action<uint, byte> poke, uint address, string text)
    {
        uint at = address + CommandLine;
        poke(at++, (byte)text.Length);
        foreach (char character in text) { poke(at++, (byte)character); }
        poke(at, 0);
    }

    private static uint Long(Func<uint, byte> peek, uint address) =>
        ((uint)peek(address) << 24)
            | ((uint)peek(address + 1) << 16)
            | ((uint)peek(address + 2) << 8)
            | peek(address + 3);
}
