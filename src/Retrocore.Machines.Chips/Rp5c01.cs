// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Ricoh RP5C01 real-time clock, the MSX2's: the counters, a bank with the alarm, and two banks of memory, 26 digits
///  of 4 bits, that the clock's battery keeps.
/// </summary>
/// <remarks>
///  <para>
///   Written from the <i>MSX2 Technical Handbook</i>, chapter 5 section 6. Its first two banks are the
///   RP5C15's, of Ricoh's data sheet, without that chip's clock output and adjust bit. The test register, which feeds a fast
///   clock to the counters, isn't modelled.
///  </para>
/// </remarks>
public sealed class Rp5c01 : RicohClock
{
    /// <summary>
    ///  The size of the memory, a digit in each byte's low four bits.
    /// </summary>
    public const int MemorySize = 26;

    private readonly byte[] _memory = new byte[MemorySize];

    /// <summary>
    ///  Creates the clock, running from midnight, January 1, of year 0, with its memory cleared.
    /// </summary>
    public Rp5c01()
        : base([0x0, 0x0, 0xF, 0x7, 0xF, 0x3, 0x7, 0xF, 0x3, 0x0, 0x1, 0x3, 0x0], modeBits: 0xF)
    {
    }

    /// <summary>
    ///  Gets the memory: bank 2's 13 digits, then bank 3's.
    /// </summary>
    public ReadOnlySpan<byte> Memory => _memory;

    /// <summary>
    ///  Loads the memory, as the battery kept it.
    /// </summary>
    /// <param name="digits">The 26 digits, of which the low four bits count.</param>
    /// <exception cref="ArgumentException">There aren't 26.</exception>
    public void LoadMemory(ReadOnlySpan<byte> digits)
    {
        if (digits.Length != MemorySize)
        {
            throw new ArgumentException($"The clock's memory is {MemorySize} digits, not {digits.Length}.", nameof(digits));
        }

        for (int index = 0; index < MemorySize; index++) { _memory[index] = (byte)(digits[index] & 0xF); }
    }

    /// <inheritdoc/>
    private protected override Span<byte> Bank(int bank) =>
        bank < 2 ? base.Bank(bank) : _memory.AsSpan((bank - 2) * 13, 13);

    /// <inheritdoc/>
    private protected override void WriteBank(int bank, int register, byte value)
    {
        if (bank < 2) { base.WriteBank(bank, register, value); }
        else { Bank(bank)[register] = (byte)(value & 0xF); }
    }
}
