// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Pascal;

namespace Retrocore.Tests;

/// <summary>
///  Memory in banks for a p-machine to be read from, 0 where a test put nothing.
/// </summary>
internal sealed class PSystemTestMemory : IPascalMemory
{
    private readonly Dictionary<(ushort Address, byte Bank), byte> _bytes = [];

    /// <inheritdoc/>
    public byte Read(ushort address, byte bank) => _bytes.GetValueOrDefault((address, bank));

    /// <summary>
    ///  Puts bytes in memory.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <param name="address">Where the first goes.</param>
    /// <param name="bytes">The bytes.</param>
    internal void Bytes(byte bank, int address, params byte[] bytes)
    {
        foreach (byte value in bytes) { _bytes[((ushort)address++, bank)] = value; }
    }

    /// <summary>
    ///  Puts words in memory, the high byte first.
    /// </summary>
    /// <param name="bank">The bank.</param>
    /// <param name="address">Where the first goes.</param>
    /// <param name="words">The words.</param>
    internal void Words(byte bank, int address, params ushort[] words)
    {
        foreach (ushort value in words)
        {
            Bytes(bank, address, (byte)(value >> 8), (byte)value);
            address += 2;
        }
    }
}
