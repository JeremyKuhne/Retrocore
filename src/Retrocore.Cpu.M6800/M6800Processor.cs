// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M6800;

/// <summary>
///  A caller-clocked MC6800 or MC6801 processor with a caller-owned bus.
/// </summary>
/// <remarks>
///  <para>
///   Instruction lengths and total cycle counts follow Motorola's documented MC6800. Each clock performs at
///   most one bus access. Each of the MC6800's instructions uses the bus in the cycles Table 8 of the <i>MC6800
///   Microcomputer System Design Data</i> (Motorola, 1976, pages 35 to 38) gives, and in the others has the table's address
///   with VMA low, which this core shows as <see cref="BusAddress"/> with no bus access. Undefined opcodes are rejected
///   rather than assigned undocumented behavior.
///  </para>
///  <para>
///   The MC6801 model follows the MC6801 Reference Manual (second edition, 1983): its instructions from Figure 4-2
///   and Table 4-1, and each instruction's bus activity from Appendix F, including the reads of $FFFF on its
///   internal cycles. TST's last cycle, which the table lists as a write, is idle.
///  </para>
///  <para>
///   The HD6301V1 model follows the HD6301V1's chapters of Hitachi's HD6301/HD6303 Series Handbook (1989). That
///   processor fetches the next opcode while it finishes an instruction, and the handbook counts an instruction from
///   the cycle after its opcode's fetch to the next opcode's. Here an instruction starts with its own fetch, so
///   the counts and the order of the accesses are the handbook's (Table 3-3-1), except that DAA, XGDX, PULA, PULB,
///   PULX, MUL and WAI fetch the next opcode after their other accesses, not before.
///  </para>
/// </remarks>
/// <typeparam name="TBus">The memory bus implementation.</typeparam>
public sealed partial class M6800Processor<TBus> where TBus : IBus<ushort, byte>
{
    private const byte Carry = 0x01;
    private const byte Overflow = 0x02;
    private const byte Zero = 0x04;
    private const byte Negative = 0x08;
    private const byte InterruptMask = 0x10;
    private const byte HalfCarry = 0x20;
    private const byte Reserved = 0xC0;
    private const ushort TrapVector = 0xFFEE;
    private static readonly byte[] s_cycles = CreateCycles(M6800Isa.InstructionSet);
    private static readonly byte[] s_cycles6801 = CreateCycles(M6800Isa.M6801InstructionSet);
    private static readonly byte[] s_cycles6301 = CreateCycles(M6800Isa.HD6301InstructionSet);
    private readonly byte[] _cycles;
    private readonly IFetchCheckBus? _fetchCheck;
    private TBus _bus;
    private M6800ExecutionState _state;

    /// <summary>
    ///  Creates a processor at an instruction boundary with IRQ masked.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    public M6800Processor(TBus bus)
        : this(bus, M6800Model.Mc6800)
    {
    }

    /// <summary>
    ///  Creates a processor of the given model at an instruction boundary with IRQ masked.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    /// <param name="model">The member of the family to run as.</param>
    public M6800Processor(TBus bus, M6800Model model)
    {
        ArgumentNullException.ThrowIfNull(bus);
        if (model is not (M6800Model.Mc6800 or M6800Model.Mc6801 or M6800Model.Hd6301V1))
        {
            throw new ArgumentOutOfRangeException(nameof(model));
        }

        if (bus is IOpcodeFetchBus<ushort, byte>)
        {
            throw new ArgumentException("The MC6800 does not use the 6502 opcode-fetch bus.", nameof(bus));
        }

        _bus = bus;
        Model = model;
        _cycles = model switch
        {
            M6800Model.Mc6801 => s_cycles6801,
            M6800Model.Hd6301V1 => s_cycles6301,
            _ => s_cycles
        };

        // A struct bus is boxed as it is now: it can only pass the question on.
        _fetchCheck = model == M6800Model.Hd6301V1 ? bus as IFetchCheckBus : null;
        _state.Registers.CC = Reserved | InterruptMask;
    }

