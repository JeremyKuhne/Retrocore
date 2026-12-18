// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The 128's ROMs: BASIC 7.0's low and high chips, the kernal chip (the screen editor, the Z80's BIOS and the
///  kernal), the character ROM, and C64 mode's BASIC and kernal.
/// </summary>
/// <remarks>
///  The part numbers are the board's (the plans repository's <c>RetroCore/assets/docs/c128/parts.txt</c>): 318018
///  (BASIC low, <c>$4000</c>), 318019 (BASIC high, <c>$8000-$BFFF</c>, so it holds the monitor that <em>Mapping</em>'s
///  <c>$FF00</c> puts at <c>$B000-$BFFF</c>), 318020 (<c>$C000-$FFFF</c>: the kernal, the screen editor and, in its
///  <c>$D000-$DFFF</c>, the Z80 BIOS, per the Programmer's Reference Guide's chapter 13, "The Mode Configuration
///  Register") and 390059 (the character ROM). The plans repository's <c>c128-roms</c> README gives the years
///  (revisions -02 and -03 are from 1985, -04 and -05 from 1986) and the character ROM's order (the 64's set first,
///  then the 128's), and has 251913-01 as C64 mode's chip: the 64's BASIC (its first 8K, for <c>$A000</c>) and kernal
///  (its second, for <c>$E000</c>), in one 16K ROM. The guide's chapter 16 ("C64 mode") calls it the internal BASIC
///  and kernal that "provide the C64 mode with the normal Commodore 64 operating system in ROM".
/// </remarks>
internal sealed class C128Roms
{
    private readonly byte[] _basicLow;
    private readonly byte[] _basicHigh;
    private readonly byte[] _kernal;
    private readonly byte[] _characters;
    private readonly byte[] _c64;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="basicLow">BASIC's low ROM, 16K.</param>
    /// <param name="basicHigh">BASIC's high ROM, 16K.</param>
    /// <param name="kernal">The kernal ROM, 16K.</param>
    /// <param name="characters">The character ROM, 8K.</param>
    /// <param name="c64">C64 mode's BASIC and kernal, 16K, or empty for a machine that never enters C64 mode.</param>
    public C128Roms(
        ReadOnlySpan<byte> basicLow,
        ReadOnlySpan<byte> basicHigh,
        ReadOnlySpan<byte> kernal,
        ReadOnlySpan<byte> characters,
        ReadOnlySpan<byte> c64 = default)
    {
        if (!c64.IsEmpty)
        {
            Check(c64, 0x4000, nameof(c64));
        }

        Check(basicLow, 0x4000, nameof(basicLow));
        Check(basicHigh, 0x4000, nameof(basicHigh));
        Check(kernal, 0x4000, nameof(kernal));
        Check(characters, 0x2000, nameof(characters));
        _basicLow = basicLow.ToArray();
        _basicHigh = basicHigh.ToArray();
        _kernal = kernal.ToArray();
        _characters = characters.ToArray();
        _c64 = c64.ToArray();
    }

    /// <summary>
    ///  Gets BASIC's low ROM, for <c>$4000-$7FFF</c>.
    /// </summary>
    public ReadOnlySpan<byte> BasicLow => _basicLow;

    /// <summary>
    ///  Gets BASIC's high ROM, for <c>$8000-$BFFF</c>.
    /// </summary>
    public ReadOnlySpan<byte> BasicHigh => _basicHigh;

    /// <summary>
    ///  Gets the kernal ROM, for <c>$C000-$FFFF</c>.
    /// </summary>
    public ReadOnlySpan<byte> Kernal => _kernal;

    /// <summary>
    ///  Gets the character ROM.
    /// </summary>
    public ReadOnlySpan<byte> Characters => _characters;

    /// <summary>
    ///  Gets C64 mode's ROM: BASIC for <c>$A000-$BFFF</c>, then the kernal for <c>$E000-$FFFF</c>; empty if the set
    ///  has none.
    /// </summary>
    public ReadOnlySpan<byte> C64 => _c64;

    /// <summary>
    ///  Gets the chips' file names in MAME's <c>c128</c> set for a revision.
    /// </summary>
    /// <param name="year">1986 (the default, -04 and -05) or 1985 (-02 and -03).</param>
    /// <returns>BASIC low, BASIC high, the kernal, the character ROM and C64 mode's ROM's files.</returns>
    public static string[] Files(int year = 1986) => year switch
    {
        1986 => ["318018-04.u33", "318019-04.u34", "318020-05.u35", "390059-01.u18", "251913-01.u32"],
        1985 => ["318018-02.u33", "318019-02.u34", "318020-03.u35", "390059-01.u18", "251913-01.u32"],
        _ => throw new ArgumentOutOfRangeException(nameof(year))
    };

    /// <summary>
    ///  Loads the chips from a folder holding MAME's <c>c128</c> set unzipped.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <param name="year">The ROMs' year, 1986 or 1985.</param>
    /// <returns>The ROMs.</returns>
    public static C128Roms LoadFromDirectory(string directory, int year = 1986)
    {
        string[] files = Files(year);
        return new(
            File.ReadAllBytes(Path.Join(directory, files[0])),
            File.ReadAllBytes(Path.Join(directory, files[1])),
            File.ReadAllBytes(Path.Join(directory, files[2])),
            File.ReadAllBytes(Path.Join(directory, files[3])),
            File.ReadAllBytes(Path.Join(directory, files[4])));
    }

    private static void Check(ReadOnlySpan<byte> rom, int length, string name)
    {
        if (rom.Length != length)
        {
            throw new ArgumentException($"The ROM is {length:N0} bytes.", name);
        }
    }
}
