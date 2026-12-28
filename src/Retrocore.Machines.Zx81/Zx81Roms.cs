// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Zx81;

/// <summary>
///  A ZX80's or ZX81's ROM, with the display routine, Sinclair BASIC and the shapes of the characters.
/// </summary>
public sealed class Zx81Roms
{
    /// <summary>
    ///  The size of a ZX80's ROM.
    /// </summary>
    public const int Zx80Size = 0x1000;

    /// <summary>
    ///  The size of the others'.
    /// </summary>
    public const int Zx81Size = 0x2000;

    /// <summary>
    ///  Creates the ROM.
    /// </summary>
    /// <param name="rom">
    ///  The ROM, copied: <c>zx80.rom</c> of MAME's <c>zx80</c> set, one of <c>zx81.rom</c>, <c>zx81a.rom</c> and
    ///  <c>zx81b.rom</c> of <c>zx81</c>, <c>zx81a.rom</c> of <c>ts1000</c> or <c>d2364c_649.u2</c> of <c>ts1500</c>.
    /// </param>
    /// <exception cref="ArgumentException">The ROM is neither 4K nor 8K.</exception>
    public Zx81Roms(ReadOnlySpan<byte> rom) => Rom = rom.Length is Zx80Size or Zx81Size
        ? rom.ToArray()
        : throw new ArgumentException($"A ZX80's ROM is 4K and a ZX81's 8K, not {rom.Length} bytes.", nameof(rom));

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlyMemory<byte> Rom { get; }
}
