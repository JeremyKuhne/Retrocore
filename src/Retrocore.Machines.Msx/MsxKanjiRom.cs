// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  A Kanji ROM on its two pairs of ports: a character's 32 bytes at a time, of the first level's 4,096 characters, and of
///  the second level's as many.
/// </summary>
/// <remarks>
///  <para>
///   The first port of a pair takes the character's low six bits and the second its high six, and reading the second
///   gives its next byte (<i>MSX2 Technical Handbook</i>, appendix 6). Writing either starts the character again, and
///   after its 32 bytes it repeats: these are the model's reading, by how the Kanji driver uses the ports.
///  </para>
/// </remarks>
public sealed class MsxKanjiRom
{
    /// <summary>
    ///  The size of both levels.
    /// </summary>
    public const int Size = 0x4_0000;

    private const int LevelSize = Size / 2;

    private readonly byte[] _rom;
    private readonly int[] _addresses = new int[2];

    /// <summary>
    ///  Creates the ROM.
    /// </summary>
    /// <param name="rom">The two levels, 256K.</param>
    /// <exception cref="ArgumentException">The ROM is not 256K.</exception>
    public MsxKanjiRom(ReadOnlySpan<byte> rom)
    {
        if (rom.Length != Size)
        {
            throw new ArgumentException($"A Kanji ROM with both levels is 256K, not {rom.Length} bytes.", nameof(rom));
        }

        _rom = rom.ToArray();
    }

    /// <summary>
    ///  Reads the next byte of a character.
    /// </summary>
    /// <param name="level">The level, 0 or 1.</param>
    /// <returns>The byte.</returns>
    public byte Read(int level)
    {
        ref int address = ref _addresses[level];
        byte value = _rom[(level * LevelSize) + address];
        address = (address & ~0x1F) | ((address + 1) & 0x1F);
        return value;
    }

    /// <summary>
    ///  Writes half of a character's number.
    /// </summary>
    /// <param name="level">The level, 0 or 1.</param>
    /// <param name="high">Whether it is the high half.</param>
    /// <param name="value">The byte, of which the low six bits count.</param>
    public void Write(int level, bool high, byte value)
    {
        int part = value & 0x3F;
        ref int address = ref _addresses[level];
        address = high ? (address & 0x7E0) | (part << 11) : (address & 0x1_F800) | (part << 5);
    }
}
