// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.M68030;

namespace Retrocore.Perf;

/// <summary>
///  A megabyte of 32-bit RAM, repeated, at a Macintosh SE/30's four clocks an access, for 68030 measurements.
/// </summary>
/// <param name="memory">The 1 MiB backing store.</param>
internal readonly struct M68030RamBus(byte[] memory) : IM68030Bus
{
    private const uint AddressMask = 0xF_FFFF;

    /// <inheritdoc/>
    public M68030BusResponse Read(uint address, M68030BusAccess access, out uint value)
    {
        value = BinaryPrimitives.ReadUInt32BigEndian(memory.AsSpan((int)(address & AddressMask & ~3u)));
        return new(waitClocks: 2);
    }

    /// <inheritdoc/>
    public M68030BusResponse Write(uint address, M68030BusAccess access, uint value)
    {
        address &= AddressMask;
        if (access.Size == 4 && (address & 3) == 0)
        {
            BinaryPrimitives.WriteUInt32BigEndian(memory.AsSpan((int)address), value);
            return new(waitClocks: 2);
        }

        int lane = (int)address & 3;
        int bytes = Math.Min(access.Size, 4 - lane);
        for (int index = 0; index < bytes; index++)
        {
            memory[(int)address + index] = (byte)(value >> (24 - ((lane + index) * 8)));
        }

        return new(waitClocks: 2);
    }
}
