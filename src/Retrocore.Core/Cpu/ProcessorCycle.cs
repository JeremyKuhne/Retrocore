// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu;

/// <summary>
///  Describes a completed CPU clock cycle without allocating a trace object.
/// </summary>
/// <remarks>
///  <para>
///   It stays 16 bytes, so traces that keep one per cycle stay dense: the two flags share a byte.
///  </para>
/// </remarks>
public readonly struct ProcessorCycle
{
    private const byte OpcodeFetchFlag = 1;
    private const byte StalledFlag = 2;

    /// <summary>
    ///  Gets the one-based cycle number since construction or state restoration.
    /// </summary>
    public ulong Number { get; init; }

    /// <summary>
    ///  Gets the bus address, as wide as the CPU's address bus.
    /// </summary>
    public uint Address { get; init; }

    /// <summary>
    ///  Gets the value read or written, as wide as the CPU's data bus.
    /// </summary>
    public ushort Value { get; init; }

    /// <summary>
    ///  Gets the bus operation. Address and value are meaningful only for read or write operations.
    /// </summary>
    public BusOperation Operation { get; init; }

    // Declared after the properties' fields, so it fills the last byte rather than padding the first.
    private readonly byte _flags;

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
}
