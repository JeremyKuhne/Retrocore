// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  Everything the core needs to resume, including a bus cycle and an instruction in progress, so snapshots restore
///  exactly.
/// </summary>
internal struct I8086ExecutionState
{
    /// <summary>
    ///  AX, CX, DX, BX, SP, BP, SI and DI, as instructions number them.
    /// </summary>
    internal I8086WordRegisters Registers;

    /// <summary>
    ///  ES, CS, SS and DS, as instructions number them.
    /// </summary>
    internal I8086SegmentRegisters Segments;

    /// <summary>
    ///  The offset of the next byte the execution unit takes from the queue.
    /// </summary>
    internal ushort InstructionPointer;

    /// <summary>
    ///  The offset of the next byte the bus unit fetches.
    /// </summary>
    internal ushort FetchPointer;

    /// <summary>
    ///  The flags, without the bits that always read as one.
    /// </summary>
    internal I8086Flags Flags;

    /// <summary>
    ///  The elapsed clocks.
    /// </summary>
    internal ulong ClockCount;

    /// <summary>
    ///  The input lines now.
    /// </summary>
    internal I8086Signals Signals;

    /// <summary>
    ///  The input lines as the last clock sampled them.
    /// </summary>
    internal I8086Signals SampledSignals;

    /// <summary>
    ///  Whether NMI went high in the last clock.
    /// </summary>
    internal bool RisingNmi;

    /// <summary>
    ///  Whether an NMI edge waits for an instruction boundary.
    /// </summary>
    internal bool PendingNmi;

    /// <summary>
    ///  Whether the running instruction started with TF set, so it ends in a trap.
    /// </summary>
    internal bool PendingTrap;

    /// <summary>
    ///  Whether the last instruction has just set IF, so maskable interrupts wait for the next one.
    /// </summary>
    internal bool InterruptsDelayed;

    /// <summary>
    ///  Whether the last instruction keeps interrupts from being taken before the next one.
    /// </summary>
    internal bool InhibitInterrupts;

    // The bus unit.

    /// <summary>
    ///  The instruction queue, oldest byte lowest.
    /// </summary>
    internal ulong Queue;

    /// <summary>
    ///  The bytes in the queue.
    /// </summary>
    internal byte QueueCount;

    /// <summary>
    ///  The state of the bus cycle in progress.
    /// </summary>
    internal I8086BusState BusState;

    /// <summary>
    ///  What the bus cycle in progress is for.
    /// </summary>
    internal I8086BusCycle Cycle;

    /// <summary>
    ///  What the scheduled bus cycle is for, or <see cref="I8086BusCycle.None"/>.
    /// </summary>
    internal I8086BusCycle NextCycle;

    /// <summary>
    ///  The clocks before the scheduled bus cycle's T1, once the one in progress has ended.
    /// </summary>
    internal byte NextDelay;

    /// <summary>
    ///  The idle clocks since the last bus cycle, up to two, after which the count no longer matters.
    /// </summary>
    internal byte IdleClocks;

    /// <summary>
    ///  The wait states still to run.
    /// </summary>
    internal byte WaitClocks;

    /// <summary>
    ///  Whether the bus has been asked for the bus cycle's data.
    /// </summary>
    internal bool HasTransferred;

    /// <summary>
    ///  Whether T4 follows this T3 or Tw.
    /// </summary>
    internal bool IsLastDataClock;

    /// <summary>
    ///  CS as it was two clocks before the next prefetch's T1, which that prefetch uses.
    /// </summary>
    internal ushort FetchSegment;

    /// <summary>
    ///  Whether HOLD has the bus, from the clock that grants it to the one that sees HOLD low.
    /// </summary>
    internal bool Held;

    /// <summary>
    ///  Whether HLDA is high.
    /// </summary>
    internal bool HoldAcknowledged;

    /// <summary>
    ///  The clocks until HLDA follows <see cref="Held"/>, or 0 when it has.
    /// </summary>
    internal byte HoldDelay;

    /// <summary>
    ///  The clocks until the first T1 that can follow a HOLD that has gone low, or 0.
    /// </summary>
    internal byte HoldRecovery;

    /// <summary>
    ///  Whether the next clock is the first after RESET, in which HOLD comes before the first fetch.
    /// </summary>
    internal bool LeavingReset;

    /// <summary>
    ///  Whether prefetching is suspended.
    /// </summary>
    internal bool Suspended;

    /// <summary>
    ///  Two in the clock HLT ends in, and one until prefetching goes on after it.
    /// </summary>
    internal byte Resuming;

    /// <summary>
    ///  The physical address of the bus cycle in progress.
    /// </summary>
    internal uint Address;

    /// <summary>
    ///  The sideband of the bus cycle in progress.
    /// </summary>
    internal I8086BusAccess Access;

