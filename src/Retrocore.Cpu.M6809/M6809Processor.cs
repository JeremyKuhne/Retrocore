// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M6809.M6809ConditionCode;

namespace Retrocore.Cpu.M6809;

/// <summary>
///  A caller-clocked Motorola MC6809 or Hitachi HD6309 processor with a caller-owned memory bus.
/// </summary>
/// <typeparam name="TBus">The memory bus implementation.</typeparam>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> advances one CPU clock and performs at most one bus read or write, at the
///   cycle the processor performs it. Internal cycles are bus-idle (<see cref="BusOperation.None"/>), holding the
///   last bus address without invoking the bus.
///  </para>
///  <para>
///   The core implements the documented base, page-<c>$10</c> and page-<c>$11</c> instructions, indexed
///   postbytes, hardware and software interrupts, <c>SYNC</c> and <c>CWAI</c>, and allocation-free mid-cycle
///   snapshots.
///  </para>
///  <para>
///   The HD6309 adds its registers, instructions, indexed modes and native mode, and traps what it leaves undefined.
///  </para>
///  <para>
///   On the MC6809, undefined opcodes, prefixes and postbytes behave as the chip does, as David Banks's
///   <see href="https://github.com/hoglet67/6809Decoder/wiki/Undocumented-6809-Behaviours">Undocumented 6809
///   Behaviours</see> and David Flamand's
///   <see href="https://gitlab.com/dfffffff/6809_undoc/-/blob/main/6809_undocumented_behavior.pdf">Comprehensive
///   Document of 6809 Undocumented and Undefined Behavior</see> describe them, both tested on real chips. The one
///   exception is indexed mode <c>1RRI1010</c>, which runs as <c>,R</c>.
///  </para>
/// </remarks>
public sealed partial class M6809Processor<TBus> where TBus : IBus<ushort, byte>
{
    private TBus _bus;
    private M6809ExecutionState _state;

    /// <summary>
    ///  Initializes a processor at an instruction boundary with reset condition-code masks (<c>I</c> and <c>F</c>).
    /// </summary>
    /// <param name="bus">The caller-owned memory bus. A struct bus is stored by value.</param>
    /// <param name="variant">The CPU: the MC6809 or the HD6309.</param>
    /// <exception cref="ArgumentOutOfRangeException">The variant is undefined.</exception>
    /// <exception cref="ArgumentException">
    ///  The bus implements <see cref="IOpcodeFetchBus{TAddress, TData}"/>, which only the 6502 calls.
    /// </exception>
    public M6809Processor(TBus bus, M6809Variant variant = M6809Variant.MC6809)
    {
        ArgumentNullException.ThrowIfNull(bus);
        if (bus is IOpcodeFetchBus<ushort, byte>)
        {
            throw new ArgumentException(
                $"The 6809 does not report opcode fetches; only the 6502 calls {nameof(IOpcodeFetchBus<ushort, byte>)}.",
                nameof(bus));
        }

        if (variant is not (M6809Variant.MC6809 or M6809Variant.HD6309))
        {
            throw new ArgumentOutOfRangeException(nameof(variant));
        }

        _bus = bus;
        _state.Variant = variant;
        _state.Registers = new() { CC = (byte)(InterruptMask | FastInterruptMask) };
        _state.Status = ProcessorExecutionStatus.Running;
    }

    /// <summary>
    ///  Gets the CPU the core runs.
    /// </summary>
    public M6809Variant Variant => _state.Variant;

    private bool IsHD6309 => _state.Variant == M6809Variant.HD6309;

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
    ///  Gets or sets the architectural registers at a running instruction boundary. The MC6809 keeps E, F, V and MD,
    ///  which it does not have, zero.
    /// </summary>
    /// <exception cref="InvalidOperationException">Execution is not at a running instruction boundary.</exception>
    public M6809Registers Registers
    {
        get => _state.Registers;
        set
        {
            if (!IsInstructionBoundary || _state.Status != ProcessorExecutionStatus.Running)
            {
                throw new InvalidOperationException("Registers can only be replaced at a running instruction boundary.");
            }

            if (!IsHD6309)
            {
                value.W = 0;
                value.V = 0;
                value.MD = 0;
            }

            _state.Registers = value;
        }
    }

