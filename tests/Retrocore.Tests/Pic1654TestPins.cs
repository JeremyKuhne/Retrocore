// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Pic1650;

namespace Retrocore.Tests;

/// <summary>
///  A PIC1654's pins on a bench: what the outside pulls low, and the latches as last written.
/// </summary>
internal sealed class Pic1654TestPins : IPic1654Pins
{
    /// <summary>
    ///  Gets or sets what the outside does to port A.
    /// </summary>
    public byte OutsideA { get; set; } = 0xFF;

    /// <summary>
    ///  Gets or sets what the outside does to port B.
    /// </summary>
    public byte OutsideB { get; set; } = 0xFF;

    /// <summary>
    ///  Gets port A's latch.
    /// </summary>
    public byte LatchA { get; private set; }

    /// <summary>
    ///  Gets port B's latch.
    /// </summary>
    public byte LatchB { get; private set; }

    /// <inheritdoc/>
    public byte ReadA() => OutsideA;

    /// <inheritdoc/>
    public void WriteA(byte value) => LatchA = value;

    /// <inheritdoc/>
    public byte ReadB() => OutsideB;

    /// <inheritdoc/>
    public void WriteB(byte value) => LatchB = value;
}
