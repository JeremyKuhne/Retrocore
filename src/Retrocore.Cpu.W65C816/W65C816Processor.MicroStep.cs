// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    /// <summary>
    ///  The bus intent and completion action of one scheduled clock.
    /// </summary>
    private enum MicroStep : byte
    {
        /// <summary>
        ///  Fetches a new opcode.
        /// </summary>
        Opcode,

        /// <summary>
        ///  Reads with both program and data qualifiers on interrupt or reset entry without decoding the byte.
        /// </summary>
        DiscardOpcode,

        /// <summary>
        ///  Leaves the next program address unqualified.
        /// </summary>
        Idle,

        /// <summary>
        ///  Leaves the bus idle and either enters WAI or schedules the last idle clock if an interrupt is active.
        /// </summary>
        Wait,

        /// <summary>
        ///  Finishes STP and stops execution until reset.
        /// </summary>
        Stop,

        /// <summary>
        ///  Performs an implied operation on an internal clock.
        /// </summary>
        Implied,

        /// <summary>
        ///  Fetches the first operand byte into the low latch.
        /// </summary>
        OperandLow,

        /// <summary>
        ///  Fetches the second operand byte into the high latch.
        /// </summary>
        OperandHigh,

        /// <summary>
        ///  Fetches the first immediate byte and completes a byte load.
        /// </summary>
        LoadImmediateLow,

        /// <summary>
        ///  Fetches the second immediate byte and completes a word load.
        /// </summary>
        LoadImmediateHigh,

        /// <summary>
        ///  Applies an already fetched REP or SEP mask.
        /// </summary>
        StatusMask,

        /// <summary>
        ///  Reads and discards the BRK or COP signature byte.
        /// </summary>
        DiscardSignature,

        /// <summary>
        ///  Skips WDM's second byte on an unqualified clock, as observed in the pinned 42 trace.
        /// </summary>
        SkipSignature,

        /// <summary>
        ///  Leaves the last consumed program address unqualified.
        /// </summary>
        IdlePreviousProgram,

        /// <summary>
        ///  Pushes the high byte of JSR's return offset.
        /// </summary>
        PushReturnHigh,

        /// <summary>
        ///  Pushes the low byte of JSR's return offset and installs its target.
        /// </summary>
        JumpAfterPushReturnLow,

        /// <summary>
        ///  Pushes the program bank of a native interrupt frame.
        /// </summary>
        PushProgramBank,

        /// <summary>
        ///  Pushes the high byte of the current PC.
        /// </summary>
        PushProgramHigh,

        /// <summary>
        ///  Pushes the low byte of the current PC.
        /// </summary>
        PushProgramLow,

        /// <summary>
        ///  Pushes interrupt status and enters bank zero with IRQ masked and decimal clear.
        /// </summary>
        PushInterruptStatus,

        /// <summary>
        ///  Pushes the status for a hardware interrupt, with the emulation-mode break bit clear.
        /// </summary>
        PushHardwareStatus,

        /// <summary>
        ///  Reads the stack instead of writing it and decrements S during reset.
        /// </summary>
        ResetStackRead,

        /// <summary>
        ///  Pulls the low vector byte on an asserted VPB bus read.
        /// </summary>
        VectorLow,

        /// <summary>
        ///  Pulls the high vector byte and starts at the vector.
        /// </summary>
        VectorHigh,

        /// <summary>
        ///  Pulls and installs the status before reading the rest of the return frame.
        /// </summary>
        PullStatus,

        /// <summary>
        ///  Pulls the low byte of the return PC.
        /// </summary>
        PullProgramLow,

        /// <summary>
        ///  Pulls the high byte of the return PC and finishes an emulation frame.
        /// </summary>
        PullProgramHigh,

        /// <summary>
        ///  Pulls the program bank and finishes a native frame.
        /// </summary>
        PullProgramBank,

        /// <summary>
        ///  Reads the low data byte with MLB asserted.
        /// </summary>
        ReadLockedLow,

        /// <summary>
        ///  Reads the high data byte with MLB asserted.
        /// </summary>
        ReadLockedHigh,

        /// <summary>
        ///  Changes the locked value on an unqualified modify clock.
        /// </summary>
        ModifyLocked,

        /// <summary>
        ///  Changes the accumulator in place on an internal clock.
        /// </summary>
        ModifyAccumulator,

        /// <summary>
        ///  Writes the high modified byte before the low byte.
        /// </summary>
        WriteLockedHigh,

        /// <summary>
        ///  Writes the low modified byte and ends the locked sequence.
        /// </summary>
        WriteLockedLow,

        /// <summary>
        ///  Fetches a near jump's high operand byte and installs its target.
        /// </summary>
        JumpWordHigh,

        /// <summary>
        ///  Fetches a long jump's bank operand and installs its target.
        /// </summary>
        JumpLongBank,

        /// <summary>
        ///  Fetches a long call's bank operand before saving the return offset.
        /// </summary>
        CallBank,

        /// <summary>
        ///  Leaves the address of the last stack write unqualified.
        /// </summary>
        IdleLastPush,

        /// <summary>
        ///  Pushes the low return byte and transfers control to the long call's target.
        /// </summary>
        JumpLongAfterPushReturnLow,

        /// <summary>
        ///  Reads the low byte of an indirect jump target.
        /// </summary>
        IndirectTargetLow,

        /// <summary>
        ///  Reads the high byte of an indirect jump target.
        /// </summary>
        IndirectTargetHigh,

        /// <summary>
        ///  Reads the bank byte of an indirect long jump target.
        /// </summary>
        IndirectTargetBank,

        /// <summary>
        ///  Fetches a short branch displacement and schedules the taken path.
        /// </summary>
        BranchOffset,

        /// <summary>
        ///  Completes the taken short branch.
        /// </summary>
        BranchShort,

        /// <summary>
        ///  Applies a word displacement to the PC, leaving the program bank unchanged.
        /// </summary>
        BranchLong,

        /// <summary>
        ///  Leaves the last pulled stack address unqualified and advances to the saved offset plus one.
        /// </summary>
        ReturnWithinBank,

        /// <summary>
        ///  Pushes the high byte of a register or effective address.
        /// </summary>
        PushValueHigh,

        /// <summary>
        ///  Pushes the low byte of a register or effective address.
        /// </summary>
        PushValueLow,

        /// <summary>
        ///  Pulls the low byte of a register value, finishing a byte pull.
        /// </summary>
        PullValueLow,

        /// <summary>
        ///  Pulls the high byte and finishes a word pull.
        /// </summary>
        PullValueHigh,

        /// <summary>
        ///  Resolves PER's relative operand to an offset without changing the PC.
        /// </summary>
        RelativeStackAddress,

        /// <summary>
        ///  Reads the low byte of a PEI pointer from bank zero.
        /// </summary>
        DirectStackPointerLow,

        /// <summary>
        ///  Reads the high byte of a PEI pointer without direct-page wrapping.
        /// </summary>
        DirectStackPointerHigh,

        /// <summary>
        ///  Resolves a direct-page or stack-relative base from its program operand.
        /// </summary>
        MemoryOffset,

        /// <summary>
        ///  Completes a 16-bit memory offset or indexed base.
        /// </summary>
        MemoryAddressHigh,

        /// <summary>
        ///  Completes an explicitly banked memory operand.
        /// </summary>
        MemoryAddressBank,

        /// <summary>
        ///  Fetches the low byte of a memory operand's pointer.
        /// </summary>
        MemoryPointerLow,

        /// <summary>
        ///  Fetches the high byte of a memory operand's pointer.
        /// </summary>
        MemoryPointerHigh,

        /// <summary>
        ///  Fetches an indirect long address's bank.
        /// </summary>
        MemoryPointerBank,

        /// <summary>
        ///  Leaves the intermediate index address unqualified.
        /// </summary>
        IndexedMemoryIdle,

        /// <summary>
        ///  Reads the low operand byte and completes a byte load.
        /// </summary>
        ReadMemoryLow,

        /// <summary>
        ///  Reads the high operand byte and completes a word load.
        /// </summary>
        ReadMemoryHigh,

        /// <summary>
        ///  Writes a store's low byte before its optional high byte.
        /// </summary>
        WriteMemoryLow,

        /// <summary>
        ///  Writes a word store's high byte.
        /// </summary>
        WriteMemoryHigh,

        /// <summary>
        ///  Reads a block move byte from the source bank and X.
        /// </summary>
        BlockRead,

        /// <summary>
        ///  Writes a block move byte to the destination bank and Y.
        /// </summary>
        BlockWrite,

        /// <summary>
        ///  Leaves the last block move destination unqualified.
        /// </summary>
        BlockIdle,

        /// <summary>
        ///  Finishes a block move byte and loops to the opcode if more remain.
        /// </summary>
        BlockFinish
    }
}