    /// <summary>
    ///  Gets or sets the internal latch later instructions see, which no instruction names: whether NMI is armed.
    ///  Setting <see cref="Registers"/> doesn't arm it; an instruction that writes S, PSHS, PULS or
    ///  the debugger's edit of S does.
    /// </summary>
    /// <exception cref="InvalidOperationException">Execution is not at a running instruction boundary.</exception>
    public M6809Latches Latches
    {
        get => new() { NmiArmed = _state.NmiArmed };
        set
        {
            if (!IsInstructionBoundary || _state.Status != ProcessorExecutionStatus.Running)
            {
                throw new InvalidOperationException("Latches can only be replaced at a running instruction boundary.");
            }

            _state.NmiArmed = value.NmiArmed;
        }
    }

    /// <summary>
    ///  Gets or sets asserted input lines, sampled on the next cycle.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">An undefined signal bit is set.</exception>
    public M6809Signals Signals
    {
        get => _state.Signals;
        set
        {
            const M6809Signals Valid = M6809Signals.Reset
                | M6809Signals.InterruptRequest
                | M6809Signals.FastInterruptRequest
                | M6809Signals.NonMaskableInterrupt
                | M6809Signals.Halt;

            if ((value & ~Valid) != 0)
            {
                throw new ArgumentOutOfRangeException(nameof(value));
            }

            _state.Signals = value;
        }
    }

    /// <summary>
    ///  Gets whether no instruction, reset or interrupt sequence is in progress.
    /// </summary>
    public bool IsInstructionBoundary =>
        _state.Sequence == M6809Sequence.Instruction && _state.Operation == M6809Operation.None;

    /// <summary>
    ///  Gets whether an NMI's, FIRQ's or IRQ's response is in flight: the stacking and vector fetch taken at an
    ///  instruction boundary in place of the instruction there, which runs once the handler returns.
    /// </summary>
    public bool IsTakingInterrupt => _state.Sequence == M6809Sequence.Interrupt;

    /// <summary>
    ///  Gets whether the HALT line holds the processor between instructions: it was asserted as the last cycle began
    ///  and still is, so the next cycle leaves the bus idle.
    /// </summary>
    public bool IsHeld =>
        IsInstructionBoundary && _state.HaltSampled && (_state.Signals & M6809Signals.Halt) != 0;

    /// <summary>
    ///  Gets whether the processor waits in <c>SYNC</c> or <c>CWAI</c> for an interrupt or reset.
    /// </summary>
    public bool IsWaiting => _state.Wait != M6809WaitState.None;

    /// <summary>
    ///  Gets the elapsed CPU clock count.
    /// </summary>
    public ulong CycleCount => _state.CycleCount;

    /// <summary>
    ///  Gets the execution status: <see cref="ProcessorExecutionStatus.Waiting"/> in <c>SYNC</c> or <c>CWAI</c>.
    ///  The 6809 never stops, and the HALT line leaves it <see cref="ProcessorExecutionStatus.Running"/>.
    /// </summary>
    public ProcessorExecutionStatus Status => _state.Status;

    /// <summary>
    ///  Gets whether the seven-cycle reset sequence is in flight.
    /// </summary>
    public bool IsResetting => _state.Sequence == M6809Sequence.Reset;

    /// <summary>
    ///  Gets the bus activity of the most recently completed clock, built on request.
    /// </summary>
    public ProcessorCycle LastCycle => new()
    {
        Number = _state.CycleCount,
        Operation = _state.Activity,
        Address = _state.Bus,
        Value = _state.Activity == BusOperation.None ? (byte)0 : _state.Value,
        IsOpcodeFetch = _state.OpcodeFetch
    };

    /// <summary>
    ///  Gets whether the most recent cycle fetched the first opcode byte of an instruction.
    /// </summary>
    public bool FetchedOpcode => _state.OpcodeFetch;

