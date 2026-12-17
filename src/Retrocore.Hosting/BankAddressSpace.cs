// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A <see cref="DebugMemoryBank"/> as an address space: the storage's bytes at the CPU addresses they answer at when
///  mapped.
/// </summary>
/// <param name="Bank">The bank.</param>
internal sealed record BankAddressSpace(DebugMemoryBank Bank) : IAddressSpace
{
    /// <inheritdoc/>
    public string Name => Bank.Name;

    /// <inheritdoc/>
    public string Label => Bank.Label;

    /// <inheritdoc/>
    public int UnitBits => 8;

    /// <inheritdoc/>
    public int AddressBits => 16;

    /// <inheritdoc/>
    public uint? Read(uint address) => Holds(address) ? Bank.Peek((ushort)address) : null;

    /// <inheritdoc/>
    public bool Write(uint address, uint value) =>
        Holds(address)
            && value <= byte.MaxValue
            && Bank.Writable((ushort)address)
            && Bank.Poke is { } poke
            && poke((ushort)address, (byte)value);

    // Whether the bank has a byte at an address: within its ranges, as some banks' readers index storage without
    // checking.
    private bool Holds(uint address) => address <= ushort.MaxValue && Bank.AreaOf((ushort)address) is not null;
}
