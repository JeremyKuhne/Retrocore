// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  A caller-clocked Intel 8088 or 8086 with a caller-owned bus.
/// </summary>
/// <typeparam name="TBus">The bus, which sees each bus cycle's kind, width and segment register.</typeparam>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> performs one clock of both halves of the chip: the bus unit, which runs four-clock
///   bus cycles and fills the instruction queue, and the execution unit, which empties it. An instruction therefore
///   takes the time it takes on the chip, which depends on what the queue holds and what the bus is doing.
///  </para>
///  <para>
///   The bus is called once for each bus cycle, with the byte or word it moves, in the first T3 or Tw that finds READY
///   high. <see cref="I8086Signals.NotReady"/> holds the cycle for as long as it is set, and a bus that
///   knows its wait states beforehand can give their number in its answer instead.
///  </para>
///  <para>
///   <see cref="I8086Signals.Hold"/> takes the bus once no bus cycle runs or is due, except within an instruction with a
///   <c>LOCK</c> prefix, an interrupt acknowledge or a word's two bytes. <see cref="IsHoldAcknowledged"/> follows two
///   clocks later. The execution unit goes on until it needs the bus, which comes back four clocks after HOLD goes low
///   at the soonest. This is the timing of the iAPX 86/88, 186/188 User's Manual (Intel, 1985, 210912-001), figure 1-94
///   and "Latency of HLDA to HOLD", for minimum mode. In maximum mode the pin is RQ/GT, whose pulses this core doesn't have.
///  </para>
///  <para>
///   Intel's 8086 Family User's Manual (9800722-03) gives the instructions, the bus and the queue. What it leaves
///   out, the clocks in which the two units meet and the flags it calls undefined, comes from SingleStepTests' 8088
///   and 8086 captures and documents (MIT; see <c>THIRD-PARTY-NOTICES</c>).
///  </para>
///  <para>
///   Known limit: the undocumented encodings of <c>FE</c> that call or jump through a byte operand (<c>reg</c> 2 to 5)
///   take the operand's other half from the bus lane the 8086 left undriven, which this core doesn't model.
///  </para>
/// </remarks>
public sealed partial class I8086Processor<TBus> where TBus : ISignaledBus<uint, ushort, I8086BusAccess>
{
    // The bits of the flags word the chip has no flag for: 15 to 12 and 1 read as one.
    private const ushort FixedFlags = 0xF002;
    private const I8086Flags AllFlags = I8086Flags.Carry
        | I8086Flags.Parity
        | I8086Flags.Auxiliary
        | I8086Flags.Zero
        | I8086Flags.Sign
        | I8086Flags.Trap
        | I8086Flags.InterruptEnable
        | I8086Flags.Direction
        | I8086Flags.Overflow;

    private readonly bool _wide;
    private readonly int _queueCapacity;
    private readonly int _fetchRoom;
    private TBus _bus;
    private I8086ExecutionState _state;

    /// <summary>
    ///  Initializes a processor as RESET leaves it, about to fetch from $FFFF0.
    /// </summary>
    /// <param name="model">Whether to be an 8088 or an 8086.</param>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    public I8086Processor(I8086Model model, TBus bus)
    {
        ArgumentNullException.ThrowIfNull(bus);
        if (model is not (I8086Model.I8088 or I8086Model.I8086))
        {
            throw new ArgumentOutOfRangeException(nameof(model));
        }

        Model = model;
        _wide = model == I8086Model.I8086;
        _queueCapacity = _wide ? 6 : 4;
        _fetchRoom = _wide ? 2 : 1;
        _bus = bus;
        ResetState();
    }

    /// <summary>
    ///  Gets whether this is an 8088 or an 8086.
    /// </summary>
    public I8086Model Model { get; }

    /// <summary>
    ///  Gets a read-only reference to the live bus.
    /// </summary>
    public ref readonly TBus Bus => ref _bus;

    /// <summary>
    ///  Gets the elapsed clocks.
    /// </summary>
    public ulong ClockCount => _state.ClockCount;

    /// <summary>
    ///  Gets whether an instruction, or a hardware interrupt, has been chosen and none of it has run. The chip takes
    ///  the next opcode from the queue in the last clock of the instruction before it, so its first byte has left the
    ///  queue. After RESET, or once new registers move the program, it is also so until the next clock
    ///  that RESET doesn't hold.
    /// </summary>
    public bool IsInstructionBoundary => _state.AtBoundary;

    /// <summary>
    ///  Gets whether a hardware interrupt is being taken, or the trap after an instruction.
    /// </summary>
    public bool IsTakingInterrupt => _state.HardwareInterrupt;

