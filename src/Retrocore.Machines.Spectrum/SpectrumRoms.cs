// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  A Spectrum's ROM: 16K, with the operating system and Sinclair BASIC, or a 128's two of 16K, its menu and editor
///  and then 48K BASIC, or a +2A's or +3's four, which are MAME's <c>specpl2a</c> and <c>specpls3</c> sets' two files
///  of 32K.
/// </summary>
public sealed class SpectrumRoms
{
    /// <summary>
    ///  The size of a ROM.
    /// </summary>
    public const int RomSize = 0x4000;

    private readonly ReadOnlyMemory<byte>[] _roms;

    /// <summary>
    ///  Creates a 16K or 48K machine's ROM set.
    /// </summary>
    /// <param name="rom">The 16K ROM, copied: MAME's <c>spectrum</c> set's <c>spectrum.rom</c>.</param>
    /// <exception cref="ArgumentException">The ROM is not 16K.</exception>
    public SpectrumRoms(ReadOnlySpan<byte> rom)
    {
        _roms = [Copy(rom, nameof(rom))];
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
    {
        _roms = [Copy(editor, nameof(editor)), Copy(basic, nameof(basic))];
    }

    /// <summary>
    ///  Creates a +2A's or +3's ROM set.
    /// </summary>
    /// <param name="editor">ROM 0, 16K with the menu and editor, copied.</param>
    /// <param name="syntax">ROM 1, 16K with the rest of +3 BASIC, copied.</param>
    /// <param name="dos">ROM 2, 16K with +3DOS, copied.</param>
    /// <param name="basic">ROM 3, 16K with 48K BASIC, copied.</param>
    /// <exception cref="ArgumentException">A ROM is not 16K.</exception>
    public SpectrumRoms(
        ReadOnlySpan<byte> editor,
        ReadOnlySpan<byte> syntax,
        ReadOnlySpan<byte> dos,
        ReadOnlySpan<byte> basic)
    {
        _roms =
        [
            Copy(editor, nameof(editor)),
            Copy(syntax, nameof(syntax)),
            Copy(dos, nameof(dos)),
            Copy(basic, nameof(basic))
        ];
    }

    /// <summary>
    ///  Gets the ROMs, one, two or four, in the order the machine numbers them.
    /// </summary>
    public IReadOnlyList<ReadOnlyMemory<byte>> Roms => _roms;

    private static ReadOnlyMemory<byte> Copy(ReadOnlySpan<byte> rom, string name) => rom.Length == RomSize
        ? rom.ToArray()
        : throw new ArgumentException($"A Spectrum's ROM is 16K, not {rom.Length} bytes.", name);
}
