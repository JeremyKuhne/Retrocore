// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  What an operand field of <c>I8086Isa.txt</c>, or of another processor's that shares its codec, holds.
/// </summary>
internal enum I8086OperandClass : byte
{
    /// <summary>
    ///  A byte register (<c>reg8</c>).
    /// </summary>
    ByteRegister,

    /// <summary>
    ///  A word register (<c>reg16</c>).
    /// </summary>
    WordRegister,

    /// <summary>
    ///  A segment register (<c>segment</c>).
    /// </summary>
    Segment,

    /// <summary>
    ///  A byte register or memory, whose size another operand gives (<c>rm8</c>).
    /// </summary>
    ByteOperand,

    /// <summary>
    ///  A word register or memory, whose size the instruction or another operand gives (<c>rm16</c>).
    /// </summary>
    WordOperand,

    /// <summary>
    ///  A byte register, or memory named as a byte (<c>byte-rm</c>).
    /// </summary>
    SizedByteOperand,

    /// <summary>
    ///  A word register, or memory named as a word (<c>word-rm</c>).
    /// </summary>
    SizedWordOperand,

    /// <summary>
    ///  Memory alone (<c>memory</c>).
    /// </summary>
    Memory,

    /// <summary>
    ///  A byte at an offset with no mod reg r/m byte (<c>address8</c>).
    /// </summary>
    ByteAddress,

    /// <summary>
    ///  A word at an offset with no mod reg r/m byte (<c>address16</c>).
    /// </summary>
    WordAddress,

    /// <summary>
    ///  A byte (<c>imm8</c>).
    /// </summary>
    Immediate8,

    /// <summary>
    ///  A byte whose sign the processor extends to a word (<c>signed8</c>).
    /// </summary>
    SignedImmediate8,

    /// <summary>
    ///  A word (<c>imm16</c>).
    /// </summary>
    Immediate16,

    /// <summary>
    ///  A jump's target, from a signed byte (<c>short</c>).
    /// </summary>
    Short,

    /// <summary>
    ///  A jump's or call's target, from a word (<c>near</c>).
    /// </summary>
    Near,

    /// <summary>
    ///  A jump's or call's target, from an offset and a segment (<c>far</c>).
    /// </summary>
    Far,

    /// <summary>
    ///  A word register other than <c>AX</c> (<c>other16</c>), whose place <c>NOP</c> has.
    /// </summary>
    OtherWordRegister,

    /// <summary>
    ///  A segment register that an instruction may load, any but <c>CS</c> (<c>load-segment</c>, the 80286's and the V30's).
    /// </summary>
    LoadedSegment
}
