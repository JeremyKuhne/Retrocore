// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Mcs96;

namespace Retrocore.Tests;

/// <summary>
///  A memory of 64 KB around an <see cref="Intel8098{TBus}"/>, which keeps what the serial port sends.
/// </summary>
internal sealed class Intel8098Memory : IIntel8098Bus
{
    /// <summary>
    ///  Gets the memory.
    /// </summary>
    public byte[] Bytes { get; } = new byte[0x1_0000];

    /// <summary>
    ///  Gets what the serial port has sent.
    /// </summary>
    public List<byte> Sent { get; } = [];

    /// <inheritdoc/>
    public byte Read(ushort address) => Bytes[address];

    /// <inheritdoc/>
    public void Write(ushort address, byte value) => Bytes[address] = value;

    /// <inheritdoc/>
    public byte ReadPort0() => 0xA0;

    /// <inheritdoc/>
    public int ReadAnalog(int channel) => 0x200 + channel;

    /// <inheritdoc/>
    public void Transmit(byte value) => Sent.Add(value);
}
