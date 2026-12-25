// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  A Spectrum's ROM: 16K, with the operating system and Sinclair BASIC.
/// </summary>
public sealed class SpectrumRoms
{
    /// <summary>
    ///  The size of a ROM.
    /// </summary>
    public const int RomSize = 0x4000;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="rom">The 16K ROM, copied: MAME's <c>spectrum</c> set's <c>spectrum.rom</c>.</param>
    /// <exception cref="ArgumentException">The ROM is not 16K.</exception>
    public SpectrumRoms(ReadOnlySpan<byte> rom)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException($"A Spectrum's ROM is 16K, not {rom.Length} bytes.", nameof(rom));
        }

        Rom = rom.ToArray();
    }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlyMemory<byte> Rom { get; }
}
