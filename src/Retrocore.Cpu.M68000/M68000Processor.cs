// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M68000.M68000StatusBits;

namespace Retrocore.Cpu.M68000;

/// <summary>
///  A caller-clocked Motorola 68000, or a 68008, with a caller-owned bus.
/// </summary>
/// <typeparam name="TBus">The bus, which sees each cycle's function code and data strobes.</typeparam>
/// <remarks>
///  <para>
///   Each <see cref="Step"/> performs one bus cycle (four clocks, plus the wait the bus asks for) or one internal
///   slot, or waits for a bus another master holds, in the order and at the clocks the 68000 does. Each instruction
///   runs as a micro-program built when it starts: transfers between registers and latches take no time; reads,
///   writes, prefetches and idle slots each take one step.
///  </para>
///  <para>
///   The prefetch is modelled as the 68000 has it: <c>IR</c> holds the next instruction's first word and
///   <c>IRC</c> the word after, and the program counter addresses the next word to fetch, four bytes past
///   <c>IR</c>'s.
///  </para>
///  <para>
///   It runs the whole 68000 instruction set, and an opcode the 68000 does not have takes the illegal instruction
///   exception (or the line A or line F one). It takes the instructions' own exceptions (<c>TRAP</c>,
///   <c>TRAPV</c>, <c>CHK</c>, divide by zero, privilege violations), address errors, bus errors (a cycle the bus
///   ends with <see cref="BusEnding.BusError"/>), trace, interrupts (<see cref="InterruptLevel"/>) and reset
///   (<see cref="Reset"/>), and halts when an address or bus error strikes while another is being processed.
///   <c>RESET</c> calls <see cref="DevicesReset"/>, and another bus master holds the bus through
///   <see cref="BusHeldUntil"/>.
///  </para>
///  <para>
///   As a 68008 (<see cref="M68000Model.M68008"/>) it has an 8-bit bus: every cycle moves a byte, and a word takes
///   two, each its own <see cref="Step"/>, so another master can have the bus between them.
///  </para>
/// </remarks>
public sealed partial class M68000Processor<TBus> where TBus : ISignaledBus<uint, ushort, M68000BusAccess>
{
    private const int ScratchCapacity = 256;
    private const int OpcodeCount = 1 << 16;
    private const int BranchProgramCount = 6;
    private const int Byte = 0;
    private const int Word = 1;
    private const int Long = 2;

    // The first slots are scratch for decoding and exceptions. Cached programs after them are never modified.
    private M68000Micro[] _program = new M68000Micro[ScratchCapacity];
    private readonly int[] _decodedPrograms = new int[OpcodeCount + BranchProgramCount];
    private int _programEnd = ScratchCapacity;
    private bool _cacheable;
    private readonly bool _byteWide;
    private TBus _bus;
    private M68000RegisterFile _registers;
    private uint _otherStackPointer;
    private ushort _status;
    private uint _pc;
    private ushort _ir;
    private ushort _irc;
    private ushort _heldIr;
    private ushort _ird;
    private uint _irdAddress;
    private uint _instructionEnd;
    private uint _address;
    private uint _data;

    // The first byte a 68008 read of a word it is still reading.
    private byte _upperByte;
    private uint _source;
    private uint _extension;
    private uint _extensionAddress;
    private int _count;
    private int _index;
    private bool _refill;
    private bool _halted;
    private bool _stopped;
    private bool _ready;

    // Set while a group 0 exception or reset runs, until the handler's first instruction or an interrupt starts; an
    // address or bus error then halts the 68000, as a double bus fault does.
    private bool _exceptionInProgress;
    private ulong _clocks;
    private M68000Sequence _sequence;

    // A group 0 exception's frame.
    private uint _faultAddress;
    private ushort _faultStatus;
    private uint _faultPc;

    /// <summary>
    ///  Initializes a 68000 at an instruction boundary in supervisor mode with interrupts masked, its prefetch
    ///  empty until <see cref="Registers"/> sets where it runs.
    /// </summary>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    public M68000Processor(TBus bus)
        : this(M68000Model.M68000, bus)
    {
    }

