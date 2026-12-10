// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A class bus of NOPs, with ports, that records the opcode fetches it is told of.
/// </summary>
internal sealed class OpcodeFetchBus : IOpcodeFetchBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  Gets the addresses of the opcode fetches, in order.
    /// </summary>
    internal List<ushort> OpcodeFetches { get; } = [];

    /// <inheritdoc/>
    public byte Read(ushort address) => 0xEA;

    /// <inheritdoc/>
    public byte ReadOpcode(ushort address)
    {
        OpcodeFetches.Add(address);
        return 0xEA;
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
    }

    /// <inheritdoc/>
    public byte In(ushort port) => 0xFF;

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
    }
}
