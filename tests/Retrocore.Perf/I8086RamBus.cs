// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;

namespace Retrocore.Perf;

/// <summary>
///  A megabyte of RAM and idle ports for 8086 throughput measurements.
/// </summary>
/// <param name="memory">The 1 MiB backing store.</param>
internal readonly struct I8086RamBus(byte[] memory) : ISignaledBus<uint, ushort, I8086BusAccess>
{
    /// <inheritdoc/>
    public BusResponse Read(uint address, I8086BusAccess access, out ushort value)
    {
        value = access.IsPort ? (ushort)0xFFFF : memory[address];
        if (access.IsWord && !access.IsPort) { value |= (ushort)(memory[address + 1] << 8); }
        return BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, I8086BusAccess access, ushort value)
    {
        if (!access.IsPort)
        {
            memory[address] = (byte)value;
            if (access.IsWord) { memory[address + 1] = (byte)(value >> 8); }
        }

        return BusResponse.Acknowledged;
    }
}
