// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The SID chips: the NMOS 6581 the 64 shipped with, and the HMOS 8580 of the 64C and later 128s.
/// </summary>
public enum SidModel
{
    /// <summary>
    ///  The 6581, whose voices carry a DC level, so writing the volume alone makes a sound, and whose filter distorts.
    /// </summary>
    Mos6581,

    /// <summary>
    ///  The 8580, whose voices carry almost none, and whose filter is linear.
    /// </summary>
    Mos8580
}
