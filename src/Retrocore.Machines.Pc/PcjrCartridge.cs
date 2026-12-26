// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A program cartridge for one of the PCjr's two slots: ROMs that chip selects of 32K each place from <c>D0000h</c> on.
/// </summary>
/// <remarks>
///  <para>
///   From "Program Cartridge and Interface" in the <i>IBM PCjr Technical Reference</i> (November 1983). A ROM smaller
///   than its chip select's 32K is there more than once. The standard place is <c>E0000h</c>, and a second cartridge's is
///   <c>D0000h</c>, where Cartridge BASIC looks for its programs. A cartridge with the chip selects of the system
///   board's ROMs takes their place.
///  </para>
///  <para>
///   The file of a cartridge doesn't say where its ROMs go, so <see cref="PcjrCartridge(ReadOnlySpan{byte})"/> goes by
///   the header that the BIOS looks for: <c>55h</c>, <c>AAh</c> and the length in units of 512 bytes. A cartridge with
///   one ROM answers to both chip selects of its place here. The real ones have either: Cassette BASIC looks for
///   Cartridge BASIC at <c>E8000h</c>, and Activision's Pitfall II points an interrupt into segment <c>E000h</c>.
///  </para>
/// </remarks>
public sealed class PcjrCartridge
{
    /// <summary>
    ///  The space of a chip select.
    /// </summary>
    public const int SelectSize = 0x8000;

    /// <summary>
    ///  The first address a cartridge can have, that of an optional second one.
    /// </summary>
    public const uint OptionalAddress = 0xD0000;

    /// <summary>
    ///  The usual address of a cartridge.
    /// </summary>
    public const uint StandardAddress = 0xE0000;

    /// <summary>
    ///  The address of a cartridge that replaces the system board's ROMs.
    /// </summary>
    public const uint BaseAddress = 0xF0000;

    /// <summary>
    ///  The largest cartridge, two chip selects.
    /// </summary>
    public const int MaximumSize = 2 * SelectSize;

    private const int SmallestSize = 0x800;
    private const int LengthUnit = 512;

    // The ROM of each of the cartridge's chip selects.
    private readonly byte[][] _roms;

    /// <summary>
    ///  Creates a cartridge from its ROMs' contents, one after the other.
    /// </summary>
    /// <param name="image">
    ///  The contents, copied: a power of 2 from 2K to 64K. Two ROMs of the same size whose header asks for more than one
    ///  chip select's space go to a chip select each.
    /// </param>
    /// <exception cref="ArgumentException"><paramref name="image"/> has another size.</exception>
    public PcjrCartridge(ReadOnlySpan<byte> image)
    {
        if (image.Length is < SmallestSize or > MaximumSize || !int.IsPow2(image.Length))
        {
            throw new ArgumentException(
                $"A PCjr cartridge is 2K, 4K, 8K, 16K, 32K or 64K, not {image.Length} bytes.",
                nameof(image));
        }

        bool hasHeader = image[0] == 0x55 && image[1] == 0xAA;
        bool isSplit = image.Length > SelectSize || (hasHeader && image[2] * LengthUnit > SelectSize);
        _roms = isSplit
            ? [image[..(image.Length / 2)].ToArray(), image[(image.Length / 2)..].ToArray()]
            : [image.ToArray(), image.ToArray()];

        // The 8088 starts 16 bytes before the end, with a far jump in every BIOS.
        ReplacesBase = !hasHeader && image.Length == MaximumSize && image[^16] == 0xEA;
    }

    /// <summary>
    ///  Gets whether it takes the place of the system board's ROMs.
    /// </summary>
    public bool ReplacesBase { get; }

    /// <summary>
    ///  Gets the byte at an offset from the cartridge's address.
    /// </summary>
    /// <param name="offset">The offset.</param>
    /// <returns>The byte, or null outside of the cartridge.</returns>
    internal byte? this[uint offset]
    {
        get
        {
            if (!Has(offset)) { return null; }
            byte[] rom = _roms[offset / SelectSize];
            return rom[offset & (uint)(rom.Length - 1)];
        }
    }

    /// <summary>
    ///  Gets whether the cartridge has a ROM at an offset from its address.
    /// </summary>
    /// <param name="offset">The offset.</param>
    /// <returns>Whether it has.</returns>
    internal static bool Has(uint offset) => offset < MaximumSize;
}
