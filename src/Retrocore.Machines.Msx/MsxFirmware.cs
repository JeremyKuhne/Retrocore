// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  The FS-A1WX's or FS-A1ST's own programs in its slot 3-3: 2 or 4 MB of ROM, with the word processor and its
///  dictionary, and 16K of RAM that a battery keeps, shown in six banks of 8K from <c>$0000</c> to <c>$BFFF</c>.
/// </summary>
/// <remarks>
///  <para>
///   The gate array does the switching, and no document in hand describes it. The addresses are the ones the ROM's
///   programs use: writing <c>$6000</c>, <c>$6400</c>, <c>$6800</c>, <c>$6C00</c>, <c>$7000</c> and <c>$7800</c> sets the
///   bank at <c>$0000</c>, <c>$2000</c>, <c>$4000</c>, <c>$6000</c>, <c>$8000</c> and <c>$A000</c>; and while bit 2 of the
///   byte written at <c>$7FF9</c> is 1, <c>$7FF0</c> to <c>$7FF5</c> read the banks back. That the RAM is banks
///   <c>$80</c> to <c>$83</c>, the same 16K twice, and takes no write in <c>$4000</c>-<c>$7FFF</c>, is from MAME's
///   <c>panasonic08.cpp</c> (BSD-3-Clause, Wilbert Pol).
///  </para>
///  <para>
///   The FS-A1ST's system IC has the same, by its ROM's programs, and a ninth bit for each bank, the bank's own bit
///   of the byte at <c>$7FF8</c>, from bit 0 for <c>$0000</c>, while bit 4 of the one at <c>$7FF9</c> is 1. The 4 MB
///   are the banks' space more than chips: the upper half of the ROM's image is empty. That its RAM is only banks
///   <c>$80</c> and <c>$81</c>, and takes writes wherever it is shown, is from MAME's <c>panasonic08r.cpp</c>
///   (BSD-3-Clause, Wilbert Pol), which also has the main RAM from bank <c>$180</c> up; that isn't modeled.
///  </para>
/// </remarks>
public sealed class MsxFirmware
{
    /// <summary>
    ///  The size of the FS-A1WX's ROM.
    /// </summary>
    public const int RomSize = 0x20_0000;

    /// <summary>
    ///  The size of the FS-A1ST's ROM, which has all its others but the Kanji ROM in it.
    /// </summary>
    public const int StRomSize = 0x40_0000;

    /// <summary>
    ///  The size of the RAM that a battery keeps.
    /// </summary>
    public const int RamSize = 0x4000;

    private const int BankSize = 0x2000;
    private const int FirstRamBank = 0x80;
    private const int LastRamBank = 0x83;
    private const int LastStRamBank = 0x81;
    private const ushort ControlRegister = 0x7FF9;
    private const byte ReadBanks = 0x04;
    private const ushort HighBitsRegister = 0x7FF8;
    private const byte UseHighBits = 0x10;

    private readonly byte[] _rom;
    private readonly byte[] _ram = new byte[RamSize];
    private readonly byte[] _banks = new byte[6];
    private byte _control;
    private byte _highBits;

    /// <summary>
    ///  Creates the firmware with its RAM all <c>$FF</c>, as before its first use.
    /// </summary>
    /// <param name="rom">The ROM, 2 or 4 MB.</param>
    /// <exception cref="ArgumentException">The ROM is neither.</exception>
    public MsxFirmware(ReadOnlySpan<byte> rom)
    {
        if (rom.Length is not (RomSize or StRomSize))
        {
            throw new ArgumentException($"The firmware is 2 MB, or 4 MB, not {rom.Length} bytes.", nameof(rom));
        }

        _rom = rom.ToArray();

        // A new RAM holds anything. It must not be all zeros: the word processor takes the sum of its learned words' $13FF
        // bytes for the check byte before them, so zeros pass for a used dictionary, and its search never ends.
        _ram.AsSpan().Fill(0xFF);
    }

    /// <summary>
    ///  Gets the RAM that a battery keeps.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the low eight bits of the bank shown at each 8K from <c>$0000</c>.
    /// </summary>
    public ReadOnlySpan<byte> Banks => _banks;

    /// <summary>
    ///  Reads an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte; <c>$FF</c> from <c>$C000</c> up.</returns>
    public byte Read(ushort address)
    {
        int page = address >> 13;
        if (page >= _banks.Length) { return 0xFF; }
        if ((_control & ReadBanks) != 0 && (address & 0xFFF8) == 0x7FF0)
        {
            int register = address & 7;
            return register < _banks.Length ? _banks[register] : (byte)0;
        }

        if (address == HighBitsRegister && HasHighBits) { return _highBits; }
        int bank = Bank(page);
        int offset = address & (BankSize - 1);
        return IsRam(bank) ? _ram[RamOffset(bank, offset)] : _rom[(bank * BankSize) + offset];
    }

    /// <summary>
    ///  Writes an address: a bank's register, or the RAM where it is shown.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    public void Write(ushort address, byte value)
    {
        switch (address)
        {
            case 0x6000:
                _banks[0] = value;
                return;
            case 0x6400:
                _banks[1] = value;
                return;
            case 0x6800:
                _banks[2] = value;
                return;
            case 0x6C00:
                _banks[3] = value;
                return;
            case 0x7000:
                _banks[4] = value;
                return;
            case 0x7800:
                _banks[5] = value;
                return;
            case 0x7400 or 0x7C00 when HasHighBits:
                // By panasonic08r.cpp, the banks at $C000 and $E000, which aren't modeled.
                return;
            case ControlRegister:
                _control = value;
                return;
            case HighBitsRegister:
                _highBits = value;
                return;
        }

        if (address >= 0xC000 || (address is >= 0x4000 and < 0x8000 && !HasHighBits)) { return; }
        int bank = Bank(address >> 13);
        if (IsRam(bank)) { _ram[RamOffset(bank, address & (BankSize - 1))] = value; }
    }

    /// <summary>
    ///  Shows bank 0 everywhere, as a reset does; the RAM keeps what it holds.
    /// </summary>
    internal void Reset()
    {
        Array.Clear(_banks);
        _control = 0;
        _highBits = 0;
    }

    private bool HasHighBits => _rom.Length == StRomSize;

    private int Bank(int page) =>
        _banks[page] | (HasHighBits && (_control & UseHighBits) != 0 && (_highBits & (1 << page)) != 0 ? 0x100 : 0);

    private bool IsRam(int bank) => bank >= FirstRamBank && bank <= (HasHighBits ? LastStRamBank : LastRamBank);

    private static int RamOffset(int bank, int offset) => ((bank & 1) * BankSize) + offset;
}
