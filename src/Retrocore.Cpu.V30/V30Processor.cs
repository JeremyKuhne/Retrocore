// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  A caller-clocked NEC V30 (uPD70116) with a caller-owned bus.
/// </summary>
/// <typeparam name="TBus">The bus, which sees each bus cycle's kind, width and segment register.</typeparam>
/// <remarks>
///  <para>
///   The V30 has the 8086's pins and runs its instructions, those of the 80186 and some of its own, in fewer clocks.
///   Its mode flag, <see cref="V30Flags.Native"/>, turns it into an 8080: <c>BRKEM</c> clears it and <c>RETEM</c>
///   sets it. The names here are the 8086's. NEC's documents call AX AW, BX BW, CX CW, DX DW, SI IX, DI IY, CS PS and
///   DS DS0, among others.
///  </para>
///  <para>
///   Each <see cref="StepCycle"/> performs one clock of both halves of the chip: the bus unit, which runs four-clock
///   bus cycles and fills the instruction queue, and the execution unit, which empties it. An instruction therefore
///   takes the time it takes on the chip, which depends on what the queue holds and what the bus is doing. Each step
///   of an instruction's routine takes a clock, as each line of the chip's microcode does.
///  </para>
///  <para>
///   The bus is called once for each bus cycle, with the byte or word it moves, in the first T3 or Tw that finds READY
///   high. <see cref="I8086Signals.NotReady"/> holds the cycle for as long as it is set, and a bus that
///   knows its wait states beforehand can give their number in its answer instead.
///  </para>
///  <para>
///   NEC's V20/V30 User's Manual (October 1986), data sheet and instruction manual (U11301E) give the instructions, the
///   8080 mode and the bus. What they leave out comes from SingleStepTests' V30 captures and documents, from the
///   listing of the chip's microcode in dbalsom's x86_microcode and, for how the bus unit chooses between prefetches
///   and requests and when an interrupt is taken, from XTCE-Blue (see <c>THIRD-PARTY-NOTICES</c>).
///  </para>
///  <para>
///   Known limits: no capture covers the 8080 mode, whose clocks follow the listing alone. HLDRQ is the 8086's HOLD,
///   except that it also goes before a bus cycle that is due and has not begun, unless it has only just given the bus
///   back. The opcodes NEC leaves undefined after <c>0F</c>, and in 8080 mode, do nothing. SingleStepTests' documents
///   have the chip run on into the routine of a later opcode, which takes some of them two or three bytes.
///   POP and LEA with a register as their operand leave out what the captures show of the chip's insides.
///  </para>
/// </remarks>
public sealed partial class V30Processor<TBus> where TBus : ISignaledBus<uint, ushort, I8086BusAccess>
{
    // The bits of the flags word the chip has no flag for: 14 to 12 and 1 read as one.
    private const ushort FixedFlags = 0x7002;
    private const I8086Flags AllFlags = I8086Flags.Carry
        | I8086Flags.Parity
        | I8086Flags.Auxiliary
        | I8086Flags.Zero
        | I8086Flags.Sign
        | I8086Flags.Trap
        | I8086Flags.InterruptEnable
        | I8086Flags.Direction
        | I8086Flags.Overflow
        | V30Flags.Native;

    private TBus _bus;
    private V30ExecutionState _state;

    /// <summary>
    ///  Initializes a processor as RESET leaves it, about to fetch from $FFFF0.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    public V30Processor(TBus bus)
    {
        ArgumentNullException.ThrowIfNull(bus);
        _bus = bus;
        ResetState();
    }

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
    ///  that RESET doesn't hold. A halted processor is at none, and an interrupt that ends HLT has none before it.
    /// </summary>
    public bool IsInstructionBoundary => _state.AtBoundary;

    /// <summary>
    ///  Gets whether the next instruction is still to be fetched, after RESET or a move of the program. When it has
    ///  come there is another boundary, before it runs.
    /// </summary>
    public bool IsStarting => _state.IsStarting;

    /// <summary>
    ///  Gets whether a hardware interrupt is being taken, or the trap after an instruction.
    /// </summary>
    public bool IsTakingInterrupt => _state.HardwareInterrupt;

    /// <summary>
    ///  Gets whether the processor has halted.
    /// </summary>
    public bool IsHalted => _state.Halted;

    /// <summary>
    ///  Gets whether the processor runs its own instructions rather than the 8080's.
    /// </summary>
    public bool IsNative => HasFlag(V30Flags.Native);

    /// <summary>
    ///  Gets whether HLDAK is high: the processor has given up the bus to who asserts <see cref="I8086Signals.Hold"/>.
    /// </summary>
    public bool IsHoldAcknowledged => _state.HoldAcknowledged;

    /// <summary>
    ///  Gets whether the processor is waiting for its inputs: held by RESET, or halted with nothing there to wake it.
    /// </summary>
    public bool IsWaiting =>
        (_state.SampledSignals & I8086Signals.Reset) != 0 || (IsHalted && !IsWaking);

    /// <summary>
    ///  Gets whether LOCK is asserted: in an instruction with the prefix, and between an interrupt's two acknowledges.
    /// </summary>
    public bool IsLocked => _state.LockLine;

