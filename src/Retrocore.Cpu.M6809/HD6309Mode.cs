// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6809;

/// <summary>
///  The bits of the HD6309's mode and error register MD, which reset clears. <c>LDMD</c> writes the two mode bits;
///  <c>BITMD</c> tests and clears the two error bits.
/// </summary>
[Flags]
public enum HD6309Mode : byte
{
    /// <summary>
    ///  Emulation mode, with no error recorded.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Native mode: fewer cycles, and interrupts stack E and F between DP and B.
    /// </summary>
    Native = 0x01,

    /// <summary>
    ///  FIRQ stacks every register, as IRQ does.
    /// </summary>
    FastInterruptStacksAll = 0x02,

    /// <summary>
    ///  An undefined instruction trapped.
    /// </summary>
    IllegalInstruction = 0x40,

    /// <summary>
    ///  A division by zero trapped.
    /// </summary>
    DivisionByZero = 0x80
}
