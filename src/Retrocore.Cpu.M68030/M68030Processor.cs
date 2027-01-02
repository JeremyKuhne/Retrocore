// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M68030.M68030StatusBits;

namespace Retrocore.Cpu.M68030;

/// <summary>
///  A Motorola 68030 on a machine's bus: its instructions, both caches, its exceptions, and the time they take.
/// </summary>
/// <typeparam name="TBus">
///  The machine's bus. A struct lets the processor's code for it be compiled into one piece.
/// </typeparam>
/// <remarks>
///  <para>
///   Written from the MC68030 User's Manual, second edition (Motorola, 1989). One step is a whole instruction or the
///   start of an exception. Its clocks are the manual's instruction timing tables (11.6), with the overlap of an
///   instruction's head and the tail of the one before it (equation 11-2), the data cache's effect (11.4), and the
///   wait states of the machine's memory. Instruction words that aren't in the instruction cache, and writes, use the
///   bus while the processor goes on, and a cycle waits for the bus to be free. The comments say what the
///   manual leaves open.
///  </para>
///  <para>
///   An instruction whose bus cycle fails takes the bus error exception, and <c>RTE</c> from it goes on with that
///   cycle, as the 68030 does: the stack frame keeps what the instruction had read, and no operand cycle that worked
///   is run again. The instruction's own words are read again, where the 68030 has them in the frame. Only
///   <c>TAS</c>, <c>CAS</c> and <c>CAS2</c> start over, as the manual says.
///  </para>
///  <para>
///   The memory management unit is the manual's section 9. An <see cref="M68882"/> can be beside the processor; the
///   instructions of other coprocessors take the F-line exception.
///  </para>
/// </remarks>
public sealed partial class M68030Processor<TBus> where TBus : IM68030Bus
{
    private const int A7 = 15;
    private const int StoppedClocks = 4;

    private TBus _bus;
    private M68030RegisterFile _registers;

    // The stack pointers that aren't A7 now. The one that is A7 is in _registers alone.
    private uint _userStack;
    private uint _interruptStack;
    private uint _masterStack;

    // The status register's upper byte, in place.
    private uint _system = Supervisor | InterruptMask;

    // The condition codes: N is the top bit of _n, V that of _v; Z is set when _z is zero; C and X are 0 or 1.
    private uint _n;
    private uint _z = 1;
    private uint _v;
    private uint _c;
    private uint _x;

    private uint _pc;
    private uint _vectorBase;
    private uint _sourceFunctionCode;
    private uint _destinationFunctionCode;

    // CACR, and what of it counts while CDIS may be asserted.
    private uint _cacheRegister;
    private uint _cacheControl;
    private uint _cacheAddress;

    private bool _ready;
    private bool _halted;
    private bool _stopped;
    private bool _resetPending;

    /// <summary>
    ///  Creates a 68030 on a bus. Call <see cref="Reset"/>, or set <see cref="Registers"/>, before the first step.
    /// </summary>
    /// <param name="bus">The machine's bus.</param>
    /// <param name="coprocessor">
    ///  The floating-point coprocessor, or null for a machine without one, where its instructions take the F-line
    ///  exception.
    /// </param>
    public M68030Processor(TBus bus, M68882? coprocessor = null)
    {
        ArgumentNullException.ThrowIfNull(bus);
        _bus = bus;
        _coprocessor = coprocessor;
    }

    /// <summary>
    ///  Gets the machine's bus.
    /// </summary>
    public ref readonly TBus Bus => ref _bus;

    /// <summary>
    ///  Gets the clocks since the processor was made, at the end of the last step. During a bus cycle, about when it
    ///  starts; a cycle that the processor doesn't wait for can be given a clock some way off.
    /// </summary>
    public ulong Clocks => (ulong)_clocks;

    /// <summary>
    ///  Gets or sets what the <c>RESET</c> instruction resets: the devices. Neither the processor nor its coprocessor is one
    ///  unless the machine wires the coprocessor so.
    /// </summary>
    public Action? DevicesReset { get; set; }

