// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  A caller-clocked Intel 80286 with a caller-owned bus.
/// </summary>
/// <typeparam name="TBus">The bus, which sees each bus cycle's kind, width and LOCK.</typeparam>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> performs one processor clock, which is two of the CLK pin's, of three of the chip's
///   units: the bus unit, which runs two-clock bus cycles and prefetches; the instruction unit, which decodes up to
///   three instructions ahead; and the execution unit. An instruction therefore takes the time it takes on the chip,
///   which depends on what has been decoded and what the bus is doing.
///  </para>
///  <para>
///   The bus is called once for each bus cycle, in its first Tc, with the byte or word it moves; its answer gives the
///   wait states, and <see cref="I80286Signals.NotReady"/> holds the cycle for as long as it is set. Every address has
///   24 bits: a machine that wants the 8086's wraparound at a megabyte holds A20 low itself.
///  </para>
///  <para>
///   Intel's 80286 Programmer's Reference Manual (210498-005) gives the instructions and protection, and its 80286
///   Hardware Reference Manual (210760-002) the bus and the queues. What they leave out, the clocks in which the units
///   meet, the flags they call undefined and what IDIV does with some overflows, comes from SingleStepTests' 80286
///   captures and documents (MIT; see <c>THIRD-PARTY-NOTICES</c>). SPK286's technical reference (MIT; see there too)
///   gives two things measured on an Intel N80286-12: what a JMP to a task does with NT, and where PUSHA stops at a
///   stack segment's limit. Comments that begin "Possible follow-up" note where that document differs from this
///   core.
///  </para>
///  <para>
///   Known limits: the data channel that moves an 80287's memory operands (PEREQ and PEACK#) isn't there, and neither is
///   <c>LOADALL</c>, which Intel's manuals don't mention. In protected mode the clocks add up to those of the manual,
///   but where each bus cycle falls among them is a guess.
///  </para>
/// </remarks>
public sealed partial class I80286Processor<TBus> where TBus : ISignaledBus<uint, ushort, I80286BusAccess>
{
    private const int ES = 0;
    private const int CS = 1;
    private const int SS = 2;
    private const int DS = 3;

    private const int AX = 0;
    private const int CX = 1;
    private const int DX = 2;
    private const int BX = 3;
    private const int SP = 4;
    private const int BP = 5;
    private const int SI = 6;
    private const int DI = 7;

    private const I80286Flags ArithmeticFlags = I80286Flags.Carry
        | I80286Flags.Parity
        | I80286Flags.Auxiliary
        | I80286Flags.Zero
        | I80286Flags.Sign
        | I80286Flags.Overflow;

    // Real mode has neither IOPL nor NT.
    private const I80286Flags RealFlags = ArithmeticFlags
        | I80286Flags.Trap
        | I80286Flags.InterruptEnable
        | I80286Flags.Direction;

    private const I80286Flags AllFlags = RealFlags | I80286Flags.IoPrivilege | I80286Flags.NestedTask;

    // Bit 1 of the flags reads as one.
    private const ushort FixedFlags = 0x0002;

    // A present, writable data segment that has been accessed: what every segment register holds in real mode.
    private const byte RealAccess = 0x93;

    // With the two before a fetch's Ts, the 38 CLK cycles from the end of RESET to the first bus cycle (80286 Hardware
    // Reference Manual, "80286 External Signals").
    private const int ResetClocks = 17;

    private TBus _bus;
    private I80286ExecutionState _state;

    /// <summary>
    ///  Initializes a processor as RESET leaves it, about to fetch from $FFFFF0.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    public I80286Processor(TBus bus)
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
    ///  Gets whether an instruction has ended, and the one after it, or an interrupt, has not started.
    /// </summary>
    public bool IsInstructionBoundary =>
        _state.Operation == I80286Operation.None && _state.ClockCount + 1 >= _state.ResumeClock;

    /// <summary>
    ///  Gets whether the next clock starts an instruction, which has been decoded, or an interrupt's response, unless
    ///  RESET comes. Between instructions the processor can wait some clocks for that.
    /// </summary>
    public bool IsInstructionNext =>
        _state.ClockCount + 1 >= _state.ResumeClock
            && (_state.Source != I80286InterruptSource.None
                ? _state.Operation is not (I80286Operation.Instruction or I80286Operation.Interrupt)
                : InstructionReady(_state.ClockCount + 1));

