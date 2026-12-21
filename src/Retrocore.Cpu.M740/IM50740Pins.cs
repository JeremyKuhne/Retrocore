// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M740;

/// <summary>
///  What an M50740's four eight-bit ports connect to.
/// </summary>
/// <remarks>
///  Its outputs are open-drain transistors: ports 0 to 2 pull a pin low for a 0 and let it go for a 1, and port 3 pulls
///  it high for a 1 and lets it go for a 0. What a pin let go reads is the board's to say.
/// </remarks>
public interface IM50740Pins
{
    /// <summary>
    ///  Reads a port's pins.
    /// </summary>
    /// <param name="port">The port, 0 to 3.</param>
    /// <returns>The pins' levels; those of outputs are ignored.</returns>
    byte ReadPort(int port);

    /// <summary>
    ///  Drives a port's pins, after a write of its data or its directions, and on each reset, the chip's creation
    ///  included.
    /// </summary>
    /// <param name="port">The port, 0 to 3.</param>
    /// <param name="value">The port's latch.</param>
    /// <param name="outputs">The pins that are outputs; the others float.</param>
    void WritePort(int port, byte value, byte outputs);
}
