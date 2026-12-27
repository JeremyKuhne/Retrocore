// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The IBM Personal Computer AT's ROMs, and its display adapter's.
/// </summary>
public sealed class AtRoms
{
    /// <summary>
    ///  The size of each of the system board's two ROMs.
    /// </summary>
    public const int HalfSize = 0x8000;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="even">
    ///  The 32K ROM of the even addresses, copied: MAME's <c>ibm5170</c> set's <c>6181028.u27</c> or
    ///  <c>6480090.u27</c>, or its <c>ibm5170a</c> set's <c>62x0820.u27</c>.
    /// </param>
    /// <param name="odd">
    ///  The 32K ROM of the odd addresses, copied: <c>6181029.u47</c>, <c>6480091.u47</c> or <c>62x0821.u47</c>.
    /// </param>
    /// <param name="characters">
    ///  The 8K character generator of a color/graphics or monochrome adapter, copied, or nothing.
    /// </param>
    /// <param name="egaBios">The 16K BIOS of the Enhanced Graphics Adapter, copied, or nothing.</param>
    /// <param name="vgaBios">The BIOS of IBM's VGA card, copied, as <see cref="PcRoms"/> takes it, or nothing.</param>
    /// <exception cref="ArgumentException">A ROM has another size.</exception>
    public AtRoms(
        ReadOnlySpan<byte> even,
        ReadOnlySpan<byte> odd,
        ReadOnlySpan<byte> characters,
        ReadOnlySpan<byte> egaBios = default,
        ReadOnlySpan<byte> vgaBios = default)
    {
        Check(even, HalfSize, isOptional: false, nameof(even));
        Check(odd, HalfSize, isOptional: false, nameof(odd));
        Check(characters, PcRoms.CharacterSize, isOptional: true, nameof(characters));
        Check(egaBios, PcRoms.EgaBiosSize, isOptional: true, nameof(egaBios));
        byte[] system = new byte[HalfSize * 2];
        for (int index = 0; index < HalfSize; index++)
        {
            system[index * 2] = even[index];
            system[(index * 2) + 1] = odd[index];
        }

        System = system;
        Characters = characters.ToArray();
        EgaBios = egaBios.ToArray();
        VgaBios = PcRoms.CopyVgaBios(vgaBios);
    }

    /// <summary>
    ///  Gets the BIOS and Cassette BASIC, 64K at <c>F0000h</c> and again at <c>FF0000h</c>.
    /// </summary>
    public ReadOnlyMemory<byte> System { get; }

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

    private static void Check(ReadOnlySpan<byte> rom, int size, bool isOptional, string name)
    {
        if (rom.Length == size || (isOptional && rom.IsEmpty)) { return; }
        throw new ArgumentException($"The ROM is {size / 1024}K, not {rom.Length} bytes.", name);
    }
}
