// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The bits of the 68030's status register beside the condition codes, which are the 68000's.
/// </summary>
public static class M68030StatusBits
{
    /// <summary>
    ///  The interrupt priority mask, bits 8-10.
    /// </summary>
    public const ushort InterruptMask = 7 << 8;

    /// <summary>
    ///  The master bit: in supervisor mode, A7 is the master stack pointer when it is set, and the interrupt stack
    ///  pointer when it is clear.
    /// </summary>
    public const ushort Master = 1 << 12;

    /// <summary>
    ///  The supervisor bit.
    /// </summary>
    public const ushort Supervisor = 1 << 13;

    /// <summary>
    ///  T0, which traces the instructions that change the flow of control.
    /// </summary>
    public const ushort TraceFlow = 1 << 14;

    /// <summary>
    ///  T1, which traces every instruction.
    /// </summary>
    public const ushort TraceAll = 1 << 15;

    /// <summary>
    ///  The status register's upper byte: the bits that only a supervisor program can change.
    /// </summary>
    public const ushort System = TraceAll | TraceFlow | Supervisor | Master | InterruptMask;

    /// <summary>
    ///  Every bit the 68030 has; the others read as zero.
    /// </summary>
    public const ushort Implemented = System | M68000StatusBits.ConditionCodes;
}
