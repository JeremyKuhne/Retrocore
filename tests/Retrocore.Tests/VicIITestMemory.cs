// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Tests;

/// <summary>
///  A VIC-II's 16K and colour RAM for its tests, which they fill directly.
/// </summary>
internal sealed class VicIITestMemory : IVicIIMemory
{
    /// <summary>
    ///  Gets the 16K the chip reads.
    /// </summary>
    public byte[] Bytes { get; } = new byte[0x4000];

    /// <summary>
    ///  Gets the colour RAM's nybbles.
    /// </summary>
    public byte[] Colours { get; } = new byte[0x400];

    /// <inheritdoc/>
    public byte Fetch(int address) => Bytes[address & 0x3FFF];

    /// <inheritdoc/>
    public byte FetchColour(int index) => Colours[index & 0x3FF];
}
