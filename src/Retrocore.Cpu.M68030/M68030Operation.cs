// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  What an opcode word has the 68030 do. An entry covers every size and address that one method handles.
/// </summary>
internal enum M68030Operation : byte
{
    /// <summary>
    ///  No instruction: the illegal instruction exception.
    /// </summary>
    Illegal,

    /// <summary>
    ///  <c>ORI</c>, <c>ANDI</c>, <c>SUBI</c>, <c>ADDI</c>, <c>EORI</c> and <c>CMPI</c>.
    /// </summary>
    ImmediateOperation,

    /// <summary>
    ///  <c>ORI</c>, <c>ANDI</c> and <c>EORI</c> to CCR or SR.
    /// </summary>
    ImmediateToStatus,

    /// <summary>
    ///  <c>CMP2</c> and <c>CHK2</c>.
    /// </summary>
    CompareBounds,

    /// <summary>
    ///  <c>CAS</c>.
    /// </summary>
    CompareAndSwap,

    /// <summary>
    ///  <c>CAS2</c>.
    /// </summary>
    CompareAndSwapPair,

    /// <summary>
    ///  <c>MOVES</c>.
    /// </summary>
    MoveSpace,

    /// <summary>
    ///  <c>BTST</c>, <c>BCHG</c>, <c>BCLR</c> and <c>BSET</c>.
    /// </summary>
    Bit,

    /// <summary>
    ///  <c>MOVEP</c>.
    /// </summary>
    MovePeripheral,

    /// <summary>
    ///  <c>MOVE</c>.
    /// </summary>
    Move,

    /// <summary>
    ///  <c>MOVEA</c>.
    /// </summary>
    MoveAddress,

    /// <summary>
    ///  <c>MOVEQ</c>.
    /// </summary>
    MoveQuick,

    /// <summary>
    ///  <c>NEGX</c>.
    /// </summary>
    NegateExtended,

    /// <summary>
    ///  <c>CLR</c>.
    /// </summary>
    Clear,

    /// <summary>
    ///  <c>NEG</c>.
    /// </summary>
    Negate,

    /// <summary>
    ///  <c>NOT</c>.
    /// </summary>
    Not,

    /// <summary>
    ///  <c>TST</c>.
    /// </summary>
    Test,

    /// <summary>
    ///  <c>MOVE</c> from SR or CCR.
    /// </summary>
    MoveFromStatus,

    /// <summary>
    ///  <c>MOVE</c> to CCR.
    /// </summary>
    MoveToConditionCodes,

    /// <summary>
    ///  <c>MOVE</c> to SR.
    /// </summary>
    MoveToStatus,

    /// <summary>
    ///  <c>CHK</c>.
    /// </summary>
    Check,

    /// <summary>
    ///  <c>LEA</c>.
    /// </summary>
    LoadAddress,

    /// <summary>
    ///  <c>PEA</c>.
    /// </summary>
    PushAddress,

    /// <summary>
    ///  <c>NBCD</c>.
    /// </summary>
    NegateDecimal,

    /// <summary>
    ///  <c>SWAP</c>.
    /// </summary>
    Swap,

    /// <summary>
    ///  <c>EXT</c> and <c>EXTB</c>.
    /// </summary>
    SignExtend,

    /// <summary>
    ///  <c>MOVEM</c> to memory.
    /// </summary>
    StoreRegisters,

    /// <summary>
    ///  <c>MOVEM</c> from memory.
    /// </summary>
    LoadRegisters,

    /// <summary>
    ///  <c>TAS</c>.
    /// </summary>
    TestAndSet,

    /// <summary>
    ///  <c>MULU.L</c> and <c>MULS.L</c>.
    /// </summary>
    MultiplyLong,

    /// <summary>
    ///  <c>DIVU.L</c> and <c>DIVS.L</c>.
    /// </summary>
    DivideLong,

    /// <summary>
    ///  <c>BKPT</c>.
    /// </summary>
    Breakpoint,

    /// <summary>
    ///  <c>TRAP</c>.
    /// </summary>
    Trap,

    /// <summary>
    ///  <c>LINK</c>.
    /// </summary>
    Link,