    /// <summary>
    ///  Gets the member of the family the processor runs as.
    /// </summary>
    public M6800Model Model { get; }

    /// <summary>
    ///  Gets a read-only reference to the bus.
    /// </summary>
    public ref readonly TBus Bus => ref _bus;

    /// <summary>
    ///  Replaces the state of a struct bus.
    /// </summary>
    /// <param name="bus">The replacement bus state.</param>
    public void RestoreBus(TBus bus)
    {
        if (!typeof(TBus).IsValueType)
        {
            throw new InvalidOperationException("Only a struct bus can be replaced.");
        }

        _bus = bus;
    }

    /// <summary>
    ///  Gets or sets the registers at a running instruction boundary.
    /// </summary>
    public M6800Registers Registers
    {
        get => _state.Registers;
        set
        {
            if (!IsInstructionBoundary || IsWaiting)
            {
                throw new InvalidOperationException("Registers can only be replaced at a running instruction boundary.");
            }

            value.CC |= Reserved;

            // The last cycle's address can be worked out from the registers, so it is kept before they change.
            _state.BusAddress = BusAddress;
            _state.Cycle = 0;
            _state.Registers = value;
        }
    }

    /// <summary>
    ///  Gets the registers without a copy.
    /// </summary>
    internal ref readonly M6800Registers CurrentRegisters => ref _state.Registers;

    /// <summary>
    ///  Gets whether, between two instructions, nothing but the next one is under way or asked for: no interrupt, wait or
    ///  change of an input line. A non-maskable interrupt's line can stay asserted.
    /// </summary>
    internal bool IsUndisturbed =>
        _state.Sequence == M6800Sequence.Boundary
            && _state.Signals == _state.PreviousSignals
            && ((_state.Signals | _state.BoundarySignals) & ~M6800Signals.NonMaskableInterrupt) == 0
            && !_state.PendingNmi
            && !_state.BoundaryNmi
            && _state.InternalVector == 0
            && _state.IrqDelay == 0
            && !_state.Waiting
            && !_state.Sleeping
            && !_state.Halted
            && !_state.PendingHaltedIrq;

    /// <summary>
    ///  Counts cycles in which the processor would come back to where it is, but for the index register.
    /// </summary>
    /// <param name="cycles">The cycles.</param>
    /// <param name="countedDown">What they would take from the index register.</param>
    internal void SkipCycles(int cycles, int countedDown)
    {
        _state.CycleCount += (ulong)cycles;
        _state.Registers.X -= (ushort)countedDown;
    }

    /// <summary>
    ///  Gets or sets asserted input lines, sampled on the next clock.
    /// </summary>
    public M6800Signals Signals
    {
        get => _state.Signals;
        set
        {
            const M6800Signals Valid = M6800Signals.Reset
                | M6800Signals.InterruptRequest
                | M6800Signals.NonMaskableInterrupt
                | M6800Signals.Halt;

            if ((value & ~Valid) != 0)
            {
                throw new ArgumentOutOfRangeException(nameof(value));
            }

            _state.Signals = value;
        }
    }

    /// <summary>
    ///  Gets whether no instruction, interrupt, or reset is in flight.
    /// </summary>
    public bool IsInstructionBoundary => _state.Sequence == M6800Sequence.Boundary;

    /// <summary>
    ///  Gets whether an interrupt response is in flight.
    /// </summary>
    public bool IsTakingInterrupt => _state.Sequence == M6800Sequence.Interrupt;

    /// <summary>
    ///  Gets whether reset is in flight.
    /// </summary>
    public bool IsResetting => _state.Sequence == M6800Sequence.Reset;

    /// <summary>
    ///  Gets whether HALT holds the processor at a boundary, so its next clock remains idle.
    /// </summary>
    public bool IsHeld =>
        IsInstructionBoundary
            && (_state.Signals & (M6800Signals.Halt | M6800Signals.Reset)) == M6800Signals.Halt
            && (_state.Halted
                || _state.Waiting
                || !_state.BoundarySampled
                || (_state.BoundarySignals & M6800Signals.Halt) != 0);

