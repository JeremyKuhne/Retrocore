// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  The routines that run the instructions. Some instructions go from one to another.
/// </summary>
internal enum V30Routine : byte
{
    /// <summary>
    ///  None: the decoder runs these alone.
    /// </summary>
    Prefix,

    /// <summary>
    ///  An operation of an r/m operand and a register.
    /// </summary>
    Arithmetic,

    /// <summary>
    ///  An operation of AL or AX and an immediate value.
    /// </summary>
    ArithmeticAccumulator,

    /// <summary>
    ///  An operation of an r/m operand and an immediate value.
    /// </summary>
    ArithmeticImmediate,

    /// <summary>
    ///  An operation of a register and an r/m operand.
    /// </summary>
    ArithmeticToRegister,

    /// <summary>
    ///  AAA and AAS.
    /// </summary>
    AsciiAdjust,

    /// <summary>
    ///  AAD.
    /// </summary>
    AsciiAdjustDivide,

    /// <summary>
    ///  AAM.
    /// </summary>
    AsciiAdjustMultiply,

    /// <summary>
    ///  TEST1, CLR1, SET1 and NOT1.
    /// </summary>
    Bit,

    /// <summary>
    ///  BOUND.
    /// </summary>
    Bound,

    /// <summary>
    ///  INT 3.
    /// </summary>
    Breakpoint,

    /// <summary>
    ///  CALL with a far address.
    /// </summary>
    CallFar,

    /// <summary>
    ///  CALL through a far pointer in memory.
    /// </summary>
    CallFarOperand,

    /// <summary>
    ///  CALLN, with which 8080 code calls the V30's own code.
    /// </summary>
    CallNative,

    /// <summary>
    ///  CALL with a displacement.
    /// </summary>
    CallNear,

    /// <summary>
    ///  CALL through an r/m operand.
    /// </summary>
    CallOperand,

    /// <summary>
    ///  CMPS.
    /// </summary>
    CompareString,

    /// <summary>
    ///  INC and DEC of an r/m operand.
    /// </summary>
    Count,

    /// <summary>
    ///  INC and DEC of a word register.
    /// </summary>
    CountRegister,

    /// <summary>
    ///  DAA and DAS.
    /// </summary>
    DecimalAdjust,

    /// <summary>
    ///  ADD4S, SUB4S and CMP4S.
    /// </summary>
    DecimalString,

    /// <summary>
    ///  DIV.
    /// </summary>
    Divide,

    /// <summary>
    ///  IDIV once its magnitudes are there.
    /// </summary>
    DivideAndSign,

    /// <summary>
    ///  IDIV's magnitudes.
    /// </summary>
    DivideMagnitudes,

    /// <summary>
    ///  IDIV.
    /// </summary>
    DivideSigned,

    /// <summary>
    ///  The 8080's DAD.
    /// </summary>
    EmulationAddPair,

    /// <summary>
    ///  The 8080's operations of A and a register or memory.
    /// </summary>
    EmulationArithmetic,

    /// <summary>
    ///  The 8080's operations of A and an immediate byte.
    /// </summary>
    EmulationArithmeticImmediate,

    /// <summary>
    ///  The 8080's CALL.
    /// </summary>
    EmulationCall,

    /// <summary>
    ///  The 8080's conditional calls.
    /// </summary>
    EmulationCallConditional,

    /// <summary>
    ///  The 8080's CMA.
    /// </summary>
    EmulationComplement,

    /// <summary>
    ///  The 8080's INR and DCR.
    /// </summary>
    EmulationCount,

    /// <summary>
    ///  The 8080's INX and DCX.
    /// </summary>
    EmulationCountPair,

    /// <summary>
    ///  The 8080's DAA.
    /// </summary>
    EmulationDecimalAdjust,

    /// <summary>
    ///  The 8080's XCHG.
    /// </summary>
    EmulationExchange,

    /// <summary>
    ///  The 8080's XTHL.
    /// </summary>
    EmulationExchangeStack,

    /// <summary>
    ///  The 8080's IN.
    /// </summary>
    EmulationInput,

