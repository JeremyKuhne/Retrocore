// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  A Spectrum's ROM: 16K, with the operating system and Sinclair BASIC, or a 128's two of 16K, its menu and editor
///  and then 48K BASIC.
/// </summary>
public sealed class SpectrumRoms
{
    /// <summary>
    ///  The size of a ROM.
    /// </summary>
    public const int RomSize = 0x4000;

    /// <summary>
    ///  Creates a 16K or 48K machine's ROM set.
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
    ///  Creates a 128's or +2's ROM set.
    /// </summary>
    /// <param name="editor">
    ///  ROM 0, 16K with the menu and editor, copied: <c>zx128_0.rom</c> of MAME's <c>spec128</c> set, or
    ///  <c>zxp2_0.rom</c> of <c>specpls2</c>.
    /// </param>
    /// <param name="basic">ROM 1, 16K with 48K BASIC, copied: <c>zx128_1.rom</c> or <c>zxp2_1.rom</c>.</param>
    /// <exception cref="ArgumentException">A ROM is not 16K.</exception>
    public SpectrumRoms(ReadOnlySpan<byte> editor, ReadOnlySpan<byte> basic)
        : this(editor)
    {
        if (basic.Length != RomSize)
        {
            throw new ArgumentException($"A Spectrum's ROM is 16K, not {basic.Length} bytes.", nameof(basic));
        }

        Rom1 = basic.ToArray();
    }

    /// <summary>
    ///  Gets the ROM, or a 128's ROM 0.
    /// </summary>
    public ReadOnlyMemory<byte> Rom { get; }

    /// <summary>
    ///  Gets a 128's ROM 1, or nothing.
    /// </summary>
    public ReadOnlyMemory<byte> Rom1 { get; }
}
