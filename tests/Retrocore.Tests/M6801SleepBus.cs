// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  The external bus of <see cref="M6801SleepTests"/>: four bytes of RAM, and a device whose register counts its reads.
/// </summary>
internal sealed class M6801SleepBus : IBus<ushort, byte>
{
    /// <summary>
    ///  The address of the device's register.
    /// </summary>
    internal const int DeviceAddress = 0x0300;

    private readonly byte[] _ram = new byte[4];
    private byte _reads;

    /// <summary>
    ///  Gets or sets what is told of a read or a write that a loop's turns can't repeat.
    /// </summary>
    internal Action? Forget { get; set; }

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        if (address != DeviceAddress) { return _ram[address & 3]; }
        Forget?.Invoke();
        return _reads++;
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (_ram[address & 3] == value) { return; }
        Forget?.Invoke();
        _ram[address & 3] = value;
    }
}
