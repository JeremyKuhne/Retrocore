// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  A ColecoVision cartridge: its ROM at <c>$8000</c>-<c>$FFFF</c>, read through the slot's four 8K enables, directly
///  or through one of the bank-switching boards MAME emulates.
/// </summary>
/// <remarks>
///  <para>
///   An image (<c>.col</c>, <c>.rom</c> or <c>.bin</c>, as MAME takes them) is the ROM's bytes from its start. Its size
///   picks the board as MAME's slot picks it: 1M or 2M is an X-in-1 multicart, anything else over 32K a MegaCart, and
///   the rest a standard cartridge, whose addresses past the image's end read <c>$FF</c>. OS7 starts a cartridge whose
///   first two bytes are <c>$AA</c> <c>$55</c> after its title screen, and one whose first two are <c>$55</c>
///   <c>$AA</c> at once; with neither, it shows its screen asking for a cartridge.
///  </para>
///  <para>
///   A MegaCart's image is 16K banks. The last is at <c>$8000</c>-<c>$BFFF</c> and the selected one at
///   <c>$C000</c>-<c>$FFFF</c>; reading <c>$FFC0</c>-<c>$FFFF</c> selects the bank the address's low bits name (masked
///   by one less than the number of banks), and the read returns a byte of the newly selected bank. Bank 0 is
///   selected at reset. A MegaCart of two banks or fewer reads as a standard cartridge, as in MAME.
///  </para>
///  <para>
///   An X-in-1 image is 32K games, the last at reset. Reading <c>$FFC0</c>-<c>$FFFF</c> returns the byte of the game
///   shown, then selects game <c>address - $FFC0</c> (modulo the number of games) for the reads after it.
///  </para>
///  <para>
///   The two boards follow MAME's <c>bus/coleco/cartridge/megacart.cpp</c> (BSD-3-Clause, copyright-holders:Mark/Space
///   Inc.) and <c>xin1.cpp</c> (BSD-3-Clause, copyright-holders:Wilbert Pol); see THIRD-PARTY-NOTICES.
///  </para>
/// </remarks>
public sealed class ColecoCartridge
{
    /// <summary>
    ///  The largest cartridge without bank switching.
    /// </summary>
    public const int MaximumSize = 0x8000;

    /// <summary>
    ///  The largest cartridge image: an X-in-1 of 64 games.
    /// </summary>
    public const int MaximumImageSize = 0x200000;

    private const int BankSize = 0x4000;
    private const int SelectStart = 0x7FC0;

    private readonly byte[] _rom;
    private readonly int _banks;
    private int _bank;
    private int _gameOffset;

    /// <summary>
    ///  Creates the cartridge from its image, on the board its size picks.
    /// </summary>
    /// <param name="image">The ROM's bytes, copied: 1 byte to 2M.</param>
    /// <exception cref="ArgumentException">The image is empty or larger than 2M.</exception>
    public ColecoCartridge(ReadOnlySpan<byte> image)
        : this(image, image.Length > MaximumImageSize ? throw TooLarge(image.Length) : KindOf(image.Length))
    {
    }

    /// <summary>
    ///  Creates the cartridge from its image, on a board.
    /// </summary>
    /// <param name="image">The ROM's bytes, copied: 1 byte to 32K for a standard cartridge, else to 2M.</param>
    /// <param name="kind">The board.</param>
    /// <exception cref="ArgumentException">
    ///  The image is empty or too large for the board, or an X-in-1's image isn't whole 32K games.
    /// </exception>
    public ColecoCartridge(ReadOnlySpan<byte> image, ColecoCartridgeKind kind)
    {
        int largest = kind == ColecoCartridgeKind.Standard ? MaximumSize : MaximumImageSize;
        if (image.IsEmpty || image.Length > largest)
        {
            throw new ArgumentException(
                $"{ImageName(kind)} is 1 byte to {largest / 1024}K, not {image.Length} bytes.",
                nameof(image));
        }

        if (kind == ColecoCartridgeKind.XIn1 && image.Length % MaximumSize != 0)
        {
            throw new ArgumentException(
                $"An X-in-1 image is whole 32K games, not {image.Length} bytes.",
                nameof(image));
        }

        _rom = image.ToArray();
        Kind = kind;
        _banks = _rom.Length / BankSize;
        Reset();
    }