    /// <summary>
    ///  Gets whether WAI is waiting for an unmasked interrupt or reset.
    /// </summary>
    public bool IsWaiting => _state.Waiting;

    /// <summary>
    ///  Gets whether SLP has stopped an HD6301V1, until an interrupt request or a reset.
    /// </summary>
    public bool IsSleeping => _state.Sleeping;

    /// <summary>
    ///  Gets the processor's execution status.
    /// </summary>
    public ProcessorExecutionStatus Status => IsWaiting || IsSleeping ? ProcessorExecutionStatus.Waiting : ProcessorExecutionStatus.Running;

    /// <summary>
    ///  Gets elapsed clocks.
    /// </summary>
    public ulong CycleCount => _state.CycleCount;

    /// <summary>
    ///  Gets the most recently completed clock's bus activity.
    /// </summary>
    public ProcessorCycle LastCycle => new()
    {
        Number = _state.CycleCount,
        Operation = _state.Activity,
        Address = BusAddress,
        Value = _state.Activity == BusOperation.None ? (byte)0 : _state.BusValue,
        IsOpcodeFetch = _state.OpcodeFetch
    };

    /// <summary>
    ///  Gets whether the most recently completed clock fetched an instruction opcode, without building <see cref="LastCycle"/>.
    /// </summary>
    public bool FetchedOpcode => _state.OpcodeFetch;

    /// <summary>
    ///  Gets the address on the bus in the most recently completed clock, without building <see cref="LastCycle"/>. An
    ///  MC6800 has one in an instruction's internal cycles too.
    /// </summary>
    public ushort BusAddress =>
        _state.Activity != BusOperation.None || Model != M6800Model.Mc6800 ? _state.BusAddress : InternalAddress();

    /// <summary>
    ///  Starts reset, abandoning the current instruction or wait.
    /// </summary>
    /// <remarks>
    ///  RESET must be held for eight clocks at power-up, or three for a warm reset. Vector reads wait for both
    ///  RESET and HALT to be released. Calling this method starts a modeled three-clock warm reset.
    /// </remarks>
    public void Reset()
    {
        _state.Sequence = M6800Sequence.Reset;
        _state.Cycle = 0;
        _state.Waiting = false;
        _state.Sleeping = false;
        _state.PendingNmi = false;
        _state.PendingHaltedIrq = false;
        _state.BoundarySampled = false;
        _state.Halted = false;
        _state.IrqDelay = 0;
        _state.Registers = new() { CC = Reserved | InterruptMask };
    }

    /// <summary>
    ///  Captures the complete processor state without accessing the bus.
    /// </summary>
    /// <returns>The snapshot.</returns>
    public M6800Snapshot CaptureState() => new(_state, Model);

    /// <summary>
    ///  Restores a captured processor state without accessing the bus.
    /// </summary>
    /// <param name="snapshot">A previously captured snapshot of the same model.</param>
    public void RestoreState(M6800Snapshot snapshot)
    {
        if (!snapshot.IsInitialized)
        {
            throw new ArgumentException("A captured snapshot is required.", nameof(snapshot));
        }

        if (snapshot.Model != Model)
        {
            throw new ArgumentException("The snapshot was captured from another model.", nameof(snapshot));
        }

        _state = snapshot.State;
    }

