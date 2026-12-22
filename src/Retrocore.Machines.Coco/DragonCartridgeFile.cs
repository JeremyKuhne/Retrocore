// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  A <c>.dgn</c> file: a Dragon cartridge's ROM after a 16-byte header.
/// </summary>
/// <remarks>
///  <para>
///   The header is read from the eight files in TOSEC's Dragon set of 2012, as no specification was found: <c>$A1</c>, a
///   name of eight characters, <c>$02</c> and two zeros, then the load and start addresses, high byte first, both
///   <c>$C000</c> in all eight. Only the first byte and the load address are checked.
///  </para>
/// </remarks>
public static class DragonCartridgeFile
{
    /// <summary>
    ///  The format's name, its extension in capitals.
    /// </summary>
    public const string Format = "DGN";

    /// <summary>
    ///  The header's length.
    /// </summary>
    public const int HeaderSize = 16;

    private const byte Signature = 0xA1;
    private const int LoadAddressOffset = 12;

    /// <summary>
    ///  Gets the ROM in a file.
    /// </summary>
    /// <param name="file">The file's bytes.</param>
    /// <returns>The bytes after the header.</returns>
    /// <exception cref="ArgumentException">The file has no such header, or its ROM is not for <c>$C000</c>.</exception>
    public static ReadOnlySpan<byte> Rom(ReadOnlySpan<byte> file)
    {
        if (file.Length <= HeaderSize || file[0] != Signature)
        {
            throw new ArgumentException("This is not a .dgn cartridge: those start with $A1 and a 16-byte header.");
        }

        int address = (file[LoadAddressOffset] << 8) | file[LoadAddressOffset + 1];
        return address == 0xC000
            ? file[HeaderSize..]
            : throw new ArgumentException($"The cartridge is for ${address:X4}; a Dragon's cartridges are at $C000.");
    }
}
