// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C64;
using System.Numerics;

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  A 128 cartridge: the external function ROM, which the MMU's configuration register maps in C128 mode at
///  <c>$8000-$BFFF</c> (the expansion port's ROML) and <c>$C000-$FFFF</c> (its ROMH).
/// </summary>
/// <remarks>
///  <para>
///   The <em>Commodore 128 Programmer's Reference Guide</em> gives ROML and ROMH as the external ROM's selects for the
///   two 16K spaces (chapter 16, the expansion bus's pins), and the header the kernal looks for at the start of each
///   (chapter 13, "Auto starting a ROM application cartridge"): a cold start, a warm start, an identifier (1 starts the
///   cartridge at reset) and <c>CBM</c> at offsets 7 to 9. Such a cartridge leaves GAME and EXROM high, as the kernal enters C64 mode when
///   either is low; a 64's is <see cref="C64Cartridge"/>.
///  </para>
///  <para>
///   The VICE manual's "C128 Cartridge Specifics" gives the kinds of hardware and that a ROM smaller than its 16K space
///   shows again through the rest of it. A space with no ROM reads as the open bus. Two of its kinds are refused: the
///   manual does not give the Comal 80's bank register's bits, and the GMod2's EEPROM is not built.
///  </para>
/// </remarks>
internal sealed class C128Cartridge
{
    private const int BankSize = 0x4000;
    private const int RamWindow = 0x80;
    private static ReadOnlySpan<byte> CrtSignature => "C128 CARTRIDGE  "u8;

    // The header's "CBM" and where it is.
    private const int HeaderNameOffset = 7;
    private static ReadOnlySpan<byte> HeaderName => "CBM"u8;

    private readonly byte[]?[] _low;
    private readonly byte[]? _high;

    // A Partner 128's RAM; empty in the others.
    private readonly byte[] _ram;
    private int _bank;
    private int _ramBlock;

    private C128Cartridge(C128CartridgeType type, byte[]?[] low, byte[]? high, string name)
    {
        Type = type;
        Name = name;
        _low = low;
        _high = high;
        _ram = type == C128CartridgeType.Partner ? new byte[0x2000] : [];
    }

    /// <summary>
    ///  Gets the cartridge's hardware.
    /// </summary>
    public C128CartridgeType Type { get; }

    /// <summary>
    ///  Gets the cartridge's name, empty when it has none.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the bank at <c>$8000</c>.
    /// </summary>
    public int Bank => _bank;

    /// <summary>
    ///  Gets whether a cartridge's file is for C128 mode, rather than a 64's: a <c>.crt</c> signed for the 128, a raw
    ///  32K, which no plain 64 cartridge is, or a raw 8K or 16K with the 128's header.
    /// </summary>
    /// <param name="data">The file.</param>
    /// <returns>Whether it is a 128 cartridge.</returns>
    public static bool IsCartridge(ReadOnlySpan<byte> data) => IsCrt(data)
        || data.Length == 2 * BankSize
        || (data.Length is BankSize or (BankSize / 2) && data[HeaderNameOffset..].StartsWith(HeaderName));

    /// <summary>
    ///  Gets whether a file is a <c>.crt</c> signed for the 128.
    /// </summary>
    /// <param name="data">The file.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsCrt(ReadOnlySpan<byte> data) => data.StartsWith(CrtSignature);

    /// <summary>
    ///  Reads a cartridge: a <c>.crt</c>, or a raw ROM of 8K or 16K at <c>$8000</c>, or 32K whose second half is at
    ///  <c>$C000</c>.
    /// </summary>
    /// <param name="data">The file.</param>
    /// <param name="name">The name to give a raw ROM.</param>
    /// <returns>The cartridge.</returns>
    /// <exception cref="InvalidDataException">The file is no 128 cartridge the machine runs.</exception>
    public static C128Cartridge Load(byte[] data, string name = "")
    {
        ArgumentNullException.ThrowIfNull(data);
        if (data.AsSpan().StartsWith(CrtSignature))
        {
            return ReadCrt(data);
        }

        return data.Length switch
        {
            BankSize / 2 or BankSize => new(C128CartridgeType.Normal, [CrtFile.Mirror(data, BankSize)], high: null, name),
            2 * BankSize => new(C128CartridgeType.Normal, [data[..BankSize]], data[BankSize..], name),
            _ => throw new InvalidDataException($"A raw 128 cartridge is 8K, 16K or 32K; this one is {data.Length} bytes.")
        };
    }

    /// <summary>
    ///  Resets what the expansion port's RESET line resets: the bank and the RAM's window. The RAM keeps its bytes.
    /// </summary>
    public void Reset()
    {
        _bank = 0;
        _ramBlock = 0;
    }

