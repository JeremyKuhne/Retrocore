// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  Everything the core needs to resume, including a bus cycle and an instruction in progress, so snapshots restore
///  exactly.
/// </summary>
internal struct V30ExecutionState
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
    ///  The flags, MD included, without the bits that always read the same.
    /// </summary>
    internal I8086Flags Flags;

    /// <summary>
    ///  Flags that a routine has written and the register shows in the next clock.
    /// </summary>
    internal I8086Flags NewFlags;

    /// <summary>
    ///  Whether there are <see cref="NewFlags"/>.
    /// </summary>
    internal bool HasNewFlags;

    /// <summary>
    ///  The flags as they stood when this clock began, which the choice of the next instruction uses.
    /// </summary>
    internal I8086Flags DecodeFlags;

    /// <summary>
    ///  Whether popped flags may change MD: from BRKEM to RETEM.
    /// </summary>
    internal bool ModeWritable;

    /// <summary>
    ///  The elapsed clocks.
    /// </summary>
    internal ulong ClockCount;

    /// <summary>
    ///  The input lines now.
    /// </summary>
    internal I8086Signals Signals;

    /// <summary>
    ///  The input lines as this clock sampled them.
    /// </summary>
    internal I8086Signals SampledSignals;

    // Interrupts.

    /// <summary>
    ///  Whether an NMI edge waits to be taken.
    /// </summary>
    internal bool PendingNmi;

    /// <summary>
    ///  <see cref="PendingNmi"/> as the last clock ended.
    /// </summary>
    internal bool SampledNmi;

    /// <summary>
    ///  <see cref="SampledNmi"/> a clock earlier still, which an instruction's end uses.
    /// </summary>
    internal bool EarlierNmi;

    /// <summary>
    ///  INTR in the last clock.
    /// </summary>
    internal bool SampledIntr;

    /// <summary>
    ///  Whether the running instruction started with TF set, so it ends in a trap.
    /// </summary>
    internal bool InstructionTrap;

    /// <summary>
    ///  Whether the instruction that has ended asked for a trap.
    /// </summary>
    internal bool PendingTrap;

    /// <summary>
    ///  Whether the instruction keeps interrupts from being taken before the next one.
    /// </summary>
    internal bool InhibitInterrupts;

    /// <summary>
    ///  Whether IF, as the ending instruction found it, allows INTR.
    /// </summary>
    internal bool BoundaryAllowsIntr;

    /// <summary>
    ///  Whether what follows the running instruction has been decided.
    /// </summary>
    internal bool HasBoundary;

    /// <summary>
    ///  What follows it.
    /// </summary>
    internal V30Interrupt Boundary;

    /// <summary>
    ///  TF when that was decided.
    /// </summary>
    internal bool BoundaryTrap;

    /// <summary>
    ///  The clock in which that was decided.
    /// </summary>
    internal ulong BoundaryClock;

    /// <summary>
    ///  Whether a hardware interrupt or a trap is being taken, rather than an instruction run.
    /// </summary>
    internal bool HardwareInterrupt;

    /// <summary>
    ///  Whether an interrupt's first acknowledge cycle has begun and its second has not.
    /// </summary>
    internal bool InterruptLocked;

    // HLT.

    /// <summary>
    ///  Whether the processor has halted.
    /// </summary>
    internal bool Halted;

    /// <summary>
    ///  The first clock in which HLT's bus cycle can be shown, or 0 when none is due.
    /// </summary>
    internal ulong HaltAnnouncement;

    /// <summary>
    ///  The clock in which HLT ends, or 0 when nothing has woken the processor.
    /// </summary>
    internal ulong HaltWake;

    /// <summary>
    ///  The clocks in which a prefetch already chosen can still begin.
    /// </summary>
    internal byte HaltFetches;

    /// <summary>
    ///  The clocks before prefetching goes on after INTR woke the processor, or 0.
    /// </summary>
    internal byte HaltResume;

    /// <summary>
    ///  Whether an NMI came with an INTR that is masked, which can cost a clock.
    /// </summary>
    internal bool HaltNmiWait;

    /// <summary>
    ///  The state shown for HLT's bus cycle, which moves nothing.
    /// </summary>
    internal I8086BusState HaltState;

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
    ///  The fetched bytes on their way to the queue.
    /// </summary>
    internal ushort ArrivingData;

    /// <summary>
    ///  How many they are.
    /// </summary>
    internal byte ArrivingBytes;

    /// <summary>
    ///  The clocks until they are in the queue. A routine can take them a clock early.
    /// </summary>
    internal byte ArrivalDelay;

    /// <summary>
    ///  The clocks before a prefetch can begin.
    /// </summary>
    internal byte FetchDelay;

    /// <summary>
    ///  The clocks until prefetching is suspended, plus one, or 0.
    /// </summary>
    internal byte SuspendDelay;

    /// <summary>
    ///  Whether prefetching is suspended.
    /// </summary>
    internal bool Suspended;

    /// <summary>
    ///  What a queue flush that has been asked for waits for.
    /// </summary>
    internal V30FlushWait FlushWait;

    /// <summary>
    ///  The clocks it still waits.
    /// </summary>
    internal byte FlushDelay;

    /// <summary>
    ///  Where it fetches from.
    /// </summary>
    internal ushort FlushTarget;

    /// <summary>
    ///  Whether that address came from memory, and so reaches the bus unit later.
    /// </summary>
    internal bool FlushFromOperand;

    /// <summary>
    ///  Whether that address was just added up.
    /// </summary>
    internal bool FlushFromSum;

    /// <summary>
    ///  Whether an interrupt's routine may begin before it.
    /// </summary>
    internal bool FlushOverlapsInterrupt;

    /// <summary>
    ///  Whether prefetching is to be suspended as soon as it is done.
    /// </summary>
    internal bool SuspendAfterFlush;

    /// <summary>
    ///  The clock in which a routine last read IP.
    /// </summary>
    internal ulong PointerClock;

    /// <summary>
    ///  The clock in which CS last changed.
    /// </summary>
    internal ulong CodeSegmentClock;

    /// <summary>
    ///  CS before that, which a prefetch in the next clock still uses.
    /// </summary>
    internal ushort EarlierCodeSegment;

    /// <summary>
    ///  Whether it changed to a word read from memory that has not been fetched from.
    /// </summary>
    internal bool CodeSegmentFromOperand;

    /// <summary>
    ///  The state of the bus cycle in progress.
    /// </summary>
    internal I8086BusState BusState;

    /// <summary>
    ///  What the bus cycle in progress, or the last one, is for.
    /// </summary>
    internal I8086BusCycle Cycle;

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
    ///  Whether HLDRQ has the bus, from the clock that grants it to the one that sees HLDRQ low.
    /// </summary>
    internal bool Held;

    /// <summary>
    ///  Whether HLDAK is high.
    /// </summary>
    internal bool HoldAcknowledged;

    /// <summary>
    ///  The clocks until HLDAK follows <see cref="Held"/>, or 0 when it has.
    /// </summary>
    internal byte HoldDelay;

    /// <summary>
    ///  Whether the next clock is the first after RESET, in which HLDRQ comes before the first fetch.
    /// </summary>
    internal bool LeavingReset;

    /// <summary>
    ///  The clocks until the first T1 that can follow a HLDRQ that has gone low, or 0.
    /// </summary>
    internal byte HoldRecovery;

    /// <summary>
    ///  Whether a bus cycle that waits goes before a HLDRQ, because the last one has only just ended.
    /// </summary>
    internal bool HoldYields;

    // The execution unit's requests: one the bus unit works on and one behind it.

    /// <summary>
    ///  Whether the bus unit has a request.
    /// </summary>
    internal bool HasRequest;

    /// <summary>
    ///  The request.
    /// </summary>
    internal V30Request Request;

    /// <summary>
    ///  The clocks until it can begin.
    /// </summary>
    internal byte RequestDelay;

    /// <summary>
    ///  At or below this many of them, no prefetch may begin.
    /// </summary>
    internal byte ReserveDelay;

    /// <summary>
    ///  Whether its first byte has moved and its second is next.
    /// </summary>
    internal bool SecondByte;

    /// <summary>
    ///  Whether its write has been accepted, in the last T3 or Tw.
    /// </summary>
    internal bool WriteAccepted;

    /// <summary>
    ///  Whether the data of its write is there.
    /// </summary>
    internal bool HasWriteData;

    /// <summary>
    ///  The data of its write.
    /// </summary>
    internal ushort WriteData;

    /// <summary>
    ///  The first byte of its read.
    /// </summary>
    internal ushort ReadData;

    /// <summary>
    ///  Whether another request waits behind it.
    /// </summary>
    internal bool HasQueuedRequest;

    /// <summary>
    ///  That request.
    /// </summary>
    internal V30Request QueuedRequest;

    /// <summary>
    ///  The clocks until that one can begin.
    /// </summary>
    internal byte QueuedDelay;

    /// <summary>
    ///  Whether the data of its write is there.
    /// </summary>
    internal bool QueuedHasData;

    /// <summary>
    ///  The data of its write.
    /// </summary>
    internal ushort QueuedData;

    /// <summary>
    ///  Whether it writes what the request before it reads.
    /// </summary>
    internal bool QueuedForwards;

    /// <summary>
    ///  Words read and not yet taken, oldest lowest.
    /// </summary>
    internal uint ReadResults;

    /// <summary>
    ///  How many they are.
    /// </summary>
    internal byte ReadCount;

    // The execution unit's side of memory.

    /// <summary>
    ///  The offset or port of the next request.
    /// </summary>
    internal ushort Offset;

    /// <summary>
    ///  The clock in which it was set.
    /// </summary>
    internal ulong OffsetClock;

    /// <summary>
    ///  Whether no request has used it.
    /// </summary>
    internal bool HasOffset;

    /// <summary>
    ///  The word last read, or the next to write.
    /// </summary>
    internal ushort Operand;

    /// <summary>
    ///  The clock in which it was set.
    /// </summary>
    internal ulong OperandClock;

    /// <summary>
    ///  Whether nothing has used it.
    /// </summary>
    internal bool HasOperand;

    /// <summary>
    ///  Whether the next word read goes to <see cref="Operand"/> as it comes.
    /// </summary>
    internal bool LatchRead;

    // The execution unit.

    /// <summary>
    ///  What the execution unit is doing.
    /// </summary>
    internal V30Phase Phase;

    /// <summary>
    ///  Whether an instruction or an interrupt has begun and not ended.
    /// </summary>
    internal bool InInstruction;

    /// <summary>
    ///  Whether an instruction or an interrupt has been chosen and none of it has run, or a move has just put the
    ///  program at an address.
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
    ///  Whether the running instruction is one of the V30's rather than the 8080's.
    /// </summary>
    internal bool IsNative;

    /// <summary>
    ///  The clocks the execution unit spends before its next step.
    /// </summary>
    internal ushort Delay;

    /// <summary>
    ///  Whether the last clock took an opcode, which the next one decodes.
    /// </summary>
    internal bool HasOpcode;

    /// <summary>
    ///  The clocks an opcode that ModR/M extends takes to decode, once.
    /// </summary>
    internal byte Decoding;

    /// <summary>
    ///  The routine that is running.
    /// </summary>
    internal V30Routine Routine;

    /// <summary>
    ///  Its next step.
    /// </summary>
    internal byte Step;

    /// <summary>
    ///  The step after the one that is running.
    /// </summary>
    internal byte NextStep;

    /// <summary>
    ///  Whether the step that ran could not finish, and is run again.
    /// </summary>
    internal bool Stalled;

    /// <summary>
    ///  Whether it could not because of a transfer in progress.
    /// </summary>
    internal bool AwaitingOperand;

    /// <summary>
    ///  Whether the step waited for a write that has now been accepted.
    /// </summary>
    internal bool AfterWriteWait;

    /// <summary>
    ///  Whether the step before this one did, and this one follows it directly.
    /// </summary>
    internal bool AfterWriteWaitStep;

    /// <summary>
    ///  Whether the step before the routine's last has run.
    /// </summary>
    internal bool Ending;

    /// <summary>
    ///  Whether a request was pending then, so the next opcode can't be taken with the last step.
    /// </summary>
    internal bool EndedOnRequest;

    /// <summary>
    ///  The opcode.
    /// </summary>
    internal byte Opcode;

    /// <summary>
    ///  Whether it followed 0F, or ED in 8080 mode.
    /// </summary>
    internal bool IsExtended;

    /// <summary>
    ///  The ModR/M byte.
    /// </summary>
    internal byte ModRM;

    /// <summary>
    ///  What the opcode decodes to.
    /// </summary>
    internal V30OpcodeInfo Info;

    /// <summary>
    ///  The operation the opcode or its ModR/M byte selects.
    /// </summary>
    internal V30Operation Operation;

    /// <summary>
    ///  Whether the instruction works on words.
    /// </summary>
    internal bool IsWord;

    /// <summary>
    ///  Whether the instruction has a memory operand.
    /// </summary>
    internal bool HasMemory;

    /// <summary>
    ///  Whether a byte instruction uses a whole register all the same: FE's calls, jumps and pushes.
    /// </summary>
    internal bool WholeRegister;

    /// <summary>
    ///  Whether the write of the memory operand has been asked for before its data was there.
    /// </summary>
    internal bool WriteReserved;

    /// <summary>
    ///  The memory operand's offset.
    /// </summary>
    internal ushort EffectiveAddress;

    /// <summary>
    ///  The memory operand's segment register, before any override.
    /// </summary>
    internal I8086Segment OperandSegment;

    /// <summary>
    ///  Whether a segment override prefix applies.
    /// </summary>
    internal bool HasOverride;

    /// <summary>
    ///  The segment register the override names.
    /// </summary>
    internal I8086Segment Override;

    /// <summary>
    ///  The repeat prefix, or zero.
    /// </summary>
    internal byte Repeat;

    /// <summary>
    ///  Whether a LOCK prefix applies.
    /// </summary>
    internal bool Locked;

    /// <summary>
    ///  Whether that prefix asserts LOCK.
    /// </summary>
    internal bool LockHeld;

    /// <summary>
    ///  Whether LOCK is asserted.
    /// </summary>
    internal bool LockLine;

    /// <summary>
    ///  The displacement.
    /// </summary>
    internal ushort Displacement;

    /// <summary>
    ///  How many bytes it has.
    /// </summary>
    internal byte DisplacementBytes;

    /// <summary>
    ///  How many of them have been taken.
    /// </summary>
    internal byte DisplacementTaken;

    /// <summary>
    ///  Whether one of them was late.
    /// </summary>
    internal bool DisplacementStalled;

    /// <summary>
    ///  The clocks until the memory operand's address is there.
    /// </summary>
    internal byte AddressDelay;

    /// <summary>
    ///  The count of a loop.
    /// </summary>
    internal ushort Count;

    /// <summary>
    ///  A working register that holds a value between steps.
    /// </summary>
    internal ushort A;

    /// <inheritdoc cref="A"/>
    internal ushort B;

    /// <inheritdoc cref="A"/>
    internal ushort C;

    /// <summary>
    ///  Whether a byte of a decimal string's result was not zero.
    /// </summary>
    internal bool Nonzero;

    // What the queue status lines report.

    /// <summary>
    ///  What they report for this clock.
    /// </summary>
    internal I8086QueueOperation QueueOperation;

    /// <summary>
    ///  The byte taken.
    /// </summary>
    internal byte QueueByte;

    /// <summary>
    ///  What they report for the next clock.
    /// </summary>
    internal I8086QueueOperation NextQueueOperation;

    /// <summary>
    ///  The byte taken then.
    /// </summary>
    internal byte NextQueueByte;
}
