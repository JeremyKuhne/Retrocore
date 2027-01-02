// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Cpu.Z80;

/// <summary>
///  A caller-clocked, T-state exact Z80, or an R800, with a caller-owned memory and I/O bus.
/// </summary>
/// <typeparam name="TBus">The memory and I/O bus.</typeparam>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one T-state and makes at most one bus access, at the T-state the Z80
///   makes it: an opcode read on T2 of M1 followed by refresh, memory on T2 of a 3 T-state cycle, I/O on T3
///   of a 4 T-state cycle. WAIT holds an access while it is asserted. The core keeps the undocumented state
///   later instructions observe: MEMPTR (WZ), Q for <c>SCF</c> and <c>CCF</c>, and the X and Y flags.
///  </para>
///  <para>
///   As an R800 (<see cref="Z80Model.R800"/>), each <see cref="StepCycle"/> is one of its clocks, and so is each bus
///   access. The internal clocks beside them make each instruction as long as the instruction table of the "MSX turbo R
///   Technical Handbook" (appendix A) has it, which leaves out the waits of memory: the machine adds those through WAIT,
///   from <see cref="NextPhase"/> and <see cref="NextAddress"/>. Where the table can't be met or is silent:
///  </para>
///  <para>
///   It prints 3 for the last turn of <c>INIR</c> and <c>OTIR</c>, whose four accesses take 4 here. Its <c>DJNZ</c>
///   takes 2 whether it branches or not. It doesn't time an interrupt's response: here an acknowledge takes the place
///   of the opcode of an <c>RST</c>, 4 clocks, with 2 more to read mode 2's vector. The flags it leaves undefined, the X
///   and Y flags and MEMPTR are the Z80's, as are the flags of the block I/O instructions, where the table repeats what
///   Zilog's manual has and the Z80 doesn't do. The turbo R has no NMI, and this one's is as long as an <c>RST</c>. R
///   counts opcode fetches as the Z80's does, without a refresh on the bus: the R800 refreshes by itself.
///  </para>
///  <para>
///   <c>SLL</c> shifting a 0 into bit 0 on the R800 follows MAME 0.289's r800.cpp by AJR and Wilbert Pol
///   (BSD-3-Clause; see <c>THIRD-PARTY-NOTICES</c>).
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Z80Processor<TBus> where TBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    // The activity of a T-state that WAIT stretched; LastCycle reports it as no operation, stalled.
    private const BusOperation StalledActivity = (BusOperation)0xFF;

    // The activity of the R800's opcode read, whose clock already chose the next cycle; LastCycle reports a read.
    private const BusOperation R800FetchActivity = (BusOperation)0xFE;

    private readonly bool _isR800;
    private readonly Z80MachineCycle _fetchCycle;
    private readonly Z80MachineCycle _haltCycle;
    private readonly Z80MachineCycle _readCycle;
    private readonly Z80MachineCycle _writeCycle;
    private readonly Z80MachineCycle _inputCycle;
    private readonly Z80MachineCycle _outputCycle;

    [NotState("What the processor is in saves its bus")]
    private TBus _bus;
    private Z80ExecutionState _state;

    /// <summary>
    ///  Constructs a processor in its reset state, at an instruction boundary with PC at zero.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    /// <param name="model">The processor.</param>
    /// <exception cref="ArgumentOutOfRangeException">The model is undefined.</exception>
    /// <exception cref="ArgumentException">
    ///  The bus implements <see cref="IOpcodeFetchBus{TAddress, TData}"/>, which only the 6502 calls.
    /// </exception>
    public Z80Processor(TBus bus, Z80Model model = Z80Model.Z80)
    {
        ArgumentNullException.ThrowIfNull(bus);
        if (model > Z80Model.R800) { throw new ArgumentOutOfRangeException(nameof(model)); }
        if (bus is IOpcodeFetchBus<ushort, byte>)
        {
            throw new ArgumentException(
                $"The Z80 does not report opcode fetches; only the 6502 calls {nameof(IOpcodeFetchBus<ushort, byte>)}.",
                nameof(bus));
        }

        _bus = bus;
        _isR800 = model == Z80Model.R800;
        _fetchCycle = _isR800 ? Z80MachineCycle.R800Fetch : Z80MachineCycle.Fetch;
        _haltCycle = _isR800 ? Z80MachineCycle.R800Halt : Z80MachineCycle.HaltFetch;
        _readCycle = _isR800 ? Z80MachineCycle.R800Read : Z80MachineCycle.Read;
        _writeCycle = _isR800 ? Z80MachineCycle.R800Write : Z80MachineCycle.Write;
        _inputCycle = _isR800 ? Z80MachineCycle.R800InputRead : Z80MachineCycle.InputRead;
        _outputCycle = _isR800 ? Z80MachineCycle.R800OutputWrite : Z80MachineCycle.OutputWrite;
        _state.InterruptData = 0xFF;
        ResetRegisters();
    }

    /// <summary>
    ///  Gets the processor.
    /// </summary>
    public Z80Model Model => _isR800 ? Z80Model.R800 : Z80Model.Z80;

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
    ///  Gets or sets the registers at an instruction boundary. The internal latches are <see cref="Latches"/>.
    /// </summary>
    /// <exception cref="InvalidOperationException">An instruction is in progress.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The interrupt mode isn't 0, 1 or 2.</exception>
    public Z80Registers Registers
    {
        get => _state.Registers;
        set
        {
            if (!IsInstructionBoundary)
            {
                throw new InvalidOperationException("Registers can only be replaced at an instruction boundary.");
            }

            ArgumentOutOfRangeException.ThrowIfGreaterThan(value.InterruptMode, (byte)2, nameof(value));
            _state.Registers = value;
        }
    }

    /// <summary>
    ///  Gets or sets the internal latches later instructions see, which no instruction names: MEMPTR, Q and the
    ///  flags EI and <c>LD A,I</c> leave for the next instruction.
    /// </summary>
    /// <exception cref="InvalidOperationException">Set away from an instruction boundary.</exception>
    public Z80Latches Latches
    {
        get => new()
        {
            WZ = _state.WZ,
            Q = _state.Q,
            AfterEnable = _state.AfterEnable,
            AfterLoadInterrupt = _state.AfterLoadInterrupt
        };
        set
        {
            if (!IsInstructionBoundary)
            {
                throw new InvalidOperationException("Latches can only be replaced at an instruction boundary.");
            }

            _state.WZ = value.WZ;
            _state.Q = value.Q;
            _state.AfterEnable = value.AfterEnable;
            _state.AfterLoadInterrupt = value.AfterLoadInterrupt;
        }
    }

    /// <summary>
    ///  Gets or sets the input lines, sampled on the next T-state.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">An undefined line is set.</exception>
    public Z80Signals Signals
    {
        get => _state.Signals;
        set
        {
            const Z80Signals Interrupts = Z80Signals.InterruptRequest | Z80Signals.NonMaskableInterrupt;
            const Z80Signals Valid = Z80Signals.Reset | Interrupts | Z80Signals.Wait | Z80Signals.BusRequest;

            _state.Signals = (value & ~Valid) == 0 ? value : throw new ArgumentOutOfRangeException(nameof(value));
        }
    }

    /// <summary>
    ///  Gets or sets the byte a device puts on the data bus when it acknowledges an interrupt: the opcode in
    ///  mode 0, ignored in mode 1, the vector's low byte in mode 2. A floating bus reads <c>$FF</c>.
    /// </summary>
    public byte InterruptData
    {
        get => _state.InterruptData;
        set => _state.InterruptData = value;
    }

    /// <summary>
    ///  Gets whether no instruction or interrupt sequence is in progress. A halted processor is at one between
    ///  its refresh cycles.
    /// </summary>
    public bool IsInstructionBoundary => _state.Operation == Z80Operation.None && _state.Cycle == Z80MachineCycle.None;

    /// <summary>
    ///  Gets whether an interrupt's or NMI's response is in flight, taken at an instruction boundary in place of the
    ///  instruction there, which runs once the handler returns. In mode 0 it holds through the acknowledge, after
    ///  which the opcode the device gave runs as an instruction would.
    /// </summary>
    public bool IsTakingInterrupt =>
        _state.Cycle is Z80MachineCycle.Acknowledge or Z80MachineCycle.NonMaskableFetch or Z80MachineCycle.R800Acknowledge
            || _state.Operation is Z80Operation.Interrupt or Z80Operation.NonMaskable
            || (AcknowledgedInterrupt && _isR800 && !IsInstructionBoundary);

    /// <summary>
    ///  Gets whether the processor waits in <c>HALT</c> for an interrupt or reset, running refresh cycles, or an R800's idle
    ///  clocks.
    /// </summary>
    public bool IsWaiting => _state.Halted;

    /// <summary>
    ///  Gets whether the processor has given up the bus to BUSRQ (BUSAK is asserted): its T-states then do nothing
    ///  until <see cref="Z80Signals.BusRequest"/> clears, and for one T-state after.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The Z80 samples BUSRQ in the last T-state of each machine cycle and releases the bus from the next (Z80 CPU
    ///   User Manual, "Bus Request/Acknowledge Cycle"), and takes the bus back a T-state after the request clears. Here
    ///   a request is taken at the end of each machine cycle the core models, which doesn't always match the chip's:
    ///   extra internal T-states that extend an opcode fetch or a memory cycle are their own cycle, so a request can
    ///   be taken between the access and them, where the chip, whose cycle includes them, takes it after; and the
    ///   seven internal T-states of <c>ADD HL,rr</c>, <c>ADC HL,rr</c> and <c>SBC HL,rr</c> are one cycle here and two
    ///   (four and three) on the chip, so a request after the fourth waits for the seventh. A released processor keeps
    ///   its <see cref="Status"/>, and <see cref="StepInstruction"/> doesn't count its idle T-states as reaching a
    ///   boundary. A RESET edge while released takes the bus back, and a request still held is taken again at the end
    ///   of the first machine cycle after it.
    ///  </para>
    /// </remarks>
    public bool IsBusReleased => _state.BusReleased;

    /// <summary>
    ///  Gets whether the WAIT line held the last T-state's access.
    /// </summary>
    public bool IsHeld => _state.Activity == StalledActivity;

    /// <summary>
    ///  Gets the memory access whose T2 the next T-state runs, sampling WAIT before it reads or writes, or
    ///  <see cref="Z80MemoryAccess.None"/>. A machine's wait logic, which sees M1 and MREQ go low in T1, asserts WAIT
    ///  from here for each wait state it adds; while WAIT holds the access, this stays the same and
    ///  <see cref="IsHeld"/> is set.
    /// </summary>
    public Z80MemoryAccess AccessSamplingWait => _state.T != 1
        ? _isR800 ? R800Access : Z80MemoryAccess.None
        : _state.Cycle switch
        {
            Z80MachineCycle.Fetch or Z80MachineCycle.HaltFetch or Z80MachineCycle.NonMaskableFetch =>
                Z80MemoryAccess.OpcodeFetch,
            Z80MachineCycle.Read => Z80MemoryAccess.Read,
            Z80MachineCycle.Write => Z80MemoryAccess.Write,
            _ => Z80MemoryAccess.None
        };

    /// <summary>
    ///  Gets the port of the output cycle whose wait state the next T-state runs, sampling WAIT before it writes, or
    ///  null. A device that holds WAIT for its own write, as the SN76489A's READY does, asserts it from here; while
    ///  WAIT holds the write, this stays the same and <see cref="IsHeld"/> is set.
    /// </summary>
    public ushort? OutputSamplingWait =>
        _state.Cycle == Z80MachineCycle.OutputWrite && _state.T == 2
            ? _state.Bus
            : _state.Cycle == Z80MachineCycle.R800OutputWrite && _isR800 && !_state.BusReleased ? _state.Address : null;

    /// <summary>
    ///  Gets whether the last T-state put a byte out, before the wait state of its output cycle: <see cref="OutputSamplingWait"/>
    ///  has its port and <see cref="OutputValue"/> the byte. A Z80's only; an R800 writes in one clock.
    /// </summary>
    public bool HasBegunOutput => _state.Cycle == Z80MachineCycle.OutputWrite && _state.T == 2 && !IsHeld;

    /// <summary>
    ///  Gets the byte that an output cycle drives, while <see cref="OutputSamplingWait"/> has its port.
    /// </summary>
    public byte OutputValue => _state.Value;

    // The cycle the R800's next clock runs, as each of its accesses is a cycle's first clock: between instructions, the
    // one it will begin, and an idle one while the bus is released. It doesn't foresee a RESET edge not sampled yet.
    private Z80MachineCycle R800NextCycle
    {
        get
        {
            if (_state.BusReleased) { return Z80MachineCycle.Internal; }
            if (_state.Cycle != Z80MachineCycle.None) { return _state.Cycle; }
            Z80Signals asserted = _state.Signals & ~_state.PreviousSignals;
            if (_state.PendingNmi || (asserted & Z80Signals.NonMaskableInterrupt) != 0)
            {
                return Z80MachineCycle.Internal;
            }

            if (InterruptReady()) { return Z80MachineCycle.R800Acknowledge; }
            return _state.Halted ? Z80MachineCycle.R800Halt : Z80MachineCycle.R800Fetch;
        }
    }

    private Z80MemoryAccess R800Access
    {
        [MethodImpl(MethodImplOptions.NoInlining)]
        get => R800NextCycle switch
        {
            Z80MachineCycle.R800Fetch => Z80MemoryAccess.OpcodeFetch,
            Z80MachineCycle.R800Read => Z80MemoryAccess.Read,
            Z80MachineCycle.R800Write => Z80MemoryAccess.Write,
            _ => Z80MemoryAccess.None
        };
    }

    /// <summary>
    ///  Gets the next R800 cycle and its address in one lookup.
    /// </summary>
    /// <param name="address">The address, meaningful for memory and I/O accesses.</param>
    /// <returns>The next machine cycle.</returns>
    internal Z80MachineCycle R800BusAccess(out ushort address)
    {
        Z80MachineCycle cycle = R800NextCycle;
        address = cycle == Z80MachineCycle.R800Fetch ? _state.Registers.PC : _state.Address;
        return cycle;
    }

    /// <summary>
    ///  Gets what the request lines do as the next T-state starts, for a machine that holds the Z80's clock instead of
    ///  its WAIT line: it runs no <see cref="StepCycle"/> while it holds it.
    /// </summary>
    public Z80BusPhase NextPhase => _state.T == 0
        ? _isR800 ? R800Phase : Z80BusPhase.Idle
        : _state.Cycle switch
        {
            Z80MachineCycle.Internal => Z80BusPhase.Idle,
            Z80MachineCycle.InputRead or Z80MachineCycle.OutputWrite =>
                _state.T == 1 ? Z80BusPhase.PortRequest : Z80BusPhase.Port,
            _ => Z80BusPhase.Memory
        };

    private Z80BusPhase R800Phase => R800NextCycle switch
    {
        Z80MachineCycle.Internal or Z80MachineCycle.R800Halt => Z80BusPhase.Idle,
        Z80MachineCycle.R800InputRead or Z80MachineCycle.R800OutputWrite => Z80BusPhase.Port,
        _ => Z80BusPhase.Memory
    };

    /// <summary>
    ///  Gets whether the next T-state is a memory cycle's T1, in which MREQ goes low, for a machine that makes such a
    ///  cycle wait. An interrupt's acknowledge counts, too.
    /// </summary>
    public bool StartsMemoryCycle => _state.T == 0
        && _state.Cycle is not (Z80MachineCycle.Internal or Z80MachineCycle.InputRead or Z80MachineCycle.OutputWrite);

    /// <summary>
    ///  Gets the address on the bus in the next T-state: a new machine cycle's own from its T1, the last one's in an
    ///  internal operation, which after an opcode's fetch is the refresh's, I and R, or the R800's opcode's own.
    /// </summary>
    public ushort NextAddress => _state.T != 0 || (_isR800 && R800Phase == Z80BusPhase.Idle)
        ? _state.Bus
        : _state.Cycle switch
        {
            Z80MachineCycle.Read or Z80MachineCycle.Write or Z80MachineCycle.InputRead or Z80MachineCycle.OutputWrite =>
                _state.Address,
            Z80MachineCycle.R800Read or Z80MachineCycle.R800Write => _state.Address,
            Z80MachineCycle.R800InputRead or Z80MachineCycle.R800OutputWrite => _state.Address,
            Z80MachineCycle.Internal => _state.Bus,
            _ => _state.Registers.PC
        };

    /// <summary>
    ///  Gets the elapsed T-states.
    /// </summary>
    public ulong CycleCount => _state.CycleCount;

    /// <summary>
    ///  Gets the execution status: <see cref="ProcessorExecutionStatus.Waiting"/> in <c>HALT</c>. The Z80 never
    ///  stops.
    /// </summary>
    public ProcessorExecutionStatus Status => _state.Status;

    /// <summary>
    ///  Resets the processor: PC, I, R, the interrupt flip-flops and mode clear, and AF and SP become
    ///  <c>$FFFF</c>, abandoning any instruction in progress or a halt. It takes effect at once, with no sequence of
    ///  T-states, so the next T-state fetches from 0.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The RESET line (<see cref="Z80Signals.Reset"/>) resets on its asserting edge; holding it doesn't hold the
    ///   processor.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
        ResetRegisters();
        _state.Cycle = Z80MachineCycle.None;
        _state.T = 0;
        _state.Operation = Z80Operation.None;
        _state.Continuation = Z80Continuation.None;
        _state.Halted = false;
        _state.BusReleased = false;
        _state.PendingNmi = false;
        _state.Status = ProcessorExecutionStatus.Running;
    }

    /// <summary>
    ///  Captures the complete processor state without accessing the bus.
    /// </summary>
    /// <returns>The snapshot.</returns>
    public Z80Snapshot CaptureState() => new(_state);

    /// <summary>
    ///  Restores a captured state without accessing the bus.
    /// </summary>
    /// <param name="snapshot">A snapshot from <see cref="CaptureState"/>.</param>
    /// <exception cref="ArgumentException">The snapshot is uninitialized.</exception>
    public void RestoreState(Z80Snapshot snapshot) =>
        _state = snapshot.IsInitialized
            ? snapshot.State
            : throw new ArgumentException("A captured snapshot is required.", nameof(snapshot));

    /// <summary>
    ///  Gets the bus activity of the last T-state, built on request so stepping costs nothing for it.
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
                Operation = stalled ? BusOperation.None : activity == R800FetchActivity ? BusOperation.Read : activity,
                Address = _state.Bus,
                Value = activity is BusOperation.None or BusOperation.Refresh || stalled ? (byte)0 : LastBusValue,
                IsOpcodeFetch = FetchedOpcode,
                IsStalled = stalled
            };
        }
    }

    /// <summary>
    ///  Gets whether the last T-state read an opcode: an M1 read, or the acknowledge that takes an interrupt
    ///  opcode, not stretched by WAIT. Cheaper than <see cref="LastCycle"/> for stepping to instructions.
    /// </summary>
    public bool FetchedOpcode =>
        _state.Activity is BusOperation.InterruptAcknowledge or R800FetchActivity
            || (_state.Activity == BusOperation.Read && _state.Cycle is Z80MachineCycle.Fetch
                or Z80MachineCycle.HaltFetch
                or Z80MachineCycle.NonMaskableFetch);

    /// <summary>
    ///  Gets whether the last T-state put an opcode's address on the bus with M1, or WAIT has kept it there since: the
    ///  next one that WAIT doesn't stretch reads it (<see cref="FetchedOpcode"/>). The R800, whose fetch is a single
    ///  clock, never has it.
    /// </summary>
    public bool IsAddressingOpcode => _state.T == 1
        && _state.Cycle is Z80MachineCycle.Fetch or Z80MachineCycle.HaltFetch or Z80MachineCycle.NonMaskableFetch;

    /// <summary>
    ///  Gets whether the last T-state put a refresh address on the bus, once in each opcode fetch and interrupt
    ///  acknowledge. The R800 never does. Cheaper than <see cref="LastCycle"/>.
    /// </summary>
    public bool IsRefreshing => _state.Activity == BusOperation.Refresh;

    /// <summary>
    ///  Gets whether the last T-state acknowledged a maskable interrupt. Cheaper than <see cref="LastCycle"/>.
    /// </summary>
    public bool AcknowledgedInterrupt => _state.Activity == BusOperation.InterruptAcknowledge;

    /// <summary>
    ///  Gets the byte transferred on the data bus during the last T-state, when that T-state transferred one.
    ///  Cheaper than <see cref="LastCycle"/> when paired with <see cref="FetchedOpcode"/>.
    /// </summary>
    public byte LastBusValue => _isR800 ? _state.Transferred : _state.Value;

    /// <summary>
    ///  Advances one T-state; <see cref="LastCycle"/> then describes its bus activity.
    /// </summary>
    public void StepCycle()
    {
        if (_state.Signals != _state.PreviousSignals) { SampleSignals(); }
        _state.CycleCount++;
        if (_state.BusReleased)
        {
            // The T-state that first sees BUSRQ inactive still floats the bus; the processor takes it back on the
            // next one.
            _state.Activity = BusOperation.None;
            if ((_state.Signals & Z80Signals.BusRequest) == 0) { _state.BusReleased = false; }
            return;
        }

        if (_state.Cycle == Z80MachineCycle.None) { Begin(); }
        Tick();
    }

    /// <summary>
    ///  Finishes the current instruction or interrupt response, or runs one at a boundary, within a T-state limit.
    ///  A processor waiting in <c>HALT</c> returns at once unless an interrupt will end the wait.
    /// </summary>
    /// <param name="maximumCycles">The most T-states to run.</param>
    /// <returns>
    ///  What reached the boundary (<see cref="StepStop.InstructionRetired"/> or
    ///  <see cref="StepStop.InterruptEntered"/>, which in mode 0 includes the opcode the device gave),
    ///  <see cref="StepStop.Waiting"/>, or <see cref="StepStop.BudgetExhausted"/>; and the T-states it ran.
    /// </returns>
    /// <exception cref="ArgumentOutOfRangeException">The limit is not positive.</exception>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 64)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = _state.CycleCount;
        bool tookInterrupt = IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            // An NMI or RESET edge while halted must latch before deciding whether the CPU still waits.
            if (_state.Halted && _state.Signals != _state.PreviousSignals) { SampleSignals(); }
            if (_state.Halted && IsInstructionBoundary && !InterruptReady())
            {
                return new() { Stop = StepStop.Waiting, Cycles = _state.CycleCount - start };
            }

            // A T-state without the bus, the one that takes it back included, doesn't reach a boundary.
            bool released = _state.BusReleased;
            StepCycle();
            tookInterrupt |= AcknowledgedInterrupt;
            if (IsInstructionBoundary && !released)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = _state.CycleCount - start
                };
            }

            tookInterrupt |= IsTakingInterrupt;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = _state.CycleCount - start };
    }

    /// <summary>
    ///  Runs exactly the requested T-states, including halted ones.
    /// </summary>
    /// <param name="cycleBudget">The T-states to run.</param>
    /// <returns>
    ///  <see cref="StepStop.Waiting"/> if it ends in <c>HALT</c>, otherwise <see cref="StepStop.BudgetExhausted"/>;
    ///  and the T-states run.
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

    private void ResetRegisters()
    {
        _state.Registers = new()
        {
            AF = 0xFFFF,
            SP = 0xFFFF,
            Iff1 = false,
            Iff2 = false
        };

        _state.WZ = 0;
        _state.Q = 0;
        _state.AfterEnable = false;
        _state.AfterLoadInterrupt = false;
    }

    private void SampleSignals()
    {
        Z80Signals asserted = _state.Signals & ~_state.PreviousSignals;
        _state.PendingNmi |= (asserted & Z80Signals.NonMaskableInterrupt) != 0;
        _state.PreviousSignals = _state.Signals;
        if ((asserted & Z80Signals.Reset) != 0) { Reset(); }
    }

    // A maskable interrupt is taken when INT is low, IFF1 is set and the last instruction was not EI.
    private bool InterruptReady() =>
        _state.PendingNmi
            || ((_state.Signals & Z80Signals.InterruptRequest) != 0 && _state.Registers.Iff1 && !_state.AfterEnable);

    // Chooses the next machine cycle: the instruction's next one, or at a boundary an interrupt or a fetch.
    private void Begin()
    {
        if (_state.Operation != Z80Operation.None) { return; }
        if (InterruptReady())
        {
            AcceptInterrupt();
            return;
        }

        _state.Status = _state.Halted ? ProcessorExecutionStatus.Waiting : ProcessorExecutionStatus.Running;
        _state.Cycle = _state.Halted ? _haltCycle : _fetchCycle;

        _state.T = 0;
        if (!_state.Halted)
        {
            _state.Operation = Z80Operation.Decode;
            _state.Step = 0;
            _state.Index = 0;
            _state.FlagsWritten = false;
        }
    }

    private void AcceptInterrupt()
    {
        ref Z80Registers registers = ref _state.Registers;
        _state.Halted = false;
        _state.Status = ProcessorExecutionStatus.Running;
        _state.FlagsWritten = false;
        _state.Index = 0;
        _state.Step = 0;

        // An interrupt right after LD A,I or LD A,R clears the parity flag they copied from IFF2.
        if (_state.AfterLoadInterrupt)
        {
            registers.F &= unchecked((byte)~Z80Flags.PV);
            _state.FlagsWritten = true;
        }

        _state.AfterLoadInterrupt = false;
        _state.AfterEnable = false;
        _state.T = 0;
        if (_state.PendingNmi)
        {
            _state.PendingNmi = false;
            registers.Iff1 = false;
            _state.Operation = Z80Operation.NonMaskable;
            _state.Cycle = _isR800 ? Z80MachineCycle.Internal : Z80MachineCycle.NonMaskableFetch;
            _state.Length = 2;
            return;
        }

        registers.Iff1 = false;
        registers.Iff2 = false;
        _state.Cycle = _isR800 ? Z80MachineCycle.R800Acknowledge : Z80MachineCycle.Acknowledge;

        // Mode 0 executes the byte on the bus as an opcode, normally an RST.
        _state.Operation = registers.InterruptMode == 0 ? Z80Operation.Decode : Z80Operation.Interrupt;
    }

    // One jump on the cycle kind and T-state chooses the Z80's work. Keep the R800's single-clock
    // bus cycles out of this dispatch.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void Tick()
    {
        const int Fetch = (int)Z80MachineCycle.Fetch << 3;
        const int HaltFetch = (int)Z80MachineCycle.HaltFetch << 3;
        const int NonMaskableFetch = (int)Z80MachineCycle.NonMaskableFetch << 3;
        const int Acknowledge = (int)Z80MachineCycle.Acknowledge << 3;
        const int Read = (int)Z80MachineCycle.Read << 3;
        const int Write = (int)Z80MachineCycle.Write << 3;
        const int InputRead = (int)Z80MachineCycle.InputRead << 3;
        const int OutputWrite = (int)Z80MachineCycle.OutputWrite << 3;

        switch (((int)_state.Cycle << 3) | _state.T)
        {
            case Fetch:
            case HaltFetch:
            case NonMaskableFetch:
            case Acknowledge:
                _state.Bus = _state.Registers.PC;
                _state.Activity = BusOperation.None;
                _state.T++;
                return;
            case Read:
            case Write:
            case InputRead:
            case OutputWrite:
                _state.Bus = _state.Address;
                _state.Activity = BusOperation.None;
                _state.T++;
                return;
            case Fetch + 1:
                if (Stalled()) { return; }
                _state.Value = _bus.Read(_state.Bus);
                _state.Registers.PC++;
                _state.Activity = BusOperation.Read;
                _state.T++;
                return;
            case HaltFetch + 1:
            case NonMaskableFetch + 1:
            case Read + 1:
                if (Stalled()) { return; }
                _state.Value = _bus.Read(_state.Bus);
                _state.Activity = BusOperation.Read;
                _state.T++;
                return;
            case Write + 1:
                if (Stalled()) { return; }
                _bus.Write(_state.Bus, _state.Value);
                _state.Activity = BusOperation.Write;
                _state.T++;
                return;
            case InputRead + 2:
                if (Stalled()) { return; }
                _state.Value = _bus.In(_state.Bus);
                _state.Activity = BusOperation.IoRead;
                _state.T++;
                return;
            case OutputWrite + 2:
                if (Stalled()) { return; }
                _bus.Out(_state.Bus, _state.Value);
                _state.Activity = BusOperation.IoWrite;
                _state.T++;
                return;
            case Acknowledge + 3:
                if (Stalled()) { return; }
                _state.Value = _state.InterruptData;
                _state.Activity = BusOperation.InterruptAcknowledge;
                _state.T++;
                return;
            case Fetch + 2:
            case HaltFetch + 2:
            case NonMaskableFetch + 2:
            case Acknowledge + 4:
                Refresh();
                _state.T++;
                return;
            case NonMaskableFetch + 3:
            case Acknowledge + 1:
            case Acknowledge + 2:
            case InputRead + 1:
            case OutputWrite + 1:
                _state.Activity = BusOperation.None;
                _state.T++;
                return;
            case HaltFetch + 3:
                _state.Activity = BusOperation.None;
                _state.Cycle = Z80MachineCycle.None;
                _state.T = 0;
                SampleBusRequest();
                return;
            case Fetch + 3:
            case NonMaskableFetch + 4:
            case Acknowledge + 5:
            case Read + 2:
            case Write + 2:
            case InputRead + 3:
            case OutputWrite + 3:
                EndCycle();
                return;
            default:
                if (_state.Cycle != Z80MachineCycle.Internal)
                {
                    TickR800();
                    return;
                }

                // An internal cycle holds the bus for its length; one of none still takes a T-state.
                _state.Activity = BusOperation.None;
                if (_state.T + 1 < _state.Length)
                {
                    _state.T++;
                    return;
                }

                if (_isR800) { EndR800Cycle(BusOperation.None); }
                else { EndCycle(); }
                return;
        }
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void TickR800()
    {
        switch (_state.Cycle)
        {
            case Z80MachineCycle.R800Fetch:
                _state.Bus = _state.Registers.PC;
                if (Stalled()) { return; }
                _state.Value = _bus.Read(_state.Bus);
                _state.Registers.PC++;
                CountFetch();
                EndR800Cycle(R800FetchActivity);
                return;
            case Z80MachineCycle.R800Halt:
                _state.Activity = BusOperation.None;
                _state.Cycle = Z80MachineCycle.None;
                SampleBusRequest();
                return;
            case Z80MachineCycle.R800Acknowledge:
                _state.Bus = _state.Registers.PC;
                if (Stalled()) { return; }
                _state.Value = _state.InterruptData;
                CountFetch();
                EndR800Cycle(BusOperation.InterruptAcknowledge);
                return;
            case Z80MachineCycle.R800Read:
                _state.Bus = _state.Address;
                if (Stalled()) { return; }
                _state.Value = _bus.Read(_state.Bus);
                EndR800Cycle(BusOperation.Read);
                return;
            case Z80MachineCycle.R800Write:
                _state.Bus = _state.Address;
                if (Stalled()) { return; }
                _bus.Write(_state.Bus, _state.Value);
                EndR800Cycle(BusOperation.Write);
                return;
            case Z80MachineCycle.R800InputRead:
                _state.Bus = _state.Address;
                if (Stalled()) { return; }
                _state.Value = _bus.In(_state.Bus);
                EndR800Cycle(BusOperation.IoRead);
                return;
            case Z80MachineCycle.R800OutputWrite:
                _state.Bus = _state.Address;
                if (Stalled()) { return; }
                _bus.Out(_state.Bus, _state.Value);
                EndR800Cycle(BusOperation.IoWrite);
                return;
        }
    }

    // A wait state repeats the access T-state without advancing it.
    private bool Stalled()
    {
        if ((_state.Signals & Z80Signals.Wait) == 0) { return false; }
        _state.Activity = StalledActivity;
        return true;
    }

    // The machine cycle's last T-state: the instruction takes its result and chooses what follows.
    private void EndCycle()
    {
        _state.Activity = BusOperation.None;
        _state.Cycle = Z80MachineCycle.None;
        _state.T = 0;
        SampleBusRequest();
        Continue();
    }

    // The R800's cycle ends in the clock of its access, and passes over internal work that takes it no clock.
    private void EndR800Cycle(BusOperation activity)
    {
        _state.Transferred = _state.Value;
        EndCycle();
        while (_state is { Cycle: Z80MachineCycle.Internal, Length: 0 })
        {
            _state.Cycle = Z80MachineCycle.None;
            Continue();
        }

        _state.Activity = activity;
    }

    // BUSRQ, sampled in a machine cycle's last T-state, releases the bus from the next one.
    private void SampleBusRequest()
    {
        if ((_state.Signals & Z80Signals.BusRequest) != 0) { _state.BusReleased = true; }
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void Refresh()
    {
        ref Z80Registers registers = ref _state.Registers;
        _state.Bus = (ushort)((registers.I << 8) | registers.R);
        CountFetch();
        _state.Activity = BusOperation.Refresh;
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void CountFetch()
    {
        ref Z80Registers registers = ref _state.Registers;
        registers.R = (byte)((registers.R & 0x80) | ((registers.R + 1) & 0x7F));
    }
}
