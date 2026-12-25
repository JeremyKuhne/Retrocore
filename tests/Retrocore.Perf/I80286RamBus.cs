// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;

namespace Retrocore.Perf;

/// <summary>
///  A megabyte of RAM, repeated, and idle ports for 80286 throughput measurements.
/// </summary>
/// <param name="memory">The 1 MiB backing store.</param>
internal readonly struct I80286RamBus(byte[] memory) : ISignaledBus<uint, ushort, I80286BusAccess>
{
    private const uint AddressMask = 0xF_FFFF;

    /// <inheritdoc/>
    public BusResponse Read(uint address, I80286BusAccess access, out ushort value)
    {
        address &= AddressMask;
        value = access.IsPort ? (ushort)0xFFFF : memory[address];
        if (access.IsWord && !access.IsPort) { value |= (ushort)(memory[address + 1] << 8); }
        return BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, I80286BusAccess access, ushort value)
    {
        if (!access.IsPort)
        {
            address &= AddressMask;
            memory[address] = (byte)value;
            if (access.IsWord) { memory[address + 1] = (byte)(value >> 8); }
        }

        return BusResponse.Acknowledged;
    }
}
