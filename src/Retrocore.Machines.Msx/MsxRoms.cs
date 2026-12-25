// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX's ROM: the BIOS and MSX BASIC 1.0, 32K.
/// </summary>
public sealed class MsxRoms
{
    /// <summary>
    ///  The ROM's size.
    /// </summary>
    public const int BiosSize = 0x8000;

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
    ///  Gets the BIOS and BASIC.
    /// </summary>
    public ReadOnlyMemory<byte> Bios { get; }
}
