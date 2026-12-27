// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8080;

/// <summary>
///  A caller-clocked, state-exact Intel 8080 or 8085 with a caller-owned memory and I/O bus.
/// </summary>
/// <typeparam name="TBus">The memory and I/O bus.</typeparam>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one clock state and makes at most one bus access. Every machine cycle puts its
///   address out on T1, samples READY on T2, where <see cref="I8080Signals.Wait"/> adds wait states, and moves its
///   byte on T3; M1 decodes on T4, and an instruction with the 8080's 5-state or the 8085's 6-state M1 adds idle
///   states after it. An I/O port's number is on both halves of the address bus, as the chips put it.
///  </para>
///  <para>
///   An interrupt acknowledge takes one opcode from <see cref="InterruptData"/>, normally <c>RST</c>; a device that
///   supplies a longer instruction, such as an 8259's <c>CALL</c>, is not modelled, so its operands would come from
///   memory.
///  </para>
///  <para>
///   HOLD follows the 8080's timing in Intel's <i>8080 Microcomputer Systems User's Manual</i> (98-153B, pp. 2-12 and
///   2-13); see <see cref="IsBusReleased"/>. The 8085's is not modelled.
///  </para>
/// </remarks>
public sealed partial class I8080Processor<TBus> where TBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    // The activity of a state that READY stretched; LastCycle reports it as no operation, stalled.
    private const BusOperation StalledActivity = (BusOperation)0xFF;

    // No line: set in PreviousSignals while HOLD is asserted, latched or acknowledged, so the one comparison StepCycle
    // makes for the edges also finds the states HOLD needs.
    private const I8080Signals HoldPending = (I8080Signals)0x8000;

    private TBus _bus;
    private I8080ExecutionState _state;

    /// <summary>
    ///  Constructs a processor in its reset state, at an instruction boundary with PC at zero.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    /// <param name="variant">The CPU: the 8080 or the 8085.</param>
    /// <exception cref="ArgumentOutOfRangeException">The variant is undefined.</exception>
    /// <exception cref="ArgumentException">
    ///  The bus implements <see cref="IOpcodeFetchBus{TAddress, TData}"/>, which only the 6502 calls.
    /// </exception>
    public I8080Processor(TBus bus, I8080Variant variant = I8080Variant.I8080)
    {
        ArgumentNullException.ThrowIfNull(bus);
        if (bus is IOpcodeFetchBus<ushort, byte>)
        {
            throw new ArgumentException(
                $"The 8080 does not report opcode fetches; only the 6502 calls {nameof(IOpcodeFetchBus<ushort, byte>)}.",
                nameof(bus));
        }

        if (variant is not (I8080Variant.I8080 or I8080Variant.I8085))
        {
            throw new ArgumentOutOfRangeException(nameof(variant));
        }

        _bus = bus;
        _state.Variant = variant;
        _state.InterruptData = 0xFF;
        Reset();
        _state.Registers.F = NormalizeFlags(0);
    }

    /// <summary>
    ///  Gets the CPU.
    /// </summary>
    public I8080Variant Variant => _state.Variant;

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
    ///  Gets or sets the registers at an instruction boundary. The flags keep only the bits the CPU has, as
    ///  <c>POP PSW</c> does: on the 8080 bit 1 reads 1 and bits 3 and 5 read 0, and on the 8085 bit 3 reads 0.
    /// </summary>
    /// <exception cref="InvalidOperationException">An instruction is in progress.</exception>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  On the 8085, an interrupt mask above 7; on the 8080, which has neither, a nonzero mask or SOD.
    /// </exception>
    public I8080Registers Registers
    {
        get => _state.Registers;
        set
        {
            if (!IsInstructionBoundary)
            {
                throw new InvalidOperationException("Registers can only be replaced at an instruction boundary.");
            }

            ArgumentOutOfRangeException.ThrowIfGreaterThan(value.InterruptMask, Is8085 ? (byte)7 : (byte)0, nameof(value));
            if (!Is8085 && value.SerialOutput)
            {
                throw new ArgumentOutOfRangeException(nameof(value), "The 8080 has no SOD output.");
            }

            value.F = NormalizeFlags(value.F);
            _state.Registers = value;
        }
    }

    /// <summary>
    ///  Gets or sets the internal latch the next instruction sees, which no instruction names: whether the last
    ///  instruction was <c>EI</c>.
    /// </summary>
    /// <exception cref="InvalidOperationException">An instruction is in progress.</exception>
    public I8080Latches Latches
    {
        get => new() { AfterEnable = _state.AfterEnable };
        set
        {
            if (!IsInstructionBoundary)
            {
                throw new InvalidOperationException("Latches can only be replaced at an instruction boundary.");
            }

            _state.AfterEnable = value.AfterEnable;
        }
    }

    /// <summary>
    ///  Gets or sets the input lines, sampled on the next state. The 8080 has only RESET, INT, READY and
    ///  HOLD, and the 8085's HOLD is not modelled.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">A line the CPU lacks is set.</exception>
    public I8080Signals Signals
    {
        get => _state.Signals;
        set
        {
            const I8080Signals Common = I8080Signals.Reset | I8080Signals.InterruptRequest | I8080Signals.Wait;
            I8080Signals valid = Is8085 ? (I8080Signals)0xFF : Common | I8080Signals.Hold;
            _state.Signals = (value & ~valid) == 0 ? value : throw new ArgumentOutOfRangeException(nameof(value));
        }
    }

    /// <summary>
    ///  Gets or sets the opcode a device puts on the data bus when it acknowledges an INT or INTR, normally an
    ///  <c>RST</c>. A floating bus reads <c>$FF</c>, which is <c>RST 7</c>.
    /// </summary>
    public byte InterruptData
    {
        get => _state.InterruptData;
        set => _state.InterruptData = value;
    }

    /// <summary>
    ///  Gets whether no instruction or interrupt sequence is in progress. A halted processor is at one between its
    ///  halt states.
    /// </summary>
    public bool IsInstructionBoundary => _state.Operation == I8080Operation.None && _state.Cycle == I8080MachineCycle.None;

    /// <summary>
    ///  Gets whether the processor has just left an instruction boundary for an interrupt's response rather than
    ///  the instruction there, which runs once the handler returns: the acknowledge that reads the device's opcode,
    ///  which then runs as an instruction would, or the 8085's TRAP or RST 5.5 to 7.5. Read it on the first cycle
    ///  after the boundary: an <c>RST</c> instruction's internal cycle after its fetch looks the same.
    /// </summary>
    public bool IsTakingInterrupt =>
        _state.Cycle == I8080MachineCycle.Acknowledge
            || (_state.Operation == I8080Operation.Restart && _state.Cycle == I8080MachineCycle.Internal && _state.Step == 1);

    /// <summary>
    ///  Gets whether the processor waits in <c>HLT</c> (also <c>HALT</c>) for an interrupt or reset.
    /// </summary>
    public bool IsWaiting => _state.Halted;

    /// <summary>
    ///  Gets whether READY, low (<see cref="I8080Signals.Wait"/>), held the last state's access.
    /// </summary>
    public bool IsHeld => _state.Activity == StalledActivity;

    /// <summary>
    ///  Gets whether the processor had given up the bus to HOLD in the last state (HLDA).
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The 8080 samples HOLD in T2, and in each wait state, but latches it only when READY is high. It gives up the
    ///   bus from T3 of a read, input or interrupt acknowledge, whose byte still arrives, and from the state after T3
    ///   of a write or output. It finishes the machine cycle and then stops, <see cref="IsHolding"/>. The state that
    ///   finds HOLD clear is the last one without the bus. A halted processor also gives up the bus, and <c>DAD</c> does
    ///   in either of its two cycles without a bus access.
    ///  </para>
    /// </remarks>
    public bool IsBusReleased => _state.BusReleased;

    /// <summary>
    ///  Gets whether HOLD stopped the processor in the last state: the bus was given up and the machine cycle before
    ///  was complete. The processor is where it was, so such a state after an instruction's last one leaves
    ///  <see cref="IsInstructionBoundary"/> set.
    /// </summary>
    public bool IsHolding => _state.Holding;

    /// <summary>
    ///  Gets whether a bus cycle has put its address out and next samples READY.
    /// </summary>
    public bool IsAddressOut =>
        _state.T == 1 && _state.Cycle is not (I8080MachineCycle.None or I8080MachineCycle.Internal);

    /// <summary>
    ///  Gets the address the last state had on the bus.
    /// </summary>
    public ushort AddressBus => _state.Bus;

    /// <summary>
    ///  Gets the value the CPU is writing in a write or output cycle, or the last one it moved.
    /// </summary>
    public byte DataLatch => _state.Value;

    /// <summary>
    ///  Gets the status byte the 8080 puts on its data bus at the start of the machine cycle in progress: bit 0
    ///  interrupt acknowledge, 1 not writing (WO), 2 stack, 3 halt acknowledge, 4 output, 5 opcode fetch (M1), 6
    ///  input, 7 memory read. Halted, it is $8A. Otherwise it is 0 between machine cycles and in internal ones.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   From the status chart of Intel's <i>8080 Microcomputer Systems User's Manual</i> (98-153B, p. 2-6).
    ///  </para>
    /// </remarks>
    public byte CycleStatus => StatusByte(_state.Cycle, _state.Operation);

    /// <summary>
    ///  Gets the last status byte the 8080 put out, as a latch strobed by SYNC keeps it for the control bus and a front
    ///  panel's lights: <see cref="CycleStatus"/>, or between machine cycles the last one's.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>DAD</c>'s two internal cycles generate no SYNC (98-153B, p. 2-20, note 8), so they keep its fetch's.
    ///   RESET leaves the last bus cycle's until the fetch after it.
    ///  </para>
    /// </remarks>
    public byte StatusLatch => StatusByte(_state.StatusCycle, _state.StatusOperation);

    private byte StatusByte(I8080MachineCycle cycle, I8080Operation operation) => cycle switch
    {
        _ when _state.Halted => 0x8A,
        I8080MachineCycle.Fetch => 0xA2,
        I8080MachineCycle.Acknowledge => (byte)(_state.EndedHalt ? 0x2B : 0x23),
        I8080MachineCycle.Read => (byte)(ReadsStack(operation) ? 0x86 : 0x82),
        I8080MachineCycle.Write => (byte)(WritesStack(operation) ? 0x04 : 0x00),
        I8080MachineCycle.InputRead => 0x42,
        I8080MachineCycle.OutputWrite => 0x10,
        _ => 0
    };

    private static bool ReadsStack(I8080Operation operation) =>
        operation is I8080Operation.Return or I8080Operation.Pop or I8080Operation.ExchangeStack;

    private static bool WritesStack(I8080Operation operation) =>
        operation is
            I8080Operation.Call or I8080Operation.Restart or I8080Operation.Push or I8080Operation.ExchangeStack;

    /// <summary>
    ///  Gets INTE (the 8085's IE): whether maskable interrupts are taken, without copying <see cref="Registers"/>.
    /// </summary>
    public bool InterruptEnable => _state.Registers.InterruptEnable;

    /// <summary>
    ///  Gets the 8085's SOD output, which <c>SIM</c> sets, without copying <see cref="Registers"/>.
    /// </summary>
    public bool SerialOutput => _state.Registers.SerialOutput;

    /// <summary>
    ///  Gets the elapsed states.
    /// </summary>
    public ulong CycleCount => _state.CycleCount;

    /// <summary>
    ///  Gets the execution status: <see cref="ProcessorExecutionStatus.Waiting"/> in <c>HLT</c>. The 8080 never
    ///  stops.
    /// </summary>
    public ProcessorExecutionStatus Status => _state.Status;

    private bool Is8085 => _state.Variant == I8080Variant.I8085;

    // The flag bits the CPU keeps; the 8080's bit 1 always reads 1.
    private byte NormalizeFlags(byte flags) =>
        Is8085 ? (byte)(flags & I8080Flags.Mask8085) : (byte)((flags & I8080Flags.Mask8080) | I8080Flags.V);

    /// <summary>
    ///  Resets the processor: PC clears, interrupts are disabled, and on the 8085 the RST 5.5, 6.5 and 7.5 masks
    ///  are set, the RST 7.5 latch and SOD clear. Other registers keep their values. Any instruction in progress, or
    ///  a halt, is abandoned. It takes effect at once, with no sequence of cycles, so the next state fetches from 0.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The RESET line (<see cref="I8080Signals.Reset"/>) resets on its asserting edge; holding it doesn't hold the
    ///   processor.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
        ref I8080Registers r = ref _state.Registers;
        r.PC = 0;
        r.InterruptEnable = false;
        _state.AfterEnable = false;
        r.InterruptMask = Is8085 ? (byte)7 : (byte)0;
        r.SerialOutput = false;
        _state.PendingTrap = false;
        _state.PendingRestart75 = false;
        _state.AfterTrap = false;
        _state.HoldLatch = false;
        _state.BusReleased = false;
        _state.Holding = false;
        _state.Cycle = I8080MachineCycle.None;
        _state.Operation = I8080Operation.None;
        _state.Activity = BusOperation.None;
        _state.Halted = false;
        _state.Status = ProcessorExecutionStatus.Running;
    }

    /// <summary>
    ///  Captures the complete processor state without accessing the bus.
    /// </summary>
    /// <returns>The snapshot.</returns>
    public I8080Snapshot CaptureState() => new(_state);

    /// <summary>
    ///  Restores a captured state without accessing the bus.
    /// </summary>
    /// <param name="snapshot">A snapshot from <see cref="CaptureState"/> of a processor of the same CPU.</param>
    /// <exception cref="ArgumentException">The snapshot is uninitialized or of the other CPU.</exception>
    public void RestoreState(I8080Snapshot snapshot) =>
        _state = snapshot.IsInitialized && snapshot.State.Variant == _state.Variant
            ? snapshot.State
            : throw new ArgumentException("A snapshot captured from the same CPU is required.", nameof(snapshot));

    /// <summary>
    ///  Gets the bus activity of the last state, built on request so stepping costs nothing for it.
    /// </summary>
    public ProcessorCycle LastCycle
    {
        get
        {
            BusOperation activity = _state.Activity;
            bool stalled = activity == StalledActivity;
            return new()
            {
                Number = _state.CycleCount,
                Operation = stalled ? BusOperation.None : activity,
                Address = _state.Bus,
                Value = activity == BusOperation.None || stalled ? (byte)0 : _state.Data,
                IsOpcodeFetch = FetchedOpcode,
                IsStalled = stalled
            };
        }
    }

    /// <summary>
    ///  Gets whether the last state read an opcode: the T3 of an M1 or of an interrupt acknowledge. Cheaper than
    ///  <see cref="LastCycle"/> for stepping to instructions.
    /// </summary>
    public bool FetchedOpcode =>
        _state.OpcodeTransfer && _state.Activity is BusOperation.Read or BusOperation.InterruptAcknowledge;

    /// <summary>
    ///  Advances one state; <see cref="LastCycle"/> then describes its bus activity.
    /// </summary>
    public void StepCycle()
    {
        _state.CycleCount++;
        if (_state.Signals != _state.PreviousSignals)
        {
            SampleSignals();
            if ((_state.PreviousSignals & HoldPending) != 0 && Hold()) { return; }
        }

        if (_state.Cycle == I8080MachineCycle.None) { Begin(); }
        Tick();
    }

    /// <summary>
    ///  Finishes the current instruction or interrupt response, or runs one at a boundary, within a state limit. A
    ///  processor waiting in <c>HLT</c> returns at once unless an interrupt will end the wait.
    /// </summary>
    /// <param name="maximumCycles">The most states to run.</param>
    /// <returns>
    ///  What reached the boundary (<see cref="StepStop.InstructionRetired"/> or
    ///  <see cref="StepStop.InterruptEntered"/>, which includes the device's or the restart's opcode),
    ///  <see cref="StepStop.Waiting"/>, or <see cref="StepStop.BudgetExhausted"/>; and the states it ran.
    /// </returns>
    /// <exception cref="ArgumentOutOfRangeException">The limit is not positive.</exception>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 64)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = _state.CycleCount;
        // Only the first state after a boundary tells a response from an RST, whose internal cycle looks the same.
        bool first = IsInstructionBoundary;
        bool tookInterrupt = false;
        for (int index = 0; index < maximumCycles; index++)
        {
            // A TRAP, RST 7.5 or RESET edge while halted must latch before deciding whether the CPU still waits.
            if (_state.Halted && _state.Signals != _state.PreviousSignals) { SampleSignals(); }
            if (_state.Halted && IsInstructionBoundary && !InterruptReady())
            {
                return new() { Stop = StepStop.Waiting, Cycles = _state.CycleCount - start };
            }

            StepCycle();
            // A state HOLD takes doesn't move the processor, so it reaches no boundary.
            if (_state.Holding) { continue; }
            if (first)
            {
                tookInterrupt = IsTakingInterrupt;
                first = false;
            }

            if (IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = _state.CycleCount - start
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = _state.CycleCount - start };
    }

    /// <summary>
    ///  Runs exactly the requested states, including halted ones.
    /// </summary>
    /// <param name="cycleBudget">The states to run.</param>
    /// <returns>
    ///  <see cref="StepStop.Waiting"/> if it ends in <c>HLT</c>, otherwise <see cref="StepStop.BudgetExhausted"/>; and
    ///  the states run.
    /// </returns>
    public ProcessorExecutionResult Run(ulong cycleBudget)
    {
        for (ulong index = 0; index < cycleBudget; index++) { StepCycle(); }
        return new()
        {
            Stop = _state.Halted ? StepStop.Waiting : StepStop.BudgetExhausted,
            Cycles = cycleBudget
        };
    }

    private void SampleSignals()
    {
        I8080Signals asserted = _state.Signals & ~_state.PreviousSignals;
        _state.PreviousSignals = _state.Signals;

        // TRAP's edge is latched, but the line must also stay high until it is taken.
        bool edge = (asserted & I8080Signals.Trap) != 0;
        _state.PendingTrap = (_state.Signals & I8080Signals.Trap) != 0 && (_state.PendingTrap || edge);
        _state.PendingRestart75 |= (asserted & I8080Signals.Restart75) != 0;
        if ((asserted & I8080Signals.Reset) != 0) { Reset(); }
        if ((_state.Signals & I8080Signals.Hold) != 0 || _state.HoldLatch || _state.BusReleased)
        {
            _state.PreviousSignals |= HoldPending;
        }
    }

    // One state's HOLD and HLDA. Returns whether HOLD takes the state, so that the processor does nothing in it.
    private bool Hold()
    {
        // HLDA and the stop follow the latch as the last state left it. A write keeps the bus through T3.
        int t = _state.T;
        bool writes = _state.Cycle is I8080MachineCycle.Write or I8080MachineCycle.OutputWrite;
        bool adds = _state is { Cycle: I8080MachineCycle.Internal, Operation: I8080Operation.Delay, Length: 6 };
        _state.BusReleased = _state.HoldLatch && !(writes && t == 2);

        // DAD's six internal states are two machine cycles; the others extend the one before.
        bool begins = _state.Cycle switch
        {
            I8080MachineCycle.None => true,
            I8080MachineCycle.Internal => adds && t is 0 or 3,
            _ => t == 0
        };

        _state.Holding = _state.HoldLatch && begins;

        // T2 and the wait states sample HOLD with READY, and so do the halt states, but not one that an interrupt ends.
        // Once latched it holds until it clears.
        bool samples = _state.Cycle switch
        {
            I8080MachineCycle.None => _state.Halted && !InterruptReady(),
            I8080MachineCycle.Internal => adds && t is 1 or 4,
            _ => t == 1 && (_state.Signals & I8080Signals.Wait) == 0
        };

        _state.HoldLatch = (_state.Signals & I8080Signals.Hold) != 0 && (_state.HoldLatch || samples);
        if (_state.Holding) { _state.Activity = BusOperation.None; }
        return _state.Holding;
    }

    // TRAP is taken at any boundary; the others need interrupts enabled, and not right after EI. The 8085's
    // RST 7.5, 6.5 and 5.5 also need their mask bits clear.
    private bool InterruptReady()
    {
        if (_state.PendingTrap) { return true; }
        ref I8080Registers r = ref _state.Registers;
        if (!r.InterruptEnable || _state.AfterEnable) { return false; }
        if ((_state.Signals & I8080Signals.InterruptRequest) != 0) { return true; }
        return Is8085 && PendingVector() != 0;
    }

    // The highest-priority unmasked RST 7.5, 6.5 or 5.5 vector, or 0.
    private ushort PendingVector()
    {
        byte mask = _state.Registers.InterruptMask;
        if (_state.PendingRestart75 && (mask & 4) == 0) { return 0x003C; }
        if ((_state.Signals & I8080Signals.Restart65) != 0 && (mask & 2) == 0) { return 0x0034; }
        if ((_state.Signals & I8080Signals.Restart55) != 0 && (mask & 1) == 0) { return 0x002C; }
        return 0;
    }

    // Chooses the next machine cycle at a boundary: an interrupt, a halt state, or a fetch.
    private void Begin()
    {
        if (InterruptReady())
        {
            AcceptInterrupt();
            return;
        }

        _state.T = 0;
        if (_state.Halted)
        {
            _state.Status = ProcessorExecutionStatus.Waiting;
            _state.Cycle = I8080MachineCycle.Internal;
            _state.Length = 1;
            return;
        }

        _state.Status = ProcessorExecutionStatus.Running;
        _state.Cycle = I8080MachineCycle.Fetch;
        _state.Operation = I8080Operation.Decode;
        _state.Step = 0;
    }

    private void AcceptInterrupt()
    {
        ref I8080Registers r = ref _state.Registers;
        _state.EndedHalt = _state.Halted;
        _state.Halted = false;
        _state.Status = ProcessorExecutionStatus.Running;
        _state.T = 0;
        if (_state.PendingTrap)
        {
            _state.PendingTrap = false;
            _state.TrapEnable = r.InterruptEnable;
            _state.AfterTrap = true;
            r.InterruptEnable = false;
            StartVectored(0x0024);
            return;
        }

        // TRAP, then RST 7.5, 6.5 and 5.5, then INTR.
        r.InterruptEnable = false;
        ushort vector = Is8085 ? PendingVector() : (ushort)0;
        if (vector != 0)
        {
            if (vector == 0x003C) { _state.PendingRestart75 = false; }
            StartVectored(vector);
            return;
        }

        // INT or INTR: the device's opcode runs, normally an RST.
        _state.Cycle = I8080MachineCycle.Acknowledge;
        _state.Operation = I8080Operation.Decode;
        _state.Step = 0;
    }

    // The 8085's internal restarts: 6 bus-idle states in place of M1, then the restart's two pushes.
    private void StartVectored(ushort vector)
    {
        _state.Word = vector;
        _state.Selector = Always;
        _state.Operation = I8080Operation.Restart;
        _state.Step = 1;
        Internal(6);
    }

    // Choose the work with one dispatch on the machine cycle and T-state.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void Tick()
    {
        const int Fetch = (int)I8080MachineCycle.Fetch << 2;
        const int Acknowledge = (int)I8080MachineCycle.Acknowledge << 2;
        const int Read = (int)I8080MachineCycle.Read << 2;
        const int Write = (int)I8080MachineCycle.Write << 2;
        const int InputRead = (int)I8080MachineCycle.InputRead << 2;
        const int OutputWrite = (int)I8080MachineCycle.OutputWrite << 2;

        // Bus cycles have at most four states. Internal cycles follow every bus cycle in the enum.
        switch (((int)_state.Cycle << 2) + _state.T)
        {
            case Fetch:
            case Acknowledge:
                _state.Bus = _state.Registers.PC;
                LatchStatus();
                _state.Activity = BusOperation.None;
                _state.T++;
                return;
            case Read:
            case Write:
            case InputRead:
            case OutputWrite:
                _state.Bus = _state.Address;
                LatchStatus();
                _state.Activity = BusOperation.None;
                _state.T++;
                return;
            case Fetch + 1:
            case Acknowledge + 1:
            case Read + 1:
            case Write + 1:
            case InputRead + 1:
            case OutputWrite + 1:
                if ((_state.Signals & I8080Signals.Wait) != 0)
                {
                    _state.Activity = StalledActivity;
                    return;
                }

                _state.Activity = BusOperation.None;
                _state.T++;
                return;
            case Fetch + 2:
                _state.OpcodeTransfer = false;
                _state.Value = _bus.Read(_state.Bus);
                _state.Registers.PC++;
                _state.Activity = BusOperation.Read;
                _state.OpcodeTransfer = true;
                _state.Data = _state.Value;
                _state.T++;
                return;
            case Acknowledge + 2:
                _state.Value = _state.InterruptData;
                _state.Activity = BusOperation.InterruptAcknowledge;
                _state.OpcodeTransfer = true;
                _state.Data = _state.Value;
                _state.T++;
                return;
            case Read + 2:
                _state.OpcodeTransfer = false;
                _state.Value = _bus.Read(_state.Bus);
                _state.Activity = BusOperation.Read;
                break;
            case Write + 2:
                _state.OpcodeTransfer = false;
                _bus.Write(_state.Bus, _state.Value);
                _state.Activity = BusOperation.Write;
                break;
            case InputRead + 2:
                _state.OpcodeTransfer = false;
                _state.Value = _bus.In(_state.Bus);
                _state.Activity = BusOperation.IoRead;
                break;
            case OutputWrite + 2:
                _state.OpcodeTransfer = false;
                _bus.Out(_state.Bus, _state.Value);
                _state.Activity = BusOperation.IoWrite;
                break;
            case Fetch + 3:
            case Acknowledge + 3:
                _state.Activity = BusOperation.None;
                EndCycle();
                return;
            default:
                _state.Activity = BusOperation.None;
                if (++_state.T >= _state.Length) { EndCycle(); }
                return;
        }

        _state.Data = _state.Value;
        EndCycle();
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void LatchStatus()
    {
        _state.StatusCycle = _state.Cycle;
        _state.StatusOperation = _state.Operation;
    }

    // The machine cycle's last state: the instruction takes its result and chooses what follows.
    private void EndCycle()
    {
        _state.Cycle = I8080MachineCycle.None;
        _state.T = 0;
        switch (_state.Operation)
        {
            case I8080Operation.None:
                return;
            case I8080Operation.Decode:
                Decode(_state.Value);
                return;
            default:
                Execute();
                return;
        }
    }
}