    /// <summary>
    ///  BRKEM and CALLN once they have their type.
    /// </summary>
    EmulationInterrupt,

    /// <summary>
    ///  The 8080's JMP.
    /// </summary>
    EmulationJump,

    /// <summary>
    ///  The 8080's conditional jumps.
    /// </summary>
    EmulationJumpConditional,

    /// <summary>
    ///  The 8080's PCHL.
    /// </summary>
    EmulationJumpIndirect,

    /// <summary>
    ///  The 8080's LDA and LHLD.
    /// </summary>
    EmulationLoadDirect,

    /// <summary>
    ///  The 8080's LDAX.
    /// </summary>
    EmulationLoadIndirect,

    /// <summary>
    ///  The 8080's LXI.
    /// </summary>
    EmulationLoadPair,

    /// <summary>
    ///  The 8080's MOV.
    /// </summary>
    EmulationMove,

    /// <summary>
    ///  The 8080's MVI.
    /// </summary>
    EmulationMoveImmediate,

    /// <summary>
    ///  The 8080's OUT.
    /// </summary>
    EmulationOutput,

    /// <summary>
    ///  The 8080's POP of a register pair.
    /// </summary>
    EmulationPop,

    /// <summary>
    ///  The 8080's POP PSW.
    /// </summary>
    EmulationPopFlags,

    /// <summary>
    ///  The 8080's PUSH of a register pair.
    /// </summary>
    EmulationPush,

    /// <summary>
    ///  The 8080's PUSH PSW.
    /// </summary>
    EmulationPushFlags,

    /// <summary>
    ///  The 8080's RST.
    /// </summary>
    EmulationRestart,

    /// <summary>
    ///  The 8080's RET.
    /// </summary>
    EmulationReturn,

    /// <summary>
    ///  The 8080's conditional returns.
    /// </summary>
    EmulationReturnConditional,

    /// <summary>
    ///  The 8080's RLC, RRC, RAL and RAR.
    /// </summary>
    EmulationRotate,

    /// <summary>
    ///  The 8080's SPHL.
    /// </summary>
    EmulationSetStack,

    /// <summary>
    ///  The 8080's STA and SHLD.
    /// </summary>
    EmulationStoreDirect,

    /// <summary>
    ///  The 8080's STAX.
    /// </summary>
    EmulationStoreIndirect,

    /// <summary>
    ///  The end of a repeated string instruction.
    /// </summary>
    EndRepeat,

    /// <summary>
    ///  RETF once its offset is being read.
    /// </summary>
    EndReturnFar,

    /// <summary>
    ///  IRET, and RETEM, once the offset is being read.
    /// </summary>
    EndReturnFromInterrupt,

    /// <summary>
    ///  ENTER as far as its first push.
    /// </summary>
    Enter,

    /// <summary>
    ///  BRKEM, whose steps CALLN runs too.
    /// </summary>
    EnterEmulation,

    /// <summary>
    ///  The rest of ENTER.
    /// </summary>
    EnterFrame,

    /// <summary>
    ///  XCHG of an r/m operand and a register.
    /// </summary>
    Exchange,

    /// <summary>
    ///  XCHG of AX and a register, and NOP.
    /// </summary>
    ExchangeAccumulator,

    /// <summary>
    ///  CBW.
    /// </summary>
    ExtendByte,

    /// <summary>
    ///  CWD.
    /// </summary>
    ExtendWord,

    /// <summary>
    ///  BEXT.
    /// </summary>
    ExtractBits,

    /// <summary>
    ///  The instructions that the ModR/M byte chooses, which have routines of their own.
    /// </summary>
    Group,

    /// <summary>
    ///  IN with an immediate port.
    /// </summary>
    Input,

    /// <summary>
    ///  INS.
    /// </summary>
    InputString,

    /// <summary>
    ///  IN with the port in DX.
    /// </summary>
    InputVariable,

    /// <summary>
    ///  BINS once the field's place is known.
    /// </summary>
    InsertAndStore,

    /// <summary>
    ///  BINS.
    /// </summary>
    InsertBits,

