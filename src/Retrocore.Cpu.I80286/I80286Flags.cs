// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The flags register's bits (80286 Programmer's Reference Manual, table 3-2).
/// </summary>
[Flags]
public enum I80286Flags : ushort
{
    /// <summary>
    ///  No flag.
    /// </summary>
    None = 0,

    /// <summary>
    ///  CF, the carry.
    /// </summary>
    Carry = 0x0001,

    /// <summary>
    ///  PF, set when the result's low byte has an even number of ones.
    /// </summary>
    Parity = 0x0004,

    /// <summary>
    ///  AF, the carry out of bit 3.
    /// </summary>
    Auxiliary = 0x0010,

    /// <summary>
    ///  ZF, set when the result is zero.
    /// </summary>
    Zero = 0x0040,

    /// <summary>
    ///  SF, the result's sign.
    /// </summary>
    Sign = 0x0080,

    /// <summary>
    ///  TF, which interrupts after each instruction.
    /// </summary>
    Trap = 0x0100,

    /// <summary>
    ///  IF, which allows maskable interrupts.
    /// </summary>
    InterruptEnable = 0x0200,

    /// <summary>
    ///  DF, which makes the string instructions step down.
    /// </summary>
    Direction = 0x0400,

    /// <summary>
    ///  OF, the signed overflow.
    /// </summary>
    Overflow = 0x0800,

    /// <summary>
    ///  IOPL, the least privileged level that may use the I/O instructions, 0 to 3. Real mode leaves it 0.
    /// </summary>
    IoPrivilege = 0x3000,

    /// <summary>
    ///  NT, set in a task that interrupted another or was called by it. <c>IRET</c> goes back to that one.
    ///  Real mode leaves it 0.
    /// </summary>
    NestedTask = 0x4000
}
