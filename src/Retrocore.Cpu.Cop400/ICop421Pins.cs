// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Cop400;

/// <summary>
///  What a COP421's pins connect to: the eight-bit L port, the four-bit G and D ports, and the serial pins SI, SO and
///  SK.
/// </summary>
public interface ICop421Pins
{
    /// <summary>
    ///  Reads the L port's pins, for <c>INL</c>.
    /// </summary>
    /// <returns>The pins' levels.</returns>
    byte ReadL();

    /// <summary>
    ///  Drives the L port: Q while EN2 is set, or the pins float (<paramref name="driven"/> false).
    /// </summary>
    /// <param name="value">Q, or 0 while the pins float.</param>
    /// <param name="driven">Whether the COP drives the pins.</param>
    void WriteL(byte value, bool driven);

    /// <summary>
    ///  Reads the G port's four pins.
    /// </summary>
    /// <returns>The pins' levels, in bits 0-3.</returns>
    byte ReadG();

    /// <summary>
    ///  Drives the G port's four pins.
    /// </summary>
    /// <param name="value">The levels, in bits 0-3.</param>
    void WriteG(byte value);

    /// <summary>
    ///  Drives the D port's four pins.
    /// </summary>
    /// <param name="value">The levels, in bits 0-3.</param>
    void WriteD(byte value);

    /// <summary>
    ///  Reads the serial input SI.
    /// </summary>
    /// <returns>The pin's level.</returns>
    bool ReadSI();

    /// <summary>
    ///  Drives the serial output SO.
    /// </summary>
    /// <param name="level">The level.</param>
    void WriteSO(bool level);

    /// <summary>
    ///  Drives the serial clock SK.
    /// </summary>
    /// <param name="level">The level.</param>
    void WriteSK(bool level);
}
