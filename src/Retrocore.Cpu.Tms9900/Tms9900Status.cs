// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  The bits of the TMS 9900's status register. TI numbers bits from the most significant, so ST0 is
///  <c>0x8000</c> and ST15 is <c>0x0001</c> (TMS 9900 Microprocessor Data Manual, May 1976, §3.4).
/// </summary>
public static class Tms9900Status
{
    /// <summary>
    ///  ST0, logical greater than.
    /// </summary>
    public const ushort LogicalGreater = 0x8000;

    /// <summary>
    ///  ST1, arithmetic greater than.
    /// </summary>
    public const ushort ArithmeticGreater = 0x4000;

    /// <summary>
    ///  ST2, equal.
    /// </summary>
    public const ushort Equal = 0x2000;

    /// <summary>
    ///  ST3, carry.
    /// </summary>
    public const ushort Carry = 0x1000;

    /// <summary>
    ///  ST4, overflow.
    /// </summary>
    public const ushort Overflow = 0x0800;

    /// <summary>
    ///  ST5, odd parity.
    /// </summary>
    public const ushort OddParity = 0x0400;

    /// <summary>
    ///  ST6, set by <c>XOP</c>.
    /// </summary>
    public const ushort ExtendedOperation = 0x0200;

    /// <summary>
    ///  ST12-ST15, the interrupt mask: interrupts of this level and lower-numbered (higher priority) are enabled.
    /// </summary>
    public const ushort InterruptMask = 0x000F;

    /// <summary>
    ///  The bits the TMS 9900 has: ST7-ST11 are not used and read as zero.
    /// </summary>
    public const ushort Implemented = 0xFE0F;
}
