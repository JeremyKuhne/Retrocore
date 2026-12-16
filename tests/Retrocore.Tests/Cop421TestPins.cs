// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Cop400;

namespace Retrocore.Tests;

/// <summary>
///  A COP421's pins for tests: inputs the test sets, and the outputs and SK's edges as the COP last drove them.
/// </summary>
internal sealed class Cop421TestPins : ICop421Pins
{
    /// <summary>
    ///  Gets or sets the L port's pins.
    /// </summary>
    public byte LInput { get; set; } = 0xFF;

    /// <summary>
    ///  Gets or sets the G port's pins.
    /// </summary>
    public byte GInput { get; set; }

    /// <summary>
    ///  Gets or sets SI.
    /// </summary>
    public bool SerialInput { get; set; }

    /// <summary>
    ///  Gets the L port as last driven.
    /// </summary>
    public byte L { get; private set; }

    /// <summary>
    ///  Gets whether the COP drives the L port.
    /// </summary>
    public bool LDriven { get; private set; }

    /// <summary>
    ///  Gets the G port as last driven.
    /// </summary>
    public byte G { get; private set; }

    /// <summary>
    ///  Gets the D port as last driven.
    /// </summary>
    public byte D { get; private set; } = 0xFF;

    /// <summary>
    ///  Gets SO as last driven.
    /// </summary>
    public bool SerialOutput { get; private set; }

    /// <summary>
    ///  Gets SK as last driven.
    /// </summary>
    public bool SerialClock { get; private set; } = true;

    /// <summary>
    ///  Gets the rising edges SK has made.
    /// </summary>
    public int SerialClockRises { get; private set; }

    /// <inheritdoc/>
    public byte ReadL() => LInput;

    /// <inheritdoc/>
    public void WriteL(byte value, bool driven)
    {
        L = value;
        LDriven = driven;
    }

    /// <inheritdoc/>
    public byte ReadG() => GInput;

    /// <inheritdoc/>
    public void WriteG(byte value) => G = value;

    /// <inheritdoc/>
    public void WriteD(byte value) => D = value;

    /// <inheritdoc/>
    public bool ReadSI() => SerialInput;

    /// <inheritdoc/>
    public void WriteSO(bool level) => SerialOutput = level;

    /// <inheritdoc/>
    public void WriteSK(bool level)
    {
        if (level && !SerialClock)
        {
            SerialClockRises++;
        }

        SerialClock = level;
    }
}