    /// <summary>
    ///  Initializes a 68000 or a 68008 at an instruction boundary in supervisor mode with interrupts masked, its
    ///  prefetch empty until <see cref="Registers"/> sets where it runs.
    /// </summary>
    /// <param name="model">The processor.</param>
    /// <param name="bus">The caller-owned bus. A struct bus is stored by value.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="model"/> isn't a processor this has.</exception>
    public M68000Processor(M68000Model model, TBus bus)
    {
        ArgumentNullException.ThrowIfNull(bus);
        if (model is not (M68000Model.M68000 or M68000Model.M68008))
        {
            throw new ArgumentOutOfRangeException(nameof(model), model, "The model isn't a 68000 or a 68008.");
        }

        _byteWide = model == M68000Model.M68008;
        _bus = bus;
        _status = Supervisor | InterruptMask;
    }

    /// <summary>
    ///  Gets a read-only reference to the live bus.
    /// </summary>
    public ref readonly TBus Bus => ref _bus;

    /// <summary>
    ///  Gets which processor this is.
    /// </summary>
    public M68000Model Model => _byteWide ? M68000Model.M68008 : M68000Model.M68000;

    /// <summary>
    ///  Gets the elapsed clock count.
    /// </summary>
    public ulong Clocks => _clocks;

    /// <summary>
    ///  Gets or sets the clock, on <see cref="Clocks"/>' count, that another bus master keeps the bus until: a step
    ///  that comes to a bus cycle before then ends at that clock, and the next step performs the cycle. Internal slots
    ///  run on meanwhile.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   This is what bus arbitration comes to for a processor that runs a cycle at a time (M68000 User's Manual, 5.2):
    ///   it gives up the bus once its current cycle ends, so a machine sets this between two steps. <c>TAS</c> is one
    ///   cycle from its read to its write, so the write doesn't wait. A step from a boundary that only waits has still
    ///   started the next instruction, or the exception it found due.
    ///  </para>
    /// </remarks>
    public ulong BusHeldUntil { get; set; }

    /// <summary>
    ///  Gets or sets what the <c>RESET</c> instruction's signal does: called as the RESET line, which the instruction
    ///  holds low for 124 clocks to reset the devices outside the 68000, is let go.
    /// </summary>
    public Action? DevicesReset { get; set; }

    /// <summary>
    ///  Gets whether no instruction, exception or prefetch refill is in progress (a refill new registers still need
    ///  has not started, so does not count), or the 68000 has halted.
    /// </summary>
    public bool IsInstructionBoundary => _index == _count;

    /// <summary>
    ///  Gets what the 68000 is running, or last ran to the boundary <see cref="Step"/> reached: an instruction, which
    ///  includes the exception a <c>TRAP</c>, <c>CHK</c> or an illegal opcode takes, or a sequence of its own, such as
    ///  a reset's or an interrupt's. It starts as <see cref="M68000Sequence.Instruction"/>; <see cref="Reset"/> and
    ///  setting the registers leave it until the next step starts what they set up.
    /// </summary>
    public M68000Sequence Sequence => _sequence;

    /// <summary>
    ///  Gets whether the 68000 has halted on an address or bus error during another's processing, as a double bus
    ///  fault halts it. <see cref="Step"/> then only idles until <see cref="Registers"/> is set or
    ///  <see cref="Reset"/> is called.
    /// </summary>
    public bool IsHalted => _halted;

    /// <summary>
    ///  Gets whether a <c>STOP</c> has stopped the 68000. <see cref="Step"/> then only idles until an interrupt it
    ///  takes (see <see cref="InterruptLevel"/>), a trace, or <see cref="Reset"/> ends it, or
    ///  <see cref="Registers"/> is set.
    /// </summary>
    public bool IsStopped => _stopped;

    /// <summary>
    ///  Gets whether the status register's supervisor bit is set, without building <see cref="Registers"/>.
    /// </summary>
    public bool IsSupervisor => (_status & Supervisor) != 0;

