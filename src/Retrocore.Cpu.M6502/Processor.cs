// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information


using Retrocore.Machines.States;

namespace Retrocore.Cpu.M6502;

/// <summary>
///  A caller-clocked processor with a caller-owned bus. Each cycle performs at most one bus access.
///  Supports NMOS 6502, WDC W65C02S, Rockwell R65C02, and NCR 65C02 instruction encodings.
/// </summary>
/// <typeparam name="TBus">The memory and device bus implementation.</typeparam>
[Stateful]
public sealed partial class Processor<TBus> where TBus : IBus<ushort, byte>
{
    // The bus, when it is a class that wants to know its opcode fetches. A field, not a static: class buses share one
    // copy of this generic code, where a static would be looked up on every fetch.
    [NotState("Set as the machine is built")]
    private readonly IOpcodeFetchBus<ushort, byte>? _opcodeFetchBus;

    // The variant's opcode table, resolved once rather than on every fetch.
    [NotState("The chip's")]
    private readonly OpCode[] _opcodes;
    [NotState("The chip's")]
    private readonly ProcessorContinuation[] _continuations;
    [NotState("What the processor is in saves its bus")]
    private TBus _bus;
    private ProcessorExecutionState _state;

    /// <summary>
    ///  Constructs a processor at an instruction boundary. Call <see cref="Reset"/> to read the reset vector.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    /// <param name="variant">The processor variant.</param>
    /// <exception cref="ArgumentException">
    ///  The bus is a struct implementing <see cref="IOpcodeFetchBus{TAddress, TData}"/>.
    /// </exception>
    public Processor(TBus bus, ProcessorVariant variant = ProcessorVariant.Mos6502)
    {
        ArgumentNullException.ThrowIfNull(bus);
        if (variant is < ProcessorVariant.Mos6502 or > ProcessorVariant.Ncr65C02)
        {
            throw new ArgumentOutOfRangeException(nameof(variant));
        }

        if (typeof(TBus).IsValueType && typeof(IOpcodeFetchBus<ushort, byte>).IsAssignableFrom(typeof(TBus)))
        {
            throw new ArgumentException(
                $"{typeof(TBus).Name} is a struct, and only a class bus is told its opcode fetches; make it a class.",
                nameof(bus));
        }

        _bus = bus;
        _opcodeFetchBus = typeof(TBus).IsValueType ? null : bus as IOpcodeFetchBus<ushort, byte>;
        Variant = variant;
        _opcodes = OpcodeTable.Get(variant).ToArray();
        _continuations = _opcodes.Select(GetContinuation).ToArray();
        _state.Registers.StackPointer = 0xFD;
        _state.Registers.Status = StatusRegister.Unused | StatusRegister.IRQBDisable;
    }

    /// <summary>
    ///  Gets the emulated CPU variant.
    /// </summary>
    public ProcessorVariant Variant { get; }

    /// <summary>
    ///  Gets the bits of A that an NMOS chip's ANE (<c>$8B</c>) lets through whether they are set or not. RDY holding
    ///  the operand's read takes bit 0 away.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   They differ from chip to chip, and with its warmth. <c>$EE</c> is what the SingleStepTests vectors have.
    ///  </para>
    /// </remarks>
    public byte AneBits { get; init; } = 0xEE;

    /// <summary>
    ///  Gets a read-only reference to the live bus, through which a struct bus's state can be read without a copy.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The reference is read-only so the processor cannot be detached from its machine's bus. Calling a member of a
    ///   struct bus that is not <see langword="readonly"/> through it acts on a copy; use <see cref="RestoreBus"/> to
    ///   replace a struct bus's state.
    ///  </para>
    /// </remarks>
    public ref readonly TBus Bus => ref _bus;

    /// <summary>
    ///  Replaces a struct bus's state, as when restoring it alongside a snapshot. The caller must synchronize access.
    /// </summary>
    /// <param name="bus">The struct bus state to run against from the next cycle.</param>
    /// <exception cref="InvalidOperationException">
    ///  <typeparamref name="TBus"/> is a class: a class bus holds its own state, and replacing it would detach the
    ///  processor from the machine's bus.
    /// </exception>
    public void RestoreBus(TBus bus)
    {
        if (!typeof(TBus).IsValueType)
        {
            throw new InvalidOperationException("Only a struct bus's state can be replaced; a class bus holds its own.");
        }

        _bus = bus;
    }

