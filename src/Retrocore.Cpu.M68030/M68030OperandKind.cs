// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  What the bits and extension words of an operand class hold.
/// </summary>
internal enum M68030OperandKind : byte
{
    /// <summary>
    ///  An effective address.
    /// </summary>
    Address,

    /// <summary>
    ///  An effective address, and a bit field's offset and width.
    /// </summary>
    BitField,

    /// <summary>
    ///  An immediate in extension words.
    /// </summary>
    Immediate,

    /// <summary>
    ///  A branch with its displacement in the opcode word.
    /// </summary>
    Branch,

    /// <summary>
    ///  A branch with a displacement word.
    /// </summary>
    BranchWord,

    /// <summary>
    ///  A branch with a long displacement.
    /// </summary>
    BranchLong,

    /// <summary>
    ///  A signed displacement word, with no address of its own.
    /// </summary>
    Displacement,

    /// <summary>
    ///  A signed long displacement, with no address of its own.
    /// </summary>
    DisplacementLong,

    /// <summary>
    ///  MOVEM's register list, D0 in bit 0.
    /// </summary>
    List,

    /// <summary>
    ///  MOVEM's register list for a predecrement address, D0 in bit 15.
    /// </summary>
    ReversedList,

    /// <summary>
    ///  A data or address register.
    /// </summary>
    Register,

    /// <summary>
    ///  Two data registers, the high half or the remainder first.
    /// </summary>
    RegisterPair,

    /// <summary>
    ///  A pair that must name two different registers.
    /// </summary>
    TwoRegisters,

    /// <summary>
    ///  A pair that must name one register twice, and shows it once.
    /// </summary>
    OneRegister,

    /// <summary>
    ///  A pair of which the instruction uses the low register only.
    /// </summary>
    LowRegister,

    /// <summary>
    ///  MOVEC's control register.
    /// </summary>
    ControlRegister,

    /// <summary>
    ///  A register of the memory management unit.
    /// </summary>
    MmuRegister,

    /// <summary>
    ///  A register of the memory management unit whose loading flushes the address translation cache.
    /// </summary>
    MmuTranslationRegister,

    /// <summary>
    ///  A function code: a number, a data register, SFC or DFC.
    /// </summary>
    FunctionCode,

    /// <summary>
    ///  The level that PTEST searches the translation tables to, which isn't 0.
    /// </summary>
    TableLevel,

    /// <summary>
    ///  CAS2's two sets of a compare register, an update register and an address register.
    /// </summary>
    CompareAndSwapPair,

    /// <summary>
    ///  An address and a packed decimal number's k-factor.
    /// </summary>
    Packed,

    /// <summary>
    ///  A source and a destination floating-point register, or one that is both.
    /// </summary>
    FloatRegisters,

    /// <summary>
    ///  FPCR, FPSR or FPIAR.
    /// </summary>
    FloatControlRegister,

    /// <summary>
    ///  Two or three of FPCR, FPSR and FPIAR.
    /// </summary>
    FloatControlList,

    /// <summary>
    ///  The constants for two or three of FPCR, FPSR and FPIAR, and the list of them.
    /// </summary>
    FloatControlConstants,

    /// <summary>
    ///  A list of floating-point registers, with FP0 in the high bit.
    /// </summary>
    FloatList,

    /// <summary>
    ///  A list of floating-point registers, with FP0 in the low bit.
    /// </summary>
    ReversedFloatList
}
