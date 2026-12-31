// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information


namespace Retrocore.Cpu.M6502;

/// <summary>
///  Complete CPU execution state, including in-flight latches but excluding the bus.
/// </summary>
internal struct ProcessorExecutionState
{
    /// <summary>
    ///  Architectural registers.
    /// </summary>
    internal ProcessorRegisters Registers;

    /// <summary>
    ///  Current input assertions.
    /// </summary>
    internal ProcessorSignals Signals;

    /// <summary>
    ///  Inputs sampled on the preceding cycle.
    /// </summary>
    internal ProcessorSignals PreviousSignals;

    /// <summary>
    ///  Whether an NMI edge is pending: latched on the cycle it arrives, and taken once an instruction's poll has seen
    ///  it (<see cref="NmiPolled"/>), or by BRK's or an interrupt's sequence, an NMI's included, when it arrives by
    ///  the cycle that pushes P.
    /// </summary>
    internal bool PendingNmi;

    /// <summary>
    ///  Whether the last instruction's poll saw a pending NMI edge, which the next boundary takes. An edge that
    ///  arrives after the poll waits for the next instruction's.
    /// </summary>
    internal bool NmiPolled;

    /// <summary>
    ///  Whether the active hardware interrupt uses the NMI vector.
    /// </summary>
    internal bool InterruptNmi;

    /// <summary>
    ///  Current microsequence.
    /// </summary>
    internal ProcessorSequence Sequence;

    /// <summary>
    ///  Current non-memory sequence phase; zero denotes an instruction boundary. Direct memory
    ///  continuations keep it nonzero until completion or entry into a data tail.
    /// </summary>
    internal byte Phase;

    /// <summary>
    ///  The next microstep, including opcode fetch and system sequences.
    /// </summary>
    internal ProcessorContinuation Continuation;

    /// <summary>
    ///  The decoded instruction.
    /// </summary>
    internal OpCode Instruction;

    /// <summary>
    ///  Address latch.
    /// </summary>
    internal ushort Address;

    /// <summary>
    ///  Unindexed address latch.
    /// </summary>
    internal ushort BaseAddress;

    /// <summary>
    ///  Zero-page pointer latch.
    /// </summary>
    internal byte Pointer;

    /// <summary>
    ///  Interrupt eligibility sampled before the final cycle of an instruction.
    /// </summary>
    internal bool IrqPending;

    /// <summary>
    ///  Whether interrupt polling has occurred since registers were replaced; until it has, the next boundary takes
    ///  the lines as they are.
    /// </summary>
    internal bool IrqPolled;

    /// <summary>
    ///  The interrupt mask that CLI, SEI and PLP poll IRQ with: the one before them, but for a CLI or SEI that RDY held
    ///  on the NMOS 6502.
    /// </summary>
    internal bool InterruptMasked;

    /// <summary>
    ///  Whether IRQ was asserted in the first cycle of RDY's last hold.
    /// </summary>
    internal bool IrqAsHoldBegan;

    /// <summary>
    ///  Data latch.
    /// </summary>
    internal byte Data;

    /// <summary>
    ///  Whether the processor runs, waits (WAI) or is stopped (STP, or JAM).
    /// </summary>
    internal ProcessorExecutionStatus Status;

    /// <summary>
    ///  Whether a JAM stopped the processor, which then reads the bus each cycle until reset; STP leaves the bus idle.
    /// </summary>
    internal bool Jammed;

    /// <summary>
    ///  Total elapsed CPU cycles.
    /// </summary>
    internal ulong CycleCount;

    /// <summary>
    ///  The bus operation of the last cycle, <see cref="BusOperation.None"/> for an idle one.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   This field and the four after it are set by each cycle's one read or write; jammed cycles make one too. Only
    ///   an idle cycle, waiting or stopped, makes no access, and it clears them. Nothing else clears them, so a cycle
    ///   added without an access would report the last cycle's, a held flag included.
    ///  </para>
    /// </remarks>
    internal BusOperation BusActivity;

    /// <summary>
    ///  The address the last cycle put on the bus, or 0 for an idle one.
    /// </summary>
    internal ushort BusAddress;

    /// <summary>
    ///  The byte the last cycle read or wrote, or 0 for an idle one.
    /// </summary>
    internal byte BusValue;

    /// <summary>
    ///  Whether the last cycle's read was an opcode fetch.
    /// </summary>
    internal bool BusOpcodeFetch;

    /// <summary>
    ///  Whether RDY held the last cycle.
    /// </summary>
    internal bool BusStalled;

    /// <summary>
    ///  Whether RDY held an immediate operand's read, or the one an indexed address makes while its high byte is
    ///  put right.
    /// </summary>
    internal bool OperandHeld;
}