    /// <summary>
    ///  Gets whether an instruction ended in the last clock.
    /// </summary>
    public bool IsInstructionEnd => _ended;

    /// <summary>
    ///  Gets whether only a change of the inputs gets the processor going: it is halted, shut down, or held by RESET.
    /// </summary>
    public bool IsWaiting =>
        (_state.SampledSignals & I80286Signals.Reset) != 0
            || (_state.Operation is I80286Operation.Halted or I80286Operation.ShutDown
                && _state.Source == I80286InterruptSource.None);

    /// <summary>
    ///  Gets whether a hardware interrupt, an exception or the trap after an instruction has been chosen or is being
    ///  taken.
    /// </summary>
    public bool IsTakingInterrupt => _state.Source != I80286InterruptSource.None;

    /// <summary>
    ///  Gets whether the processor has halted.
    /// </summary>
    public bool IsHalted => _state.Operation == I80286Operation.Halted;

    /// <summary>
    ///  Gets whether the processor has shut down, which only NMI or RESET ends. An AT's board answers with RESET.
    /// </summary>
    public bool IsShutDown => _state.Operation == I80286Operation.ShutDown;

    /// <summary>
    ///  Gets whether HLDA is asserted: another device has the bus.
    /// </summary>
    public bool IsHoldAcknowledged => _state.BusState == I80286BusState.Hold;

    /// <summary>
    ///  Gets whether the processor is in protected mode.
    /// </summary>
    public bool IsProtected => (_state.Registers.Status & I80286MachineStatus.ProtectionEnable) != 0;

    /// <summary>
    ///  Gets the machine status word's bits.
    /// </summary>
    public I80286MachineStatus MachineStatus => _state.Registers.Status;

    /// <summary>
    ///  Gets CPL, the privilege level the program runs at: 0, the most privileged, to 3.
    /// </summary>
    public int PrivilegeLevel => _state.Registers.Level;

    /// <summary>
    ///  Gets GDTR.
    /// </summary>
    public I80286TableRegister GlobalDescriptorTable => _state.Registers.GlobalTable;

    /// <summary>
    ///  Gets IDTR.
    /// </summary>
    public I80286TableRegister InterruptDescriptorTable => _state.Registers.InterruptTable;

    /// <summary>
    ///  Gets LDTR.
    /// </summary>
    public I80286SegmentRegister LocalDescriptorTable => _state.Registers.LocalTable;

    /// <summary>
    ///  Gets TR.
    /// </summary>
    public I80286SegmentRegister TaskRegister => _state.Registers.Task;

