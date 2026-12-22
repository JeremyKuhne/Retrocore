// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M740;

namespace Retrocore.Tests;

/// <summary>
///  64K of RAM for a 740-series processor, which lists each access and can hold an interrupt.
/// </summary>
internal sealed class M740TestBus : IM740Bus
{
    /// <summary>
    ///  Gets the memory.
    /// </summary>
    public byte[] Memory { get; } = new byte[0x10000];

    /// <summary>
    ///  Gets the accesses since the list was last cleared, such as <c>R1000</c> or <c>W0010=7F</c>.
    /// </summary>
    public List<string> Accesses { get; } = [];

    /// <inheritdoc/>
    public bool InterruptPending { get; set; }

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        Accesses.Add($"R{address:X4}");
        return Memory[address];
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        Accesses.Add($"W{address:X4}={value:X2}");
        Memory[address] = value;
    }

    /// <inheritdoc/>
    public ushort AcknowledgeInterrupt()
    {
        InterruptPending = false;
        return 0xFFFA;
    }
}