    /// <summary>
    ///  Gets whether the processor has halted.
    /// </summary>
    public bool IsHalted => _state.Phase == I8086Phase.Halted;

    /// <summary>
    ///  Gets whether HLDA is high: the processor has given up the bus to who asserts <see cref="I8086Signals.Hold"/>.
    /// </summary>
    public bool IsHoldAcknowledged => _state.HoldAcknowledged;

    /// <summary>
    ///  Gets whether the processor is waiting for its inputs: held by RESET, or halted with nothing there to wake it.
    /// </summary>
    public bool IsWaiting =>
        (_state.SampledSignals & I8086Signals.Reset) != 0 || (IsHalted && !IsWaking);

    /// <summary>
    ///  Gets whether the first instruction after RESET, or after a move to another address, is still to be fetched. The
    ///  boundary that taking it makes is no instruction's end.
    /// </summary>
    public bool IsStarting => _state.IsStarting;

    /// <summary>
    ///  Gets whether LOCK is asserted: in an instruction with the prefix, and between an interrupt's two acknowledges.
    /// </summary>
    public bool IsLocked => _state.LockLine;

    /// <summary>
    ///  Gets or sets the registers at an instruction boundary. Setting CS or IP to another address empties the
    ///  instruction queue and fetches from there; setting the others leaves the queue alone. An interrupt that is
    ///  pending, or being taken, stays so.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Read between boundaries, the registers show partial state, and IP is where the execution unit has got to in
    ///   the instruction.
    ///  </para>
    /// </remarks>
    /// <exception cref="InvalidOperationException">
    ///  Thrown when they are set while execution is not at an instruction boundary.
    /// </exception>
    public I8086Registers Registers
    {
        get => new()
        {
            AX = _state.Registers[AX],
            CX = _state.Registers[CX],
            DX = _state.Registers[DX],
            BX = _state.Registers[BX],
            SP = _state.Registers[SP],
            BP = _state.Registers[BP],
            SI = _state.Registers[SI],
            DI = _state.Registers[DI],
            ES = _state.Segments[ES],
            CS = _state.Segments[CS],
            SS = _state.Segments[SS],
            DS = _state.Segments[DS],
            IP = _state.AtBoundary ? _state.InstructionStart : _state.InstructionPointer,
            Flags = _state.Flags
        };
        set
        {
            if (!IsInstructionBoundary)
            {
                throw new InvalidOperationException("Registers can only be replaced at an instruction boundary.");
            }

            bool moves = value.CS != _state.Segments[CS] || value.IP != _state.InstructionStart;
            SetRegisters(value);
            if (IsTakingInterrupt)
            {
                // The interrupt will push the new address, and flush the queue.
                _state.InstructionPointer = value.IP;
                _state.InstructionStart = value.IP;

                // The new flags are the ones it pushes, so they say whether a trap follows, unless this is the trap.
                bool trapping = _state.Phase == I8086Phase.Interrupt && _state.TemporaryA == TrapType;
                _state.PendingTrap = !trapping && (_state.Flags & I8086Flags.Trap) != 0;
            }
            else if (moves)
            {
                MoveTo(value.IP);
            }
            else if (_state.Phase == I8086Phase.Decode)
            {
                // The instruction whose opcode has been taken is trapped by the new flags.
                _state.PendingTrap = (_state.Flags & I8086Flags.Trap) != 0;
            }
        }
    }

    /// <summary>
    ///  Gets or sets the input lines, which the next clock samples.
    /// </summary>
    public I8086Signals Signals
    {
        get => _state.Signals;
        set
        {
            const I8086Signals Valid = I8086Signals.InterruptRequest
                | I8086Signals.NonMaskableInterrupt
                | I8086Signals.NotReady
                | I8086Signals.Busy
                | I8086Signals.Reset
                | I8086Signals.Hold;

            _state.Signals = (value & ~Valid) == 0 ? value : throw new ArgumentOutOfRangeException(nameof(value));
        }
    }

    /// <summary>
    ///  Gets the state of the bus in the last clock.
    /// </summary>
    public I8086BusState BusState => _state.BusState;

    /// <summary>
    ///  Gets whether the last clock was the bus cycle's last T3 or Tw, by whose end its data has moved.
    /// </summary>
    public bool IsLastDataClock =>
        _state.IsLastDataClock && _state.BusState is (I8086BusState.T3 or I8086BusState.Wait);

