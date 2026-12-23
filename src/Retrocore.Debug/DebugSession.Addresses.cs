// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Globalization;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    /// <summary>
    ///  Gets the highest address in a bank, or in the machine CPU's memory: $FFFF for most banks, whose CPU is 16-bit, and
    ///  for a 16-bit CPU, and more for a wider one, such as the 68000's $FFFFFF.
    /// </summary>
    /// <param name="bank">The bank, or null for memory as the CPU maps it.</param>
    /// <returns>The mask of its addresses.</returns>
    private uint AddressMask(DebugMemoryBank? bank) =>
        bank is null ? Target.Processor.InstructionSet.AddressMask : bank.AddressMask;

    /// <summary>
    ///  Checks that a value is an address in a bank, or in the machine CPU's memory.
    /// </summary>
    /// <param name="value">The value, such as an evaluated expression.</param>
    /// <param name="bank">The bank, or null for memory as the CPU maps it.</param>
    /// <returns>The address.</returns>
    /// <exception cref="OverflowException">The value is beyond the CPU's addresses.</exception>
    private uint CheckedAddress(long value, DebugMemoryBank? bank = null)
    {
        uint mask = AddressMask(bank);
        if (value < 0 || value > mask)
        {
            throw new OverflowException($"${value:X} is outside the CPU's addresses, $0-${mask:X}.");
        }

        return (uint)value;
    }

    /// <summary>
    ///  Formats an address in hex with as many digits as the machine CPU's addresses have, four for a 16-bit CPU and
    ///  six for the 68000, or four before a machine launches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The hex digits, without a prefix.</returns>
    private string Hex(long address)
    {
        int digits = _target?.Processor.InstructionSet.Description.AddressDigits ?? 4;
        return address.ToString("X" + digits.ToString(CultureInfo.InvariantCulture), CultureInfo.InvariantCulture);
    }
}
