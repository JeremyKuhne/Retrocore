// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The ROMs of an IBM PC or PC XT: the BIOS, Cassette BASIC, which an empty socket may stand for, the display
///  adapter's, which are the character generator of the color/graphics or the monochrome one, or the BIOS of the enhanced
///  one or the VGA, and the fixed disk adapter's.
/// </summary>
public sealed class PcRoms
{
    /// <summary>
    ///  The BIOS's size.
    /// </summary>
    public const int BiosSize = 0x2000;

    /// <summary>
    ///  The size of the PC XT's two ROMs of 32K, which have the BIOS at the end and Cassette BASIC before it.
    /// </summary>
    public const int XtBiosSize = 0x10000;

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
    ///  The size of the VGA's BIOS.
    /// </summary>
    public const int VgaBiosSize = 0x6000;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="bios">
    ///  The 8K BIOS, copied: MAME's <c>ibm5150</c> set has the three IBM made. For a PC XT, its two ROMs together, 64K:
    ///  <c>5000027.u19</c> and <c>1501512.u18</c> of the <c>ibm5160</c> set, for one.
    /// </param>
    /// <param name="basic">
    ///  The 32K Cassette BASIC, copied, or nothing for a machine without it or a PC XT, whose ROMs have it already.
    /// </param>
    /// <param name="characters">
    ///  The 8K character generator, copied: MAME's <c>cga</c> set's <c>5788005.u33</c>. The monochrome
    ///  adapter has the same part. Nothing for a machine with neither.
    /// </param>
    /// <param name="egaBios">
    ///  The 16K BIOS of the Enhanced Graphics Adapter, copied: MAME's <c>ega</c> set's <c>6277356.u44</c>, or nothing
    ///  for a machine without one.
    /// </param>
    /// <param name="vgaBios">
    ///  The 24K BIOS of IBM's VGA card, copied: the first 24K of MAME's <c>ibm_vga</c> set's <c>ibm-vga.bin</c>, whose
    ///  other 8K, all zeros, may be there too. Nothing for a machine without one.
    /// </param>
    /// <param name="fixedDisk">
    ///  The 8K BIOS of the fixed disk adapter, copied, which brings the adapter, or nothing for a machine without one.
    /// </param>
    /// <exception cref="ArgumentException">A ROM has another size.</exception>
    public PcRoms(
        ReadOnlySpan<byte> bios,
        ReadOnlySpan<byte> basic,
        ReadOnlySpan<byte> characters,
        ReadOnlySpan<byte> egaBios = default,
        ReadOnlySpan<byte> vgaBios = default,
        ReadOnlySpan<byte> fixedDisk = default)
    {
        if (bios.Length is not (BiosSize or XtBiosSize))
        {
            throw new ArgumentException(
                $"An IBM PC's BIOS is 8K, and a PC XT's two ROMs are 64K, not {bios.Length} bytes.",
                nameof(bios));
        }

        if (bios.Length == XtBiosSize && !basic.IsEmpty)
        {
            throw new ArgumentException("A PC XT's ROMs have Cassette BASIC already.", nameof(basic));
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
        VgaBios = CopyVgaBios(vgaBios);
        FixedDisk = fixedDisk.ToArray();
    }

    /// <summary>
    ///  Gets the BIOS, at <c>FE000h</c>, or a PC XT's two ROMs, at <c>F0000h</c>.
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

    /// <summary>
    ///  Gets the VGA's BIOS, or nothing.
    /// </summary>
    public ReadOnlyMemory<byte> VgaBios { get; }

    /// <summary>
    ///  Gets the fixed disk adapter's BIOS, or nothing.
    /// </summary>
    public ReadOnlyMemory<byte> FixedDisk { get; }

    /// <summary>
    ///  Copies the VGA's BIOS without the zeros that end its dump.
    /// </summary>
    /// <param name="vgaBios">The BIOS, 24K, or 32K with the zeros, or nothing.</param>
    /// <returns>The 24K, or nothing.</returns>
    /// <exception cref="ArgumentException"><paramref name="vgaBios"/> has another size.</exception>
    internal static byte[] CopyVgaBios(ReadOnlySpan<byte> vgaBios)
    {
        if (vgaBios.Length is not (0 or VgaBiosSize or 0x8000))
        {
            throw new ArgumentException(
                $"The VGA's BIOS is 24K, or 32K with zeros at the end, not {vgaBios.Length} bytes.",
                nameof(vgaBios));
        }

        return vgaBios[..Math.Min(vgaBios.Length, VgaBiosSize)].ToArray();
    }
}