    /// <summary>
    ///  Pulses reset: starts the seven-cycle reset sequence, abandoning any instruction in flight or a wait. The
    ///  program counter keeps its value until the caller advances the clock; the sequence's last cycles load it from
    ///  the vector at <c>$FFFE</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The RESET line (<see cref="M6809Signals.Reset"/>) starts the same sequence, and while it is held the
    ///   sequence holds before the vector's read, so the processor stays in reset until it is released.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
        _state.Sequence = M6809Sequence.Reset;
        _state.Operation = M6809Operation.None;
        _state.AddressPhase = M6809AddressPhase.Ready;
        _state.Step = 0;
        _state.Wait = M6809WaitState.None;
        _state.PendingNmi = false;
        _state.NmiArmed = false;
        _state.Status = ProcessorExecutionStatus.Running;
    }

    /// <summary>
    ///  Captures the complete processor state without accessing the bus or allocating.
    /// </summary>
    /// <returns>A snapshot that can be restored into this processor.</returns>
    public M6809Snapshot CaptureState() => new(_state);

    /// <summary>
    ///  Restores a captured state without accessing the bus or allocating.
    /// </summary>
    /// <param name="snapshot">A snapshot from <see cref="CaptureState"/> of a processor of the same CPU.</param>
    /// <exception cref="ArgumentException">The snapshot is uninitialized or of the other CPU.</exception>
    public void RestoreState(M6809Snapshot snapshot)
    {
        if (!snapshot.IsInitialized || snapshot.State.Variant != _state.Variant)
        {
            throw new ArgumentException("A snapshot captured from the same CPU is required.", nameof(snapshot));
        }

        _state = snapshot.State;
    }

    /// <summary>
    ///  Advances one CPU clock cycle; <see cref="LastCycle"/> then describes its bus activity.
    /// </summary>
    public void StepCycle()
    {
        if (_state.Signals != _state.PreviousSignals)
        {
            SampleSignals();
        }

        bool haltSampled = _state.HaltSampled;
        bool halt = (_state.Signals & M6809Signals.Halt) != 0;
        _state.HaltSampled = halt;
        _state.CycleCount++;
        _state.Activity = BusOperation.None;
        _state.OpcodeFetch = false;

        if (_state.Sequence == M6809Sequence.Reset)
        {
            AdvanceReset();
            return;
        }

        if (_state.Sequence == M6809Sequence.Interrupt)
        {
            AdvanceInterrupt();
            return;
        }

        if (_state.Operation != M6809Operation.None)
        {
            AdvanceOperation();
            return;
        }

        // HALT takes effect between instructions when it was asserted before the last one's final cycle, so a HALT
        // raised by that cycle's own access stops the processor an instruction later. The halted cycles leave the
        // bus idle.
        if (halt && haltSampled)
        {
            return;
        }

        if (_state.Wait != M6809WaitState.None)
        {
            if (!WaitCanResume())
            {
                _state.Status = ProcessorExecutionStatus.Waiting;
                return;
            }

            bool prestacked = _state.Wait == M6809WaitState.Cwai;
            _state.Wait = M6809WaitState.None;
            _state.Status = ProcessorExecutionStatus.Running;
            if (StartPendingInterrupt(prestacked))
            {
                return;
            }

            // A masked interrupt wakes SYNC; one internal cycle re-enables the bus before the next fetch.
            return;
        }

        if (StartPendingInterrupt(prestacked: false))
        {
            return;
        }

        // An unprefixed store immediate's flags depend on the instruction before it.
        _state.PreviousFlagGroup = _state.FlagGroup;
        _state.PreviousFlagGroupValue = _state.FlagGroupValue;
        _state.FlagGroup = M6809FlagGroup.Default;
        _state.Step = 0;
        DecodePage0(ReadOperand(opcode: true));
    }

    /// <summary>
    ///  Finishes the current instruction or sequence, or runs one from a boundary, within a clock budget. A
    ///  processor waiting in <c>SYNC</c> or <c>CWAI</c> returns at once unless its inputs will end the wait.
    /// </summary>
    /// <param name="maximumCycles">The maximum number of clocks to execute.</param>
    /// <returns>
    ///  What reached the boundary (<see cref="StepStop.InstructionRetired"/>, <see cref="StepStop.InterruptEntered"/>
    ///  or <see cref="StepStop.ResetCompleted"/>), <see cref="StepStop.Waiting"/> when the processor waits, including
    ///  when the instruction was <c>SYNC</c> or <c>CWAI</c>, or <see cref="StepStop.BudgetExhausted"/>; and the
    ///  clocks run.
    /// </returns>
    /// <exception cref="ArgumentOutOfRangeException">The limit is not positive.</exception>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 64)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = _state.CycleCount;
        bool started = !IsInstructionBoundary;
        bool tookInterrupt = IsTakingInterrupt;
        bool reset = IsResetting;
        for (int index = 0; index < maximumCycles; index++)
        {
            if (IsWaiting && IsInstructionBoundary && !CanResumeFromSignals())
            {
                return new() { Stop = StepStop.Waiting, Cycles = _state.CycleCount - start };
            }

            StepCycle();
            started |= FetchedOpcode || !IsInstructionBoundary;
            if (started && IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(
                        _state.Status,
                        ProcessorExecutionResult.SequenceStop(tookInterrupt, reset)),
                    Cycles = _state.CycleCount - start
                };
            }

            tookInterrupt |= IsTakingInterrupt;
            reset |= IsResetting;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = _state.CycleCount - start };
    }

    /// <summary>
    ///  Runs exactly the requested number of CPU clocks, including waiting ones.
    /// </summary>
    /// <param name="cycleBudget">The number of clocks.</param>
    /// <returns>
    ///  <see cref="StepStop.Waiting"/> if it ends waiting, otherwise <see cref="StepStop.BudgetExhausted"/>; and the
    ///  clocks run.
    /// </returns>
    public ProcessorExecutionResult Run(ulong cycleBudget)
    {
        for (ulong index = 0; index < cycleBudget; index++)
        {
            StepCycle();
        }

        return new()
        {
            Stop = IsWaiting ? StepStop.Waiting : StepStop.BudgetExhausted,
            Cycles = cycleBudget
        };
    }

    private void SampleSignals()
    {
        M6809Signals rising = _state.Signals & ~_state.PreviousSignals;
        if (_state.NmiArmed && (rising & M6809Signals.NonMaskableInterrupt) != 0)
        {
            _state.PendingNmi = true;
        }

        if ((rising & M6809Signals.Reset) != 0 || ((_state.Signals & M6809Signals.Reset) != 0 && _state.Sequence != M6809Sequence.Reset))
        {
            Reset();
        }

        _state.PreviousSignals = _state.Signals;
    }

    private bool UnmaskedInterruptReady(bool pendingNmi) =>
        pendingNmi
            || ((_state.Signals & M6809Signals.FastInterruptRequest) != 0 && (_state.Registers.CC & (byte)FastInterruptMask) == 0)
            || ((_state.Signals & M6809Signals.InterruptRequest) != 0 && (_state.Registers.CC & (byte)InterruptMask) == 0);

    private bool WaitCanResume() =>
        _state.Wait == M6809WaitState.Sync
            ? _state.PendingNmi || (_state.Signals & (M6809Signals.InterruptRequest | M6809Signals.FastInterruptRequest)) != 0
            : UnmaskedInterruptReady(_state.PendingNmi);

    private bool CanResumeFromSignals()
    {
        if ((_state.Signals & M6809Signals.Reset) != 0)
        {
            return true;
        }

        M6809Signals rising = _state.Signals & ~_state.PreviousSignals;
        bool pendingNmi = _state.PendingNmi || (_state.NmiArmed && (rising & M6809Signals.NonMaskableInterrupt) != 0);
        return _state.Wait == M6809WaitState.Sync
            ? pendingNmi || (_state.Signals & (M6809Signals.InterruptRequest | M6809Signals.FastInterruptRequest)) != 0
            : UnmaskedInterruptReady(pendingNmi);
    }

    private bool StartPendingInterrupt(bool prestacked)
    {
        ref M6809Registers r = ref _state.Registers;
        bool nmi = _state.PendingNmi;
        bool firq = !nmi && (_state.Signals & M6809Signals.FastInterruptRequest) != 0 && (r.CC & (byte)FastInterruptMask) == 0;
        bool irq = !nmi && !firq && (_state.Signals & M6809Signals.InterruptRequest) != 0 && (r.CC & (byte)InterruptMask) == 0;
        if (!nmi && !firq && !irq)
        {
            return false;
        }

        _state.Sequence = M6809Sequence.Interrupt;
        _state.Operation = M6809Operation.None;
        _state.AddressPhase = M6809AddressPhase.Ready;
        _state.Step = 0;
        _state.Effective = nmi ? (ushort)0xFFFC : firq ? (ushort)0xFFF6 : (ushort)0xFFF8;
        _state.Postbyte = nmi ? (byte)1 : firq ? (byte)2 : (byte)3;
        _state.InterruptPrestacked = prestacked;
        if (nmi)
        {
            _state.PendingNmi = false;
        }

        AdvanceInterrupt();
        return true;
    }

    private void Complete()
    {
        _state.Sequence = M6809Sequence.Instruction;
        _state.Operation = M6809Operation.None;
        _state.AddressPhase = M6809AddressPhase.Ready;
        _state.Step = 0;
        _state.Status = _state.Wait == M6809WaitState.None
            ? ProcessorExecutionStatus.Running
            : ProcessorExecutionStatus.Waiting;
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private byte ReadOperand(bool opcode)
    {
        ushort address = _state.Registers.PC++;
        byte value = _bus.Read(address);
        _state.Bus = address;
        _state.Value = value;
        _state.Activity = BusOperation.Read;
        _state.OpcodeFetch = opcode;
        return value;
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private byte BusRead(ushort address)
    {
        byte value = _bus.Read(address);
        _state.Bus = address;
        _state.Value = value;
        _state.Activity = BusOperation.Read;
        return value;
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void BusWrite(ushort address, byte value)
    {
        _bus.Write(address, value);
        _state.Bus = address;
        _state.Value = value;
        _state.Activity = BusOperation.Write;
    }
}