    /// <summary>
    ///  <c>UNLK</c>.
    /// </summary>
    Unlink,

    /// <summary>
    ///  <c>MOVE</c> to and from USP.
    /// </summary>
    MoveUserStack,

    /// <summary>
    ///  <c>MOVEC</c>.
    /// </summary>
    MoveControl,

    /// <summary>
    ///  <c>RESET</c>.
    /// </summary>
    ResetDevices,

    /// <summary>
    ///  <c>NOP</c>.
    /// </summary>
    NoOperation,

    /// <summary>
    ///  <c>STOP</c>.
    /// </summary>
    Stop,

    /// <summary>
    ///  <c>RTE</c>.
    /// </summary>
    ReturnFromException,

    /// <summary>
    ///  <c>RTD</c>.
    /// </summary>
    ReturnAndDeallocate,

    /// <summary>
    ///  <c>RTS</c>.
    /// </summary>
    Return,

    /// <summary>
    ///  <c>TRAPV</c>.
    /// </summary>
    TrapOnOverflow,

    /// <summary>
    ///  <c>RTR</c>.
    /// </summary>
    ReturnAndRestore,

    /// <summary>
    ///  <c>JSR</c>.
    /// </summary>
    JumpToSubroutine,

    /// <summary>
    ///  <c>JMP</c>.
    /// </summary>
    Jump,

    /// <summary>
    ///  <c>ADDQ</c> and <c>SUBQ</c>.
    /// </summary>
    AddQuick,

    /// <summary>
    ///  The <c>Scc</c> instructions.
    /// </summary>
    SetOnCondition,

    /// <summary>
    ///  The <c>DBcc</c> instructions.
    /// </summary>
    DecrementAndBranch,

    /// <summary>
    ///  The <c>TRAPcc</c> instructions.
    /// </summary>
    TrapOnCondition,

    /// <summary>
    ///  The <c>Bcc</c> instructions and <c>BRA</c>.
    /// </summary>
    Branch,

    /// <summary>
    ///  <c>BSR</c>.
    /// </summary>
    BranchToSubroutine,

    /// <summary>
    ///  <c>OR</c>, <c>AND</c>, <c>EOR</c>, <c>ADD</c>, <c>SUB</c> and <c>CMP</c> to a data register.
    /// </summary>
    OperateToData,

    /// <summary>
    ///  The same but <c>CMP</c>, from a data register.
    /// </summary>
    OperateFromData,

    /// <summary>
    ///  <c>ADDA</c>, <c>SUBA</c> and <c>CMPA</c>.
    /// </summary>
    OperateToAddress,

    /// <summary>
    ///  <c>ADDX</c> and <c>SUBX</c>.
    /// </summary>
    OperateExtended,

    /// <summary>
    ///  <c>ABCD</c> and <c>SBCD</c>.
    /// </summary>
    OperateDecimal,

    /// <summary>
    ///  <c>CMPM</c>.
    /// </summary>
    CompareMemory,

    /// <summary>
    ///  <c>MULU.W</c> and <c>MULS.W</c>.
    /// </summary>
    Multiply,

    /// <summary>
    ///  <c>DIVU.W</c> and <c>DIVS.W</c>.
    /// </summary>
    Divide,

    /// <summary>
    ///  <c>PACK</c>.
    /// </summary>
    Pack,

    /// <summary>
    ///  <c>UNPK</c>.
    /// </summary>
    Unpack,

    /// <summary>
    ///  <c>EXG</c>.
    /// </summary>
    Exchange,

    /// <summary>
    ///  The shifts and rotates of a data register.
    /// </summary>
    Shift,

    /// <summary>
    ///  The shifts and rotates of a word in memory.
    /// </summary>
    ShiftMemory,

    /// <summary>
    ///  The bit field instructions.
    /// </summary>
    BitField,

    /// <summary>
    ///  An opcode of line A: an exception for software to run something by.
    /// </summary>
    LineA,

    /// <summary>
    ///  An opcode of line F: a coprocessor's or the memory management unit's.
    /// </summary>
    LineF
}
