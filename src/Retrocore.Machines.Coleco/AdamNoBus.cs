// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The external bus of a 6801 in single-chip mode, which has none: reads float high and writes go nowhere.
/// </summary>
public readonly struct AdamNoBus : IBus<ushort, byte>
{
    /// <inheritdoc/>
    public byte Read(ushort address) => 0xFF;

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
    }
}
