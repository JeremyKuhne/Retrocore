// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

/// <summary>
///  The processor of a caller-clocked Intel 80186 with a caller-owned bus.
/// </summary>
/// <typeparam name="TBus">The bus, which sees each bus cycle's kind, width and segment register.</typeparam>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> performs one clock of both halves of the chip: the bus unit, which runs four-clock
///   bus cycles and fills the queue of six bytes, and the execution unit, which takes the instructions from it. The bus
///   is called once for each bus cycle, in the first T3 or Tw that finds READY high.
///  </para>
///  <para>
///   The chip also has timers, DMA channels, an interrupt controller, chip selects and a wait state generator. They are
///   not here: a machine has them behind its bus, at the addresses its relocation register gives. It drives
///   <see cref="Signals"/> as their interrupts and bus requests need, and sets <see cref="HasInternalVectors"/> and
///   <see cref="TrapsEscape"/> as their registers say.
///  </para>
///  <para>
///   The instructions, the bus and HOLD follow Intel's iAPX 86/88, 186/188 User's Manual (1985, 210912-001),
///   80186/80188 Hardware Reference Manual (1990, 270788-001) and 80C186XL User's Manual (1995, 272164-003).
///  </para>
///  <para>
///   Known limits: an instruction takes the clocks of the manual's table 2-9, and those it waits for the queue, for the
///   bus and for wait states on top. Where in those clocks its bus cycles come is a guess, made so that they fit,
///   except for interrupts, whose places the manuals give. Intel says that memory operands can cost a clock or two
///   more, which the core leaves out. Where the table gives a range and doesn't say what decides, the core takes the
///   most, and <c>IMUL</c> by an immediate, which has no clocks for memory there, takes 6 more for it as the other
///   multiplications do. No tests recorded from a real 80186 were found to check any of this against.
///  </para>
///  <para>
///   The flags Intel calls undefined after an instruction stay as they were, except that OF follows a shift by more
///   than one as it does a shift by one. What Intel doesn't define, and doesn't list as taking interrupt 6, is an
///   assumption. <c>MOV</c> to CS takes interrupt 6, and so do <c>LEA</c>, <c>LDS</c>, <c>LES</c> and the far
///   <c>CALL</c> and <c>JMP</c> when they name a register, all as on the 80286. A shift with a reg field of 6 is
///   <c>SHL</c>, and FE with one of 2 to 6 does what FF does. The rest do what they do on the 8086.
///  </para>
/// </remarks>
public sealed partial class I80186Processor<TBus> where TBus : ISignaledBus<uint, ushort, I8086BusAccess>
{
    private const int AX = 0;
    private const int CX = 1;
    private const int DX = 2;
    private const int BX = 3;
    private const int SP = 4;
    private const int BP = 5;
    private const int SI = 6;
    private const int DI = 7;

    private const int ES = 0;
    private const int CS = 1;
    private const int SS = 2;
    private const int DS = 3;

    private const uint AddressMask = 0xF_FFFF;
    private const int QueueCapacity = 6;

    // A bus cycle without wait states.
    private const int BusClocks = 4;

    // Each prefix but a string instruction's REP takes two clocks beside those of its instruction (table 2-9).
    private const int PrefixClocks = 2;

    // The first fetch's T1 is six and a half clocks after RES goes high (210912-001, "Reset").
    private const int ResetClocks = 6;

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

    private TBus _bus;
    private I80186ExecutionState _state;

    /// <summary>
    ///  Initializes a processor as RESET leaves it, about to fetch from $FFFF0.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    public I80186Processor(TBus bus)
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
    ///  Gets the elapsed clocks. One is a clock of the processor, half the frequency of the crystal.
    /// </summary>
    public ulong ClockCount => _state.ClockCount;

    /// <summary>
    ///  Gets whether the last instruction has ended and the next, or a hardware interrupt, has not begun. It stays so
    ///  while the queue is empty.
    /// </summary>
    public bool IsInstructionBoundary =>
        _state.Operation == I80186Operation.None && IsResumeDue;

    private bool IsResumeDue => _state.ClockCount + 1 >= _state.ResumeClock;

    /// <summary>
    ///  Gets whether the next clock begins an instruction or a hardware interrupt.
    /// </summary>
    public bool IsInstructionNext =>
        IsResumeDue
            && (_state.Source != I80186InterruptSource.None
                ? _state.Operation is I80186Operation.None or I80186Operation.Halted
                : _state.Operation == I80186Operation.None && _state.QueueCount != 0);

    /// <summary>
    ///  Gets whether a hardware interrupt has been chosen or is being taken, or the trap after an instruction.
    /// </summary>
    public bool IsTakingInterrupt => _state.Source != I80186InterruptSource.None;

    /// <summary>
    ///  Gets whether the processor has halted.
    /// </summary>
    public bool IsHalted => _state.Operation == I80186Operation.Halted;

