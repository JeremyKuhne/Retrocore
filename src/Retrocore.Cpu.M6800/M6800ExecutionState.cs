// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  The processor's complete execution state, excluding the bus.
/// </summary>
internal struct M6800ExecutionState
{
    /// <summary>
    ///  Architectural registers.
    /// </summary>
    internal M6800Registers Registers;

    /// <summary>
    ///  Elapsed processor clocks.
    /// </summary>
    internal ulong CycleCount;

    /// <summary>
    ///  Current input lines.
    /// </summary>
    internal M6800Signals Signals;

    /// <summary>
    ///  Last sampled input lines.
    /// </summary>
    internal M6800Signals PreviousSignals;

    /// <summary>
    ///  Input lines sampled before the last cycle of an instruction or interrupt.
    /// </summary>
    internal M6800Signals BoundarySignals;

    /// <summary>
    ///  Active top-level sequence.
    /// </summary>
    internal M6800Sequence Sequence;

    /// <summary>
    ///  Most recent bus operation.
    /// </summary>
    internal BusOperation Activity;

    /// <summary>
    ///  Most recent bus address.
    /// </summary>
    internal ushort BusAddress;

    /// <summary>
    ///  Current effective address.
    /// </summary>
    internal ushort Effective;

    /// <summary>
    ///  Latched operand or vector byte.
    /// </summary>
    internal ushort Temporary;

    /// <summary>
    ///  Interrupt vector address.
    /// </summary>
    internal ushort Vector;

    /// <summary>
    ///  The MC6801's requested internal interrupt vector, or 0.
    /// </summary>
    internal ushort InternalVector;

    /// <summary>
    ///  Most recent bus value.
    /// </summary>
    internal byte BusValue;

    /// <summary>
    ///  Current instruction opcode.
    /// </summary>
    internal byte Opcode;

    /// <summary>
    ///  Clock within the current sequence.
    /// </summary>
    internal byte Cycle;

    /// <summary>
    ///  Instruction duration.
    /// </summary>
    internal byte TotalCycles;

    /// <summary>
    ///  Remaining instructions before an IRQ is recognized.
    /// </summary>
    internal byte IrqDelay;

    /// <summary>
    ///  Whether the last clock fetched an opcode.
    /// </summary>
    internal bool OpcodeFetch;

    /// <summary>
    ///  Whether an NMI edge is pending.
    /// </summary>
    internal bool PendingNmi;

    /// <summary>
    ///  Whether an NMI was pending at the last instruction boundary's recognition point.
    /// </summary>
    internal bool BoundaryNmi;

    /// <summary>
    ///  Whether the boundary has a saved input sample.
    /// </summary>
    internal bool BoundarySampled;

    /// <summary>
    ///  Whether HALT has stopped the processor at a boundary.
    /// </summary>
    internal bool Halted;

    /// <summary>
    ///  Whether an unmasked IRQ was sampled while halted.
    /// </summary>
    internal bool PendingHaltedIrq;

    /// <summary>
    ///  Whether WAI has stacked the state and is waiting.
    /// </summary>
    internal bool Waiting;

    /// <summary>
    ///  Whether SLP has stopped the processor, in the third cycle, counting the opcode fetch as the first.
    /// </summary>
    internal bool Sleeping;

    /// <summary>
    ///  Whether the current interrupt was prestacked by WAI.
    /// </summary>
    internal bool Prestacked;
}