    /// <summary>
    ///  Advances one clock and records its bus operation in <see cref="LastCycle"/>.
    /// </summary>
    /// <exception cref="InvalidOperationException">
    ///  An undocumented opcode was fetched; an HD6301V1 traps it instead.
    /// </exception>
    public void StepCycle()
    {
        if ((_state.Signals | _state.PreviousSignals) != 0)
        {
            M6800Signals rising = _state.Signals & ~_state.PreviousSignals;
            _state.PreviousSignals = _state.Signals;
            if ((rising & M6800Signals.NonMaskableInterrupt) != 0)
            {
                _state.PendingNmi = true;
            }

            if ((rising & M6800Signals.Reset) != 0
                || ((_state.Signals & M6800Signals.Reset) != 0 && !IsResetting))
            {
                Reset();
            }
        }

        _state.CycleCount++;
        _state.Activity = BusOperation.None;
        _state.OpcodeFetch = false;
        if (IsResetting)
        {
            AdvanceReset();
            return;
        }

        if (IsTakingInterrupt)
        {
            if (_state.Cycle + 1 == (_state.Prestacked ? 4 : 12)) { SampleBoundary(); }
            AdvanceInterrupt();
            return;
        }

        if (_state.Sequence == M6800Sequence.Instruction)
        {
            if (_state.Sleeping)
            {
                if (!IsWakeRequested) { return; }
                _state.Sleeping = false;
            }

            if (_state.Cycle + 1 == _state.TotalCycles) { SampleBoundary(); }
            AdvanceInstruction();
            return;
        }

        bool resumed = _state.Halted;
        bool useSample = _state.BoundarySampled && !_state.Halted && !_state.Waiting;
        M6800Signals boundary = useSample ? _state.BoundarySignals : _state.Signals;
        if (_state.Waiting && _state.BoundarySampled)
        {
            boundary |= _state.BoundarySignals & M6800Signals.InterruptRequest;
        }

        bool pendingNmi = useSample ? _state.BoundaryNmi : _state.PendingNmi;
        _state.BoundarySampled = false;
        if (_state.Halted || (boundary & M6800Signals.Halt) != 0)
        {
            if ((_state.Signals & M6800Signals.Halt) != 0)
            {
                _state.Halted = true;
                _state.PendingHaltedIrq |= ((_state.Signals | boundary) & M6800Signals.InterruptRequest) != 0
                    && (_state.Registers.CC & InterruptMask) == 0;

                return;
            }

            _state.Halted = false;
        }

        if (resumed) { pendingNmi = _state.PendingNmi; }
        bool suppressIrq = _state.IrqDelay != 0;
        if (suppressIrq && !_state.Waiting && Model != M6800Model.Hd6301V1)
        {
            _state.IrqDelay--;
        }

        bool irqLine = _state.PendingHaltedIrq || (boundary & M6800Signals.InterruptRequest) != 0;
        bool irq = !suppressIrq
            && (irqLine || _state.InternalVector != 0)
            && (_state.Registers.CC & InterruptMask) == 0;

        if (pendingNmi || irq)
        {
            _state.Vector = pendingNmi ? (ushort)0xFFFC : irqLine ? (ushort)0xFFF8 : _state.InternalVector;
            if (!pendingNmi) { _state.PendingHaltedIrq = false; }
            if (pendingNmi) { _state.PendingNmi = false; }
            _state.Prestacked = _state.Waiting;
            _state.Waiting = false;
            _state.Sequence = M6800Sequence.Interrupt;
            _state.Cycle = 0;
            AdvanceInterrupt();
            return;
        }

        if (_state.Waiting)
        {
            return;
        }

        ushort address = _state.Registers.PC;
        byte opcode = ReadPc();
        _state.OpcodeFetch = true;
        byte cycles = _cycles[opcode];
        if (Model == M6800Model.Hd6301V1)
        {
            if (cycles == 0 || _fetchCheck?.CanFetch(address) == false)
            {
                // An undefined opcode, or one from outside memory: TRAP stacks the opcode's own address.
                _state.Registers.PC = address;
                _state.Vector = TrapVector;
                _state.Prestacked = false;
                _state.Sequence = M6800Sequence.Interrupt;
                _state.Cycle = 1;
                return;
            }

            _state.IrqDelay -= Math.Min(_state.IrqDelay, cycles);
            if (cycles == 1)
            {
                SampleBoundary();
                AdvanceInherent6301(opcode, cycle: 1, total: 1);
                return;
            }
        }
        else if (cycles == 0)
        {
            string name = Model == M6800Model.Mc6801 ? "MC6801" : "MC6800";
            throw new InvalidOperationException($"Undocumented {name} opcode ${opcode:X2} at ${address:X4}.");
        }

        _state.Opcode = opcode;
        _state.TotalCycles = cycles;
        _state.Cycle = 1;
        _state.Sequence = M6800Sequence.Instruction;
    }

