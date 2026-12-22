// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The bits of the setup register of the <see cref="Swim"/>'s ISM.
/// </summary>
[Flags]
public enum IsmSetups : byte
{
    /// <summary>
    ///  None of them.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Makes the Q3 input the head select output, which the 44-pin chip also has on a pin of its own.
    /// </summary>
    HeadSelectOutput = 0x01,

    /// <summary>
    ///  Pulls the 3.5SEL output low.
    /// </summary>
    Select35 = 0x02,

    /// <summary>
    ///  Reads GCR, which has no mark bytes to wait for.
    /// </summary>
    Gcr = 0x04,

    /// <summary>
    ///  Divides the clock by two.
    /// </summary>
    HalfClock = 0x08,

    /// <summary>
    ///  Corrects what is read for the disk's speed and asymmetry.
    /// </summary>
    Correction = 0x10,

    /// <summary>
    ///  Reads and writes pulses, as IBM drives take them, rather than transitions.
    /// </summary>
    Pulses = 0x20,

    /// <summary>
    ///  Leaves out the translation to and from MFM, as GCR needs.
    /// </summary>
    NoTranslation = 0x40,

    /// <summary>
    ///  Keeps the drives enabled for a while after <see cref="IsmModes.MotorOn"/> is cleared.
    /// </summary>
    Timer = 0x80
}