    /// <summary>
    ///  Gets or sets the registers at an instruction boundary. Setting them leaves the prefetch to be refilled from
    ///  the new program counter, by two prefetched words, in the next <see cref="Step"/>s; until those start, the
    ///  program counter reads back as set.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Read between boundaries, or while <see cref="IsHalted"/>, the registers show partial state and the program
    ///   counter is not meaningful.
    ///  </para>
    ///  <para>
    ///   Setting them also ends a halt or a <c>STOP</c> and drops a pending reset, trace, or rise to level 7.
    ///  </para>
    /// </remarks>
    /// <exception cref="InvalidOperationException">
    ///  Thrown when they are set while execution is not at an instruction boundary.
    /// </exception>
    public M68000Registers Registers
    {
        get
        {
            bool supervisor = (_status & Supervisor) != 0;
            return new()
            {
                D0 = _registers[0],
                D1 = _registers[1],
                D2 = _registers[2],
                D3 = _registers[3],
                D4 = _registers[4],
                D5 = _registers[5],
                D6 = _registers[6],
                D7 = _registers[7],
                A0 = _registers[8],
                A1 = _registers[9],
                A2 = _registers[10],
                A3 = _registers[11],
                A4 = _registers[12],
                A5 = _registers[13],
                A6 = _registers[14],
                UserStackPointer = supervisor ? _otherStackPointer : _registers[15],
                SupervisorStackPointer = supervisor ? _registers[15] : _otherStackPointer,
                ProgramCounter = _refill || _stopped ? _pc : _pc - 4,
                StatusRegister = _status
            };
        }
        set
        {
            if (!IsInstructionBoundary)
            {
                throw new InvalidOperationException("Registers can only be replaced at an instruction boundary.");
            }

            SetRegisters(value);
            _pc = value.ProgramCounter;
            _count = 0;
            _index = 0;
            _refill = true;
            _ready = true;
            _halted = false;
            _stopped = false;
            _resetPending = false;
            _tracePending = false;
            DropNonMaskable();
            _exceptionInProgress = false;
        }
    }

    /// <summary>
    ///  Sets the registers and prefetch as they stand mid-stream, for tests that start from a captured state.
    /// </summary>
    /// <param name="registers">The registers; the program counter is the next prefetch's address.</param>
    /// <param name="ir">The next instruction's first word.</param>
    /// <param name="irc">The word after it.</param>
    /// <param name="stopped">Whether a <c>STOP</c> has stopped the 68000, as <see cref="IsStopped"/> read it.</param>
    internal void LoadState(M68000Registers registers, ushort ir, ushort irc, bool stopped = false)
    {
        SetRegisters(registers);
        _pc = registers.ProgramCounter;
        _ir = ir;
        _irc = irc;
        _count = 0;
        _index = 0;
        _refill = false;
        _ready = true;
        _halted = false;
        _stopped = stopped;
        _resetPending = false;
        _tracePending = false;
        DropNonMaskable();
        _exceptionInProgress = false;
    }

    /// <summary>
    ///  Gets the registers with the program counter as the next prefetch's address, for tests; a stopped 68000 also
    ///  needs <see cref="IsStopped"/> to resume as it was. Save only once the prefetch is filled: a refill still
    ///  pending after <see cref="Registers"/> is set is lost, and so are a halt, an address or bus error being
    ///  processed, and a pending reset, trace or level 7 interrupt.
    /// </summary>
    /// <param name="ir">Receives the next instruction's first word.</param>
    /// <param name="irc">Receives the word after it.</param>
    /// <returns>The registers.</returns>
    internal M68000Registers SaveState(out ushort ir, out ushort irc)
    {
        ir = _ir;
        irc = _irc;
        M68000Registers registers = Registers;
        registers.ProgramCounter = _pc;
        return registers;
    }

    /// <summary>
    ///  Performs one bus cycle or internal slot, or waits for the bus until <see cref="BusHeldUntil"/>; once halted
    ///  or stopped, idles four clocks.
    /// </summary>
    /// <exception cref="InvalidOperationException"><see cref="Registers"/> has not been set.</exception>
    public void Step()
    {
        if (!_ready)
        {
            ThrowRegistersNotSet();
        }

        // A stopped 68000 has no last bus cycle to look at the interrupt lines in, so it looks as it idles.
        if (_stopped) { _sampleClock = _clocks; }
        if (_halted || (_stopped && _index == _count && !InterruptDue()))
        {
            // Nothing else takes the level's changes while halted.
            if (_halted) { SampleEveryChange(); }
            _clocks += 4;
            return;
        }

        while (true)
        {
            if (_index == _count)
            {
                Start();
            }

            M68000Micro micro = _program[_index];
            if (_clocks < BusHeldUntil && NeedsBus(micro))
            {
                _clocks = BusHeldUntil;
                return;
            }

            _index++;
            switch (micro.Kind)
            {
                case M68000MicroKind.Action:
                    Act(micro);
                    continue;
                case M68000MicroKind.Idle:
                    _clocks += micro.First;
                    return;
                case M68000MicroKind.Read:
                    Read(micro.Access);
                    return;
                case M68000MicroKind.Write:
                    Write(micro.Access);
                    return;
                case M68000MicroKind.Prefetch:
                    Prefetch(last: false, micro.Access);
                    return;
                case M68000MicroKind.PrefetchLast:
                    Prefetch(last: true, micro.Access);
                    return;
                default:
                    MoveByte(micro);
                    return;
            }
        }
    }