    /// <summary>
    ///  Gets or sets the registers at an instruction boundary. Setting CS or IP to another address empties the
    ///  instruction queue and fetches from there, and so does changing <see cref="V30Flags.Native"/>; setting the others
    ///  leaves the queue alone. An interrupt that is pending, or being taken, stays so, and one being taken returns to
    ///  the new address.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Read between boundaries, the registers show partial state, and IP is where the execution unit has got to in
    ///   the instruction.
    ///  </para>
    ///  <para>
    ///   Clearing <see cref="V30Flags.Native"/> starts the 8080 mode as <c>BRKEM</c> does, and setting it ends the mode as
    ///   <c>RETEM</c> does, but neither moves anything on the stack.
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
            Flags = _state.HasNewFlags ? _state.NewFlags : _state.Flags
        };
        set
        {
            if (!IsInstructionBoundary)
            {
                throw new InvalidOperationException("Registers can only be replaced at an instruction boundary.");
            }

            bool moves = value.CS != _state.Segments[CS] || value.IP != _state.InstructionStart;
            I8086Flags changes = (value.Flags ^ Registers.Flags) & (I8086Flags.Trap | V30Flags.Native);
            SetRegisters(value);
            bool traps = IsNative && HasFlag(I8086Flags.Trap);
            if (IsTakingInterrupt)
            {
                // The interrupt will push the new address, and flush the queue.
                _state.InstructionPointer = value.IP;
                _state.InstructionStart = value.IP;

                // The new flags are the ones it pushes, so they say whether a trap follows, unless this is the trap.
                if (changes != 0) { _state.InstructionTrap = traps && _state.Routine != V30Routine.Trap; }
            }
            else if (moves || (_state.InInstruction && _state.IsNative != IsNative))
            {
                // Another mode reads the opcode another way.
                MoveTo(value.IP);
            }
            else if (_state.InInstruction && changes != 0)
            {
                // The instruction whose opcode has been taken is trapped by the new flags.
                _state.InstructionTrap = traps;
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
    public I8086BusState BusState =>
        _state.HaltState != I8086BusState.Idle ? _state.HaltState : _state.BusState;

    /// <summary>
    ///  Gets whether the last clock was the bus cycle's last T3 or Tw, by whose end its data has moved.
    /// </summary>
    public bool IsLastDataClock => IsLastDataTime;

    /// <summary>
    ///  Gets what the bus cycle in progress is for, or <see cref="I8086BusCycle.None"/> when the bus is idle.
    /// </summary>
    public I8086BusCycle BusCycle =>
        _state.HaltState != I8086BusState.Idle
            ? I8086BusCycle.Halt
            : _state.BusState == I8086BusState.Idle ? I8086BusCycle.None : _state.Cycle;

    /// <summary>
    ///  Gets the physical address, or the port, of the last bus cycle.
    /// </summary>
    public uint BusAddress => _state.Address;

    /// <summary>
    ///  Gets the data of the last bus cycle. A write drives its own from T2.
    /// </summary>
    public ushort BusData => _state.BusData;

    /// <summary>
    ///  Gets what QS1 and QS0 report of the instruction queue in the last clock. The decoder's reads show in the clock that
    ///  makes them, and a routine's a clock later.
    /// </summary>
    public I8086QueueOperation QueueOperation => _state.QueueOperation;

    /// <summary>
    ///  Gets the byte that <see cref="QueueOperation"/> reports as taken.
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
    public V30Snapshot CaptureState() => new(_state);

    /// <summary>
    ///  Restores a captured state.
    /// </summary>
    /// <param name="snapshot">The state.</param>
    /// <exception cref="ArgumentException">Thrown when the snapshot was not captured.</exception>
    public void RestoreState(V30Snapshot snapshot) =>
        _state = snapshot.IsInitialized
            ? snapshot.State
            : throw new ArgumentException("A captured snapshot is required.", nameof(snapshot));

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
        if (_state.HasOpcode) { DecodeOpcode(); }
        _state.ClockCount++;
        _state.QueueOperation = _state.NextQueueOperation;
        _state.QueueByte = _state.NextQueueByte;
        _state.NextQueueOperation = I8086QueueOperation.None;
        _state.DecodeFlags = _state.Flags;
        if (_state.HasNewFlags)
        {
            _state.Flags = _state.NewFlags;
            _state.HasNewFlags = false;
        }

        SampleSignals();
        if ((_state.SampledSignals & I8086Signals.Reset) != 0)
        {
            _state.LeavingReset = true;
            return;
        }

        if (_state.HoldDelay != 0 && --_state.HoldDelay == 0) { _state.HoldAcknowledged = _state.Held; }
        if (_state.HoldRecovery != 0) { _state.HoldRecovery--; }
        if (_state.LeavingReset) { LeaveReset(); }

        // LOCK follows its prefix by a clock, and lasts until the next instruction's first byte.
        _state.LockHeld = (_state.LockHeld || (_state.Locked && _state.Phase == V30Phase.Prefix)) && !IsInterruptChosen;
        if (_state.HaltFetches != 0 && --_state.HaltFetches == 0) { _state.Suspended = true; }
        bool waits = TryBeginInterrupt();
        if (_state.ArrivalDelay != 0 && --_state.ArrivalDelay == 0) { EndArrival(); }
        AdvanceBus();
        if (_state.LatchRead) { LatchRead(); }
        AdvanceFlush();
        if (_state.Halted)
        {
            _state.AtBoundary = false;
        }
        else if (!waits)
        {
            RunExecution();
        }

        _state.LockLine = _state.LockHeld || _state.InterruptLocked;
        if (!_state.HasRequest) { _state.WriteAccepted = false; }
        _state.EarlierNmi = _state.SampledNmi;
        _state.SampledNmi = _state.PendingNmi;
        _state.SampledIntr = HasIntr;
        if (IsInterruptNext) { BeginInterrupt(_state.Boundary); }
    }

    /// <summary>
    ///  Runs to the next instruction boundary, or until the processor waits for its inputs: halted, or held by RESET.
    /// </summary>
    /// <param name="maximumCycles">
    ///  The most clocks to run. A repeated string instruction or a long decimal one takes many.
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

        if (queue.Length != 0) { _state.FetchDelay = 2; }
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

        // Flags that stay as they are keep the clock in which the last instruction's come into force.
        I8086Flags flags = value.Flags & AllFlags;
        I8086Flags changes = flags ^ (_state.HasNewFlags ? _state.NewFlags : _state.Flags);
        if (changes == 0) { return; }
        _state.Flags = flags;
        _state.HasNewFlags = false;
        if ((changes & V30Flags.Native) != 0) { _state.ModeWritable = !IsNative; }
    }

    // RESET clears the flags but for MD, IP, DS, SS and ES, and sets CS to $FFFF (V20/V30 User's Manual, "RESET"). The other
    // registers keep what they held.
    private void ResetState()
    {
        _state.Segments[ES] = 0;
        _state.Segments[CS] = 0xFFFF;
        _state.Segments[SS] = 0;
        _state.Segments[DS] = 0;
        _state.Flags = V30Flags.Native;
        _state.HasNewFlags = false;
        _state.ModeWritable = false;
        _state.Held = false;
        _state.HoldAcknowledged = false;
        _state.HoldDelay = 0;
        _state.HoldRecovery = 0;
        _state.HoldYields = false;
        _state.LeavingReset = true;
        BeginAt(0);
    }

    // A HLDRQ that is there as soon as RESET ends has the bus before the first fetch.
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
        bool pendingNmi = _state.PendingNmi;
        bool sampledNmi = _state.SampledNmi;
        bool inhibited = _state.InhibitInterrupts || _state.InInstruction;
        bool allowed = _state.BoundaryAllowsIntr;
        BeginAt(offset);
        _state.PendingNmi = pendingNmi;
        _state.SampledNmi = sampledNmi;
        _state.InhibitInterrupts = inhibited;
        _state.BoundaryAllowsIntr = allowed;
    }

    // Abandons whatever was in progress and starts fetching at an offset in the code segment.
    private void BeginAt(ushort offset)
    {
        _state.InstructionPointer = offset;
        _state.InstructionStart = offset;
        _state.FetchPointer = offset;
        _state.Queue = 0;
        _state.QueueCount = 0;
        _state.ArrivingBytes = 0;
        _state.ArrivalDelay = 0;
        _state.FetchDelay = 0;
        _state.SuspendDelay = 0;
        _state.Suspended = false;
        _state.FlushWait = V30FlushWait.None;
        _state.FlushOverlapsInterrupt = false;
        _state.SuspendAfterFlush = false;
        _state.PointerClock = 0;
        _state.CodeSegmentClock = 0;
        _state.EarlierCodeSegment = _state.Segments[CS];
        _state.CodeSegmentFromOperand = false;
        _state.BusState = I8086BusState.Idle;
        _state.Cycle = I8086BusCycle.None;
        _state.IdleClocks = 2;
        _state.WaitClocks = 0;
        _state.HasRequest = false;
        _state.RequestDelay = 0;
        _state.SecondByte = false;
        _state.WriteAccepted = false;
        _state.HasQueuedRequest = false;
        _state.QueuedDelay = 0;
        _state.Halted = false;
        _state.HaltState = I8086BusState.Idle;
        _state.HaltAnnouncement = 0;
        _state.HaltFetches = 0;
        _state.PendingNmi = false;
        _state.SampledNmi = false;
        _state.EarlierNmi = false;
        _state.SampledIntr = false;
        _state.InstructionTrap = false;
        _state.PendingTrap = false;
        _state.InhibitInterrupts = false;
        _state.BoundaryAllowsIntr = true;
        _state.HasBoundary = false;
        _state.HardwareInterrupt = false;
        _state.InterruptLocked = false;
        _state.LockHeld = false;
        _state.LockLine = false;
        _state.NextQueueOperation = I8086QueueOperation.None;
        ClearInstruction();
        _state.IsStarting = true;
        _state.AtBoundary = true;
    }
}