    /// <summary>
    ///  Any interrupt once its type is known.
    /// </summary>
    Interrupt,

    /// <summary>
    ///  INTO.
    /// </summary>
    InterruptOnOverflow,

    /// <summary>
    ///  The conditional jumps.
    /// </summary>
    JumpConditional,

    /// <summary>
    ///  JCXZ.
    /// </summary>
    JumpCountZero,

    /// <summary>
    ///  JMP with a far address.
    /// </summary>
    JumpFar,

    /// <summary>
    ///  JMP through a far pointer in memory.
    /// </summary>
    JumpFarOperand,

    /// <summary>
    ///  JMP with a 16-bit displacement.
    /// </summary>
    JumpNear,

    /// <summary>
    ///  JMP through an r/m operand.
    /// </summary>
    JumpOperand,

    /// <summary>
    ///  JMP with an 8-bit displacement.
    /// </summary>
    JumpShort,

    /// <summary>
    ///  LEAVE.
    /// </summary>
    Leave,

    /// <summary>
    ///  RETEM, which ends 8080 code.
    /// </summary>
    LeaveEmulation,

    /// <summary>
    ///  MOV of an r/m operand to a register.
    /// </summary>
    Load,

    /// <summary>
    ///  LEA.
    /// </summary>
    LoadAddress,

    /// <summary>
    ///  MOV of a byte or word at an immediate offset to AL or AX.
    /// </summary>
    LoadDirect,

    /// <summary>
    ///  LAHF.
    /// </summary>
    LoadFlags,

    /// <summary>
    ///  MOV of an immediate value to a register.
    /// </summary>
    LoadImmediate,

    /// <summary>
    ///  LES and LDS.
    /// </summary>
    LoadPointer,

    /// <summary>
    ///  MOV of an r/m operand to a segment register.
    /// </summary>
    LoadSegment,

    /// <summary>
    ///  LODS.
    /// </summary>
    LoadString,

    /// <summary>
    ///  LOOP.
    /// </summary>
    Loop,

    /// <summary>
    ///  LOOPE and LOOPNE.
    /// </summary>
    LoopWhile,

    /// <summary>
    ///  The interrupt that INTR asks for.
    /// </summary>
    Maskable,

    /// <summary>
    ///  MOVS.
    /// </summary>
    MoveString,

    /// <summary>
    ///  MUL.
    /// </summary>
    Multiply,

    /// <summary>
    ///  The end of every multiplication.
    /// </summary>
    MultiplyFlags,

    /// <summary>
    ///  IMUL of an r/m operand and an immediate value.
    /// </summary>
    MultiplyImmediate,

    /// <summary>
    ///  Both signed multiplications once their operands are there.
    /// </summary>
    MultiplyMagnitudes,

    /// <summary>
    ///  IMUL of an r/m operand and AL or AX.
    /// </summary>
    MultiplySigned,

    /// <summary>
    ///  What a signed multiplication does before its end.
    /// </summary>
    MultiplySignedFlags,

    /// <summary>
    ///  NEG.
    /// </summary>
    Negate,

    /// <summary>
    ///  The interrupt that NMI asks for.
    /// </summary>
    NonMaskable,

    /// <summary>
    ///  NOT.
    /// </summary>
    Not,

    /// <summary>
    ///  The coprocessor's instructions, for which only the operand is read, and the undefined ones.
    /// </summary>
    Nothing,

    /// <summary>
    ///  OUT with an immediate port.
    /// </summary>
    Output,

    /// <summary>
    ///  OUTS.
    /// </summary>
    OutputString,

    /// <summary>
    ///  OUT with the port in DX.
    /// </summary>
    OutputVariable,

    /// <summary>
    ///  POPA.
    /// </summary>
    PopAll,

    /// <summary>
    ///  POPF.
    /// </summary>
    PopFlags,

    /// <summary>
    ///  POP of an r/m operand.
    /// </summary>
    PopOperand,

    /// <summary>
    ///  POP of a word register.
    /// </summary>
    PopRegister,

