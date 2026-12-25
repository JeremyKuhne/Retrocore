// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX cartridge without bank switching: up to 64K of ROM at a fixed address.
/// </summary>
/// <remarks>
///  <para>
///   An image (<c>.rom</c> or <c>.bin</c>) is the ROM's bytes and doesn't say where they go. A cartridge's header, 16
///   bytes that start with <c>AB</c>, is at <c>$4000</c> or <c>$8000</c>, and holds the addresses of its INIT and
///   STATEMENT routines, its DEVICE routine and its BASIC program's TEXT (<i>MSX2 Technical Handbook</i>, chapter 5,
///   7.3.1). So the image is placed (<see cref="PlaceOf"/>):
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     At <c>$0000</c> if it has a header <c>$4000</c> bytes in and none at its start.
///    </description>
///   </item>
///   <item>
///    <description>
///     At <c>$8000</c> if it is up to 16K and the first of its header's addresses that isn't 0 is from <c>$8000</c>
///     to <c>$BFFF</c>, as a BASIC program's always is.
///    </description>
///   </item>
///   <item>
///    <description>
///     At <c>$4000</c> otherwise; an image of more than 48K, which wouldn't fit there, at <c>$0000</c>.
///    </description>
///   </item>
///  </list>
///  <para>
///   This is the model's rule, not the standard's: the header says enough to run every program, but a real cartridge's
///   wiring decides. An image of 8K or less repeats through its 16K page, as a ROM selected by the slot's <c>CS1</c> or
///   <c>CS2</c>, which each cover a page, does when A13 goes nowhere. Every other address is empty.
///  </para>
/// </remarks>
public sealed class MsxCartridge
{
    /// <summary>
    ///  The largest cartridge without bank switching.
    /// </summary>
    public const int MaximumSize = 0x10000;

    private const int PageSize = 0x4000;
    private const int SmallSize = 0x2000;

    private readonly byte[] _rom;

    /// <summary>
    ///  Creates the cartridge, placed by its header.
    /// </summary>
    /// <param name="image">The ROM's bytes, copied: 1 byte to 64K.</param>
    /// <exception cref="ArgumentException">The image is empty or larger than 64K.</exception>
    public MsxCartridge(ReadOnlySpan<byte> image)
        : this(image, PlaceOf(image))
    {
    }

    /// <summary>
    ///  Creates the cartridge at an address.
    /// </summary>
    /// <param name="image">The ROM's bytes, copied: 1 byte to 64K.</param>
    /// <param name="start">The address of its first byte, at the start of a 16K page.</param>
    /// <exception cref="ArgumentException">The image is empty, or doesn't fit from there.</exception>
    public MsxCartridge(ReadOnlySpan<byte> image, ushort start)
    {
        if (image.IsEmpty || image.Length > MaximumSize)
        {
            throw new ArgumentException(
                $"An MSX cartridge without bank switching is 1 byte to 64K, not {image.Length} bytes.",
                nameof(image));
        }

        if (start % PageSize != 0 || start + image.Length > MaximumSize)
        {
            throw new ArgumentException(
                $"A cartridge of {image.Length} bytes doesn't go at ${start:X4}.",
                nameof(start));
        }

        _rom = image.ToArray();
        Start = start;
    }

    /// <summary>
    ///  Gets the address of the image's first byte.
    /// </summary>
    public ushort Start { get; }

    /// <summary>
    ///  Gets the image's size.
    /// </summary>
    public int Size => _rom.Length;

    /// <summary>
    ///  Gets the address an image goes at, by its header and size.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The address of its first byte.</returns>
    public static ushort PlaceOf(ReadOnlySpan<byte> image)
    {
        if (!HasHeader(image))
        {
            bool second = image.Length > PageSize && HasHeader(image[PageSize..]);
            return (ushort)(second || image.Length > MaximumSize - PageSize ? 0 : PageSize);
        }

        if (image.Length > MaximumSize - PageSize) { return 0; }
        if (image.Length > PageSize) { return PageSize; }

        // INIT, STATEMENT, DEVICE and TEXT.
        for (int offset = 2; offset < 10; offset += 2)
        {
            int address = image[offset] | (image[offset + 1] << 8);
            if (address != 0) { return (ushort)(address is >= 0x8000 and < 0xC000 ? 0x8000 : PageSize); }
        }

        return PageSize;
    }

    /// <summary>
    ///  Gets whether the cartridge answers an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it does.</returns>
    public bool Answers(ushort address) => Offset(address) >= 0;

    /// <summary>
    ///  Reads the cartridge.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte, or <c>$FF</c> where it doesn't answer.</returns>
    public byte Read(ushort address)
    {
        int offset = Offset(address);
        return offset < 0 ? (byte)0xFF : _rom[offset];
    }

    private int Offset(ushort address)
    {
        int offset = address - Start;
        if (_rom.Length <= SmallSize && offset is >= SmallSize and < PageSize) { offset -= SmallSize; }
        return offset >= 0 && offset < _rom.Length ? offset : -1;
    }

    private static bool HasHeader(ReadOnlySpan<byte> image) =>
        image.Length >= 16 && image[0] == (byte)'A' && image[1] == (byte)'B';
}
