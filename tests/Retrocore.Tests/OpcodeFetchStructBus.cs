// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A struct bus of NOPs that asks to be told its opcode fetches, which a struct bus cannot be.
/// </summary>
internal readonly struct OpcodeFetchStructBus : IOpcodeFetchBus<ushort, byte>
{
    /// <inheritdoc/>
    public byte Read(ushort address) => 0xEA;

    /// <inheritdoc/>
    public byte ReadOpcode(ushort address) => 0xEA;

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
    }
}
