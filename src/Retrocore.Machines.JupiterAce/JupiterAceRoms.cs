// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  The Jupiter Ace's ROM: its FORTH, its editor, the tapes and the shapes of the characters.
/// </summary>
public sealed class JupiterAceRoms
{
    /// <summary>
    ///  The size of the ROM.
    /// </summary>
    public const int Size = 0x2000;

    /// <summary>
    ///  The size of each of the board's two chips.
    /// </summary>
    public const int ChipSize = 0x1000;

    /// <summary>
    ///  Creates the ROM.
    /// </summary>
    /// <param name="rom">The ROM, copied: <c>rom-a.z1</c> and then <c>rom-b.z2</c> of MAME's <c>jupace</c> set.</param>
    /// <exception cref="ArgumentException">The ROM isn't 8K.</exception>
    public JupiterAceRoms(ReadOnlySpan<byte> rom) => Rom = rom.Length == Size
        ? rom.ToArray()
        : throw new ArgumentException($"A Jupiter Ace's ROM is 8K, not {rom.Length} bytes.", nameof(rom));

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlyMemory<byte> Rom { get; }
}
