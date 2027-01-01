// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Mcs96;

/// <summary>
///  The bits of the MCS-96's program status word above its interrupt mask, which is the word's low byte.
/// </summary>
[Flags]
public enum Mcs96Status : ushort
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  ST: a one went through the carry and out in a right shift.
    /// </summary>
    Sticky = 0x0100,

    /// <summary>
    ///  I: interrupts are enabled.
    /// </summary>
    Interrupts = 0x0200,

    /// <summary>
    ///  C: the carry, or no borrow.
    /// </summary>
    Carry = 0x0800,

    /// <summary>
    ///  VT: an overflow since this was last cleared.
    /// </summary>
    OverflowTrap = 0x1000,

    /// <summary>
    ///  V: the result doesn't fit.
    /// </summary>
    Overflow = 0x2000,

    /// <summary>
    ///  N: the result, had it fitted, is negative.
    /// </summary>
    Negative = 0x4000,

    /// <summary>
    ///  Z: the result is zero.
    /// </summary>
    Zero = 0x8000
}
