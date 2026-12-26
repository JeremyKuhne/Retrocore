// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Tests;

/// <summary>
///  Test pins: inputs set by the test, the last outputs, and a loop from P24 to P23.
/// </summary>
internal sealed class M6801TestPins : IM6801Pins
{
    /// <inheritdoc/>
    public bool HasCaptureInput { get; init; } = true;

    /// <summary>
    ///  Gets the pin levels by port number.
    /// </summary>
    public byte[] Inputs { get; } = new byte[5];

    /// <summary>
    ///  Gets the driven levels by port number.
    /// </summary>
    public byte[] Outputs { get; } = new byte[5];

    /// <summary>
    ///  Gets the driven pins by port number.
    /// </summary>
    public byte[] Driven { get; } = new byte[5];

    /// <summary>
    ///  Gets or sets whether P23 reads P24 (high when P24 isn't driven).
    /// </summary>
    public bool Loopback { get; set; }

    /// <summary>
    ///  Gets whether P24 was ever driven low.
    /// </summary>
    public bool LowSeen { get; private set; }

    /// <summary>
    ///  Gets the OS3 pulses.
    /// </summary>
    public int Strobes { get; private set; }

    /// <inheritdoc/>
    public byte ReadPort(int port)
    {
        byte value = Inputs[port];
        if (Loopback && port == 2)
        {
            bool line = (Driven[2] & 0x10) == 0 || (Outputs[2] & 0x10) != 0;
            value = (byte)((value & ~0x08) | (line ? 0x08 : 0));
        }

        return value;
    }

    /// <inheritdoc/>
    public void WritePort(int port, byte value, byte driven)
    {
        Outputs[port] = value;
        Driven[port] = driven;
        LowSeen |= port == 2 && (driven & 0x10) != 0 && (value & 0x10) == 0;
    }

    /// <inheritdoc/>
    public void StrobeOutput() => Strobes++;
}
