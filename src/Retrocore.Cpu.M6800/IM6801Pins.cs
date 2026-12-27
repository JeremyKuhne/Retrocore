// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  What an MC6801's I/O pins connect to: ports 1 to 4 and the port 3 output strobe (OS3, the SC2 pin in single-chip
///  mode).
/// </summary>
/// <remarks>
///  Port 2 has five pins, bits 0 to 4. Its bits 0 to 2 are also read at reset for the operating mode (PC0 to PC2).
///  The SCI reads the receive pin (P23), and the timer watches the input capture pin (P20), every cycle they need
///  it. In the expanded modes, port 3 and port 4's outputs carry the external bus and are not read or written here;
///  port 4's bits set as inputs are still read in modes 5 and 6.
/// </remarks>
public interface IM6801Pins
{
    /// <summary>
    ///  Gets whether the timer's input capture pin (P20) can change during normal operation.
    ///  Sampled once when the microcomputer is created.
    /// </summary>
    bool HasCaptureInput => true;

    /// <summary>
    ///  Opts in to event-driven SCI sampling when P23 is a passive input with synchronous level-change notifications.
    ///  On success the pins report its current level before returning, then synchronously report every change
    ///  to the level <see cref="ReadPort"/> returns for P23.
    /// </summary>
    /// <param name="changed">Receives P23's level.</param>
    /// <returns>Whether these pins can supply the notifications.</returns>
    bool TrySubscribeSerialInput(Action<bool> changed) => false;

    /// <summary>
    ///  Reads a port's pins.
    /// </summary>
    /// <param name="port">The port, 1 to 4.</param>
    /// <returns>The pins' levels; bits a port doesn't have are ignored.</returns>
    byte ReadPort(int port);

    /// <summary>
    ///  Drives a port's output pins after a change of its data, direction or on-chip function outputs.
    /// </summary>
    /// <param name="port">The port, 1 to 4.</param>
    /// <param name="value">The levels of the driven pins; other bits are 0.</param>
    /// <param name="driven">The pins the MCU drives; the others are inputs.</param>
    void WritePort(int port, byte value, byte driven);

    /// <summary>
    ///  Pulses the port 3 output strobe (OS3, active low) for one cycle, after a read or write of the port 3 data
    ///  register as the port 3 control and status register selects. Only in single-chip mode.
    /// </summary>
    void StrobeOutput();
}