    // What ends SLP: a request that reaches the processor, even one the I bit masks. A source whose own enable bit is
    // clear makes no request.
    private bool IsWakeRequested =>
        _state.PendingNmi || (_state.Signals & M6800Signals.InterruptRequest) != 0 || _state.InternalVector != 0;

    private void SampleBoundary()
    {
        _state.BoundarySignals = _state.Signals;
        _state.BoundaryNmi = _state.PendingNmi;
        _state.BoundarySampled = true;
    }

    /// <summary>
    ///  Runs until one instruction or sequence ends, or the budget is exhausted.
    /// </summary>
    /// <param name="maximumCycles">Maximum clocks to run.</param>
    /// <returns>The reason for stopping and the clocks run.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 64)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = CycleCount;
        bool started = !IsInstructionBoundary;
        bool interrupt = IsTakingInterrupt;
        bool reset = IsResetting;
        for (int index = 0; index < maximumCycles; index++)
        {
            bool pendingNmi = _state.PendingNmi
                || ((_state.Signals & ~_state.PreviousSignals & M6800Signals.NonMaskableInterrupt) != 0);

            bool sampledIrq = _state.BoundarySampled && (_state.BoundarySignals & M6800Signals.InterruptRequest) != 0;
            bool irqLine = (_state.Signals & M6800Signals.InterruptRequest) != 0;
            bool irq = (_state.PendingHaltedIrq || sampledIrq || irqLine || _state.InternalVector != 0)
                && (_state.Registers.CC & InterruptMask) == 0
                && _state.IrqDelay == 0;

            if (IsSleeping && !pendingNmi && !IsWakeRequested && (_state.Signals & M6800Signals.Reset) == 0)
            {
                return new() { Stop = StepStop.Waiting, Cycles = CycleCount - start };
            }

            if (IsWaiting
                && IsInstructionBoundary
                && !pendingNmi
                && !irq
                && (_state.Signals & M6800Signals.Reset) == 0)
            {
                return new() { Stop = StepStop.Waiting, Cycles = CycleCount - start };
            }

            StepCycle();
            started |= _state.OpcodeFetch || !IsInstructionBoundary;
            interrupt |= IsTakingInterrupt;
            reset |= IsResetting;
            if (started && IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(Status, ProcessorExecutionResult.SequenceStop(interrupt, reset)),
                    Cycles = CycleCount - start
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = CycleCount - start };
    }

    /// <summary>
    ///  Runs exactly the requested number of clocks, including waiting clocks.
    /// </summary>
    /// <param name="cycleBudget">The number of clocks.</param>
    /// <returns>The final status and number of clocks run.</returns>
    public ProcessorExecutionResult Run(ulong cycleBudget)
    {
        for (ulong index = 0; index < cycleBudget; index++)
        {
            StepCycle();
        }

        bool stopped = IsWaiting || IsSleeping;
        return new() { Stop = stopped ? StepStop.Waiting : StepStop.BudgetExhausted, Cycles = cycleBudget };
    }

    private static byte[] CreateCycles(InstructionSet set)
    {
        byte[] cycles = new byte[256];
        foreach (IsaEncoding encoding in set.Encodings)
        {
            cycles[encoding.OpcodeByte(0)] = encoding.Cycles;
        }

        return cycles;
    }

    private void AdvanceReset()
    {
        if (_state.Cycle < 3)
        {
            _state.Cycle++;
        }
        else if ((_state.Signals & (M6800Signals.Reset | M6800Signals.Halt)) == 0)
        {
            if (_state.Cycle++ == 3)
            {
                _state.Temporary = (ushort)(Read(0xFFFE) << 8);
            }
            else
            {
                _state.Registers.PC = (ushort)(_state.Temporary | Read(0xFFFF));
                _state.Sequence = M6800Sequence.Boundary;
            }
        }
    }