    /// <summary>
    ///  Passes four clocks per step during STOP, if no work or interrupt is pending.
    ///  The caller must keep the interrupt lines unchanged for the whole run.
    /// </summary>
    /// <param name="steps">The number of idle steps to pass, greater than zero.</param>
    /// <returns>Whether the steps were passed.</returns>
    public bool TryIdle(int steps)
    {
        if (steps <= 0 || !_stopped || _halted || _index != _count || _levelChanges.Count != 0 || InterruptDue())
        {
            return false;
        }

        _clocks += 4UL * (ulong)steps;
        _sampleClock = _clocks - 4;
        return true;
    }

    // Whether a step of the micro-program waits while another master has the bus. A read-modify-write cycle keeps AS
    // asserted from its read to its write, so nothing takes the bus between the two.
    private static bool NeedsBus(M68000Micro micro) =>
        micro.Kind is not (M68000MicroKind.Action or M68000MicroKind.Idle)
            && (micro.Kind != M68000MicroKind.Write || (micro.Access & M68000Access.Locked) == 0);

    // Counts a bus cycle's clocks. The interrupt lines are sampled at the end of S4, after any wait states (figure
    // 5-11). That is a clock and a half before the end, so in whole clocks a level from two before it is seen.
    private void EndCycle(BusResponse response)
    {
        _clocks += 4u + response.WaitClocks;
        _sampleClock = _clocks - 2;
    }

    private void SetRegisters(in M68000Registers value)
    {
        _registers[0] = value.D0;
        _registers[1] = value.D1;
        _registers[2] = value.D2;
        _registers[3] = value.D3;
        _registers[4] = value.D4;
        _registers[5] = value.D5;
        _registers[6] = value.D6;
        _registers[7] = value.D7;
        _registers[8] = value.A0;
        _registers[9] = value.A1;
        _registers[10] = value.A2;
        _registers[11] = value.A3;
        _registers[12] = value.A4;
        _registers[13] = value.A5;
        _registers[14] = value.A6;
        _status = (ushort)(value.StatusRegister & Implemented);
        bool supervisor = (_status & Supervisor) != 0;
        _registers[15] = supervisor ? value.SupervisorStackPointer : value.UserStackPointer;
        _otherStackPointer = supervisor ? value.UserStackPointer : value.SupervisorStackPointer;
    }

    // Starts the next instruction from IR, or the refill that new registers need first.
    private void Start()
    {
        _index = 0;
        _count = 0;
        if (_refill)
        {
            // An odd program counter faults here; the frame stacks the program counter that was set (a choice no fixture
            // checks yet).
            _refill = false;
            _sequence = M68000Sequence.Refill;
            _faultPc = _pc;
            _irdAddress = _pc;
            Emit(M68000MicroKind.Prefetch);
            Emit(M68000MicroKind.PrefetchLast);
            return;
        }

        if (StartPendingException())
        {
            return;
        }

        _exceptionInProgress = false;
        _sequence = M68000Sequence.Instruction;
        _tracePending = (_status & M68000StatusBits.Trace) != 0;
        _ird = _ir;
        _irdAddress = _pc - 4;
        _instructionEnd = _irdAddress + 2;
        _faultPc = _irdAddress + 2;

        int key = _ird;
        if ((key >> 12) == 6)
        {
            // Only the branch path and displacement size change the program. The actions use the live displacement.
            int condition = (key >> 8) & 15;
            int path = condition == 1 ? 4 : Condition(condition) ? 0 : 2;
            key = OpcodeCount + path + ((key & 0xFF) == 0 ? 0 : 1);
        }

        int decoded = _decodedPrograms[key];
        if (decoded != 0)
        {
            _index = decoded >>> 8;
            _count = _index + (decoded & 0xFF);
            return;
        }

        _cacheable = true;
        Decode(_ird);
        if (_cacheable) { CacheProgram(key); }
    }

    private void CacheProgram(int key)
    {
        if (_programEnd + _count > _program.Length)
        {
            Array.Resize(ref _program, _program.Length * 2);
        }

        Array.Copy(_program, 0, _program, _programEnd, _count);
        _decodedPrograms[key] = (_programEnd << 8) | _count;
        _programEnd += _count;
    }

