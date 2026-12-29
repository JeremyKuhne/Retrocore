// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;
using Retrocore.Cpu.I8086;

namespace Retrocore.Tests;

/// <summary>
///  A megabyte whose bytes come from a seed until they are written. Fetches see a program and then <c>NOP</c>s, and
///  each interrupt vector names a handler of its own.
/// </summary>
/// <param name="seed">What the bytes come from.</param>
/// <param name="program">The program.</param>
/// <param name="registers">The registers, whose CS and IP say where the program is.</param>
internal sealed class RealModeMemory(int seed, List<byte> program, I8086Registers registers)
    : ISignaledBus<uint, ushort, I80286BusAccess>, ISignaledBus<uint, ushort, I8086BusAccess>
{
    /// <summary>
    ///  The segment of every interrupt vector.
    /// </summary>
    public const ushort HandlerSegment = 0x5000;

    private readonly uint _start = Physical(registers.CS, registers.IP);

    /// <summary>
    ///  Gets the bytes written, the ports' above the megabyte.
    /// </summary>
    public Dictionary<uint, byte> Written { get; } = [];

    /// <summary>
    ///  Gets the bytes that differ from what was there. The 80286 doesn't write the result of a shift by zero.
    /// </summary>
    public IEnumerable<(uint Address, byte Value)> Changes =>
        Written.Where(item => item.Value != Original(item.Key)).Select(item => (item.Key, item.Value)).Order();

    /// <summary>
    ///  Gets the address of an offset in a segment.
    /// </summary>
    /// <param name="segment">The segment register.</param>
    /// <param name="offset">The offset.</param>
    /// <returns>The address, in the first megabyte.</returns>
    public static uint Physical(ushort segment, ushort offset) => ((uint)segment * 16 + offset) & 0xF_FFFF;

    /// <inheritdoc/>
    public BusResponse Read(uint address, I80286BusAccess access, out ushort value)
    {
        value = Read(address, access.IsWord, access.IsPort, access.Cycle == I80286BusCycle.Fetch);
        return BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, I80286BusAccess access, ushort value) =>
        Write(address, access.IsWord, access.IsPort, value);

    /// <inheritdoc/>
    public BusResponse Read(uint address, I8086BusAccess access, out ushort value)
    {
        value = Read(address, access.IsWord, access.IsPort, access.Cycle == I8086BusCycle.Fetch);
        return BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, I8086BusAccess access, ushort value) =>
        Write(address, access.IsWord, access.IsPort, value);

    private ushort Read(uint address, bool word, bool port, bool fetch)
    {
        int value = Read(address, port, fetch);
        return (ushort)(word ? value | Read(address + 1, port, fetch) << 8 : value);
    }

    private byte Read(uint address, bool port, bool fetch)
    {
        address = port ? address | 0x100_0000 : address & 0xF_FFFF;
        if (fetch)
        {
            long index = (long)address - _start;
            return index >= 0 && index < program.Count ? program[(int)index] : (byte)0x90;
        }

        return Written.TryGetValue(address, out byte value) ? value : Original(address);
    }

    private byte Original(uint address)
    {
        if (address >= 0x400) { return (byte)(((uint)seed ^ address) * 0x9E37_79B1u >> 13); }
        int vector = (int)(address >> 2) * 16;
        return (address & 3) switch
        {
            0 => (byte)vector,
            1 => (byte)(vector >> 8),
            2 => unchecked((byte)HandlerSegment),
            _ => HandlerSegment >> 8
        };
    }

    private BusResponse Write(uint address, bool word, bool port, ushort value)
    {
        Written[port ? address | 0x100_0000 : address & 0xF_FFFF] = (byte)value;
        if (word) { Written[port ? address + 1 | 0x100_0000 : address + 1 & 0xF_FFFF] = (byte)(value >> 8); }
        return BusResponse.Acknowledged;
    }
}
