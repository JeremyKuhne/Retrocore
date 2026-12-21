// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6809;

/// <summary>
///  The CPUs the core runs.
/// </summary>
public enum M6809Variant : byte
{
    /// <summary>
    ///  The Motorola MC6809 (and MC6809E), with its undocumented instructions.
    /// </summary>
    MC6809,

    /// <summary>
    ///  The Hitachi HD6309 (and HD6309E): the MC6809's documented instructions, more registers and instructions, a
    ///  native mode that runs in fewer cycles, and a trap for undefined instructions and division by zero.
    /// </summary>
    HD6309
}