    /// <summary>
    ///  Gets or sets whether CDIS is asserted: neither cache is used, whatever CACR says, and both keep what they have
    ///  (MC68030UM 5.11.1).
    /// </summary>
    public bool CachesDisabled
    {
        get;
        set
        {
            field = value;
            UpdateCacheControl();
        }
    }

    /// <summary>
    ///  Gets whether a double bus fault has halted the processor. Only a reset starts it again, or setting
    ///  <see cref="Registers"/>.
    /// </summary>
    public bool IsHalted => _halted;

    /// <summary>
    ///  Gets whether the processor waits for an interrupt after a <c>STOP</c>.
    /// </summary>
    public bool IsStopped => _stopped;

    /// <summary>
    ///  Gets whether the processor is in supervisor mode.
    /// </summary>
    public bool IsSupervisor => (_system & Supervisor) != 0;

    /// <summary>
    ///  Gets or sets the registers. Setting them starts at the new program counter, with what the caches hold kept.
    /// </summary>
    /// <exception cref="ArgumentException">The program counter is odd.</exception>
    public M68030Registers Registers
    {
        get => new()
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
            UserStackPointer = ReadStackPointer(0),
            InterruptStackPointer = ReadStackPointer(Supervisor),
            MasterStackPointer = ReadStackPointer(Supervisor | Master),
            ProgramCounter = _pc,
            StatusRegister = (ushort)StatusRegister,
            VectorBase = _vectorBase,
            SourceFunctionCode = (byte)_sourceFunctionCode,
            DestinationFunctionCode = (byte)_destinationFunctionCode,
            CacheControl = _cacheRegister,
            CacheAddress = _cacheAddress,
            CpuRootPointer = _cpuRoot,
            SupervisorRootPointer = _supervisorRoot,
            TranslationControl = _translationControl,
            TransparentTranslation0 = _transparent0,
            TransparentTranslation1 = _transparent1,
            TranslationStatus = (ushort)_translationStatus
        };
        set
        {
            if ((value.ProgramCounter & 1) != 0)
            {
                throw new ArgumentException("The program counter is odd.", nameof(value));
            }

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
            _registers[A7] = value.A7;
            _userStack = value.UserStackPointer;
            _interruptStack = value.InterruptStackPointer;
            _masterStack = value.MasterStackPointer;
            _system = (uint)value.StatusRegister & M68030StatusBits.System;
            ConditionCodes = value.StatusRegister;
            _vectorBase = value.VectorBase;
            _sourceFunctionCode = value.SourceFunctionCode & 7u;
            _destinationFunctionCode = value.DestinationFunctionCode & 7u;
            _cacheRegister = value.CacheControl & CacheControlKept;
            UpdateCacheControl();
            _cacheAddress = value.CacheAddress;
            SetTranslation(in value);
            _ready = true;
            _halted = false;
            _stopped = false;
            _resetPending = false;
            _faultInProgress = false;
            _resume = false;
            _replay = 0;
            _resumePushed = 0;
            _pc = value.ProgramCounter;
            _refill = true;
        }
    }

    // The whole status register.
    private uint StatusRegister => _system | ConditionCodes;

    // X, N, Z, V and C in the status register's low bits.
    private uint ConditionCodes
    {
        get => (_x << 4) | (_n >> 31 << 3) | (_z == 0 ? 4u : 0) | (_v >> 31 << 1) | _c;
        set
        {
            _x = (value >> 4) & 1;
            _n = value << 28;
            _z = ~value & 4;
            _v = value << 30;
            _c = value & 1;
        }
    }

    /// <summary>
    ///  Asserts RESET, for the coprocessor too: the next step reads the first stack pointer and program counter.
    /// </summary>
    public void Reset()
    {
        _resetPending = true;
        _ready = true;
        _halted = false;
        _stopped = false;
        _faultInProgress = false;
        _resume = false;
        _replay = 0;
        _resumePushed = 0;
        _refill = false;
        _nonMaskablePending = false;
        _coprocessor?.Reset();
    }

    /// <summary>
    ///  Runs one instruction, or starts one exception. A stopped or halted processor lets four clocks pass, and one that
    ///  waits for the coprocessor up to forty before it tries the instruction again.
    /// </summary>
    /// <exception cref="InvalidOperationException">
    ///  Neither a reset nor <see cref="Registers"/> has set the registers.
    /// </exception>
    public void Step()
    {
        if (!_ready)
        {
            throw new InvalidOperationException("The registers are not set. Reset the processor, or set them.");
        }

        if (_halted || (_stopped && !_resetPending && !InterruptDue()))
        {
            _clocks += StoppedClocks;
            return;
        }

        try
        {
            if (_resetPending)
            {
                TakeReset();
                return;
            }

            if (_refill)
            {
                _refill = false;
                _instruction = _pc;
                Jump(_pc);
            }

            if (InterruptDue())
            {
                _stopped = false;
                TakeInterrupt();
                return;
            }

            Run(_system);
            while (_resume)
            {
                // RTE goes straight on with the instruction that a bus fault left.
                _resume = false;
                _replay = _resumeReplay;
                _progress = _resumeProgress;
                _partialCount = _resumePartialCount;
                _partial = _resumePartial;
                Run(_resumeTracedBy);
                if (!_resume) { _resumePushed = 0; }
            }
        }
        catch (M68030BusFault)
        {
            TakeBusFault();
        }
    }

    /// <summary>
    ///  Lets a stopped processor's steps pass at once, when nothing can end the stop.
    /// </summary>
    /// <param name="steps">The steps.</param>
    /// <returns>Whether they passed; false leaves everything as it was.</returns>
    public bool TryIdle(int steps)
    {
        if (steps <= 0 || !_stopped || _halted || _resetPending || InterruptDue()) { return false; }

        _clocks += StoppedClocks * (long)steps;
        return true;
    }

    // One instruction, and the trace exception after it.
    private void Run(uint tracedBy)
    {
        _instruction = _pc;
        _startSystem = _system;
        _tracedBy = tracedBy;
        _step = 0;
        _undoCount = 0;
        _flowChanged = false;
        _isTraced = true;
        uint opcode = FetchWord();
        Execute(opcode);
        _replay = 0;
        _progress = 0;
        if ((tracedBy & (TraceAll | TraceFlow)) != 0) { Trace(tracedBy); }
    }

    // Changes the status register's upper byte, and A7 with it. The caller refills the pipe where the 68030 does.
    private void SetSystem(uint value)
    {
        value &= M68030StatusBits.System;
        if (((value ^ _system) & (Supervisor | Master)) != 0)
        {
            WriteStackPointer(_system, _registers[A7]);
            _system = value;
            _registers[A7] = StoredStackPointer(value);
        }
        else
        {
            _system = value;
        }
    }

    private uint StoredStackPointer(uint system) => (system & Supervisor) == 0 ? _userStack
        : (system & Master) != 0 ? _masterStack : _interruptStack;

    private bool IsActiveStack(uint system) =>
        StackOf(system) == StackOf(_system);

    // Which stack a status register has as A7: 0 the user's, 1 the interrupt stack, 2 the master stack.
    private static int StackOf(uint system) => (system & Supervisor) == 0 ? 0 : (system & Master) == 0 ? 1 : 2;

    // The stack pointer that a status register with these bits has as A7.
    private uint ReadStackPointer(uint system) =>
        IsActiveStack(system) ? _registers[A7] : StoredStackPointer(system);

    private void WriteStackPointer(uint system, uint value)
    {
        if (IsActiveStack(system)) { _registers[A7] = value; }

        switch (StackOf(system))
        {
            case 0:
                _userStack = value;
                break;
            case 1:
                _interruptStack = value;
                break;
            default:
                _masterStack = value;
                break;
        }
    }
}