    /// <summary>
    ///  Gets or sets the registers at an instruction boundary. Setting CS or IP to another address empties the queues
    ///  and fetches from there; setting the others leaves the queues alone. An interrupt that is pending stays so.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Read between boundaries, the registers show partial state, and IP is the next instruction's.
    ///  </para>
    /// </remarks>
    /// <exception cref="InvalidOperationException">
    ///  Thrown when they are set while execution is not at an instruction boundary, or when a segment register is given
    ///  another selector in protected mode, where only an instruction can load its descriptor.
    /// </exception>
    public I80286Registers Registers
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
            ES = _state.Registers.Segments[ES].Selector,
            CS = _state.Registers.Segments[CS].Selector,
            SS = _state.Registers.Segments[SS].Selector,
            DS = _state.Registers.Segments[DS].Selector,
            IP = _state.Registers.IP,
            Flags = _state.Registers.Flags
        };
        set
        {
            if (!IsInstructionBoundary)
            {
                throw new InvalidOperationException("Registers can only be replaced at an instruction boundary.");
            }

            I80286Registers old = Registers;
            if (IsProtected && (value.ES != old.ES || value.CS != old.CS || value.SS != old.SS || value.DS != old.DS))
            {
                throw new InvalidOperationException("Segment registers can't be replaced in protected mode.");
            }

            bool moves = value.CS != old.CS || value.IP != old.IP;
            SetRegisters(value);
            if (moves) { FlushQueue(value.IP); }
        }
    }

    /// <summary>
    ///  Gets or sets the input lines, which the next clock samples.
    /// </summary>
    public I80286Signals Signals
    {
        get => _state.Signals;
        set
        {
            const I80286Signals Valid = I80286Signals.InterruptRequest
                | I80286Signals.NonMaskableInterrupt
                | I80286Signals.NotReady
                | I80286Signals.Busy
                | I80286Signals.Reset
                | I80286Signals.Hold
                | I80286Signals.CoprocessorError;

            _state.Signals = (value & ~Valid) == 0 ? value : throw new ArgumentOutOfRangeException(nameof(value));
        }
    }

    /// <summary>
    ///  Gets the state of the bus in the last clock.
    /// </summary>
    public I80286BusState BusState => _state.BusState;

    /// <summary>
    ///  Gets whether the last clock was the bus cycle's last Tc, by whose end its data has moved.
    /// </summary>
    public bool IsLastDataClock => _state.BusState == I80286BusState.PerformCommand && _state.IsLastCommand;

    /// <summary>
    ///  Gets what the bus cycle in progress is for, or <see cref="I80286BusCycle.None"/> when there is none.
    /// </summary>
    public I80286BusCycle BusCycle =>
        _state.BusState is I80286BusState.SendStatus or I80286BusState.PerformCommand
            ? _state.Current.Cycle
            : I80286BusCycle.None;

    /// <summary>
    ///  Gets the physical address, or the port, of the last bus cycle.
    /// </summary>
    public uint BusAddress => _state.Current.Address;

    /// <summary>
    ///  Gets the data of the last bus cycle.
    /// </summary>
    public ushort BusData => _state.BusData;

    /// <summary>
    ///  Gets the bytes in the prefetch queue.
    /// </summary>
    public int QueueLength => _state.QueueCount;

    /// <summary>
    ///  Gets a segment register with the descriptor the processor keeps with it.
    /// </summary>
    /// <param name="segment">The register.</param>
    /// <returns>The register.</returns>
    public I80286SegmentRegister GetSegment(I80286Segment segment)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan((int)segment, DS, nameof(segment));
        return _state.Registers.Segments[(int)segment];
    }

    /// <summary>
    ///  Puts the processor in the state RESET leaves it in, apart from the clock count and the input lines, ready to
    ///  fetch. The RESET line does the same, and takes the clocks the chip needs before that.
    /// </summary>
    public void Reset() => ResetState();

    /// <summary>
    ///  Captures the processor's state, any instruction and bus cycle in progress included. A struct bus's own state
    ///  is not in it.
    /// </summary>
    /// <returns>The state.</returns>
    public I80286Snapshot CaptureState() => new(_state);

    /// <summary>
    ///  Restores a captured state.
    /// </summary>
    /// <param name="snapshot">The state.</param>
    /// <exception cref="ArgumentException">Thrown when the snapshot was not captured.</exception>
    public void RestoreState(I80286Snapshot snapshot) =>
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
    ///  Performs one processor clock.
    /// </summary>
    public void StepCycle()
    {
        _state.ClockCount++;
        I80286Signals rising = _state.Signals & ~_state.SampledSignals;
        _state.SampledSignals = _state.Signals;
        _ended = false;
        if ((_state.SampledSignals & I80286Signals.Reset) != 0)
        {
            ResetState();
            _state.ResetEnd = _state.ClockCount + ResetClocks;
            return;
        }

        // The bus idles and no interrupt is recognized while the processor resets itself.
        if (_state.ClockCount <= _state.ResetEnd) { return; }
        _state.HoldHistory = (byte)(_state.HoldHistory << 1 | ((_state.SampledSignals & I80286Signals.Hold) != 0 ? 1 : 0));

        if ((rising & I80286Signals.NonMaskableInterrupt) != 0) { _state.PendingNmi = true; }

        // Prefetching stops a clock after decoding does, and starts again a clock after it.
        _state.FetchStopped = _state.DecodeStopped;
        AdvanceBus();
        if (_state.ClockCount >= _state.ResumeClock
            && (_state.Wait != I80286Wait.Request || _state.Request.Cycle == I80286BusCycle.None)
            && (_state.Wait != I80286Wait.Data || _state.DataStep > _state.WaitStep))
        {
            RunExecution();
        }

        if (!_state.DecodeStopped) { RunDecoder(); }
        EndFetch();
        ScheduleBus();
        ChooseInterrupt();
    }

    /// <summary>
    ///  Runs to the next instruction boundary, or until the processor waits for its inputs: halted, shut down, or held by
    ///  RESET.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The bus unit may still have the instruction's last write to do.
    ///  </para>
    /// </remarks>
    /// <param name="maximumCycles">
    ///  The most clocks to run. A task switch or a repeated string instruction takes many.
    /// </param>
    /// <returns>Why it stopped, and the clocks it ran.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 1024)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = _state.ClockCount;
        bool tookInterrupt = _state.Operation == I80286Operation.Interrupt;
        bool started = !IsInstructionBoundary;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            if (IsWaiting) { return new() { Stop = StepStop.Waiting, Cycles = _state.ClockCount - start }; }
            started |= _ended || _state.Operation != I80286Operation.None;
            tookInterrupt |= _state.Operation == I80286Operation.Interrupt;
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
    ///  Runs a number of clocks.
    /// </summary>
    /// <param name="cycleBudget">The clocks.</param>
    /// <returns>Whether the processor ended waiting, and the clocks it ran.</returns>
    public ProcessorExecutionResult Run(ulong cycleBudget)
    {
        for (ulong index = 0; index < cycleBudget; index++) { StepCycle(); }
        return new() { Stop = IsWaiting ? StepStop.Waiting : StepStop.BudgetExhausted, Cycles = cycleBudget };
    }

    private void SetRegisters(I80286Registers value)
    {
        ref I80286RegisterFile registers = ref _state.Registers;
        registers.Words[AX] = value.AX;
        registers.Words[CX] = value.CX;
        registers.Words[DX] = value.DX;
        registers.Words[BX] = value.BX;
        registers.Words[SP] = value.SP;
        registers.Words[BP] = value.BP;
        registers.Words[SI] = value.SI;
        registers.Words[DI] = value.DI;
        SetRealSegment(ES, value.ES);
        SetRealSegment(CS, value.CS);
        SetRealSegment(SS, value.SS);
        SetRealSegment(DS, value.DS);
        registers.IP = value.IP;
        registers.Flags = value.Flags & (IsProtected ? AllFlags : RealFlags);
    }

    // Loads a segment register as real mode does. The same selector leaves the descriptor alone, so that CS keeps the
    // base RESET gives it.
    private void SetRealSegment(int segment, ushort selector)
    {
        if (_state.Registers.Segments[segment].Selector != selector)
        {
            _state.Registers.Segments[segment] = RealSegment(selector);
        }
    }

    private static I80286SegmentRegister RealSegment(ushort selector) =>
        new(selector, (uint)selector << 4, 0xFFFF, RealAccess);

    // The registers RESET sets (80286 Programmer's Reference Manual, section 10.4, which gives IDTR another limit than the
    // Hardware Reference Manual's table 3-6). Neither manual names the others, which keep what they held.
    private void ResetState()
    {
        I80286RegisterFile old = _state.Registers;
        ulong clocks = _state.ClockCount;
        I80286Signals signals = _state.Signals;
        I80286Signals sampled = _state.SampledSignals;
        _state = new()
        {
            ClockCount = clocks,
            Signals = signals,
            SampledSignals = sampled,
            ResumeClock = clocks + 1
        };

        ref I80286RegisterFile registers = ref _state.Registers;
        registers = old;
        registers.Flags = I80286Flags.None;
        registers.Status = I80286MachineStatus.None;
        registers.Level = 0;
        registers.Segments[ES] = RealSegment(0);
        registers.Segments[CS] = new(0xF000, 0xFF_0000, 0xFFFF, RealAccess);
        registers.Segments[SS] = RealSegment(0);
        registers.Segments[DS] = RealSegment(0);
        registers.InterruptTable = new(0, 0x03FF);
        registers.IP = 0xFFF0;
        FlushQueue(0xFFF0);
    }
}
