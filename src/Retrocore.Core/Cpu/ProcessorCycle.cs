// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu;

/// <summary>
///  Describes a completed CPU clock cycle without allocating a trace object.
/// </summary>
/// <remarks>
///  <para>
///   It stays 16 bytes, so traces that keep one per cycle stay dense.
///  </para>
///  <para>
///   Use <see cref="Operation"/> to identify a memory or I/O access. A clock can drive an address without moving
///   anything, as a W65C816S internal cycle does; it reports <see cref="BusOperation.None"/> with the raw address kept
///   for tracing. A CPU's own sideband, such as the W65C816S's VDA, VPA, VPB and MLB, stays with that CPU.
///  </para>
/// </remarks>
public readonly struct ProcessorCycle
{
    private const byte OpcodeFetchFlag = 1;
    private const byte StalledFlag = 2;
    private const byte WordFlag = 4;

    /// <summary>
    ///  Gets the one-based cycle number since construction or state restoration.
    /// </summary>
    public ulong Number { get; init; }

    // Keep these fields in order after Number so the entire trace fits in 16 bytes.
    private readonly uint _address;
    private readonly ushort _value;
    private readonly BusOperation _operation;
    private readonly byte _flags;

    /// <summary>
    ///  Gets the reported bus address. It can be a raw pin value rather than a memory location, as on an
    ///  unqualified W65C816S cycle or a Z80 refresh.
    /// </summary>
    public uint Address { get => _address; init => _address = value; }

    /// <summary>
    ///  Gets the reported data bus value. Use <see cref="Operation"/> to tell whether a transfer took place.
    /// </summary>
    public ushort Value { get => _value; init => _value = value; }

    /// <summary>
    ///  Gets the bus operation.
    /// </summary>
    public BusOperation Operation { get => _operation; init => _operation = value; }

    /// <summary>
    ///  Gets whether this read fetched an instruction opcode.
    /// </summary>
    public bool IsOpcodeFetch
    {
        get => (_flags & OpcodeFetchFlag) != 0;
        init => _flags = value ? (byte)(_flags | OpcodeFetchFlag) : (byte)(_flags & ~OpcodeFetchFlag);
    }

    /// <summary>
    ///  Gets whether the bus cycle was held by RDY and did not advance CPU execution.
    /// </summary>
    public bool IsStalled
    {
        get => (_flags & StalledFlag) != 0;
        init => _flags = value ? (byte)(_flags | StalledFlag) : (byte)(_flags & ~StalledFlag);
    }

    /// <summary>
    ///  Gets whether the cycle moved a word, the bytes at <see cref="Address"/> and the one after it, high byte first,
    ///  as a 68000's word cycle does; otherwise it moved the one byte at <see cref="Address"/>.
    /// </summary>
    public bool IsWord
    {
        get => (_flags & WordFlag) != 0;
        init => _flags = value ? (byte)(_flags | WordFlag) : (byte)(_flags & ~WordFlag);
    }
}
