// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Pc;

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  A Tandy 1000's ROMs: its BIOS and the video array's character generator, and the BIOSes of its
///  fixed disk adapter and of its VGA.
/// </summary>
public sealed class Tandy1000Roms
{
    /// <summary>
    ///  The space the BIOS has, which a smaller ROM repeats through, as the SX's decoder has it.
    /// </summary>
    public const int BiosSpace = 0x10000;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="bios">The BIOS, 32K or 64K, copied: for the 1000, MAME's <c>v010100.f0</c>.</param>
    /// <param name="characters">
    ///  The character generator, copied: at least the 4K of its first font, all 256 characters' first line first.
    /// </param>
    /// <param name="fixedDisk">
    ///  The BIOS of an <see cref="XtFixedDiskAdapter"/>, copied, or empty for a machine without one.
    /// </param>
    /// <param name="vgaBios">
    ///  The BIOS of a <see cref="Vga"/>, copied: 24K, or the 32K of its dump. Empty for a machine without one.
    /// </param>
    /// <exception cref="ArgumentException">A ROM has another size.</exception>
    public Tandy1000Roms(
        ReadOnlySpan<byte> bios,
        ReadOnlySpan<byte> characters,
        ReadOnlySpan<byte> fixedDisk = default,
        ReadOnlySpan<byte> vgaBios = default)
    {
        if (bios.Length is not (BiosSpace or (BiosSpace / 2)))
        {
            throw new ArgumentException($"A Tandy 1000's BIOS is 32K or 64K, not {bios.Length} bytes.", nameof(bios));
        }

        if (characters.Length < Tandy1000Video.CharacterSize)
        {
            throw new ArgumentException("The character generator is at least 4K.", nameof(characters));
        }

        Bios = bios.ToArray();
        Characters = characters.ToArray();
        FixedDisk = fixedDisk.ToArray();
        VgaBios = PcRoms.CopyVgaBios(vgaBios);
    }

    /// <summary>
    ///  Gets the BIOS.
    /// </summary>
    public ReadOnlyMemory<byte> Bios { get; }

    /// <summary>
    ///  Gets the character generator.
    /// </summary>
    public ReadOnlyMemory<byte> Characters { get; }

    /// <summary>
    ///  Gets the fixed disk adapter's BIOS, which is empty without the adapter.
    /// </summary>
    public ReadOnlyMemory<byte> FixedDisk { get; }

    /// <summary>
    ///  Gets the VGA's BIOS, which is empty without the card.
    /// </summary>
    public ReadOnlyMemory<byte> VgaBios { get; }
}
