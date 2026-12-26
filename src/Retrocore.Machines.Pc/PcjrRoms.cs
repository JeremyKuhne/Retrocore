// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The PCjr's ROMs: the BIOS with Cassette BASIC, and the character generator.
/// </summary>
public sealed class PcjrRoms
{
    /// <summary>
    ///  The size of the BIOS and Cassette BASIC, two ROMs of 32K.
    /// </summary>
    public const int BiosSize = 0x10000;

    /// <summary>
    ///  The character generator's size, 256 characters of 8 lines.
    /// </summary>
    public const int CharacterSize = 0x0800;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="bios">The 64K at <c>F0000h</c>, copied: MAME's <c>ibmpcjr</c> set's <c>bios.rom</c>.</param>
    /// <param name="characters">
    ///  The character generator, copied: at least 2K, of which the first 2K count. MAME's <c>cga.chr</c> has them, with
    ///  a font of thinner strokes after them.
    /// </param>
    /// <exception cref="ArgumentException">A ROM has another size.</exception>
    public PcjrRoms(ReadOnlySpan<byte> bios, ReadOnlySpan<byte> characters)
    {
        if (bios.Length != BiosSize)
        {
            throw new ArgumentException($"A PCjr's BIOS is 64K, not {bios.Length} bytes.", nameof(bios));
        }

        if (characters.Length < CharacterSize)
        {
            throw new ArgumentException("The character generator is at least 2K.", nameof(characters));
        }

        Bios = bios.ToArray();
        Characters = characters[..CharacterSize].ToArray();
    }

    /// <summary>
    ///  Gets the BIOS and Cassette BASIC, at <c>F0000h</c>.
    /// </summary>
    public ReadOnlyMemory<byte> Bios { get; }

    /// <summary>
    ///  Gets the character generator.
    /// </summary>
    public ReadOnlyMemory<byte> Characters { get; }
}
