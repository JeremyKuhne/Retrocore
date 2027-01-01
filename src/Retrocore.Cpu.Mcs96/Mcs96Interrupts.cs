// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Mcs96;

/// <summary>
///  The MCS-96's interrupts, by their bits in the mask and pending registers.
/// </summary>
[Flags]
public enum Mcs96Interrupts : byte
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Timer 1 or timer 2 has overflowed.
    /// </summary>
    TimerOverflow = 0x01,

    /// <summary>
    ///  The analog converter is done.
    /// </summary>
    Converted = 0x02,

    /// <summary>
    ///  The high-speed input unit has an event.
    /// </summary>
    HighSpeedInput = 0x04,

    /// <summary>
    ///  The high-speed output unit has changed a pin.
    /// </summary>
    HighSpeedOutput = 0x08,

    /// <summary>
    ///  The pin HSI.0 has risen.
    /// </summary>
    HighSpeedInput0 = 0x10,

    /// <summary>
    ///  A software timer has expired.
    /// </summary>
    SoftwareTimer = 0x20,

    /// <summary>
    ///  The serial port has sent or received a byte.
    /// </summary>
    Serial = 0x40,

    /// <summary>
    ///  The pin EXTINT has risen.
    /// </summary>
    External = 0x80
}
