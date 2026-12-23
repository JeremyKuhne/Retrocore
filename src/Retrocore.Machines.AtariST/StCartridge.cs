// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  A cartridge for the Atari ST: up to 128 KB of ROM at <c>$FA0000</c>.
/// </summary>
/// <remarks>
///  <para>
///   TOS looks at its first long word as it starts. <c>$FA52235F</c> is a diagnostic cartridge, which TOS jumps to at
///   once, and <c>$ABCDEF42</c> one of applications, with a list of them after it, which TOS starts as each one's
///   header asks or leaves for the desktop to show (<em>A Hitchhiker's Guide to the BIOS</em>, Atari, 1985,
///   "Cartridge Support"). The guide's <c>$FA52255F</c> for the first is a misprint, as TOS 1.04 compares with
///   <c>$FA52235F</c>.
///  </para>
/// </remarks>
public sealed class StCartridge
{
    /// <summary>
    ///  The most ROM a cartridge has.
    /// </summary>
    public const int MaximumSize = 0x2_0000;

    private readonly byte[] _rom;

    /// <summary>
    ///  Creates a cartridge.
    /// </summary>
    /// <param name="rom">Its ROM, high byte first, copied.</param>
    /// <exception cref="ArgumentException">
    ///  <paramref name="rom"/> is empty, larger than <see cref="MaximumSize"/>, or an odd number of bytes.
    /// </exception>
    public StCartridge(ReadOnlySpan<byte> rom)
    {
        if (rom.Length is 0 or > MaximumSize || (rom.Length & 1) != 0)
        {
            throw new ArgumentException(
                "An Atari ST cartridge has an even number of bytes, from 2 to 128 KB.",
                nameof(rom));
        }

        _rom = rom.ToArray();
    }

    /// <summary>
    ///  Gets the size of its ROM.
    /// </summary>
    public int Size => _rom.Length;

    /// <summary>
    ///  Reads a word.
    /// </summary>
    /// <param name="offset">Its offset from <c>$FA0000</c>, even.</param>
    /// <returns>The word, or null past the end of the ROM, where nothing drives the bus.</returns>
    internal ushort? Read(int offset) =>
        offset < _rom.Length ? BinaryPrimitives.ReadUInt16BigEndian(_rom.AsSpan(offset)) : null;
}