    /// <summary>
    ///  Gets whether HLDA is high: the processor has given up the bus to who asserts <see cref="I8086Signals.Hold"/>.
    /// </summary>
    public bool IsHoldAcknowledged => _state.Held;

    /// <summary>
    ///  Gets whether the processor is waiting for its inputs: held by RESET, or halted with nothing there to wake it.
    ///  An interrupt that waits for HOLD to end is something that will.
    /// </summary>
    public bool IsWaiting =>
        (_state.SampledSignals & I8086Signals.Reset) != 0
            || (IsHalted
                && IsResumeDue
                && _state.Source == I80186InterruptSource.None
                && PendingInterrupt(isHeld: false) == I80186InterruptSource.None);

    /// <summary>
    ///  Gets whether LOCK is asserted: from the first bus cycle an instruction with the prefix asks for until the
    ///  instruction ends, at least to its last data clock, and from the first of an interrupt's acknowledge cycles to
    ///  the second's last data clock. HLT with the prefix keeps it until an interrupt.
    /// </summary>
    public bool IsLocked =>
        _state.Locked
            || (IsLastDataClock && _state.Cycle != I8086BusCycle.Fetch && _state.Access.IsLocked);

    /// <summary>
    ///  Gets or sets whether the coprocessor's instructions, <c>D8</c> to <c>DF</c>, take interrupt 7. It is the
    ///  relocation register's ET bit, which a machine keeps, and which RESET clears there. It counts when the
    ///  instruction's last byte is taken.
    /// </summary>
    public bool TrapsEscape
    {
        get => _state.TrapsEscape;
        set => _state.TrapsEscape = value;
    }

    /// <summary>
    ///  Gets or sets whether the interrupt controller on the chip gives the types of maskable interrupts, as it
    ///  does in master mode for all but the pins it cascades. No bus cycle runs then: the bus is read once for
    ///  <see cref="I8086BusCycle.InterruptAcknowledge"/>, in the interrupt's first clock, and gives the type at once.
    ///  Otherwise there are two bus cycles, and the second one's data is the type. It counts when the interrupt begins.
    /// </summary>
    public bool HasInternalVectors
    {
        get => _state.HasInternalVectors;
        set => _state.HasInternalVectors = value;
    }

    /// <summary>
    ///  Gets or sets the registers at an instruction boundary. Setting CS or IP to another address empties the
    ///  instruction queue and fetches from there; setting the others leaves the queue alone. An interrupt that has been
    ///  chosen is still taken, and returns to the new address.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Read between boundaries, the registers show partial state.
    ///  </para>
    /// </remarks>
    /// <exception cref="InvalidOperationException">
    ///  Thrown when they are set while execution is not at an instruction boundary.
    /// </exception>
    public I8086Registers Registers
    {
        get => new()
        {
            AX = _state.Registers.Words[AX],
            CX = _state.Registers.Words[CX],
            DX = _state.Registers.Words[DX],
            BX = _state.Registers.Words[BX],
            SP = _state.Registers.Words[SP],
            BP = _state.Registers.Words[BP],
            SI = _state.Registers.Words[SI],
            DI = _state.Registers.Words[DI],
            ES = _state.Registers.Segments[ES],
            CS = _state.Registers.Segments[CS],
            SS = _state.Registers.Segments[SS],
            DS = _state.Registers.Segments[DS],
            IP = _state.Registers.IP,
            Flags = _state.Registers.Flags
        };
        set
        {
            if (!IsInstructionBoundary)
            {
                throw new InvalidOperationException("Registers can only be replaced at an instruction boundary.");
            }

            ref I80186RegisterFile registers = ref _state.Registers;
            bool moves = value.CS != registers.Segments[CS] || value.IP != registers.IP;
            registers.Words[AX] = value.AX;
            registers.Words[CX] = value.CX;
            registers.Words[DX] = value.DX;
            registers.Words[BX] = value.BX;
            registers.Words[SP] = value.SP;
            registers.Words[BP] = value.BP;
            registers.Words[SI] = value.SI;
            registers.Words[DI] = value.DI;
            registers.Segments[ES] = value.ES;
            registers.Segments[CS] = value.CS;
            registers.Segments[SS] = value.SS;
            registers.Segments[DS] = value.DS;
            registers.IP = value.IP;
            registers.Flags = value.Flags & AllFlags;
            if (moves) { RestartFetching(value.IP); }
        }
    }

    /// <summary>
    ///  Gets or sets the input lines, which the next clock samples. TEST is <see cref="I8086Signals.Busy"/> when high,
    ///  and the interrupt controller's request to the processor is <see cref="I8086Signals.InterruptRequest"/>.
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
    ///  Gets what the last clock did with the instruction queue.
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
    ///  Puts the processor in the state RESET leaves it in, apart from the clock count, the input lines,
    ///  <see cref="TrapsEscape"/> and <see cref="HasInternalVectors"/>. Unlike the line, it takes no clocks.
    /// </summary>
    public void Reset() => ResetState();

