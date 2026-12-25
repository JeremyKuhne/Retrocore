// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The ROMs of an IBM PC: the BIOS, Cassette BASIC, which an empty socket may stand for, and the display adapter's:
///  the character generator of the color/graphics or the monochrome one, or the BIOS of the enhanced one.
/// </summary>
public sealed class PcRoms
{
    /// <summary>
    ///  The BIOS's size.
    /// </summary>
    public const int BiosSize = 0x2000;

    /// <summary>
    ///  Cassette BASIC's size, four ROMs of 8K.
    /// </summary>
    public const int BasicSize = 0x8000;

    /// <summary>
    ///  The character generator's size.
    /// </summary>
    public const int CharacterSize = 0x2000;

    /// <summary>
    ///  The size of the Enhanced Graphics Adapter's BIOS.
    /// </summary>
    public const int EgaBiosSize = 0x4000;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="bios">The 8K BIOS, copied: MAME's <c>ibm5150</c> set has the three IBM made.</param>
    /// <param name="basic">The 32K Cassette BASIC, copied, or nothing for a machine without it.</param>
    /// <param name="characters">
    ///  The 8K character generator, copied: MAME's <c>cga</c> set's <c>5788005.u33</c>. The monochrome
    ///  adapter has the same part. Nothing for a machine with neither.
    /// </param>
    /// <param name="egaBios">
    ///  The 16K BIOS of the Enhanced Graphics Adapter, copied: MAME's <c>ega</c> set's <c>6277356.u44</c>, or nothing
    ///  for a machine without one.
    /// </param>
    /// <exception cref="ArgumentException">A ROM has another size.</exception>
    public PcRoms(
        ReadOnlySpan<byte> bios,
        ReadOnlySpan<byte> basic,
        ReadOnlySpan<byte> characters,
        ReadOnlySpan<byte> egaBios = default)
    {
        if (bios.Length != BiosSize)
        {
            throw new ArgumentException($"An IBM PC's BIOS is 8K, not {bios.Length} bytes.", nameof(bios));
        }

        if (basic.Length != 0 && basic.Length != BasicSize)
        {
            throw new ArgumentException($"Cassette BASIC is 32K, not {basic.Length} bytes.", nameof(basic));
        }

        if (characters.Length != 0 && characters.Length != CharacterSize)
        {
            throw new ArgumentException(
                $"The character generator is 8K, not {characters.Length} bytes.",
                nameof(characters));
        }

        if (egaBios.Length != 0 && egaBios.Length != EgaBiosSize)
        {
            throw new ArgumentException(
                $"The Enhanced Graphics Adapter's BIOS is 16K, not {egaBios.Length} bytes.",
                nameof(egaBios));
        }

        Bios = bios.ToArray();
        Basic = basic.ToArray();
        Characters = characters.ToArray();
        EgaBios = egaBios.ToArray();
    }

    /// <summary>
    ///  Gets the BIOS, at <c>FE000h</c>.
    /// </summary>
    public ReadOnlyMemory<byte> Bios { get; }

    /// <summary>
    ///  Gets Cassette BASIC, at <c>F6000h</c>, or nothing.
    /// </summary>
    public ReadOnlyMemory<byte> Basic { get; }

    /// <summary>
    ///  Gets the character generator, or nothing.
    /// </summary>
    public ReadOnlyMemory<byte> Characters { get; }

    /// <summary>
    ///  Gets the Enhanced Graphics Adapter's BIOS, or nothing.
    /// </summary>
    public ReadOnlyMemory<byte> EgaBios { get; }
}
