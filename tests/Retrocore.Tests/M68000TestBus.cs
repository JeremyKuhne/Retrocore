// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  Flat, big-endian RAM on the 68000's signalled bus that records every cycle, for tests that check or compare a
///  68000's bus traffic. Every cycle is acknowledged with no wait unless <see cref="Respond"/> says otherwise. A cycle
///  at an odd address throws, since the 68000 has no A0.
/// </summary>
/// <param name="size">
///  The bytes of memory, a power of two; addresses past it mirror, as partly decoded RAM does.
/// </param>
internal sealed class M68000TestBus(int size = M68000TestBus.AddressSpace) : ISignaledBus<uint, ushort, M68000BusAccess>
{
    /// <summary>
    ///  The 68000's 16 MB address space.
    /// </summary>
    public const int AddressSpace = 1 << 24;

    private readonly uint _mask = BitOperations.IsPow2(size) ? (uint)size - 1
        : throw new ArgumentOutOfRangeException(nameof(size), size, "The size must be a power of two.");

    /// <summary>
    ///  Gets the memory, one byte per address, the even byte of each word first.
    /// </summary>
    public byte[] Memory { get; } = new byte[size];

    /// <summary>
    ///  Gets the cycles performed, in order.
    /// </summary>
    public List<(uint Address, M68000BusAccess Access, ushort Value, BusOperation Operation, BusResponse Response)> Cycles
    {
        get;
    } = [];

    /// <summary>
    ///  Gets or sets how the bus ends a cycle, from its address, sideband and operation; null to acknowledge every
    ///  cycle with no wait. A cycle that ends in a bus error reads nothing and writes nothing.
    /// </summary>
    public Func<uint, M68000BusAccess, BusOperation, BusResponse>? Respond { get; set; }

    /// <inheritdoc/>
    public BusResponse Read(uint address, M68000BusAccess access, out ushort value)
    {
        BusResponse response = Begin(address, access, BusOperation.Read);
        value = response.Ending == BusEnding.BusError
            ? (ushort)0
            : (ushort)((Memory[address & _mask] << 8) | Memory[(address + 1) & _mask]);

        Cycles.Add((address, access, value, BusOperation.Read, response));
        return response;
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, M68000BusAccess access, ushort value)
    {
        BusResponse response = Begin(address, access, BusOperation.Write);
        if (response.Ending != BusEnding.BusError)
        {
            if ((access.Strobes & M68000DataStrobes.Upper) != 0) { Memory[address & _mask] = (byte)(value >> 8); }
            if ((access.Strobes & M68000DataStrobes.Lower) != 0) { Memory[(address + 1) & _mask] = (byte)value; }
        }

        Cycles.Add((address, access, value, BusOperation.Write, response));
        return response;
    }

    /// <summary>
    ///  Writes big-endian words into memory, for loading a program.
    /// </summary>
    /// <param name="address">The address of the first word, even.</param>
    /// <param name="words">The words.</param>
    /// <exception cref="ArgumentException"><paramref name="address"/> is odd.</exception>
    public void Load(uint address, params ReadOnlySpan<ushort> words)
    {
        if ((address & 1) != 0) { throw new ArgumentException("Words start at even addresses.", nameof(address)); }
        foreach (ushort word in words)
        {
            Memory[address & _mask] = (byte)(word >> 8);
            Memory[(address + 1) & _mask] = (byte)word;
            address += 2;
        }
    }

    private BusResponse Begin(uint address, M68000BusAccess access, BusOperation operation)
    {
        // The 68000 has no A0: a byte's half of the bus is in its strobe.
        if ((address & 1) != 0)
        {
            throw new ArgumentException($"The bus address ${address:X6} is odd; the 68000 has no A0.", nameof(address));
        }

        return Respond?.Invoke(address, access, operation) ?? BusResponse.Acknowledged;
    }
}
