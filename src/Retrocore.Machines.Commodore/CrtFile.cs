// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.Commodore;

/// <summary>
///  A VICE <c>.crt</c> cartridge file of the 64's or the 128's, whose signature says which.
/// </summary>
/// <remarks>
///  <para>
///   The VICE manual's "The CRT cartridge image format": a header (its length at <c>$10</c>, the hardware type at
///   <c>$16</c>, EXROM and GAME at <c>$18</c> and <c>$19</c>, the name at <c>$20</c>), then CHIP packets: their length
///   at 4, the chip's type at 8 (0 ROM, 1 RAM, 2 flash, 3 EEPROM), its bank at 10, its load address at 12 and its size
///   at 14, then the bytes; all big-endian.
///  </para>
/// </remarks>
internal sealed class CrtFile
{
    private CrtFile(int hardware, bool exrom, bool game, string name, IReadOnlyList<CrtChip> chips)
    {
        Hardware = hardware;
        ExRom = exrom;
        Game = game;
        Name = name;
        Chips = chips;
    }

    /// <summary>
    ///  Gets the signature that starts a CHIP packet.
    /// </summary>
    public static ReadOnlySpan<byte> ChipSignature => "CHIP"u8;

    /// <summary>
    ///  Gets the hardware type, from the list of the machine the signature names.
    /// </summary>
    public int Hardware { get; }

    /// <summary>
    ///  Gets the EXROM line's level; only the 64's cartridges drive it.
    /// </summary>
    public bool ExRom { get; }

    /// <summary>
    ///  Gets the GAME line's level; only the 64's cartridges drive it.
    /// </summary>
    public bool Game { get; }

    /// <summary>
    ///  Gets the cartridge's name.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the ROM and flash chips, in the file's order. A flash chip's bytes are its contents at power-on, read here
    ///  as ROM.
    /// </summary>
    public IReadOnlyList<CrtChip> Chips { get; }

    /// <summary>
    ///  Reads a file past its signature, which the caller has checked.
    /// </summary>
    /// <param name="data">The file.</param>
    /// <param name="machine">The machine's name, for a refusal.</param>
    /// <param name="runs">Whether the machine runs a hardware type.</param>
    /// <returns>The cartridge's header and chips.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file is cut short, its hardware is not one the machine runs, or a chip is neither ROM nor flash.
    /// </exception>
    public static CrtFile Read(ReadOnlySpan<byte> data, string machine, Func<int, bool> runs)
    {
        if (data.Length < 0x40)
        {
            throw new InvalidDataException("The .crt file ends inside its header.");
        }

        int hardware = BinaryPrimitives.ReadUInt16BigEndian(data[0x16..]);
        if (!runs(hardware))
        {
            throw new InvalidDataException($"The .crt file is hardware type {hardware}, which the {machine} does not run.");
        }

        // Some files give the header as $20 bytes long, though it is $40, as other readers allow; a length read as
        // negative is taken as $40 too.
        int headerLength = Math.Max(BinaryPrimitives.ReadInt32BigEndian(data[0x10..]), 0x40);
        if (headerLength > data.Length)
        {
            throw new InvalidDataException("The .crt file's header length is wrong.");
        }

        List<CrtChip> chips = [];
        int offset = headerLength;
        while (offset < data.Length)
        {
            if (data.Length - offset < 0x10 || !data[offset..].StartsWith(ChipSignature))
            {
                throw new InvalidDataException($"The .crt file has no CHIP packet at {offset}.");
            }

            int length = BinaryPrimitives.ReadInt32BigEndian(data[(offset + 4)..]);
            ushort chipType = BinaryPrimitives.ReadUInt16BigEndian(data[(offset + 8)..]);
            int bank = BinaryPrimitives.ReadUInt16BigEndian(data[(offset + 10)..]);
            int address = BinaryPrimitives.ReadUInt16BigEndian(data[(offset + 12)..]);
            int size = BinaryPrimitives.ReadUInt16BigEndian(data[(offset + 14)..]);
            if (length < 0x10 + size || length > data.Length - offset)
            {
                throw new InvalidDataException($"The .crt file's CHIP packet at {offset} runs past its end.");
            }

            if (chipType == 1)
            {
                throw new InvalidDataException("The .crt file has RAM, which no cartridge type here has.");
            }

            if (chipType > 2)
            {
                throw new InvalidDataException($"The .crt file has a chip of type {chipType}, which is no ROM.");
            }

            chips.Add(new(bank, address, data.Slice(offset + 0x10, size).ToArray()));
            offset += length;
        }

        return new(
            hardware,
            data[0x18] != 0,
            data[0x19] != 0,
            System.Text.Encoding.ASCII.GetString(data.Slice(0x20, 0x20)).TrimEnd('\0', ' '),
            chips);
    }

    /// <summary>
    ///  Fills a bank with a chip, which shows again through the rest of it when it is smaller.
    /// </summary>
    /// <param name="chip">The chip's bytes.</param>
    /// <param name="bankSize">The bank's size.</param>
    /// <returns>The bank.</returns>
    /// <exception cref="InvalidDataException">The chip's size does not divide the bank's.</exception>
    public static byte[] Mirror(byte[] chip, int bankSize)
    {
        if (chip.Length == bankSize)
        {
            return chip;
        }

        if (chip.Length == 0 || bankSize % chip.Length != 0)
        {
            throw new InvalidDataException($"A {chip.Length}-byte chip does not divide a bank of {bankSize / 1024}K.");
        }

        byte[] bank = new byte[bankSize];
        for (int offset = 0; offset < bankSize; offset += chip.Length)
        {
            chip.CopyTo(bank, offset);
        }

        return bank;
    }
}
