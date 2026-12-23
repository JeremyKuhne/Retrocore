// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  How an operand field is encoded.
/// </summary>
public enum OperandFieldKind : byte
{
    /// <summary>
    ///  One byte: an unsigned or signed 8-bit value.
    /// </summary>
    Byte,

    /// <summary>
    ///  A 16-bit value in the CPU's byte order.
    /// </summary>
    Word,

    /// <summary>
    ///  An 8-bit signed displacement from the end of the instruction to a target address.
    /// </summary>
    Relative8,

    /// <summary>
    ///  A 16-bit signed displacement from the end of the instruction to a target address.
    /// </summary>
    Relative16,

    /// <summary>
    ///  An 8-bit signed displacement added to an index register, such as the Z80's <c>[IX+d]</c>. Its operand
    ///  text is empty (zero) or starts with <c>+</c> or <c>-</c>, and it is formatted with its sign.
    /// </summary>
    Displacement8,

    /// <summary>
    ///  A bit number, 0-7, held in bits 3-5 of the last opcode byte, as the Z80's <c>BIT</c>, <c>SET</c> and
    ///  <c>RES</c> hold it; it takes no operand byte.
    /// </summary>
    BitNumber,

    /// <summary>
    ///  A restart address, a multiple of 8 from 0 to <c>$38</c>, held in bits 3-5 of the last opcode byte, as the
    ///  Z80's <c>RST</c> holds it; it takes no operand byte.
    /// </summary>
    Restart,

    /// <summary>
    ///  An MC6809 indexed postbyte followed by 0, 1 or 2 offset or indirect-address bytes (1-3 bytes total).
    /// </summary>
    IndexedPostbyte,

    /// <summary>
    ///  An MC6809 <c>TFR</c> or <c>EXG</c> register-pair postbyte.
    /// </summary>
    RegisterPair,

    /// <summary>
    ///  An MC6809 <c>PSHS</c> or <c>PULS</c> register-list postbyte (bit 6 selects <c>U</c>).
    /// </summary>
    SystemStackMask,

    /// <summary>
    ///  An MC6809 <c>PSHU</c> or <c>PULU</c> register-list postbyte (bit 6 selects <c>S</c>).
    /// </summary>
    UserStackMask,

    /// <summary>
    ///  A restart number, 0-7, held in bits 3-5 of the last opcode byte, as Intel's 8080 <c>RST</c> holds it; it
    ///  takes no operand byte, and its value is the restart's address, eight times the number.
    /// </summary>
    RestartNumber,

    /// <summary>
    ///  An unsigned value held in bits of an opcode word that a bit-pattern line binds, such as a register number;
    ///  it takes no operand byte.
    /// </summary>
    OpcodeBits,

    /// <summary>
    ///  A two's complement value held in bits of an opcode word, such as the 68000's <c>MOVEQ</c> data; it takes
    ///  no operand byte.
    /// </summary>
    SignedOpcodeBits,

    /// <summary>
    ///  A count held in bits of an opcode word where all bits clear mean one more than the largest value they can
    ///  hold, as the 68000's <c>ADDQ</c> reads 0 as 8; it takes no operand byte.
    /// </summary>
    QuickOpcodeBits,

    /// <summary>
    ///  A field in bits of an opcode word that the set's <see cref="ExtensionWordCodec"/> reads, with the extension
    ///  words it selects, such as a 68000 effective address; the class the line names says which bits are valid
    ///  and what extension words they take.
    /// </summary>
    Extended,

    /// <summary>
    ///  A 24-bit value in the CPU's byte order.
    /// </summary>
    Long,

    /// <summary>
    ///  An immediate whose width follows M.
    /// </summary>
    ImmediateM,

    /// <summary>
    ///  An immediate whose width follows X.
    /// </summary>
    ImmediateX,

    /// <summary>
    ///  A fixed one-byte instruction signature, not an address.
    /// </summary>
    Signature,

    /// <summary>
    ///  A 32-bit value in the CPU's byte order.
    /// </summary>
    DoubleWord,

    /// <summary>
    ///  The register-pair postbyte of an HD6309 operation between registers, such as <c>ADDR A,X</c>, which takes
    ///  the pair an 8-bit accumulator is in where the other register has 16 bits.
    /// </summary>
    RegisterOperands,

    /// <summary>
    ///  An HD6309 <c>TFM</c> postbyte naming two registers that both count up, as in <c>TFM X+,Y+</c>.
    /// </summary>
    BlockUp,

    /// <summary>
    ///  An HD6309 <c>TFM</c> postbyte naming two registers that both count down, as in <c>TFM X-,Y-</c>.
    /// </summary>
    BlockDown,

    /// <summary>
    ///  An HD6309 <c>TFM</c> postbyte naming two registers of which the first counts up, as in <c>TFM X+,Y</c>.
    /// </summary>
    BlockOut,

    /// <summary>
    ///  An HD6309 <c>TFM</c> postbyte naming two registers of which the second counts up, as in <c>TFM X,Y+</c>.
    /// </summary>
    BlockIn,

    /// <summary>
    ///  An HD6309 postbyte naming a register, its bit and a memory bit, then a direct-page address, for an
    ///  instruction that changes the register, as in <c>LDBT A,7,FLAGS,2</c>.
    /// </summary>
    BitLoad,

    /// <summary>
    ///  The same operand as <see cref="BitLoad"/> with the postbyte's two bit numbers exchanged, for
    ///  <c>STBT</c>, which changes memory.
    /// </summary>
    BitStore,

    /// <summary>
    ///  A bit number, 0-7, held in bits 5-7 of the last opcode byte, as the MELPS 740's <c>SEB</c> and <c>BBS</c>
    ///  hold it; it takes no operand byte.
    /// </summary>
    HighBitNumber,

    /// <summary>
    ///  The low byte of an address in the last page of the instruction's 8 KB, as in the MELPS 740's
    ///  <c>JSR \label</c>.
    /// </summary>
    SpecialPage
}