    /// <summary>
    ///  Gets what the bus cycle in progress is for, or <see cref="I8086BusCycle.None"/> when the bus is idle.
    /// </summary>
    public I8086BusCycle BusCycle => _state.BusState == I8086BusState.Idle ? I8086BusCycle.None : _state.Cycle;

    /// <summary>
    ///  Gets the physical address, or the port, of the last bus cycle.
    /// </summary>
    public uint BusAddress => _state.Address;

    /// <summary>
    ///  Gets the data of the last bus cycle. A write drives its own from T2.
    /// </summary>
    public ushort BusData => _state.BusData;

    /// <summary>
    ///  Gets what the last clock did with the instruction queue. QS1 and QS0 report it in the clock after.
    /// </summary>
    public I8086QueueOperation QueueOperation => _state.QueueOperation;

    /// <summary>
    ///  Gets the byte the last clock took from the queue, when it took one.
    /// </summary>
    public byte QueueByte => _state.QueueByte;

    /// <summary>
    ///  Gets the bytes in the instruction queue.
    /// </summary>
    public int QueueLength => _state.QueueCount;

    /// <summary>
    ///  Puts the processor in the state RESET leaves it in, apart from the clock count and the input lines.
    /// </summary>
    public void Reset() => ResetState();

    /// <summary>
    ///  Captures the processor's state, any instruction and bus cycle in progress included. A struct bus's own state
    ///  is not in it.
    /// </summary>
    /// <returns>The state.</returns>
    public I8086Snapshot CaptureState() => new(Model, _state);

    /// <summary>
    ///  Restores a captured state.
    /// </summary>
    /// <param name="snapshot">The state.</param>
    /// <exception cref="ArgumentException">
    ///  Thrown when the snapshot was not captured, or was captured from the other model.
    /// </exception>
    public void RestoreState(I8086Snapshot snapshot) =>
        _state = snapshot.IsInitialized && snapshot.Model == Model
            ? snapshot.State
            : throw new ArgumentException("A snapshot captured from the same model is required.", nameof(snapshot));

    /// <summary>
    ///  Replaces a struct bus's state.
    /// </summary>
    /// <param name="bus">The bus.</param>
    /// <exception cref="InvalidOperationException">Thrown when the bus is a class.</exception>
    public void RestoreBus(TBus bus)
    {
        if (!typeof(TBus).IsValueType)
        {
            throw new InvalidOperationException("Only a struct bus's state can be replaced; a class bus holds its own.");
        }

        _bus = bus;
    }

    /// <summary>
    ///  Performs one clock.
    /// </summary>
    public void StepCycle()
    {
        _state.ClockCount++;
        _state.QueueOperation = I8086QueueOperation.None;
        _state.RequestIsNew = false;
        _state.LockLine = _state.Locked;
        SampleSignals();
        if ((_state.SampledSignals & I8086Signals.Reset) != 0)
        {
            _state.LeavingReset = true;
            return;
        }

        if (_state.HoldDelay != 0 && --_state.HoldDelay == 0) { _state.HoldAcknowledged = _state.Held; }
        if (_state.HoldRecovery != 0) { _state.HoldRecovery--; }
        if (_state.LeavingReset) { LeaveReset(); }
        AdvanceBus();
        RunExecution();
        ScheduleBus();
    }

    /// <summary>
    ///  Runs to the next instruction boundary, or until the processor waits for its inputs: halted, or held by RESET.
    /// </summary>
    /// <param name="maximumCycles">
    ///  The most clocks to run. A long division or a repeated string instruction takes many.
    /// </param>
    /// <returns>Why it stopped, and the clocks it ran.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 1024)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = _state.ClockCount;

        // After RESET or a move the instruction is still to be fetched, and taking it is no instruction's end.
        bool fetching = _state.IsStarting;
        bool tookInterrupt = _state.HardwareInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            if (IsWaiting) { return new() { Stop = StepStop.Waiting, Cycles = _state.ClockCount - start }; }
            if (_state.AtBoundary)
            {
                if (!fetching)
                {
                    return new()
                    {
                        Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                        Cycles = _state.ClockCount - start
                    };
                }

                fetching = false;
            }

