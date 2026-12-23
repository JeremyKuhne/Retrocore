// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  An <see cref="ITi99CartridgeRom"/> that records each cycle and answers the bytes it holds, for
///  <see cref="Ti99BusTests"/>.
/// </summary>
internal sealed class Ti99RecordingCartridge : ITi99CartridgeRom
{
    /// <summary>
    ///  Gets the bytes the cartridge answers, by address.
    /// </summary>
    public Dictionary<int, byte> Memory { get; } = [];

    /// <summary>
    ///  Gets the cycles, in order.
    /// </summary>
    public List<string> Cycles { get; } = [];

    /// <inheritdoc/>
    public byte? Read(ushort address)
    {
        Cycles.Add($"R {address:X4}");
        return Memory.TryGetValue(address, out byte value) ? value : null;
    }

    /// <inheritdoc/>
    public byte? Peek(ushort address) => Memory.TryGetValue(address, out byte value) ? value : null;

    /// <inheritdoc/>
    public void Write(ushort address, byte value) => Cycles.Add($"W {address:X4} {value:X2}");

    /// <inheritdoc/>
    public void WriteCru(ushort bitAddress, bool value) => Cycles.Add($"C {bitAddress:X3} {(value ? 1 : 0)}");
}
