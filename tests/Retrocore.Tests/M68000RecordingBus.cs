// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  A 24-bit byte memory that records each bus cycle, for the 68000's conformance tests.
/// </summary>
internal sealed class M68000RecordingBus : ISignaledBus<uint, ushort, M68000BusAccess>
{
    /// <summary>
    ///  Gets the memory by byte address.
    /// </summary>
    public Dictionary<uint, byte> Memory { get; } = [];

    /// <summary>
    ///  Gets the cycles since the last clear, with zero clocks; the caller fills them in.
    /// </summary>
    public List<M68000Transaction> Cycles { get; } = [];

    /// <inheritdoc/>
    public BusResponse Read(uint address, M68000BusAccess access, out ushort value)
    {
        address &= 0xFF_FFFE;
        value = (ushort)((Byte(address) << 8) | Byte(address + 1));
        ushort driven = access.Strobes switch
        {
            M68000DataStrobes.Upper => (ushort)(value & 0xFF00),
            M68000DataStrobes.Lower => (ushort)(value & 0x00FF),
            _ => value
        };

        Cycles.Add(new(M68000TransactionKind.Read, 0, (int)access.FunctionCode, address, driven, access.Strobes));
        return BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, M68000BusAccess access, ushort value)
    {
        address &= 0xFF_FFFE;
        if ((access.Strobes & M68000DataStrobes.Upper) != 0) { Memory[address] = (byte)(value >> 8); }
        if ((access.Strobes & M68000DataStrobes.Lower) != 0) { Memory[address + 1] = (byte)value; }
        // The fixtures show a byte only on the half of the data bus its strobe selects.
        ushort driven = access.Strobes switch
        {
            M68000DataStrobes.Upper => (ushort)(value & 0xFF00),
            M68000DataStrobes.Lower => (ushort)(value & 0x00FF),
            _ => value
        };

        Cycles.Add(new(M68000TransactionKind.Write, 0, (int)access.FunctionCode, address, driven, access.Strobes));
        return BusResponse.Acknowledged;
    }

    private byte Byte(uint address) => Memory.TryGetValue(address & 0xFF_FFFF, out byte value) ? value : (byte)0;
}
