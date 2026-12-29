// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

/// <summary>
///  Everything the processor holds from one clock to the next.
/// </summary>
internal struct I80186ExecutionState
{
    /// <summary>
    ///  The elapsed clocks.
    /// </summary>
    public ulong ClockCount;

    /// <summary>
    ///  The input lines.
    /// </summary>
    public I8086Signals Signals;

    /// <summary>
    ///  The input lines as the last clock sampled them.
    /// </summary>
    public I8086Signals SampledSignals;

    /// <summary>
    ///  HOLD in the last clocks, the latest in bit 0.
    /// </summary>
    public byte HoldHistory;

    /// <summary>
    ///  The last clock of the time the processor takes after RESET ends.
    /// </summary>
    public ulong ResetEnd;

    /// <summary>
    ///  Whether NMI has risen and its interrupt has not been taken.
    /// </summary>
    public bool PendingNmi;

    /// <summary>
    ///  Whether the trap is to be taken.
    /// </summary>
    public bool PendingTrap;

    /// <summary>
    ///  Whether no interrupt may come before the next instruction.
    /// </summary>
    public bool InhibitAll;

    /// <summary>
    ///  Whether no maskable interrupt may come before the next instruction.
    /// </summary>
    public bool InhibitMaskable;

    /// <summary>
    ///  The interrupt that comes next, or is being taken.
    /// </summary>
    public I80186InterruptSource Source;

    /// <summary>
    ///  Whether the coprocessor's instructions take interrupt 7.
    /// </summary>
    public bool TrapsEscape;

    /// <summary>
    ///  Whether the interrupt controller on the chip gives the type of a maskable interrupt.
    /// </summary>
    public bool HasInternalVectors;

    /// <summary>
    ///  What <see cref="HasInternalVectors"/> was when the interrupt being taken began.
    /// </summary>
    public bool UsesInternalVector;

    /// <summary>
    ///  What <see cref="TrapsEscape"/> was when the instruction's last byte was taken.
    /// </summary>
    public bool IsEscapeTrapped;

    // The execution unit.

    /// <summary>
    ///  The registers.
    /// </summary>
    public I80186RegisterFile Registers;

    /// <summary>
    ///  The registers from which the steps of the instruction in progress start again.
    /// </summary>
    public I80186RegisterFile Checkpoint;

    /// <summary>
    ///  What the unit is doing.
    /// </summary>
    public I80186Operation Operation;

    /// <summary>
    ///  The first clock in which it goes on.
    /// </summary>
    public ulong ResumeClock;

    /// <summary>
    ///  The steps taken since the last commit.
    /// </summary>
    public byte StepCount;

    /// <summary>
    ///  What they gave.
    /// </summary>
    public I80186StepLog Log;

    /// <summary>
    ///  How far an instruction that commits part of itself has come.
    /// </summary>
    public byte Stage;

    /// <summary>
    ///  The clocks it had spent by the last commit, without those it waited.
    /// </summary>
    public int Spent;

    /// <summary>
    ///  The levels that <c>ENTER</c> has still to copy.
    /// </summary>
    public byte Levels;

    /// <summary>
    ///  The frame pointer that <c>ENTER</c> ends with.
    /// </summary>
    public ushort Frame;

    /// <summary>
    ///  The instruction being decoded or run.
    /// </summary>
    public I80186Instruction Instruction;

    /// <summary>
    ///  Whether TF was set when the instruction began.
    /// </summary>
    public bool Trapping;

    // What the execution unit wants of the bus.

    /// <summary>
    ///  The bus cycle it waits for, or none.
    /// </summary>
    public I8086BusCycle Request;

    /// <summary>
    ///  Its address.
    /// </summary>
    public uint RequestAddress;

    /// <summary>
    ///  The segment register the address came from.
    /// </summary>
    public I8086Segment RequestSegment;

    /// <summary>
    ///  Whether it moves a word.
    /// </summary>
    public bool RequestWord;

    /// <summary>
    ///  Whether the unit goes on in the write's last data clock rather than in T4.
    /// </summary>
    public bool RequestEndsEarly;

    /// <summary>
    ///  Whether the word's second byte is what is left.
    /// </summary>
    public bool RequestSecondByte;

    /// <summary>
    ///  Whether the execution unit waits for the bus.
    /// </summary>
    public bool WaitingForBus;

    /// <summary>
    ///  Whether the data it waited for has come, or gone.
    /// </summary>
    public bool RequestDone;

    /// <summary>
    ///  The data it writes, or has read.
    /// </summary>
    public ushort Operand;

    /// <summary>
    ///  Whether <c>HLT</c>'s bus cycle is due.
    /// </summary>
    public bool HaltDue;

    /// <summary>
    ///  The clock in which it will ask for the bus, once it knows.
    /// </summary>
    public ulong RequestClock;

    // The bus unit.

    /// <summary>
    ///  The bytes in the queue, the next one lowest.
    /// </summary>
    public ulong Queue;

    /// <summary>
    ///  How many there are.
    /// </summary>
    public byte QueueCount;

    /// <summary>
    ///  What the last clock did with the queue.
    /// </summary>
    public I8086QueueOperation QueueOperation;

    /// <summary>
    ///  The byte it took.
    /// </summary>
    public byte QueueByte;

    /// <summary>
    ///  The offset in CS of the next fetch.
    /// </summary>
    public ushort FetchPointer;

    /// <summary>
    ///  Whether prefetching has stopped until the queue is flushed.
    /// </summary>
    public bool FetchStopped;

    /// <summary>
    ///  The state of the bus.
    /// </summary>
    public I8086BusState BusState;

    /// <summary>
    ///  The bus cycle in progress, or the last one.
    /// </summary>
    public I8086BusCycle Cycle;

    /// <summary>
    ///  The bus cycle whose T1 is the next clock, or none.
    /// </summary>
    public I8086BusCycle NextCycle;

    /// <summary>
    ///  The address of the last bus cycle.
    /// </summary>
    public uint Address;

    /// <summary>
    ///  What the last bus cycle tells the bus.
    /// </summary>
    public I8086BusAccess Access;

    /// <summary>
    ///  Its data.
    /// </summary>
    public ushort BusData;

    /// <summary>
    ///  Whether it moves a word's second byte.
    /// </summary>
    public bool CycleSecondByte;

    /// <summary>
    ///  Whether it ends what the execution unit asked for.
    /// </summary>
    public bool CycleEndsRequest;

    /// <summary>
    ///  The wait states it has left.
    /// </summary>
    public int WaitClocks;

    /// <summary>
    ///  Whether its data has moved.
    /// </summary>
    public bool HasTransferred;

    /// <summary>
    ///  Whether T4 follows this T3 or Tw.
    /// </summary>
    public bool IsLastDataClock;

    /// <summary>
    ///  Whether LOCK is asserted.
    /// </summary>
    public bool Locked;

    /// <summary>
    ///  Whether the bus is HOLD's, which HLDA says.
    /// </summary>
    public bool Held;

    /// <summary>
    ///  Whether HLDA has just gone low.
    /// </summary>
    public bool LeavingHold;
}
