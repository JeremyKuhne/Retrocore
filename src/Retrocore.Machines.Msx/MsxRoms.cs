// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX's ROMs: the BIOS and MSX BASIC, 32K, and an MSX2's extension of them, 16K.
/// </summary>
public sealed class MsxRoms
{
    /// <summary>
    ///  The ROM's size.
    /// </summary>
    public const int BiosSize = 0x8000;

    /// <summary>
    ///  The size of an MSX2's extension ROM.
    /// </summary>
    public const int SubRomSize = 0x4000;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="bios">The 32K ROM, copied: for the SVI-728, MAME's <c>svi728</c> set's <c>728bios.rom</c>.</param>
    /// <exception cref="ArgumentException">The ROM is not 32K.</exception>
    public MsxRoms(ReadOnlySpan<byte> bios)
    {
        if (bios.Length != BiosSize)
        {
            throw new ArgumentException($"An MSX's BIOS and BASIC are 32K, not {bios.Length} bytes.", nameof(bios));
        }

        Bios = bios.ToArray();
    }

    /// <summary>
    ///  Creates an MSX2's ROM set.
    /// </summary>
    /// <param name="bios">
    ///  The 32K ROM, copied: for the NMS 8250, MAME's <c>nms8250</c> set's <c>d23c256eac.ic119</c>.
    /// </param>
    /// <param name="subRom">The 16K extension ROM, copied: that set's <c>d23128ec.ic118</c>.</param>
    /// <exception cref="ArgumentException">A ROM is the wrong size.</exception>
    public MsxRoms(ReadOnlySpan<byte> bios, ReadOnlySpan<byte> subRom)
        : this(bios)
    {
        if (subRom.Length != SubRomSize)
        {
            throw new ArgumentException($"An MSX2's extension ROM is 16K, not {subRom.Length} bytes.", nameof(subRom));
        }

        SubRom = subRom.ToArray();
    }

    /// <summary>
    ///  Gets the extension ROM, empty for an MSX.
    /// </summary>
    public ReadOnlyMemory<byte> SubRom { get; }

    /// <summary>
    ///  Gets the BIOS and BASIC.
    /// </summary>
    public ReadOnlyMemory<byte> Bios { get; }
}