            tookInterrupt |= _state.HardwareInterrupt;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = _state.ClockCount - start };
    }

    /// <summary>
    ///  Runs a number of clocks.
    /// </summary>
    /// <param name="cycleBudget">The clocks.</param>
    /// <returns>Whether the processor ended waiting, and the clocks it ran.</returns>
    public ProcessorExecutionResult Run(ulong cycleBudget)
    {
        for (ulong index = 0; index < cycleBudget; index++) { StepCycle(); }
        return new() { Stop = IsWaiting ? StepStop.Waiting : StepStop.BudgetExhausted, Cycles = cycleBudget };
    }

    /// <summary>
    ///  Sets the registers and the instruction queue as they stand mid-stream, with the bus idle, for tests that start
    ///  from a captured state.
    /// </summary>
    /// <param name="registers">The registers. IP is the first queued byte's offset.</param>
    /// <param name="queue">The queued bytes.</param>
    internal void LoadState(I8086Registers registers, ReadOnlySpan<byte> queue)
    {
        SetRegisters(registers);
        BeginAt(registers.IP);
        foreach (byte value in queue)
        {
            _state.Queue |= (ulong)value << (8 * _state.QueueCount++);
            _state.FetchPointer++;
        }

        if (queue.Length != 0)
        {
            _state.NextCycle = I8086BusCycle.None;
            _state.NextDelay = 0;
        }
    }

    private void SetRegisters(I8086Registers value)
    {
        _state.Registers[AX] = value.AX;
        _state.Registers[CX] = value.CX;
        _state.Registers[DX] = value.DX;
        _state.Registers[BX] = value.BX;
        _state.Registers[SP] = value.SP;
        _state.Registers[BP] = value.BP;
        _state.Registers[SI] = value.SI;
        _state.Registers[DI] = value.DI;
        _state.Segments[ES] = value.ES;
        _state.Segments[CS] = value.CS;
        _state.Segments[SS] = value.SS;
        _state.Segments[DS] = value.DS;
        _state.Flags = value.Flags & AllFlags;
    }

    // RESET clears the flags, IP, DS, SS and ES, and sets CS to $FFFF (8086 Family User's Manual, table 2-4). The other
    // registers keep what they held.
    private void ResetState()
    {
        _state.Segments[ES] = 0;
        _state.Segments[CS] = 0xFFFF;
        _state.Segments[SS] = 0;
        _state.Segments[DS] = 0;
        _state.Flags = I8086Flags.None;
        _state.Held = false;
        _state.HoldAcknowledged = false;
        _state.HoldDelay = 0;
        _state.HoldRecovery = 0;
        _state.LeavingReset = true;
        BeginAt(0);
    }

    // A HOLD that is there as soon as RESET ends has the bus before the first fetch.
    private void LeaveReset()
    {
        _state.LeavingReset = false;
        if ((_state.SampledSignals & I8086Signals.Hold) == 0) { return; }
        _state.Held = true;
        _state.HoldDelay = 2;
    }

    // Starts at another address between instructions, with what decides the next interrupt as it was. When the chip had
    // already passed interrupts over for an instruction, the one at the new address takes its place.
    private void MoveTo(ushort offset)
    {
        bool risingNmi = _state.RisingNmi;
        bool pendingNmi = _state.PendingNmi;
        bool delayed = _state.InterruptsDelayed;
        bool inhibited = _state.InhibitInterrupts || _state.Phase == I8086Phase.Decode;
        BeginAt(offset);
        _state.RisingNmi = risingNmi;
        _state.PendingNmi = pendingNmi;
        _state.InterruptsDelayed = delayed;
        _state.InhibitInterrupts = inhibited;
    }

    // Abandons whatever was in progress and starts fetching at an offset in the code segment.
    private void BeginAt(ushort offset)
    {
        _state.InstructionPointer = offset;
        _state.InstructionStart = offset;
        _state.FetchPointer = offset;
        _state.Queue = 0;
        _state.QueueCount = 0;
        _state.BusState = I8086BusState.Idle;
        _state.IdleClocks = 2;
        _state.WaitClocks = 0;
        _state.NextCycle = I8086BusCycle.Fetch;

        _state.NextDelay = Math.Max((byte)1, _state.HoldRecovery);
        _state.FetchSegment = _state.Segments[CS];
        _state.Suspended = false;
        _state.Request = I8086BusCycle.None;
        _state.RequestSecondByte = false;
        _state.WaitingForBus = false;
        _state.Phase = I8086Phase.FirstByte;
        _state.Delay = 0;
        _state.Step = 0;
        _state.RisingNmi = false;
        _state.PendingNmi = false;
        _state.PendingTrap = false;
        _state.InterruptsDelayed = false;
        _state.InhibitInterrupts = false;
        _state.HardwareInterrupt = false;
        _state.LockLine = false;
        _state.AfterPrefix = false;
        ClearPrefixes();
        _state.IsStarting = true;
        _state.AtBoundary = true;
    }
}
