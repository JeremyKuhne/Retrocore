// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The bits of the mode register of the <see cref="Swim"/>'s ISM.
/// </summary>
[Flags]
public enum IsmModes : byte
{
    /// <summary>
    ///  None of them.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Clears the FIFO and starts the CRC again as it is set. A program then clears it.
    /// </summary>
    ClearFifo = 0x01,

    /// <summary>
    ///  Enables drive 1, with <see cref="MotorOn"/>.
    /// </summary>
    Drive1 = 0x02,

    /// <summary>
    ///  Enables drive 2, with <see cref="MotorOn"/>.
    /// </summary>
    Drive2 = 0x04,

    /// <summary>
    ///  Reads or writes.
    /// </summary>
    Action = 0x08,

    /// <summary>
    ///  Writes rather than reads.
    /// </summary>
    Write = 0x10,

    /// <summary>
    ///  The level of the head select output: a pin of its own on the 44-pin chip, and on the 28-pin one the Q3 pin if
    ///  <see cref="IsmSetups.HeadSelectOutput"/> makes it one.
    /// </summary>
    HeadSelect = 0x20,

    /// <summary>
    ///  Shows the ISM's registers rather than the IWM's.
    /// </summary>
    Ism = 0x40,

    /// <summary>
    ///  Turns on the drive enables.
    /// </summary>
    MotorOn = 0x80
}