    /// <summary>
    ///  The data of the bus cycle in progress.
    /// </summary>
    internal ushort BusData;

    /// <summary>
    ///  Whether the bus cycle in progress moves the second byte of a word.
    /// </summary>
    internal bool CycleSecondByte;

    /// <summary>
    ///  Whether the execution unit's request ends with the bus cycle in progress.
    /// </summary>
    internal bool CycleEndsRequest;

    // The execution unit's bus request.

    /// <summary>
    ///  What the execution unit asked the bus unit for, or <see cref="I8086BusCycle.None"/>.
    /// </summary>
    internal I8086BusCycle Request;

    /// <summary>
    ///  Whether the request was made in this clock.
    /// </summary>
    internal bool RequestIsNew;

    /// <summary>
    ///  The segment register the request uses, as S4 and S3 report it.
    /// </summary>
    internal I8086Segment RequestSegment;

    /// <summary>
    ///  The segment the request's offset is in, zero for a port, a vector or an acknowledge.
    /// </summary>
    internal ushort RequestBase;

    /// <summary>
    ///  The offset or port of the request's next byte or word.
    /// </summary>
    internal ushort RequestOffset;

    /// <summary>
    ///  Whether the request is for a word.
    /// </summary>
    internal bool RequestWord;

    /// <summary>
    ///  Whether the request's first byte is moving or has moved, and its second is next.
    /// </summary>
    internal bool RequestSecondByte;

    /// <summary>
    ///  The value a request read, or is to write.
    /// </summary>
    internal ushort Operand;

    // The execution unit.

    /// <summary>
    ///  What the execution unit is doing.
    /// </summary>
    internal I8086Phase Phase;

    /// <summary>
    ///  Whether the execution unit waits for its bus request.
    /// </summary>
    internal bool WaitingForBus;

    /// <summary>
    ///  The clocks the execution unit spends before its next step.
    /// </summary>
    internal ushort Delay;

    /// <summary>
    ///  The next step of the routine that is running.
    /// </summary>
    internal byte Step;

    /// <summary>
    ///  The opcode.
    /// </summary>
    internal byte Opcode;

    /// <summary>
    ///  The ModR/M byte.
    /// </summary>
    internal byte ModRM;

    /// <summary>
    ///  Whether the instruction has a memory operand.
    /// </summary>
    internal bool HasMemory;

    /// <summary>
    ///  The memory operand's segment register, after any override.
    /// </summary>
    internal I8086Segment OperandSegment;

    /// <summary>
    ///  The memory operand's offset. Reading a pointer's second word advances it.
    /// </summary>
    internal ushort OperandOffset;

    /// <summary>
    ///  Whether a segment override prefix applies.
    /// </summary>
    internal bool HasOverride;

    /// <summary>
    ///  The segment register the override names.
    /// </summary>
    internal I8086Segment Override;

    /// <summary>
    ///  The repeat prefix, $F2 or $F3, or zero.
    /// </summary>
    internal byte Repeat;

    /// <summary>
    ///  Whether a LOCK prefix applies, or the first of an interrupt's two acknowledge cycles has begun.
    /// </summary>
    internal bool Locked;

    /// <summary>
    ///  Whether LOCK is asserted, a clock after <see cref="Locked"/>.
    /// </summary>
    internal bool LockLine;

    /// <summary>
    ///  Whether the last byte taken as an opcode was a prefix.
    /// </summary>
    internal bool AfterPrefix;

    /// <summary>
    ///  Whether an instruction or a hardware interrupt has been chosen and none of it has run, or RESET or a move has just
    ///  put the program at an address.
    /// </summary>
    internal bool AtBoundary;

    /// <summary>
    ///  Whether the first instruction after RESET or a move is still to be fetched.
    /// </summary>
    internal bool IsStarting;

    /// <summary>
    ///  The offset of the running instruction's first byte, prefixes included.
    /// </summary>
    internal ushort InstructionStart;

    /// <summary>
    ///  Whether a hardware interrupt or a trap is being taken, rather than an instruction run.
    /// </summary>
    internal bool HardwareInterrupt;

    /// <summary>
    ///  Working registers that hold values between steps.
    /// </summary>
    internal ushort TemporaryA;

    /// <inheritdoc cref="TemporaryA"/>
    internal ushort TemporaryB;

    /// <inheritdoc cref="TemporaryA"/>
    internal ushort TemporaryC;

    // What the queue status lines report for the last clock.

    /// <summary>
    ///  What the execution unit did with the queue in this clock.
    /// </summary>
    internal I8086QueueOperation QueueOperation;

    /// <summary>
    ///  The byte it took.
    /// </summary>
    internal byte QueueByte;
}
