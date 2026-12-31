// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  A computer that is 64K of RAM with nothing over it, for a RAM expansion unit's tests.
/// </summary>
internal sealed class RamExpansionMemory : IRamExpansionBus
{
    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    public byte[] Bytes { get; } = new byte[0x10000];

    /// <summary>
    ///  Gets or sets the address last read or written.
    /// </summary>
    public int LastAddress { get; set; } = -1;

    /// <inheritdoc/>
    public byte ReadForDma(ushort address)
    {
        LastAddress = address;
        return Bytes[address];
    }

    /// <inheritdoc/>
    public void WriteForDma(ushort address, byte value)
    {
        LastAddress = address;
        Bytes[address] = value;
    }
}