    /// <summary>
    ///  Gets this variant's instruction metadata without accessing the bus.
    /// </summary>
    /// <param name="encoding">The opcode byte.</param>
    /// <returns>The decoded instruction and addressing mode.</returns>
    public OpCode GetOpCode(byte encoding) => _opcodes[encoding];

    /// <summary>
    ///  Gets or sets architectural registers at an instruction boundary.
    ///  Restore a snapshot instead when resuming in the middle of a sequence.
    /// </summary>
    /// <exception cref="InvalidOperationException">Execution is not at a running instruction boundary.</exception>
    public ProcessorRegisters Registers
    {
        get => _state.Registers;
        set
        {
            if (!IsInstructionBoundary || _state.Status != ProcessorExecutionStatus.Running)
            {
                throw new InvalidOperationException("Registers can only be replaced at a running instruction boundary.");
            }

            value.Status |= StatusRegister.Unused;
            _state.Registers = value;
            _state.IrqPolled = false;
        }
    }

    /// <summary>
    ///  Gets or sets logical CPU input assertions, sampled on the next cycle.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">An undefined input flag is set.</exception>
    public ProcessorSignals Signals
    {
        get => _state.Signals;
        set
        {
            const ProcessorSignals valid = ProcessorSignals.Reset
                | ProcessorSignals.InterruptRequest
                | ProcessorSignals.NonMaskableInterrupt
                | ProcessorSignals.ReadStall
                | ProcessorSignals.SetOverflow;

            if ((value & ~valid) != 0)
            {
                throw new ArgumentOutOfRangeException(nameof(value));
            }

            _state.Signals = value;
        }
    }

    /// <summary>
    ///  Gets whether no instruction, reset, or hardware interrupt is in flight.
    ///  A processor waiting in WAI or stopped by STP is also at this boundary; a jammed one is not.
    /// </summary>
    public bool IsInstructionBoundary => _state.Phase == 0 && _state.Sequence == ProcessorSequence.Instruction;

    /// <summary>
    ///  Gets whether an IRQ's or NMI's response is in flight: the seven cycles taken at an instruction boundary in
    ///  place of the instruction there, which runs once the handler returns.
    /// </summary>
    public bool IsTakingInterrupt => _state.Sequence == ProcessorSequence.Interrupt;

    /// <summary>
    ///  Gets whether the next cycle reads the low byte of BRK's or an interrupt's vector, so that an NMI edge on it is too
    ///  late to take the vector.
    /// </summary>
    public bool IsReadingVector => _state.Sequence == ProcessorSequence.Interrupt
        ? _state.Phase == 6
        : _state.Phase == 5
            && _state.Sequence == ProcessorSequence.Instruction
            && _state.Instruction.Instruction == Instruction.BRK;

    /// <summary>
    ///  Gets whether an NMI edge or an IRQ sampled by the preceding instruction is pending.
    /// </summary>
    public bool HasLatchedInterrupt => _state.PendingNmi || (_state.IrqPolled && _state.IrqPending);

    /// <summary>
    ///  Gets the number of elapsed CPU cycles.
    /// </summary>
    public ulong CycleCount => _state.CycleCount;

    /// <summary>
    ///  Counts cycles without running them, for a machine that knows they would leave the processor and all it reaches
    ///  as they are, such as whole turns of an idle loop.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Nothing but <see cref="CycleCount"/> changes: the caller moves on whatever else keeps time with the clock.
    ///  </para>
    /// </remarks>
    /// <param name="cycles">The cycles.</param>
    public void SkipCycles(ulong cycles) => _state.CycleCount += cycles;

    /// <summary>
    ///  Gets whether the processor is running, waiting in WAI, or stopped by STP or JAM.
    /// </summary>
    public ProcessorExecutionStatus Status => _state.Status;

    /// <summary>
    ///  Gets whether the processor waits in WAI for an interrupt or reset.
    /// </summary>
    public bool IsWaiting => _state.Status == ProcessorExecutionStatus.Waiting;

    /// <summary>
    ///  Gets whether an NMOS JAM (also <c>KIL</c>, <c>HLT</c>) stopped the processor. A jammed 6502 reads the
    ///  bus each cycle until reset (<c>$FFFF</c>, with two of <c>$FFFE</c> early on); a 6502 STP stopped leaves
    ///  the bus idle. Both are <see cref="ProcessorExecutionStatus.Stopped"/>.
    /// </summary>
    public bool IsJammed => _state.Jammed;