    /// <summary>
    ///  POP of a segment register.
    /// </summary>
    PopSegment,

    /// <summary>
    ///  PUSHA.
    /// </summary>
    PushAll,

    /// <summary>
    ///  PUSHA from its second register on.
    /// </summary>
    PushAllRest,

    /// <summary>
    ///  Far calls once the address is there.
    /// </summary>
    PushAndJumpFar,

    /// <summary>
    ///  PUSH of an immediate byte.
    /// </summary>
    PushByte,

    /// <summary>
    ///  PUSHF.
    /// </summary>
    PushFlags,

    /// <summary>
    ///  PUSH of an r/m operand.
    /// </summary>
    PushOperand,

    /// <summary>
    ///  PUSH of a word register.
    /// </summary>
    PushRegister,

    /// <summary>
    ///  PUSH of a segment register.
    /// </summary>
    PushSegment,

    /// <summary>
    ///  PUSH of an immediate word.
    /// </summary>
    PushWord,

    /// <summary>
    ///  CMPS with a repeat prefix.
    /// </summary>
    RepeatCompareString,

    /// <summary>
    ///  INS with a repeat prefix.
    /// </summary>
    RepeatInputString,

    /// <summary>
    ///  LODS with a repeat prefix.
    /// </summary>
    RepeatLoadString,

    /// <summary>
    ///  MOVS with a repeat prefix.
    /// </summary>
    RepeatMoveString,

    /// <summary>
    ///  OUTS with a repeat prefix.
    /// </summary>
    RepeatOutputString,

    /// <summary>
    ///  SCAS with a repeat prefix.
    /// </summary>
    RepeatScanString,

    /// <summary>
    ///  STOS with a repeat prefix.
    /// </summary>
    RepeatStoreString,

    /// <summary>
    ///  RET.
    /// </summary>
    Return,

    /// <summary>
    ///  RET and RETF that drop parameters.
    /// </summary>
    ReturnAndDrop,

    /// <summary>
    ///  RETF.
    /// </summary>
    ReturnFar,

    /// <summary>
    ///  IRET.
    /// </summary>
    ReturnFromInterrupt,

    /// <summary>
    ///  ROL4 and ROR4.
    /// </summary>
    RotateDigit,

    /// <summary>
    ///  SCAS.
    /// </summary>
    ScanString,

    /// <summary>
    ///  Shifts by a count once it is there.
    /// </summary>
    ShiftAndStore,

    /// <summary>
    ///  Shifts and rotates by CL.
    /// </summary>
    ShiftByCount,

    /// <summary>
    ///  Shifts and rotates by an immediate byte.
    /// </summary>
    ShiftImmediate,

    /// <summary>
    ///  Shifts and rotates by one.
    /// </summary>
    ShiftOnce,

    /// <summary>
    ///  INT with a type.
    /// </summary>
    SoftwareInterrupt,

    /// <summary>
    ///  MOV of a register to an r/m operand.
    /// </summary>
    Store,

    /// <summary>
    ///  MOV of AL or AX to an immediate offset.
    /// </summary>
    StoreDirect,

    /// <summary>
    ///  SAHF.
    /// </summary>
    StoreFlags,

    /// <summary>
    ///  MOV of an immediate value to an r/m operand.
    /// </summary>
    StoreImmediate,

    /// <summary>
    ///  MOV of a segment register to an r/m operand.
    /// </summary>
    StoreSegment,

    /// <summary>
    ///  STOS.
    /// </summary>
    StoreString,

    /// <summary>
    ///  TEST of an r/m operand and a register.
    /// </summary>
    Test,

    /// <summary>
    ///  TEST of AL or AX and an immediate value.
    /// </summary>
    TestAccumulator,

    /// <summary>
    ///  TEST of an r/m operand and an immediate value.
    /// </summary>
    TestImmediate,

    /// <summary>
    ///  XLAT.
    /// </summary>
    Translate,

    /// <summary>
    ///  The trap after an instruction that started with TF set.
    /// </summary>
    Trap,

    /// <summary>
    ///  WAIT.
    /// </summary>
    Wait
}
