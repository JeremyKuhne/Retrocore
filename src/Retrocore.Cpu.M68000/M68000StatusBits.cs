// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  The bits of the 68000's status register.
/// </summary>
internal static class M68000StatusBits
{
    /// <summary>
    ///  The carry flag.
    /// </summary>
    public const ushort Carry = 1 << 0;

    /// <summary>
    ///  The overflow flag.
    /// </summary>
    public const ushort Overflow = 1 << 1;

    /// <summary>
    ///  The zero flag.
    /// </summary>
    public const ushort Zero = 1 << 2;

    /// <summary>
    ///  The negative flag.
    /// </summary>
    public const ushort Negative = 1 << 3;

    /// <summary>
    ///  The extend flag.
    /// </summary>
    public const ushort Extend = 1 << 4;

    /// <summary>
    ///  The interrupt priority mask, bits 8-10.
    /// </summary>
    public const ushort InterruptMask = 7 << 8;

    /// <summary>
    ///  The supervisor bit.
    /// </summary>
    public const ushort Supervisor = 1 << 13;

    /// <summary>
    ///  The trace bit.
    /// </summary>
    public const ushort Trace = 1 << 15;

    /// <summary>
    ///  The bits the 68000 implements; the others read as zero.
    /// </summary>
    public const ushort Implemented = Trace | Supervisor | InterruptMask | Extend | Negative | Zero | Overflow | Carry;

    /// <summary>
    ///  The condition codes X, N, Z, V and C, in the status register's low byte.
    /// </summary>
    public const ushort ConditionCodes = Extend | Negative | Zero | Overflow | Carry;
}