    private void AdvanceInterrupt()
    {
        int cycle = ++_state.Cycle;
        int total = _state.Prestacked ? 4 : 12;
        if (!_state.Prestacked && cycle == 1)
        {
            _ = Read(_state.Registers.PC);
        }
        else if (!_state.Prestacked && cycle is >= 3 and <= 9)
        {
            PushFrameByte(cycle - 3);
        }
        else if (cycle == total - 2 && Model != M6800Model.Mc6800 && _state.Vector is not (0xFFFC or TrapVector))
        {
            // The MC6801, and the HD6301V1 as the model reads it, serves the highest priority request recognized by the sequence's tenth cycle, not
            // necessarily the one that started it (Reference Manual 5.3): an NMI first, then IRQ1 (its line as it is
            // now: its flip-flop isn't modeled), then IRQ2's highest pending source, or the SCI's vector, the
            // encoder's default, if none is. An NMI latched in an earlier cycle counts as one by the ninth. After
            // WAI the state is already stacked; its sequence is taken to pick in the same place, two cycles before
            // the vector.
            if (_state.PendingNmi)
            {
                _state.Vector = 0xFFFC;
                _state.PendingNmi = false;
            }
            else if ((_state.Signals & M6800Signals.InterruptRequest) != 0)
            {
                _state.Vector = 0xFFF8;
            }
            else if (_state.Vector != 0xFFF8)
            {
                _state.Vector = _state.InternalVector != 0 ? _state.InternalVector : (ushort)0xFFF0;
            }
        }
        else if (cycle == total - 1)
        {
            // A higher priority IRQ2 source is served even if it arrives in the eleventh cycle.
            if (Model != M6800Model.Mc6800 && _state.Vector is not (0xFFFC or 0xFFF8 or TrapVector) && _state.InternalVector != 0)
            {
                _state.Vector = _state.InternalVector;
            }

            _state.Registers.CC |= InterruptMask;
            _state.Temporary = (ushort)(Read(_state.Vector) << 8);
        }
        else if (cycle == total)
        {
            _state.Registers.PC = (ushort)(_state.Temporary | Read((ushort)(_state.Vector + 1)));
            _state.Sequence = M6800Sequence.Boundary;
        }
    }

    /// <summary>
    ///  Gets or sets the vector of the highest-priority internal (IRQ2) interrupt an MC6801's on-chip peripherals
    ///  request, or 0 when none does. Like IRQ, it is masked by the I bit; IRQ comes first.
    /// </summary>
    internal ushort InternalInterruptVector
    {
        get => _state.InternalVector;
        set => _state.InternalVector = value;
    }

    private byte ReadPc()
    {
        ushort address = _state.Registers.PC++;
        return Read(address);
    }

    private byte Read(ushort address)
    {
        byte value = _bus.Read(address);
        _state.BusAddress = address;
        _state.BusValue = value;
        _state.Activity = BusOperation.Read;
        return value;
    }

    private void Write(ushort address, byte value)
    {
        _bus.Write(address, value);
        _state.BusAddress = address;
        _state.BusValue = value;
        _state.Activity = BusOperation.Write;
    }

    private void Push(byte value) => Write(_state.Registers.S--, value);

    private byte Pull() => Read(++_state.Registers.S);

    private void PushFrameByte(int index)
    {
        M6800Registers r = _state.Registers;
        byte value = index switch
        {
            0 => (byte)r.PC,
            1 => (byte)(r.PC >> 8),
            2 => (byte)r.X,
            3 => (byte)(r.X >> 8),
            4 => r.A,
            5 => r.B,
            6 => r.CC,
            _ => throw new ArgumentOutOfRangeException(nameof(index))
        };

        Push(value);
    }
}