    /// <summary>
    ///  Captures the processor's state, any instruction and bus cycle in progress included. A struct bus's own state
    ///  is not in it.
    /// </summary>
    /// <returns>The state.</returns>
    public I80186Snapshot CaptureState() => new(_state);

    /// <summary>
    ///  Restores a captured state.
    /// </summary>
    /// <param name="snapshot">The state.</param>
    /// <exception cref="ArgumentException">Thrown when the snapshot was not captured.</exception>
    public void RestoreState(I80186Snapshot snapshot) =>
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
            throw new InvalidOperationException(
                "Only a struct bus's state can be replaced; a class bus holds its own.");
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
        I8086Signals rising = _state.Signals & ~_state.SampledSignals;
        _state.SampledSignals = _state.Signals;
        _state.HoldHistory = (byte)(_state.HoldHistory << 1 | ((_state.Signals & I8086Signals.Hold) != 0 ? 1 : 0));
        if ((_state.SampledSignals & I8086Signals.Reset) != 0)
        {
            ResetState();
            _state.ResetEnd = _state.ClockCount + ResetClocks;
            return;
        }

        // The processor resets itself, already latching NMI, and gives the bus to a HOLD that is there before its first
        // fetch.
        if ((rising & I8086Signals.NonMaskableInterrupt) != 0) { _state.PendingNmi = true; }
        if (_state.ClockCount < _state.ResetEnd) { return; }
        AdvanceBus();
        if (!_state.WaitingForBus && _state.ClockCount >= _state.ResumeClock) { RunExecution(); }
        ScheduleBus();
        ChooseInterrupt();
    }

    /// <summary>
    ///  Runs to the end of the instruction or interrupt in progress, or of the next.
    /// </summary>
    /// <param name="maximumCycles">The most clocks to run.</param>
    /// <returns>Why it stopped and the clocks it took.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 1024)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = _state.ClockCount;
        bool tookInterrupt = _state.Operation == I80186Operation.Interrupt;
        bool started = !IsInstructionBoundary;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            if (IsWaiting) { return new() { Stop = StepStop.Waiting, Cycles = _state.ClockCount - start }; }
            started |= _state.Operation != I80186Operation.None
                || _state.QueueOperation == I8086QueueOperation.FirstByte;

            tookInterrupt |= _state.Operation == I80186Operation.Interrupt;
            if (started && IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = _state.ClockCount - start
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = _state.ClockCount - start };
    }

    /// <summary>
    ///  Runs a number of clocks, also while the processor waits.
    /// </summary>
    /// <param name="cycleBudget">The clocks.</param>
    /// <returns>Whether the processor waits at the end, and the clocks.</returns>
    public ProcessorExecutionResult Run(ulong cycleBudget)
    {
        for (ulong index = 0; index < cycleBudget; index++) { StepCycle(); }
        return new() { Stop = IsWaiting ? StepStop.Waiting : StepStop.BudgetExhausted, Cycles = cycleBudget };
    }

    private ushort PackedFlags => (ushort)((ushort)_state.Registers.Flags | FixedFlags);

    // Fetches from another address between instructions. The bus cycle in progress is forgotten: a write has moved its
    // data by the time its instruction ends.
    private void RestartFetching(ushort offset)
    {
        FlushQueue(offset);
        _state.QueueOperation = I8086QueueOperation.None;
        _state.BusState = I8086BusState.Idle;
        bool isBusTaken = _state.Held || _state.LeavingHold || _state.ClockCount < _state.ResetEnd;
        _state.NextCycle = isBusTaken ? I8086BusCycle.None : I8086BusCycle.Fetch;
    }

    // RESET clears the flags, IP, DS, SS and ES, and sets CS to $FFFF (210912-001, "Initialization and Processor
    // Reset"). The manuals call the other registers undefined, and they keep what they held.
    private void ResetState()
    {
        I80186RegisterFile old = _state.Registers;
        _state = new()
        {
            ClockCount = _state.ClockCount,
            Signals = _state.Signals,
            SampledSignals = _state.SampledSignals,
            HoldHistory = _state.HoldHistory,
            TrapsEscape = _state.TrapsEscape,
            HasInternalVectors = _state.HasInternalVectors,
            ResumeClock = _state.ClockCount + 1,
            Cycle = I8086BusCycle.None,
            NextCycle = I8086BusCycle.None,
            Request = I8086BusCycle.None
        };

        _state.Registers.Words = old.Words;
        _state.Registers.Segments[CS] = 0xFFFF;
        FlushQueue(0);
        _state.QueueOperation = I8086QueueOperation.None;
    }
}
