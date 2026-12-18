// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The TI-99/4A console's ROM and GROMs: the 8 KB ROM at <c>&gt;0000</c> and GROMs 0-2, 6 KB each, at GROM
///  addresses <c>&gt;0000</c>, <c>&gt;2000</c> and <c>&gt;4000</c>, which hold the monitor program, part of the
///  operating system and most of TI BASIC (Editor/Assembler manual §24.2.1.2-24.2.1.3).
/// </summary>
public sealed class Ti99Roms
{
    /// <summary>
    ///  The console's GROMs.
    /// </summary>
    public const int ConsoleGroms = 3;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="rom">The 8 KB console ROM, each word's even (most significant) byte first.</param>
    /// <param name="groms">
    ///  The console GROMs in order, either packed (<see cref="ConsoleGroms"/> × <see cref="Tmc0430.Size"/> bytes) or
    ///  as their GROM address space (three 8 KB slots, of which each GROM fills the first 6 KB).
    /// </param>
    /// <exception cref="ArgumentException">A ROM is not one of those sizes.</exception>
    public Ti99Roms(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> groms)
    {
        if (rom.Length != Ti99Bus.RomSize)
        {
            throw new ArgumentException("The console ROM is 8 KB.", nameof(rom));
        }

        int stride = groms.Length switch
        {
            ConsoleGroms * Tmc0430.Size => Tmc0430.Size,
            ConsoleGroms * 0x2000 => 0x2000,
            _ => throw new ArgumentException(
                $"The console GROMs are {ConsoleGroms * Tmc0430.Size} bytes, or {ConsoleGroms * 0x2000} with gaps.",
                nameof(groms))
        };

        Rom = rom.ToArray();
        byte[][] contents = new byte[ConsoleGroms][];
        for (int number = 0; number < ConsoleGroms; number++)
        {
            contents[number] = groms.Slice(number * stride, Tmc0430.Size).ToArray();
        }

        Groms = contents;
    }

    /// <summary>
    ///  Gets the console ROM.
    /// </summary>
    public ReadOnlyMemory<byte> Rom { get; }

    /// <summary>
    ///  Gets each console GROM's contents, <see cref="Tmc0430.Size"/> bytes.
    /// </summary>
    public IReadOnlyList<byte[]> Groms { get; }
}
