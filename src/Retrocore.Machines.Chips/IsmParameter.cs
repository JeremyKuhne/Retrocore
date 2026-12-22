// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The ISM's timing parameters, in the order that its parameter register counts through them. Three letters are the
///  cells before, at and after a pulse, short or long.
/// </summary>
internal enum IsmParameter
{
    /// <summary>
    ///  The shortest time between pulses.
    /// </summary>
    Minimum,

    /// <summary>
    ///  How much each clock counts, in 256ths, as the sync field's cells are measured for the correction.
    /// </summary>
    Multiplier,

    /// <summary>
    ///  The rest of a short cell, after a short one and before a long one.
    /// </summary>
    SSL,

    /// <summary>
    ///  The rest of a short cell, between short ones.
    /// </summary>
    SSS,

    /// <summary>
    ///  How much longer a cell of 3 units may be, after a short one and before a long one.
    /// </summary>
    SLL,

    /// <summary>
    ///  How much longer a cell of 3 units may be, between short ones.
    /// </summary>
    SLS,

    /// <summary>
    ///  How much longer a cell of 4 units may be.
    /// </summary>
    Repeat,

    /// <summary>
    ///  <see cref="SLS"/> when the cell before turns out to be short.
    /// </summary>
    CSLS,

    /// <summary>
    ///  The rest of a short cell, between long ones.
    /// </summary>
    LSL,

    /// <summary>
    ///  The rest of a short cell, after a long one and before a short one.
    /// </summary>
    LSS,

    /// <summary>
    ///  How much longer a cell of 3 units may be, between long ones.
    /// </summary>
    LLL,

    /// <summary>
    ///  How much longer a cell of 3 units may be, after a long one and before a short one.
    /// </summary>
    LLS,

    /// <summary>
    ///  The delays of a pulse written late, and of one not moved.
    /// </summary>
    LateNormal,

    /// <summary>
    ///  The time a 0 adds to a cell that is written.
    /// </summary>
    Time0,

    /// <summary>
    ///  The delays of a pulse written early, and of one not moved.
    /// </summary>
    EarlyNormal,

    /// <summary>
    ///  The time of the shortest cell that is written.
    /// </summary>
    Time1
}
