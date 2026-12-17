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
        ///  Leaves the next program address unqualified.
        /// </summary>
        Idle,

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
        ///  Consumes the BRK or COP signature byte.
        /// </summary>
        DiscardSignature,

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
        ///  Increments the locked value on an unqualified modify clock.
        /// </summary>
        IncrementLocked,

        /// <summary>
        ///  Writes the high modified byte before the low byte.
        /// </summary>
        WriteLockedHigh,

        /// <summary>
        ///  Writes the low modified byte and ends the locked sequence.
        /// </summary>
        WriteLockedLow
    }
}