    private void Emit(M68000MicroKind kind, M68000Action action = default, int first = 0, int second = 0, M68000Access access = 0)
    {
        if (_byteWide
            && kind >= M68000MicroKind.Read
            && (access & (M68000Access.Byte | M68000Access.Acknowledge)) == 0)
        {
            EmitBytes(kind, access);
            return;
        }

        _program[_count++] = new(kind, action, (byte)first, (byte)second, access);
    }

    private void Act(M68000Action action, int first = 0, int second = 0) =>
        Emit(M68000MicroKind.Action, action, first, second);

    private void Idle(int clocks) => Emit(M68000MicroKind.Idle, first: clocks);

    // The 68000's function code for a cycle.
    private M68000FunctionCode FunctionCode(bool program) => (_status & Supervisor) != 0
        ? program ? M68000FunctionCode.SupervisorProgram : M68000FunctionCode.SupervisorData
        : program ? M68000FunctionCode.UserProgram : M68000FunctionCode.UserData;

    private void Read(M68000Access access)
    {
        if ((access & M68000Access.Acknowledge) != 0)
        {
            Acknowledge((_status & InterruptMask) >> 8);
            return;
        }

        uint address = (access & M68000Access.Next) != 0 ? _address + 2 : _address;
        bool program = (access & M68000Access.Program) != 0;
        bool isByte = (access & M68000Access.Byte) != 0;
        if (!isByte && (address & 1) != 0)
        {
            AddressError(address, read: true, program);
            return;
        }

        M68000BusAccess cycle = isByte
            ? M68000BusAccess.CreateByteUnchecked(FunctionCode(program), address, (access & M68000Access.Locked) != 0)
            : M68000BusAccess.CreateWordUnchecked(FunctionCode(program));

        BusResponse response = _bus.Read(address & 0xFF_FFFE, cycle, out ushort value);
        EndCycle(response);
        if (response.Ending == BusEnding.BusError)
        {
            GroupZero(BusErrorVector, address, read: true, program);
            return;
        }

        uint word = isByte ? cycle.ByteOf(value) : value;
        _data = (access & M68000Access.High) != 0
            ? (word << 16) | (_data & 0xFFFF)
            : (_data & 0xFFFF_0000) | word;
    }

    private void Write(M68000Access access)
    {
        uint address = (access & M68000Access.Next) != 0 ? _address + 2 : _address;
        bool isByte = (access & M68000Access.Byte) != 0;
        if (!isByte && (address & 1) != 0)
        {
            AddressError(address, read: false, program: false);
            return;
        }

        ushort word = (access & M68000Access.High) != 0 ? (ushort)(_data >> 16) : (ushort)_data;
        M68000BusAccess cycle;
        if (isByte)
        {
            // A byte goes out on both halves of the data bus.
            word = (ushort)((word & 0xFF) * 0x0101);
            cycle = M68000BusAccess.CreateByteUnchecked(
                FunctionCode(program: false),
                address,
                (access & M68000Access.Locked) != 0);
        }
        else
        {
            cycle = M68000BusAccess.CreateWordUnchecked(FunctionCode(program: false));
        }

        BusResponse response = _bus.Write(address & 0xFF_FFFE, cycle, word);
        EndCycle(response);
        if (response.Ending == BusEnding.BusError)
        {
            GroupZero(BusErrorVector, address, read: false, program: false);
            return;
        }

        if ((access & M68000Access.Release) != 0)
        {
            _ir = _heldIr;
        }
    }

    private void Prefetch(bool last, M68000Access access)
    {
        if ((_pc & 1) != 0)
        {
            AddressError(_pc, read: true, program: true);
            return;
        }

        BusResponse response = _bus.Read(
            _pc & 0xFF_FFFE,
            M68000BusAccess.CreateWordUnchecked(FunctionCode(program: true)),
            out ushort value);

        EndCycle(response);
        if (response.Ending == BusEnding.BusError)
        {
            // As for an address error, the queue is left as it was.
            GroupZero(BusErrorVector, _pc, read: true, program: true);
            return;
        }

        TakePrefetch(value, last, access);
    }

    // Moves the queue on by the word a prefetch read.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void TakePrefetch(ushort value, bool last, M68000Access access)
    {
        if ((access & M68000Access.Held) != 0)
        {
            _heldIr = _irc;
        }
        else if (last)
        {
            _ir = _irc;
        }

        _irc = value;
        _pc += 2;
    }

    [DoesNotReturn]
    private static void ThrowRegistersNotSet() =>
        throw new InvalidOperationException("Set the registers before stepping the 68000.");
}
