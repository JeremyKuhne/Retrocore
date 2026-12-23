// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The external bus of the keyboard's microcomputer, which has none, as it runs in single-chip mode: reads float high
///  and writes go nowhere.
/// </summary>
public readonly struct StNoBus : IBus<ushort, byte>
{
    /// <inheritdoc/>
    public byte Read(ushort address) => 0xFF;

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
    }
}
