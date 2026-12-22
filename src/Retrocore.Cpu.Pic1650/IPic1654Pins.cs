// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Pic1650;

/// <summary>
///  What a PIC1654's pins connect to: the four-bit port A and the eight-bit port B.
/// </summary>
/// <remarks>
///  An output is an open pin with a weak pull-up: a latch bit of 0 pulls its pin low, and one of 1 lets the outside
///  decide, so a pin is high only if neither side pulls it low. The processor does that part: <see cref="ReadA"/> and
///  <see cref="ReadB"/> give what the outside does alone, with a 1 for each pin it leaves alone.
/// </remarks>
public interface IPic1654Pins
{
    /// <summary>
    ///  Reads what the outside does to port A's four pins.
    /// </summary>
    /// <returns>The levels, in bits 0-3, 1 for a pin nothing pulls low.</returns>
    byte ReadA();

    /// <summary>
    ///  Drives port A's four pins.
    /// </summary>
    /// <param name="value">The latch, in bits 0-3.</param>
    void WriteA(byte value);

    /// <summary>
    ///  Reads what the outside does to port B's eight pins.
    /// </summary>
    /// <returns>The levels, 1 for a pin nothing pulls low.</returns>
    byte ReadB();

    /// <summary>
    ///  Drives port B's eight pins.
    /// </summary>
    /// <param name="value">The latch.</param>
    void WriteB(byte value);
}
