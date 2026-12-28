// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  Everything the processor holds between clocks, copied whole for a snapshot.
/// </summary>
/// <remarks>
///  <para>
///   An instruction is written as straight code that asks for bus cycles and pauses as it goes. When one isn't done yet
///   the code gives up, and once it is done the code runs again from the start, with <see cref="Checkpoint"/>'s
///   registers and with <see cref="Log"/> giving what each step gave before. So this struct says where an instruction
///   has got to without a field for each stage of each instruction, and a fault puts every register back.
///  </para>
/// </remarks>
internal struct I80286ExecutionState
{
    /// <summary>
    ///  The elapsed clocks.
    /// </summary>
    public ulong ClockCount;

    /// <summary>
    ///  The input lines.
    /// </summary>
    public I80286Signals Signals;

    /// <summary>
    ///  The input lines as the last clock sampled them.
    /// </summary>
    public I80286Signals SampledSignals;

    /// <summary>
    ///  Whether HOLD was asserted in each of the last clocks, the latest in bit 0.
    /// </summary>
    public byte HoldHistory;

    /// <summary>
    ///  The last clock of what the processor does by itself after the RESET line.
    /// </summary>
    public ulong ResetEnd;

    /// <summary>
    ///  Whether NMI has risen and its interrupt hasn't been taken.
    /// </summary>
    public bool PendingNmi;

    /// <summary>
    ///  Whether an instruction that waits or repeats has stopped for an interrupt, which then comes even when INTR is
    ///  withdrawn.
    /// </summary>
    public bool Interrupted;

    /// <summary>
    ///  Whether an NMI handler is running, which keeps the next NMI waiting for its <c>IRET</c>.
    /// </summary>
    public bool NmiMasked;

    /// <summary>
    ///  Whether a trap follows the instruction that has just ended.
    /// </summary>
    public bool PendingTrap;

    /// <summary>
    ///  Whether every interrupt waits for an instruction more, after one that loads SS.
    /// </summary>
    public bool InhibitAll;

    /// <summary>
    ///  Whether maskable interrupts wait for an instruction more, after one that sets IF.
    /// </summary>
    public bool InhibitMaskable;

    /// <summary>
    ///  Whether the interrupt being entered is the NMI that ends a shutdown.
    /// </summary>
    public bool LeavesShutdown;

    /// <summary>
    ///  Whether a shutdown's bus cycle is still to be asked for.
    /// </summary>
    public bool ShutdownRequested;

    // The execution unit.

    /// <summary>
    ///  The registers.
    /// </summary>
    public I80286RegisterFile Registers;

    /// <summary>
    ///  The registers as they were when the operation in progress began, or when it last committed what it had done.
    /// </summary>
    public I80286RegisterFile Checkpoint;

    /// <summary>
    ///  What the execution unit is doing.
    /// </summary>
    public I80286Operation Operation;

    /// <summary>
    ///  What the execution unit waits for.
    /// </summary>
    public I80286Wait Wait;

    /// <summary>
    ///  The clock the execution unit goes on in, at the earliest.
    /// </summary>
    public ulong ResumeClock;

    /// <summary>
    ///  The step whose data <see cref="I80286Wait.Data"/> waits for.
    /// </summary>
    public byte WaitStep;

    /// <summary>
    ///  How many steps the operation in progress has taken since it began or committed.
    /// </summary>
    public byte StepCount;

    /// <summary>
    ///  The step after the last whose data has arrived.
    /// </summary>
    public byte DataStep;

    /// <summary>
    ///  What each step gave.
    /// </summary>
    public I80286StepLog Log;

    /// <summary>
    ///  How far the operation in progress has committed: the iterations of a repeated instruction, or a task switch.
    /// </summary>
    public byte Stage;

    /// <summary>
    ///  The instruction in progress.
    /// </summary>
    public I80286Instruction Instruction;

    /// <summary>
    ///  Whether TF was set when the instruction in progress began.
    /// </summary>
    public bool Trapping;

    /// <summary>
    ///  Where the interrupt chosen, or being entered, comes from.
    /// </summary>
    public I80286InterruptSource Source;

    /// <summary>
    ///  The interrupt's vector.
    /// </summary>
    public byte Vector;

    /// <summary>
    ///  The exception's error code.
    /// </summary>
    public ushort ErrorCode;

    /// <summary>
    ///  Whether the exception has an error code.
    /// </summary>
    public bool HasErrorCode;

    // The instruction unit.

    /// <summary>
    ///  The operand and transfer flags of the instruction being decoded.
    /// </summary>
    public byte DecodeShape;

    /// <summary>
    ///  What it takes next.
    /// </summary>
    public I80286DecodeStage DecodeStage;

    /// <summary>
    ///  Whether decoding has stopped, after an instruction that may go elsewhere or one it could not decode.
    /// </summary>
    public bool DecodeStopped;

    /// <summary>
    ///  The offset in CS of the next byte to decode.
    /// </summary>
    public uint DecodeOffset;

    /// <summary>
    ///  The decoded instructions.
    /// </summary>
    public I80286InstructionQueue Decoded;

    /// <summary>
    ///  The slot of the oldest decoded instruction.
    /// </summary>
    public byte DecodedHead;

    /// <summary>
    ///  How many there are.
    /// </summary>
    public byte DecodedCount;

    // The bus unit.

    /// <summary>
    ///  The prefetched bytes, the next in the low byte.
    /// </summary>
    public ulong Queue;

    /// <summary>
    ///  How many there are.
    /// </summary>
    public byte QueueCount;

    /// <summary>
    ///  How many there are with those that fetches in progress will bring.
    /// </summary>
    public byte QueueReserved;

    /// <summary>
    ///  Whether prefetching has stopped.
    /// </summary>
    public bool FetchStopped;

    /// <summary>
    ///  The offset in CS of the next bytes to fetch, past $FFFF at the end of a full segment.
    /// </summary>
    public uint FetchOffset;

    /// <summary>
    ///  The cycle the execution unit has asked for and the bus unit has not taken.
    /// </summary>
    public I80286BusOperation Request;

    /// <summary>
    ///  The cycle the bus unit runs next.
    /// </summary>
    public I80286BusOperation Next;

    /// <summary>
    ///  The clock <see cref="Next"/> can start in.
    /// </summary>
    public ulong NextClock;

    /// <summary>
    ///  The cycle in progress, or the last one.
    /// </summary>
    public I80286BusOperation Current;

    /// <summary>
    ///  The state of the bus.
    /// </summary>
    public I80286BusState BusState;

    /// <summary>
    ///  The Tc states still to come that the bus asked for.
    /// </summary>
    public byte WaitClocks;

    /// <summary>
    ///  Whether the Tc in progress is its cycle's last.
    /// </summary>
    public bool IsLastCommand;

    /// <summary>
    ///  Whether the last cycle was locked to the next.
    /// </summary>
    public bool IsBusLocked;

    /// <summary>
    ///  The data of the last bus cycle.
    /// </summary>
    public ushort BusData;

    /// <summary>
    ///  The data of the last read the execution unit asked for.
    /// </summary>
    public ushort Latch;
}
