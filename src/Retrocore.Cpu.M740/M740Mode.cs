// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M740;

/// <summary>
///  How a 740-series instruction finds its data or, for those with bus cycles of their own, which sequence it runs.
/// </summary>
internal enum M740Mode : byte
{
    /// <summary>
    ///  No instruction.
    /// </summary>
    Undefined,

    /// <summary>
    ///  The registers alone.
    /// </summary>
    Implied,

    /// <summary>
    ///  The accumulator.
    /// </summary>
    Accumulator,

    /// <summary>
    ///  The byte after the opcode.
    /// </summary>
    Immediate,

    /// <summary>
    ///  The zero page.
    /// </summary>
    ZeroPage,

    /// <summary>
    ///  The zero page plus X, wrapping in it.
    /// </summary>
    ZeroPageX,

    /// <summary>
    ///  The zero page plus Y, wrapping in it.
    /// </summary>
    ZeroPageY,

    /// <summary>
    ///  A 16-bit address.
    /// </summary>
    Absolute,

    /// <summary>
    ///  A 16-bit address plus X.
    /// </summary>
    AbsoluteX,

    /// <summary>
    ///  A 16-bit address plus Y.
    /// </summary>
    AbsoluteY,

    /// <summary>
    ///  Through the zero page's pointer at an address plus X.
    /// </summary>
    IndirectX,

    /// <summary>
    ///  Through a pointer in the zero page, plus Y.
    /// </summary>
    IndirectY,

    /// <summary>
    ///  A branch on a flag, or always.
    /// </summary>
    Relative,

    /// <summary>
    ///  A branch on a bit of the accumulator.
    /// </summary>
    AccumulatorBitRelative,

    /// <summary>
    ///  A branch on a bit of the zero page.
    /// </summary>
    ZeroPageBitRelative,

    /// <summary>
    ///  <c>LDM</c>: the byte after the opcode into the zero page.
    /// </summary>
    ImmediateToZeroPage,

    /// <summary>
    ///  <c>JMP</c> to an address.
    /// </summary>
    JumpAbsolute,

    /// <summary>
    ///  <c>JMP</c> through a pointer.
    /// </summary>
    JumpIndirect,

    /// <summary>
    ///  <c>JMP</c> through a pointer in the zero page.
    /// </summary>
    JumpZeroPageIndirect,

    /// <summary>
    ///  <c>JSR</c> to an address.
    /// </summary>
    CallAbsolute,

    /// <summary>
    ///  <c>JSR</c> through a pointer in the zero page.
    /// </summary>
    CallZeroPageIndirect,

    /// <summary>
    ///  <c>JSR</c> into the last page of the program memory.
    /// </summary>
    CallSpecialPage,

    /// <summary>
    ///  <c>PHA</c> and <c>PHP</c>.
    /// </summary>
    Push,

    /// <summary>
    ///  <c>PLA</c> and <c>PLP</c>.
    /// </summary>
    Pull,

    /// <summary>
    ///  <c>RTS</c>.
    /// </summary>
    ReturnFromSubroutine,

    /// <summary>
    ///  <c>RTI</c>.
    /// </summary>
    ReturnFromInterrupt,

    /// <summary>
    ///  <c>BRK</c>.
    /// </summary>
    Break
}