    /// <summary>
    ///  Reads the function ROM.
    /// </summary>
    /// <param name="address">The address, from <c>$8000</c>.</param>
    /// <returns>The byte, or null where the cartridge has no ROM.</returns>
    public byte? Read(int address) =>
        (address < 0xC000 ? Low() : _high) is { } rom ? rom[address & (BankSize - 1)] : null;

    /// <summary>
    ///  Reads I/O 1 or I/O 2.
    /// </summary>
    /// <param name="address">The address, <c>$DE00-$DFFF</c>.</param>
    /// <returns>The byte, or null where nothing answers.</returns>
    public byte? ReadIo(int address) => Type switch
    {
        C128CartridgeType.WarpSpeed => Read(0x9E00 | (address & 0x1FF)),
        C128CartridgeType.Partner when address < 0xDE80 => _ram[(_ramBlock * RamWindow) | (address & (RamWindow - 1))],
        C128CartridgeType.Partner when address < 0xDF00 => Read(0x9E00 | (address & 0xFF)),
        _ => null
    };

    /// <summary>
    ///  Writes I/O 1 or I/O 2.
    /// </summary>
    /// <param name="address">The address, <c>$DE00-$DFFF</c>.</param>
    /// <param name="value">The byte.</param>
    public void WriteIo(int address, byte value)
    {
        switch (Type)
        {
            case C128CartridgeType.MagicDesk when address == 0xDE00:
                _bank = value & 0x3F;
                break;
            case C128CartridgeType.Partner when address < 0xDE80:
                _ram[(_ramBlock * RamWindow) | (address & (RamWindow - 1))] = value;
                break;
            case C128CartridgeType.Partner when address == 0xDE80:
                _ramBlock = value & 0x3F;
                break;
        }
    }

    // The bank at $8000. A bank number's lines past the cartridge's go nowhere, so it wraps at the next power of two of
    // its banks; a bank a dump leaves out, inside that, reads as the open bus.
    private byte[]? Low()
    {
        if (_low.Length == 0)
        {
            return null;
        }

        int index = _bank & ((int)BitOperations.RoundUpToPowerOf2((uint)_low.Length) - 1);
        return index < _low.Length ? _low[index] : null;
    }

    private static C128Cartridge ReadCrt(ReadOnlySpan<byte> data)
    {
        CrtFile file = CrtFile.Read(data, "128", hardware => Enum.IsDefined((C128CartridgeType)hardware));
        C128CartridgeType type = (C128CartridgeType)file.Hardware;
        List<byte[]?> low = [];
        byte[]? high = null;
        foreach (IGrouping<(int Bank, bool High), CrtChip> space in file.Chips.GroupBy(
            chip => (chip.Bank, chip.Address >= 0xC000)))
        {
            (int bank, bool isHigh) = space.Key;
            int start = isHigh ? 0xC000 : 0x8000;
            CrtChip[] chips = [.. space];
            if (bank > (type == C128CartridgeType.MagicDesk ? 0x3F : 0) || (isHigh && type != C128CartridgeType.Normal))
            {
                throw new InvalidDataException(
                    $"The .crt file has a chip in bank {bank} at ${chips[0].Address:X4}, which its hardware does not have.");
            }

            // A 32K chip fills both spaces.
            if (chips is [{ Address: 0x8000, Bytes.Length: 2 * BankSize } whole] && type == C128CartridgeType.Normal)
            {
                Put(low, bank, whole.Bytes[..BankSize]);
                high = whole.Bytes[BankSize..];
                continue;
            }

            byte[] rom;
            if (chips is [{ } only] && only.Address == start)
            {
                rom = CrtFile.Mirror(only.Bytes, BankSize);
            }
            else
            {
                rom = new byte[BankSize];
                rom.AsSpan().Fill(0xFF);
                foreach (CrtChip chip in chips)
                {
                    if (chip.Address < start || chip.Address + chip.Bytes.Length > start + BankSize)
                    {
                        throw new InvalidDataException(
                            $"The .crt file has a {chip.Bytes.Length}-byte chip at ${chip.Address:X4}, where no function ROM goes.");
                    }

                    chip.Bytes.CopyTo(rom, chip.Address - start);
                }
            }

            if (isHigh)
            {
                high = rom;
            }
            else
            {
                Put(low, bank, rom);
            }
        }

        if (high is null && low.Count == 0)
        {
            throw new InvalidDataException("The cartridge has no ROM.");
        }

        return new(type, [.. low], high, file.Name);

        static void Put(List<byte[]?> banks, int bank, byte[] bytes)
        {
            while (banks.Count <= bank)
            {
                banks.Add(item: null);
            }

            banks[bank] = bytes;
        }
    }
}
