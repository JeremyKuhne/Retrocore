// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  The member of the MC6800 family a processor runs as.
/// </summary>
public enum M6800Model
{
    /// <summary>
    ///  The original MC6800.
    /// </summary>
    Mc6800,

    /// <summary>
    ///  The MC6801's processor (also the MC6803's), with its added instructions, its cycle counts and its
    ///  cycle-by-cycle bus activity. The on-chip ports, timer, serial interface and RAM are not part of this model.
    /// </summary>
    Mc6801,

    /// <summary>
    ///  The HD6301V1's processor (also the HD6303R's): the MC6801's instructions with AIM, OIM, EIM, TIM, XGDX and
    ///  SLP, its own cycle counts, many of them shorter, and the TRAP interrupt on an undefined opcode or a fetch from
    ///  outside memory.
    /// </summary>
    Hd6301V1
}