    /// <summary>
    ///  Gets the board.
    /// </summary>
    public ColecoCartridgeKind Kind { get; }

    /// <summary>
    ///  Gets the image's size.
    /// </summary>
    public int Size => _rom.Length;

    /// <summary>
    ///  Gets the MegaCart's selected bank at <c>$C000</c>-<c>$FFFF</c>, or the X-in-1's game; 0 for a standard
    ///  cartridge.
    /// </summary>
    public int Bank => Kind == ColecoCartridgeKind.XIn1 ? _gameOffset / MaximumSize : _bank;

    /// <summary>
    ///  Gets whether the board switches banks: a MegaCart of more than two banks, or an X-in-1.
    /// </summary>
    public bool IsBanked => Kind == ColecoCartridgeKind.XIn1 || (Kind == ColecoCartridgeKind.MegaCart && _banks > 2);

    /// <summary>
    ///  Gets the board an image's size picks, as MAME's slot picks it.
    /// </summary>
    /// <param name="size">The image's size.</param>
    /// <returns>The board.</returns>
    public static ColecoCartridgeKind KindOf(int size) => size switch
    {
        0x100000 or 0x200000 => ColecoCartridgeKind.XIn1,
        > MaximumSize => ColecoCartridgeKind.MegaCart,
        _ => ColecoCartridgeKind.Standard
    };

    /// <summary>
    ///  Reads the cartridge as the Z80 does, switching banks on a read of <c>$FFC0</c>-<c>$FFFF</c>.
    /// </summary>
    /// <param name="offset">The offset from <c>$8000</c>, 0 to <c>$7FFF</c>.</param>
    /// <returns>The byte, or <c>$FF</c> past the image's end.</returns>
    public byte Read(int offset)
    {
        if (offset >= SelectStart)
        {
            if (Kind == ColecoCartridgeKind.XIn1)
            {
                byte data = Peek(offset);
                _gameOffset = MaximumSize * (offset - SelectStart) % _rom.Length;
                return data;
            }

            if (IsBanked) { _bank = offset & (_banks - 1); }
        }

        return Peek(offset);
    }

    /// <summary>
    ///  Reads the cartridge without switching banks.
    /// </summary>
    /// <param name="offset">The offset from <c>$8000</c>, 0 to <c>$7FFF</c>.</param>
    /// <returns>The byte, or <c>$FF</c> past the image's end.</returns>
    public byte Peek(int offset)
    {
        int index = Kind switch
        {
            ColecoCartridgeKind.XIn1 => _gameOffset + offset,
            ColecoCartridgeKind.MegaCart when IsBanked => offset < BankSize
                ? ((_banks - 1) * BankSize) + offset
                : (_bank * BankSize) + offset - BankSize,
            _ => offset
        };

        return (uint)index < (uint)_rom.Length ? _rom[index] : (byte)0xFF;
    }

    /// <summary>
    ///  Copies the image.
    /// </summary>
    /// <returns>The ROM's bytes from its start.</returns>
    public byte[] ToArray() => [.. _rom];

    /// <summary>
    ///  Selects the board's bank at reset: bank 0 on a MegaCart, the last game on an X-in-1.
    /// </summary>
    public void Reset()
    {
        _bank = 0;
        _gameOffset = Kind == ColecoCartridgeKind.XIn1 ? _rom.Length - MaximumSize : 0;
    }

    private static ArgumentException TooLarge(int size) =>
        new($"A cartridge image is 1 byte to 2048K, not {size} bytes.", "image");

    private static string ImageName(ColecoCartridgeKind kind) => kind switch
    {
        ColecoCartridgeKind.MegaCart => "A MegaCart's image",
        ColecoCartridgeKind.XIn1 => "An X-in-1's image",
        _ => "The image of a cartridge without bank switching"
    };
}
