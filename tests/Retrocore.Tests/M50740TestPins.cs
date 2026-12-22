// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M740;

namespace Retrocore.Tests;

/// <summary>
///  An M50740's ports with nothing on them but levels a test sets.
/// </summary>
internal sealed class M50740TestPins : IM50740Pins
{
    /// <summary>
    ///  Gets the levels of the four ports' pins from outside.
    /// </summary>
    public byte[] Levels { get; } = [0xFF, 0xFF, 0xFF, 0xFF];

    /// <summary>
    ///  Gets what the chip last drove each port with: the latch and the pins that are outputs.
    /// </summary>
    public (byte Value, byte Outputs)[] Driven { get; } = new (byte Value, byte Outputs)[4];

    /// <inheritdoc/>
    public byte ReadPort(int port) => Levels[port];

    /// <inheritdoc/>
    public void WritePort(int port, byte value, byte outputs) => Driven[port] = (value, outputs);
}