    /// <summary>
    ///  Gets whether RDY held the last cycle, which the processor repeats.
    /// </summary>
    public bool IsHeld => _state.BusStalled;

    /// <summary>
    ///  Gets whether the seven-cycle reset sequence is in flight.
    /// </summary>
    public bool IsResetting => _state.Sequence == ProcessorSequence.Reset;

    /// <summary>
    ///  Gets the active instruction metadata, or null outside an instruction's microsequence.
    /// </summary>
    public OpCode? CurrentOpCode =>
        _state.Phase != 0 && _state.Sequence == ProcessorSequence.Instruction ? _state.Instruction : null;

    /// <summary>
    ///  Pulses reset: starts the seven-cycle reset sequence, abandoning any instruction in flight, a wait or a stop.
    ///  No bus access occurs, and the program counter keeps its value, until the caller advances the clock; the
    ///  sequence's last two cycles load it from the vector at <c>$FFFC</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The RESET line (<see cref="ProcessorSignals.Reset"/>) starts the same sequence on its asserting edge, and a
    ///   line still held then holds the sequence before the vector's high byte, repeating its read of <c>$FFFC</c>,
    ///   until it is released.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
        _state.Continuation = ProcessorContinuation.None;
        _state.Sequence = ProcessorSequence.Reset;
        _state.Phase = 1;
        _state.Status = ProcessorExecutionStatus.Running;
        _state.Jammed = false;
        _state.PendingNmi = false;
        _state.NmiPolled = false;
        _state.IrqPending = false;
        _state.IrqPolled = false;
    }

    /// <summary>
    ///  Captures complete CPU state without accessing the bus.
    /// </summary>
    /// <returns>A snapshot that can be restored into the same CPU variant.</returns>
    public ProcessorSnapshot CaptureState() => new(Variant, _state);

    /// <summary>
    ///  Restores complete CPU state without accessing the bus.
    /// </summary>
    /// <param name="snapshot">A snapshot previously captured from this CPU variant.</param>
    /// <exception cref="ArgumentException">The snapshot is uninitialized or belongs to a different variant.</exception>
    public void RestoreState(ProcessorSnapshot snapshot)
    {
        if (!snapshot.IsInitialized || snapshot.Variant != Variant)
        {
            throw new ArgumentException("A valid snapshot from the same CPU variant is required.", nameof(snapshot));
        }

        _state = snapshot.State;
    }

    /// <summary>
    ///  Gets the bus operation and execution metadata of the last cycle, built on request.
    /// </summary>
    public ProcessorCycle LastCycle => new()
    {
        Number = _state.CycleCount,
        Operation = _state.BusActivity,
        Address = _state.BusAddress,
        Value = _state.BusValue,
        IsOpcodeFetch = _state.BusOpcodeFetch,
        IsStalled = _state.BusStalled
    };

    /// <summary>
    ///  Gets whether the last cycle fetched an opcode, not held by RDY.
    /// </summary>
    public bool FetchedOpcode => _state.BusOpcodeFetch && !_state.BusStalled;

    /// <summary>
    ///  Advances exactly one clock cycle; <see cref="LastCycle"/> then describes it. Dummy and held reads
    ///  still invoke the bus. Idle stopped cycles advance the elapsed counter without accessing the bus.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A read held by RDY reaches the bus again on every held cycle, and once more on the cycle that completes
    ///   it, on every variant, as an NMOS 6502 repeats it (MOS's MCS6500 hardware manual, section 1.4.1.2.8;
    ///   Altirra Hardware Reference Manual, section 4.9). A write held by RDY on a CMOS variant reaches the bus only
    ///   on the cycle that completes it; <see cref="LastCycle"/> marks the held cycles before it with
    ///   <see cref="ProcessorCycle.IsStalled"/>.
    ///  </para>
    /// </remarks>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void StepCycle()
    {
        if (_state.Signals != _state.PreviousSignals) { SampleSignals(); }
        bool mayStall = (_state.PreviousSignals & ProcessorSignals.ReadStall) != 0;
        ProcessorExecutionState before = mayStall ? _state : default;
        _state.CycleCount++;
        if (_state.Continuation != ProcessorContinuation.None)
        {
            AdvanceContinuation();
        }
        else
        {
            Advance();
        }

        // A held cycle leaves the state as it was, apart from the lines, the count and the access it made.
        if (_state.BusStalled)
        {
            ProcessorExecutionState held = _state;
            _state = before;
            _state.Signals = held.Signals;
            _state.CycleCount = held.CycleCount;
            _state.BusActivity = held.BusActivity;
            _state.BusAddress = held.BusAddress;
            _state.BusValue = held.BusValue;
            _state.BusOpcodeFetch = held.BusOpcodeFetch;
            _state.BusStalled = true;
            if (!before.BusStalled) { BeginHold(); }
        }
    }

    /// <summary>
    ///  Finishes the current instruction, or starts and finishes one at a boundary, within a cycle limit. An
    ///  interrupt's or reset's sequence on the way runs through to the instruction after it. A waiting or stopped
    ///  processor that nothing resumes returns at once, without a cycle.
    /// </summary>
    /// <param name="maximumCycles">The maximum number of clock cycles to execute.</param>
    /// <returns>
    ///  <see cref="StepStop.InstructionRetired"/>; <see cref="StepStop.Waiting"/> or <see cref="StepStop.Stopped"/>
    ///  when the processor waits or stops, including when the instruction was WAI or STP; or
    ///  <see cref="StepStop.BudgetExhausted"/>. And the cycles run.
    /// </returns>
    /// <exception cref="ArgumentOutOfRangeException">The cycle limit is not positive.</exception>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 16)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = CycleCount;
        bool executingInstruction = _state.Phase != 0 && _state.Sequence == ProcessorSequence.Instruction;

        for (int i = 0; i < maximumCycles; i++)
        {
            if (Status != ProcessorExecutionStatus.Running && !CanResume())
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(Status, StepStop.InstructionRetired),
                    Cycles = CycleCount - start
                };
            }

            StepCycle();
            executingInstruction |= FetchedOpcode;
            if (executingInstruction && IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(Status, StepStop.InstructionRetired),
                    Cycles = CycleCount - start
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = CycleCount - start };
    }

    /// <summary>
    ///  Advances exactly the requested number of clock cycles, including idle or stalled cycles.
    /// </summary>
    /// <param name="cycleBudget">The number of cycles to execute.</param>
    /// <returns>
    ///  <see cref="StepStop.Waiting"/> or <see cref="StepStop.Stopped"/> if the processor ends so, otherwise
    ///  <see cref="StepStop.BudgetExhausted"/>; and the cycles run.
    /// </returns>
    public ProcessorExecutionResult Run(ulong cycleBudget)
    {
        for (ulong i = 0; i < cycleBudget; i++)
        {
            StepCycle();
        }

        return new()
        {
            Stop = ProcessorExecutionResult.StopFor(Status, StepStop.BudgetExhausted),
            Cycles = cycleBudget
        };
    }

    private void SampleSignals()
    {
        ProcessorSignals asserted = _state.Signals & ~_state.PreviousSignals;
        _state.PendingNmi |= (asserted & ProcessorSignals.NonMaskableInterrupt) != 0;
        if ((asserted & ProcessorSignals.SetOverflow) != 0)
        {
            _state.Registers.Status |= StatusRegister.Overflow;
        }

        if ((asserted & ProcessorSignals.Reset) != 0)
        {
            Reset();
        }

        _state.PreviousSignals = _state.Signals;
    }

    private bool CanResume()
    {
        ProcessorSignals asserted = _state.Signals & ~_state.PreviousSignals;
        return (asserted & ProcessorSignals.Reset) != 0
            || (_state.Status == ProcessorExecutionStatus.Waiting
                && (_state.PendingNmi
                    || (asserted & ProcessorSignals.NonMaskableInterrupt) != 0
                    || (_state.Signals & ProcessorSignals.InterruptRequest) != 0));
    }

    private void Advance()
    {
        if (_state.Jammed)
        {
            AdvanceJam();
            return;
        }

        if (_state.Status == ProcessorExecutionStatus.Waiting
            && (_state.PendingNmi || (_state.Signals & ProcessorSignals.InterruptRequest) != 0))
        {
            _state.Status = ProcessorExecutionStatus.Running;
            _state.IrqPending = (_state.Signals & ProcessorSignals.InterruptRequest) != 0
                && (_state.Registers.Status & StatusRegister.IRQBDisable) == 0;

            _state.NmiPolled = _state.PendingNmi;
            _state.IrqPolled = true;
        }

        if (_state.Status != ProcessorExecutionStatus.Running)
        {
            // An idle cycle: no access.
            _state.BusActivity = BusOperation.None;
            _state.BusAddress = 0;
            _state.BusValue = 0;
            _state.BusOpcodeFetch = false;
            _state.BusStalled = false;
            return;
        }

        if (_state.Sequence == ProcessorSequence.Reset)
        {
            AdvanceReset();
            return;
        }

        if (_state.Sequence == ProcessorSequence.Interrupt)
        {
            AdvanceInterrupt();
            return;
        }

        if (_state.Phase == 0)
        {
            // The lines as the last instruction polled them; an NMI edge since then waits for the next poll.
            bool nmi = _state.PendingNmi && (_state.NmiPolled || !_state.IrqPolled);
            if (nmi
                || (_state.IrqPolled ? _state.IrqPending
                    : ((_state.Signals & ProcessorSignals.InterruptRequest) != 0
                        && (_state.Registers.Status & StatusRegister.IRQBDisable) == 0)))
            {
                _state.InterruptNmi = nmi;
                if (nmi)
                {
                    _state.PendingNmi = false;
                    _state.NmiPolled = false;
                }

                _state.Sequence = ProcessorSequence.Interrupt;
                _state.Phase = 1;
                AdvanceInterrupt();
                return;
            }

            ushort address = _state.Registers.ProgramCounter;
            byte opcode = ReadSync(address, isOpcodeFetch: true);
            if (_state.BusStalled)
            {
                return;
            }

            _state.Instruction = GetOpCode(opcode);
            _state.Continuation = _continuations[opcode];
            _state.InterruptMasked = (_state.Registers.Status & StatusRegister.IRQBDisable) != 0;
            _state.Registers.ProgramCounter++;
            _state.Phase = 1;
            if (Variant != ProcessorVariant.Mos6502
                && _state.Instruction.Instruction == Instruction.NOP
                && _state.Instruction.AddressMode == AddressMode.Implied
                && opcode != 0xEA
                && !(Variant == ProcessorVariant.Rockwell65C02 && opcode == 0xCB))
            {
                Complete();
            }

            return;
        }

        throw new InvalidOperationException("Invalid CPU execution sequence.");
    }

    private void AdvanceReset()
    {
        switch (_state.Phase++)
        {
            case 1:
            case 2:
                Read(_state.Registers.ProgramCounter);
                break;
            case 3:
            case 4:
            case 5:
                Read(StackAddress);
                _state.Registers.StackPointer--;
                break;
            case 6:
                _state.Data = Read(0xFFFC);
                if ((_state.PreviousSignals & ProcessorSignals.Reset) != 0)
                {
                    _state.Phase = 6;
                }

                break;
            case 7:
                _state.Registers.ProgramCounter = (ushort)(_state.Data | (Read(0xFFFD) << 8));
                _state.Registers.Status |= StatusRegister.IRQBDisable;
                if (Variant != ProcessorVariant.Mos6502)
                {
                    _state.Registers.Status &= ~StatusRegister.DecimalMode;
                }

                Complete();
                break;
        }
    }

    private void AdvanceInterrupt()
    {
        switch (_state.Phase++)
        {
            case 1:
                // The fetch the interrupt replaces with BRK still raises SYNC, though its opcode is discarded.
                ReadSync(_state.Registers.ProgramCounter, isOpcodeFetch: false);
                break;
            case 2:
                Read(_state.Registers.ProgramCounter);
                break;
            case 3:
                Push((byte)(_state.Registers.ProgramCounter >> 8));
                break;
            case 4:
                Push((byte)_state.Registers.ProgramCounter);
                break;
            case 5:
                Push((byte)((_state.Registers.Status | StatusRegister.Unused) & ~StatusRegister.BRKCommand));
                SetInterruptFlags();
                TakeNmiVector();
                break;
            case 6:
                _state.Data = Read(_state.InterruptNmi ? (ushort)0xFFFA : (ushort)0xFFFE);
                break;
            case 7:
                ushort vector = _state.InterruptNmi ? (ushort)0xFFFB : (ushort)0xFFFF;
                _state.Registers.ProgramCounter = (ushort)(_state.Data | (Read(vector) << 8));
                Complete();
                break;
        }
    }

    private void AdvancePush()
    {
        if (_state.Phase++ == 1)
        {
            Read(_state.Registers.ProgramCounter);
        }
        else
        {
            Push(_state.Instruction.Instruction switch
            {
                Instruction.PHA => _state.Registers.Accumulator,
                Instruction.PHX => _state.Registers.X,
                Instruction.PHY => _state.Registers.Y,
                _ => (byte)(_state.Registers.Status | StatusRegister.Unused | StatusRegister.BRKCommand)
            });

            Complete();
        }
    }

    private void AdvanceHalt()
    {
        Instruction instruction = _state.Instruction.Instruction;
        switch (instruction)
        {
            case Instruction.WAI:
            case Instruction.STP:
                Read(_state.Registers.ProgramCounter);
                if (_state.Phase++ == 2)
                {
                    Complete();
                    _state.Status = instruction == Instruction.WAI
                        ? ProcessorExecutionStatus.Waiting
                        : ProcessorExecutionStatus.Stopped;
                }

                return;
            case Instruction.JAM:
                Read(_state.Registers.ProgramCounter);
                _state.Phase = 2;
                _state.Continuation = ProcessorContinuation.None;
                _state.Status = ProcessorExecutionStatus.Stopped;
                _state.Jammed = true;
                return;
            default:
                throw new InvalidOperationException("Invalid halt instruction.");
        }
    }

    private void AdvanceJsr()
    {
        switch (_state.Phase++)
        {
            case 1:
                _state.Data = Read(_state.Registers.ProgramCounter++);
                break;
            case 2:
                Read(StackAddress);
                break;
            case 3:
                Push((byte)(_state.Registers.ProgramCounter >> 8));
                break;
            case 4:
                Push((byte)_state.Registers.ProgramCounter);
                break;
            case 5:
                _state.Registers.ProgramCounter = (ushort)(_state.Data | (Read(_state.Registers.ProgramCounter) << 8));
                Complete();
                break;
        }
    }

    private void AdvanceReturn(bool interrupt)
    {
        switch (_state.Phase++)
        {
            case 1:
                Read(_state.Registers.ProgramCounter);
                break;
            case 2:
                Read(StackAddress);
                _state.Registers.StackPointer++;
                break;
            case 3 when interrupt:
                _state.Registers.Status = (StatusRegister)((Read(StackAddress) & ~0x10) | 0x20);
                _state.Registers.StackPointer++;
                break;
            case 3:
            case 4 when interrupt:
                _state.Data = Read(StackAddress);
                _state.Registers.StackPointer++;
                break;
            case 4:
                _state.Address = (ushort)(_state.Data | (Read(StackAddress) << 8));
                break;
            case 5 when interrupt:
                _state.Registers.ProgramCounter = (ushort)(_state.Data | (Read(StackAddress) << 8));
                Complete();
                break;
            case 5:
                Read(_state.Address);
                _state.Registers.ProgramCounter = (ushort)(_state.Address + 1);
                Complete();
                break;
        }
    }

    private void AdvancePull(Instruction instruction)
    {
        switch (_state.Phase++)
        {
            case 1:
                Read(_state.Registers.ProgramCounter);
                break;
            case 2:
                Read(StackAddress);
                _state.Registers.StackPointer++;
                break;
            case 3:
                byte value = Read(StackAddress);
                if (instruction == Instruction.PLP)
                {
                    _state.Registers.Status = (StatusRegister)((value & ~0x10) | 0x20);
                }
                else
                {
                    if (instruction == Instruction.PLA)
                    {
                        _state.Registers.Accumulator = value;
                    }
                    else if (instruction == Instruction.PLX)
                    {
                        _state.Registers.X = value;
                    }
                    else
                    {
                        _state.Registers.Y = value;
                    }

                    SetNegativeZero(value);
                }

                Complete();
                break;
        }
    }

    private void AdvanceBrk()
    {
        switch (_state.Phase++)
        {
            case 1:
                Read(_state.Registers.ProgramCounter++);
                break;
            case 2:
                Push((byte)(_state.Registers.ProgramCounter >> 8));
                break;
            case 3:
                Push((byte)_state.Registers.ProgramCounter);
                break;
            case 4:
                Push((byte)(_state.Registers.Status | StatusRegister.Unused | StatusRegister.BRKCommand));
                SetInterruptFlags();
                _state.InterruptNmi = false;
                TakeNmiVector();
                break;
            case 5:
                _state.Data = Read(_state.InterruptNmi ? (ushort)0xFFFA : (ushort)0xFFFE);
                break;
            case 6:
                _state.Registers.ProgramCounter = (ushort)(_state.Data
                        | (Read(_state.InterruptNmi ? (ushort)0xFFFB : (ushort)0xFFFF) << 8));

                Complete();
                break;
        }
    }

    // An NMI edge by the cycle that pushes P takes the vector from BRK or an IRQ, and the NMI handler runs with the P
    // they pushed, B set in BRK's and clear in an IRQ's, without taking the NMI again (Lorenz's NMI program;
    // visual6502.org's "6502 BRK and B bit"). In an NMI's own sequence such an edge is absorbed the same way. One
    // later waits for the handler's first instruction's poll. The 65C02s take it here too, which nothing has checked.
    private void TakeNmiVector()
    {
        if (_state.PendingNmi)
        {
            _state.InterruptNmi = true;
            _state.PendingNmi = false;
            _state.NmiPolled = false;
        }
    }

    private void SetInterruptFlags()
    {
        _state.Registers.Status |= StatusRegister.IRQBDisable;
        if (Variant != ProcessorVariant.Mos6502)
        {
            _state.Registers.Status &= ~StatusRegister.DecimalMode;
        }
    }

    private void ExecuteImplied(Instruction instruction)
    {
        switch (instruction)
        {
            case Instruction.NOP: break;
            case Instruction.CLC: _state.Registers.Status &= ~StatusRegister.Carry;
                break;
            case Instruction.SEC: _state.Registers.Status |= StatusRegister.Carry;
                break;
            case Instruction.CLI: _state.Registers.Status &= ~StatusRegister.IRQBDisable;
                break;
            case Instruction.SEI: _state.Registers.Status |= StatusRegister.IRQBDisable;
                break;
            case Instruction.CLV: _state.Registers.Status &= ~StatusRegister.Overflow;
                break;
            case Instruction.CLD: _state.Registers.Status &= ~StatusRegister.DecimalMode;
                break;
            case Instruction.SED: _state.Registers.Status |= StatusRegister.DecimalMode;
                break;
            case Instruction.TAX: _state.Registers.X = _state.Registers.Accumulator;
                SetNegativeZero(_state.Registers.X);
                break;
            case Instruction.TAY: _state.Registers.Y = _state.Registers.Accumulator;
                SetNegativeZero(_state.Registers.Y);
                break;
            case Instruction.TXA: _state.Registers.Accumulator = _state.Registers.X;
                SetNegativeZero(_state.Registers.Accumulator);
                break;
            case Instruction.TYA: _state.Registers.Accumulator = _state.Registers.Y;
                SetNegativeZero(_state.Registers.Accumulator);
                break;
            case Instruction.TSX: _state.Registers.X = _state.Registers.StackPointer;
                SetNegativeZero(_state.Registers.X);
                break;
            case Instruction.TXS: _state.Registers.StackPointer = _state.Registers.X;
                break;
            case Instruction.DEX: _state.Registers.X--;
                SetNegativeZero(_state.Registers.X);
                break;
            case Instruction.DEY: _state.Registers.Y--;
                SetNegativeZero(_state.Registers.Y);
                break;
            case Instruction.INX: _state.Registers.X++;
                SetNegativeZero(_state.Registers.X);
                break;
            case Instruction.INY: _state.Registers.Y++;
                SetNegativeZero(_state.Registers.Y);
                break;
            case Instruction.INC: _state.Registers.Accumulator++;
                SetNegativeZero(_state.Registers.Accumulator);
                break;
            case Instruction.DEC: _state.Registers.Accumulator--;
                SetNegativeZero(_state.Registers.Accumulator);
                break;
            default: throw new InvalidOperationException("The decoded implied instruction has no execution handler.");
        }
    }

    // Apart, like the next method, to keep a cycle's own code small.
    [MethodImpl(MethodImplOptions.NoInlining)]
    private void BeginHold() =>
        _state.IrqAsHoldBegan = (_state.PreviousSignals & ProcessorSignals.InterruptRequest) != 0;

    // CLI and SEI poll IRQ with the mask as it was before them. If RDY holds that cycle, only its first pass does: from
    // the second the new mask counts, so CLI lets the interrupt in at once, and SEI shuts it out unless it was there as
    // the hold began. PLP polls with the old mask however long it is held. As a real C64 ran VICE's irqdma programs.
    [MethodImpl(MethodImplOptions.NoInlining)]
    private void ChangeMaskAsHeld()
    {
        if (_state.Instruction.Instruction is Instruction.CLI or Instruction.SEI
            && Variant == ProcessorVariant.Mos6502)
        {
            _state.InterruptMasked = (_state.Registers.Status & StatusRegister.IRQBDisable) != 0
                && (_state.InterruptMasked || !_state.IrqAsHoldBegan);
        }
    }

    private void SetNegativeZero(byte value)
    {
        _state.Registers.Status &= ~(StatusRegister.Negative | StatusRegister.Zero);
        _state.Registers.Status |= (StatusRegister)(value & 0x80);
        if (value == 0)
        {
            _state.Registers.Status |= StatusRegister.Zero;
        }
    }

    private ushort StackAddress => (ushort)(0x100 | _state.Registers.StackPointer);

    private void Push(byte value)
    {
        Write(StackAddress, value);
        _state.Registers.StackPointer--;
    }

    // A read with SYNC high: the opcode fetch, and the fetch an interrupt discards. Kept apart from Read, which runs
    // every cycle.
    private byte ReadSync(ushort address, bool isOpcodeFetch)
    {
        if (_opcodeFetchBus is not { } fetchBus)
        {
            return Read(address, isOpcodeFetch);
        }

        byte value = fetchBus.ReadOpcode(address);
        NoteRead(address, value, isOpcodeFetch);
        return value;
    }

    private byte Read(ushort address, bool isOpcodeFetch = false)
    {
        byte value = _bus.Read(address);
        NoteRead(address, value, isOpcodeFetch);
        return value;
    }

    // A read held by RDY is still made; RESET's reads are never held.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void NoteRead(ushort address, byte value, bool isOpcodeFetch)
    {
        _state.BusActivity = BusOperation.Read;
        _state.BusAddress = address;
        _state.BusValue = value;
        _state.BusOpcodeFetch = isOpcodeFetch;
        _state.BusStalled = _state.Sequence != ProcessorSequence.Reset
            && (_state.PreviousSignals & ProcessorSignals.ReadStall) != 0;
    }

    // An NMOS 6502 ignores RDY on a write. A CMOS one stops on it, which its data sheets give without saying what the
    // bus sees while it waits, so the write is made once, on the cycle that completes it.
    private void Write(ushort address, byte value)
    {
        bool stalled = Variant != ProcessorVariant.Mos6502
            && (_state.PreviousSignals & ProcessorSignals.ReadStall) != 0;

        if (!stalled)
        {
            _bus.Write(address, value);
        }

        _state.BusActivity = BusOperation.Write;
        _state.BusAddress = address;
        _state.BusValue = value;
        _state.BusOpcodeFetch = false;
        _state.BusStalled = stalled;
    }

    // Polls IRQ and NMI as they are on an instruction's last cycle, for the next boundary to take, then ends it. BRK,
    // an interrupt's sequence and reset leave an NMI edge to the poll of the handler's first instruction, which always
    // runs, as Lorenz's NMI program measures on a 64: an edge that comes too late to take BRK's vector waits for it.
    // NmiPolled is only ever set while PendingNmi is, and cleared with it, so it needs no write while no edge waits.
    private void Complete()
    {
        bool instruction = _state.Sequence == ProcessorSequence.Instruction;
        bool masked = instruction
            && _state.Instruction.Instruction is Instruction.CLI or Instruction.SEI or Instruction.PLP
                ? _state.InterruptMasked
                : (_state.Registers.Status & StatusRegister.IRQBDisable) != 0;

        _state.IrqPending = (_state.PreviousSignals & ProcessorSignals.InterruptRequest) != 0 && !masked;
        if (_state.PendingNmi)
        {
            _state.NmiPolled = instruction && _state.Instruction.Instruction != Instruction.BRK;
        }

        _state.IrqPolled = true;
        Finish();
    }

    // Complete's poll for a taken branch on its second cycle, which changes no mask and is no BRK.
    private void PollBranch()
    {
        _state.IrqPending = (_state.PreviousSignals & ProcessorSignals.InterruptRequest) != 0
            && (_state.Registers.Status & StatusRegister.IRQBDisable) == 0;

        if (_state.PendingNmi)
        {
            _state.NmiPolled = true;
        }

        _state.IrqPolled = true;
    }

    // Ends an instruction or a sequence without polling, as a taken branch that stays on its page does.
    private void Finish()
    {
        _state.Phase = 0;
        _state.Continuation = ProcessorContinuation.None;
        _state.Sequence = ProcessorSequence.Instruction;
    }

    private void AdvanceJam()
    {
        Read(_state.Phase is 3 or 4 ? (ushort)0xFFFE : (ushort)0xFFFF);
        if (_state.Phase < 5)
        {
            _state.Phase++;
        }
    }
}
