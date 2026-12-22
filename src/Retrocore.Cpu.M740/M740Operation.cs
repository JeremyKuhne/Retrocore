// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M740;

/// <summary>
///  What a 740-series instruction does with its data, by Mitsubishi's names.
/// </summary>
internal enum M740Operation : byte
{
    /// <summary>
    ///  Nothing: the mode says it all.
    /// </summary>
    None,

    // Read memory. Those up to SBC write memory when T is set.

    /// <summary>
    ///  Load the accumulator.
    /// </summary>
    LDA,

    /// <summary>
    ///  OR into the accumulator.
    /// </summary>
    ORA,

    /// <summary>
    ///  AND into the accumulator.
    /// </summary>
    AND,

    /// <summary>
    ///  Exclusive OR into the accumulator.
    /// </summary>
    EOR,

    /// <summary>
    ///  Add with the carry.
    /// </summary>
    ADC,

    /// <summary>
    ///  Subtract with the borrow.
    /// </summary>
    SBC,

    /// <summary>
    ///  Compare the accumulator.
    /// </summary>
    CMP,

    /// <summary>
    ///  Compare X.
    /// </summary>
    CPX,

    /// <summary>
    ///  Compare Y.
    /// </summary>
    CPY,

    /// <summary>
    ///  Load X.
    /// </summary>
    LDX,

    /// <summary>
    ///  Load Y.
    /// </summary>
    LDY,

    /// <summary>
    ///  AND with the accumulator for the flags alone.
    /// </summary>
    BIT,

    /// <summary>
    ///  Set the flags from memory.
    /// </summary>
    TST,

    // Write memory.

    /// <summary>
    ///  Store the accumulator.
    /// </summary>
    STA,

    /// <summary>
    ///  Store X.
    /// </summary>
    STX,

    /// <summary>
    ///  Store Y.
    /// </summary>
    STY,

    // Change memory or the accumulator.

    /// <summary>
    ///  Shift left.
    /// </summary>
    ASL,

    /// <summary>
    ///  Shift right.
    /// </summary>
    LSR,

    /// <summary>
    ///  Rotate left through the carry.
    /// </summary>
    ROL,

    /// <summary>
    ///  Rotate right through the carry.
    /// </summary>
    ROR,

    /// <summary>
    ///  Add one.
    /// </summary>
    INC,

    /// <summary>
    ///  Subtract one.
    /// </summary>
    DEC,

    /// <summary>
    ///  Complement.
    /// </summary>
    COM,

    /// <summary>
    ///  Swap the halves of a byte.
    /// </summary>
    RRF,

    /// <summary>
    ///  Set a bit.
    /// </summary>
    SEB,

    /// <summary>
    ///  Clear a bit.
    /// </summary>
    CLB,

    // The registers and flags.

    /// <summary>
    ///  Copy the accumulator to X.
    /// </summary>
    TAX,

    /// <summary>
    ///  Copy the accumulator to Y.
    /// </summary>
    TAY,

    /// <summary>
    ///  Copy the stack pointer to X.
    /// </summary>
    TSX,

    /// <summary>
    ///  Copy X to the accumulator.
    /// </summary>
    TXA,

    /// <summary>
    ///  Copy X to the stack pointer.
    /// </summary>
    TXS,

    /// <summary>
    ///  Copy Y to the accumulator.
    /// </summary>
    TYA,

    /// <summary>
    ///  Add one to X.
    /// </summary>
    INX,

    /// <summary>
    ///  Add one to Y.
    /// </summary>
    INY,

    /// <summary>
    ///  Subtract one from X.
    /// </summary>
    DEX,

    /// <summary>
    ///  Subtract one from Y.
    /// </summary>
    DEY,

    /// <summary>
    ///  Clear the carry.
    /// </summary>
    CLC,

    /// <summary>
    ///  Clear the decimal flag.
    /// </summary>
    CLD,

    /// <summary>
    ///  Clear the interrupt disable flag.
    /// </summary>
    CLI,

    /// <summary>
    ///  Clear T.
    /// </summary>
    CLT,

    /// <summary>
    ///  Clear the overflow.
    /// </summary>
    CLV,

    /// <summary>
    ///  Set the carry.
    /// </summary>
    SEC,

    /// <summary>
    ///  Set the decimal flag.
    /// </summary>
    SED,

    /// <summary>
    ///  Set the interrupt disable flag.
    /// </summary>
    SEI,

    /// <summary>
    ///  Set T.
    /// </summary>
    SET,

    /// <summary>
    ///  Do nothing.
    /// </summary>
    NOP,

    /// <summary>
    ///  Speed up the RC oscillator.
    /// </summary>
    FST,

    /// <summary>
    ///  Slow the RC oscillator.
    /// </summary>
    SLW,

    /// <summary>
    ///  Stop the oscillator.
    /// </summary>
    STP,

    // The stack.

    /// <summary>
    ///  Push the accumulator.
    /// </summary>
    PHA,

    /// <summary>
    ///  Push the status register.
    /// </summary>
    PHP,

    /// <summary>
    ///  Pull the accumulator.
    /// </summary>
    PLA,

    /// <summary>
    ///  Pull the status register.
    /// </summary>
    PLP,

    // Branches.

    /// <summary>
    ///  Branch on plus.
    /// </summary>
    BPL,

    /// <summary>
    ///  Branch on minus.
    /// </summary>
    BMI,

    /// <summary>
    ///  Branch on the overflow clear.
    /// </summary>
    BVC,

    /// <summary>
    ///  Branch on the overflow set.
    /// </summary>
    BVS,

    /// <summary>
    ///  Branch on the carry clear.
    /// </summary>
    BCC,

    /// <summary>
    ///  Branch on the carry set.
    /// </summary>
    BCS,

    /// <summary>
    ///  Branch on not equal.
    /// </summary>
    BNE,

    /// <summary>
    ///  Branch on equal.
    /// </summary>
    BEQ,

    /// <summary>
    ///  Branch always.
    /// </summary>
    BRA,

    /// <summary>
    ///  Branch on a bit set.
    /// </summary>
    BBS,

    /// <summary>
    ///  Branch on a bit clear.
    /// </summary>
    BBC
}
