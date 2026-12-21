// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  An <see cref="ITi99IoPort"/> that records each cycle, for <see cref="Ti99BusTests"/>: its memory answers the
///  bytes it holds, its speech module <see cref="Speech"/>, and its CRU bit <c>&gt;880</c> reads 1.
/// </summary>
internal sealed class Ti99RecordingPort : ITi99IoPort
{
    /// <summary>
    ///  Gets the bytes the port's memory answers, by address.
    /// </summary>
    public Dictionary<int, byte> Memory { get; } = [];

    /// <summary>
    ///  Gets the cycles, in order.
    /// </summary>
    public List<string> Cycles { get; } = [];

    /// <summary>
    ///  Gets or sets what a speech read gives.
    /// </summary>
    public byte? Speech { get; set; }

    /// <inheritdoc/>
    public byte? ReadMemory(ushort address)
    {
        Cycles.Add($"R {address:X4}");
        return Memory.TryGetValue(address, out byte value) ? value : null;
    }

    /// <inheritdoc/>
    public byte? PeekMemory(ushort address) => Memory.TryGetValue(address, out byte value) ? value : null;

    /// <inheritdoc/>
    public void WriteMemory(ushort address, byte value) => Cycles.Add($"W {address:X4} {value:X2}");

    /// <inheritdoc/>
    public byte? ReadSpeech()
    {
        Cycles.Add("R speech");
        return Speech;
    }

    /// <inheritdoc/>
    public void WriteSpeech(byte value) => Cycles.Add($"W speech {value:X2}");

    /// <inheritdoc/>
    public bool? ReadCru(ushort bitAddress)
    {
        Cycles.Add($"Q {bitAddress:X3}");
        return bitAddress == 0x0880 ? true : null;
    }

    /// <inheritdoc/>
    public void WriteCru(ushort bitAddress, bool value) => Cycles.Add($"C {bitAddress:X3} {(value ? 1 : 0)}");
}
