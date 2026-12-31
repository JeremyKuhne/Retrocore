// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    /// <summary>
    ///  Every mutable CPU latch, so a snapshot captures the entire sequencer without copying the bus.
    /// </summary>
    private struct ExecutionState
    {
        /// <summary>
        ///  Both accumulator bytes, including B in narrow mode.
        /// </summary>
        internal ushort A;

        /// <inheritdoc cref="W65C816Registers.X"/>
        internal ushort X;

        /// <inheritdoc cref="W65C816Registers.Y"/>
        internal ushort Y;

        /// <inheritdoc cref="W65C816Registers.StackPointer"/>
        internal ushort S;

        /// <inheritdoc cref="W65C816Registers.DirectPage"/>
        internal ushort D;

        /// <inheritdoc cref="W65C816Registers.ProgramCounter"/>
        internal ushort Pc;

        /// <inheritdoc cref="W65C816Registers.DataBank"/>
        internal byte Dbr;

        /// <inheritdoc cref="W65C816Registers.ProgramBank"/>
        internal byte Pbr;

        /// <inheritdoc cref="W65C816Registers.Status"/>
        internal byte P;

        /// <inheritdoc cref="W65C816Registers.Emulation"/>
        internal bool Emulation;

        /// <summary>
        ///  The current sequence, excluding an opcode fetch unless it repeats a block move.
        /// </summary>
        internal MicroProgram Program;

        /// <summary>
        ///  The first unfinished step in the sequence.
        /// </summary>
        internal int NextStep;

        /// <summary>
        ///  The used length of <see cref="Program"/>, including steps appended as the address becomes known.
        /// </summary>
        internal int StepCount;

        /// <summary>
        ///  Latches program operands, resolved offsets and vector bytes.
        /// </summary>
        internal ushort Operand;

        /// <summary>
        ///  Latches memory data for transfers that span multiple clocks.
        /// </summary>
        internal ushort Data;

        /// <summary>
        ///  The opcode being executed, never a discarded reset or interrupt read.
        /// </summary>
        internal byte Opcode;

        /// <summary>
        ///  The bank-zero address of the active vector.
        /// </summary>
        internal ushort Vector;

        /// <summary>
        ///  Whether the current instruction uses full-width stack arithmetic even in emulation.
        /// </summary>
        internal bool LinearStack;

        /// <summary>
        ///  The operation selected by the current opcode's memory encoding.
        /// </summary>
        internal MemoryOperation MemoryOperation;

        /// <summary>
        ///  The memory addressing form for the active instruction.
        /// </summary>
        internal MemoryAddressing MemoryAddressing;

        /// <summary>
        ///  Whether the active operand is sixteen bits.
        /// </summary>
        internal bool MemoryWide;

        /// <summary>
        ///  Whether the active memory operation is a store.
        /// </summary>
        internal bool MemoryWrite;

        /// <summary>
        ///  Whether the active memory operation is a locked read-modify-write.
        /// </summary>
        internal bool MemoryModify;

        /// <summary>
        ///  The address of the first data byte.
        /// </summary>
        internal uint MemoryAddress;

        /// <summary>
        ///  The wrap mask for the next data byte.
        /// </summary>
        internal uint MemoryMask;

        /// <summary>
        ///  The raw address pins for an unqualified index clock.
        /// </summary>
        internal uint IndexedIdleAddress;

        /// <summary>
        ///  The bank-zero address of the first pointer byte.
        /// </summary>
        internal ushort PointerAddress;

        /// <summary>
        ///  The wrap mask for subsequent pointer bytes.
        /// </summary>
        internal ushort PointerMask;

        /// <inheritdoc cref="W65C816Processor{TBus}.CycleCount"/>
        internal ulong CycleCount;

        /// <summary>
        ///  The raw 24-bit address of the last or pending transfer.
        /// </summary>
        internal uint BusAddress;

        /// <summary>
        ///  The asserted bus qualifiers, including on an unqualified or stalled clock.
        /// </summary>
        internal W65C816BusAccess Access;

        /// <summary>
        ///  The last latched or driven bus byte.
        /// </summary>
        internal byte BusValue;

        /// <summary>
        ///  Whether RWB is driven low, independently of memory qualification.
        /// </summary>
        internal bool RwbLow;

        /// <summary>
        ///  Whether the last clock stalled on RDY or a bus wait.
        /// </summary>
        internal bool Stalled;

        /// <summary>
        ///  The number of the last clock that reset, <c>WAI</c> or <c>STP</c> held.
        /// </summary>
        internal ulong HeldClock;

        /// <summary>
        ///  Whether a bus call already took place but its clock has not completed.
        /// </summary>
        internal bool PendingBus;

        /// <summary>
        ///  The remaining clocks in the current bus wait.
        /// </summary>
        internal byte WaitClocks;

        /// <inheritdoc cref="W65C816Processor{TBus}.FetchedOpcode"/>
        internal bool FetchedOpcode;

        /// <inheritdoc cref="W65C816Processor{TBus}.StartedInstruction"/>
        internal bool StartedInstruction;

        /// <inheritdoc cref="W65C816Processor{TBus}.Sequence"/>
        internal W65C816Sequence Sequence;

        /// <inheritdoc cref="W65C816Processor{TBus}.Status"/>
        internal ProcessorExecutionStatus Status;

        /// <inheritdoc cref="W65C816Processor{TBus}.Ready"/>
        internal bool Ready;

        /// <inheritdoc cref="W65C816Processor{TBus}.IrqAsserted"/>
        internal bool IrqAsserted;

        /// <inheritdoc cref="W65C816Processor{TBus}.NmiAsserted"/>
        internal bool NmiAsserted;

        /// <inheritdoc cref="W65C816Processor{TBus}.ResetAsserted"/>
        internal bool ResetAsserted;

        /// <summary>
        ///  Whether NMIB was low at the preceding sample.
        /// </summary>
        internal bool PreviousNmi;

        /// <summary>
        ///  Whether a falling NMIB edge remains unserviced.
        /// </summary>
        internal bool NmiPending;

        /// <summary>
        ///  An unmasked IRQ accepted by WAI, retained until interrupt entry or reset.
        /// </summary>
        internal bool WakeIrqPending;

        /// <summary>
        ///  The elapsed held clocks after an interrupt requests that WAI resume.
        /// </summary>
        internal byte WakeClocks;

        /// <summary>
        ///  The number of clocks RESB was held, capped at the two-clock minimum.
        /// </summary>
        internal byte ResetClocks;
    }
}
