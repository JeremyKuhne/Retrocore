// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  A ColecoVision cartridge without bank switching: up to 32K of ROM at <c>$8000</c>-<c>$FFFF</c>, read through the
///  slot's four 8K enables.
/// </summary>
/// <remarks>
///  <para>
///   An image (<c>.col</c>, <c>.rom</c> or <c>.bin</c>, as MAME takes them) is the ROM's bytes from <c>$8000</c>.
///   Addresses past its end read <c>$FF</c>, as MAME's standard cartridge reads them. OS7 starts a cartridge whose
///   first two bytes are <c>$AA</c> <c>$55</c> after its title screen, and one whose first two are <c>$55</c>
///   <c>$AA</c> at once; with neither, it shows its screen asking for a cartridge.
///  </para>
/// </remarks>
public sealed class ColecoCartridge
{
    /// <summary>
    ///  The largest cartridge without bank switching.
    /// </summary>
    public const int MaximumSize = 0x8000;

    private readonly byte[] _rom;

    /// <summary>
    ///  Creates the cartridge from its image.
    /// </summary>
    /// <param name="image">The ROM's bytes from <c>$8000</c>, copied: 1 byte to 32K.</param>
    /// <exception cref="ArgumentException">The image is empty or larger than 32K.</exception>
    public ColecoCartridge(ReadOnlySpan<byte> image)
    {
        if (image.IsEmpty || image.Length > MaximumSize)
        {
            throw new ArgumentException(
                $"A cartridge without bank switching is 1 byte to 32K, not {image.Length} bytes.",
                nameof(image));
        }

        _rom = image.ToArray();
    }

    /// <summary>
    ///  Gets the ROM's size.
    /// </summary>
    public int Size => _rom.Length;

    /// <summary>
    ///  Reads the cartridge.
    /// </summary>
    /// <param name="offset">The offset from <c>$8000</c>.</param>
    /// <returns>The byte, or <c>$FF</c> past the ROM's end.</returns>
    public byte Read(int offset) => (uint)offset < (uint)_rom.Length ? _rom[offset] : (byte)0xFF;
}
