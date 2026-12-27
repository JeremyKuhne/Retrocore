// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The Xerox Alto's processor, the Alto II's or the Alto I's (<see cref="AltoModel"/>): a microcoded engine of TTL
///  parts whose sixteen tasks share one ALU, switching between them where the microcode allows. <see cref="Step"/>
///  runs one microinstruction cycle, about 170 ns.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the <i>Alto Hardware Manual</i> (Xerox PARC, May 1979); section numbers below are its. The data
///   paths are section 2.1's: the R registers, T, L, the ALU (<see cref="AltoAlu"/>), the shifter, the bus that ANDs
///   every source gated to it, and the constant ROM (2.2). Main memory's timing is the model's (2.3). Control is
///   section 2.4's: a micro program counter per task, a fetch one instruction ahead so that a branch condition ORs into
///   the NEXT field of the instruction after the one that tests it, and a task switch that takes effect one
///   instruction after <c>TASK</c>. The emulator task's own hardware (IR, SKIP, CARRY and their functions) is section
///   3.4's, with the Nova's carry and skip from section 3.1; the control RAM, its banks, M and the S registers are
///   section 8's.
///  </para>
///  <para>
///   The Alto II's memory timing, from section 2.3's rules and examples: counting the instruction that loads MAR as
///   cycle 1, a store (<c>MD&lt;-</c>) waits for cycle 3, a fetch (<c>&lt;-MD</c>) for cycle 5, and the next
///   <c>MAR&lt;-</c> for cycle 6; the processor suspends (repeats nothing, changes nothing) until then. Each store or
///   fetch of a reference to true memory goes to the other word of the pair than the last one did, the first to the
///   address MAR has: a flip-flop that each toggles and that MAR's low bit is XORed with (the memory address board's
///   <c>AIM.SIL-7</c>, 217173G, a2b). So section 2.3's double-word store/fetch stores at the address and fetches from
///   the address XOR 1. True memory is read when MAR is loaded, so a double-word exchange returns the old contents;
///   the I/O page is read at the fetch. The manual forbids two stores more: one before cycle 3, which is suspended
///   here, and one after cycle 4, which is too late for the pulse that writes the memory (WRITE, on the same sheet,
///   comes in cycle 5) and changes nothing there. Xerox's print server, Spruce, has microcode that stores in cycle 8
///   of a fetch. That the I/O page's registers still take a late store is a choice made here.
///  </para>
///  <para>
///   The Alto I's memory timing, from the same section and the control sheets of its memory interface (pages 65 and 66
///   of the plans repository's <c>AltoI_Schematics.pdf</c>): a store and a fetch both wait for cycle 5 (<c>MTX01</c>),
///   and a <c>MAR&lt;-</c> in cycles 3 and 4 for cycle 5, so a reference that is abandoned costs a cycle less than on
///   the Alto II. Nothing latches the words. A reference to an even address gets that word in cycle 5 and the odd word
///   of the pair in cycle 6; one to an odd address gets the odd word whenever it fetches. An even address's fetch after
///   cycle 6 finds nothing driving the memory's bus, whose lines are low true, and so reads 0. A store is written in
///   cycle 5; the manual says that some Alto Is were modified to store a second word, the odd one, in cycle 6, and this
///   one is. A later store changes nothing, in the I/O page too. The other differences are in the control board's
///   PROMs (<see cref="AltoControlProms"/>): <c>ACSOURCE</c> follows section 3.4's table, and <c>SWMODE</c> works in
///   any RAM-related task.
///  </para>
///  <para>
///   The instruction after a <c>RDRAM</c> or <c>WRTRAM</c> takes a cycle more, as those stop the processor's clock for one
///   (8.8). Here it runs in its first cycle and the second does nothing, which the memory counts too unless the
///   instruction loaded MAR, and in which its <c>TASK</c> looks at the wakeups again, as the task register loads at the
///   instruction's end (2.4). When the instruction waits for the memory as well, which the manual says "may yield
///   unspecified results", the stop is the first cycle of that wait: the control board's PROM input for the stop
///   (<see cref="AltoControlProms"/>'s NxtClkInh) is high for a cycle only. Parity isn't modeled.
///  </para>
/// </remarks>
/// <typeparam name="THost">What the processor connects to.</typeparam>
public sealed partial class AltoEngine<THost> where THost : IAltoEngineHost
{
    /// <summary>
    ///  The words in a bank of the control store.
    /// </summary>
    public const int BankSize = 1024;

    /// <summary>
    ///  The constant ROM's words.
    /// </summary>
    public const int ConstantRomSize = 256;

    /// <summary>
    ///  The first address of the I/O page, 177000B.
    /// </summary>
    public const ushort IoPage = 0xFE00;

    private const int NextMask = BankSize - 1;
    private const int MemoryIdle = 0xFF;
    private const int LastStoreCycle = 4;
    private const int AltoIDataCycle = 5;
    private const int RefreshRSelect = 0x1F;

    private readonly bool _altoI;
    private readonly AltoControlStoreConfiguration _configuration;
    private readonly uint[] _rom0;
    private readonly uint[]? _rom1;
    private readonly uint[][] _ram;
    private readonly ushort[] _constants;
    private readonly byte[] _bankSwitch;
    private THost _host;

    private readonly ushort[] _r = new ushort[32];
    private readonly ushort[] _s;
    private readonly int[] _mpc = new int[AltoTasks.Count];
    private readonly AltoMicrocodeBank[] _mpcBank = new AltoMicrocodeBank[AltoTasks.Count];
    private readonly int[] _sBank = new int[AltoTasks.Count];

    private int _task;
    private AltoMicroinstruction _mir;
    private int _mirTask;
    private int _mirAddress;
    private AltoMicrocodeBank _mirBank;

    private ushort _t;
    private ushort _l;
    private ushort _m;
    private bool _aluCarry;
    private ushort _ir;
    private bool _skip;
    private bool _carry;

    private ushort _mar;
    private int _memoryTask;
    private bool _memoryExtended;
    private int _memoryCycle = MemoryIdle;
    private bool _otherWord;
    private ushort _firstWord;
    private ushort _secondWord;

    private ushort _controlRamAddress;
    private bool _readRamPending;
    private ushort _readRamData;
    private bool _writeRamPending;

    // Whether the clock is stopped for the next cycle (8.8), and whether a wait for memory has already had that cycle.
    // And whether that cycle ends an instruction with TASK.
    private bool _clockStopped;
    private bool _stopWaited;
    private bool _stoppedTask;
    private ushort _writeRamAddress;
    private ushort _writeRamHigh;
    private ushort _resetMode = 0xFFFF;
    private ushort _ramRelatedTasks = 1;

    private bool _inStep;
    private bool _resetPending;

    /// <summary>
    ///  Creates the processor and boots it, every task starting in ROM0 at the address of its number.
    /// </summary>
    /// <param name="configuration">The control store's configuration.</param>
    /// <param name="rom0">ROM0's 1K microinstructions, logical (see <see cref="AltoMicroinstruction"/>).</param>
    /// <param name="rom1">ROM1's 1K, for <see cref="AltoControlStoreConfiguration.TwoKRom"/>; empty otherwise.</param>
    /// <param name="constants">The constant ROM's 256 words.</param>
    /// <param name="host">What the processor connects to.</param>
    /// <param name="model">The model, the Alto II if it isn't given.</param>
    /// <exception cref="ArgumentException">
    ///  A ROM has the wrong size for the configuration, or the Alto I is given one of the Alto II's options.
    /// </exception>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="configuration"/> or <paramref name="model"/> has no such value.
    /// </exception>
    public AltoEngine(
        AltoControlStoreConfiguration configuration,
        ReadOnlySpan<uint> rom0,
        ReadOnlySpan<uint> rom1,
        ReadOnlySpan<ushort> constants,
        THost host,
        AltoModel model = AltoModel.AltoII)
    {
        if (!Enum.IsDefined(configuration))
        {
            throw new ArgumentOutOfRangeException(nameof(configuration));
        }

        if (!Enum.IsDefined(model))
        {
            throw new ArgumentOutOfRangeException(nameof(model));
        }

        if (model == AltoModel.AltoI && configuration != AltoControlStoreConfiguration.OneKRam)
        {
            throw new ArgumentException("The Alto I has 1K of ROM and 1K of RAM.", nameof(configuration));
        }

        if (rom0.Length != BankSize)
        {
            throw new ArgumentException("ROM0 is 1K microinstructions.", nameof(rom0));
        }

        if (configuration == AltoControlStoreConfiguration.TwoKRom ? rom1.Length != BankSize : !rom1.IsEmpty)
        {
            throw new ArgumentException("ROM1 is 1K microinstructions, present only with the 2K ROM.", nameof(rom1));
        }

        if (constants.Length != ConstantRomSize)
        {
            throw new ArgumentException("The constant ROM is 256 words.", nameof(constants));
        }

        _altoI = model == AltoModel.AltoI;
        _configuration = configuration;
        _bankSwitch = AltoControlProms.BuildBankSwitch(configuration);
        _rom0 = rom0.ToArray();
        _rom1 = rom1.IsEmpty ? null : rom1.ToArray();
        int ramBanks = configuration == AltoControlStoreConfiguration.ThreeKRam ? 3 : 1;
        _ram = new uint[ramBanks][];
        for (int i = 0; i < ramBanks; i++)
        {
            _ram[i] = new uint[BankSize];
        }

        _s = new ushort[(configuration == AltoControlStoreConfiguration.ThreeKRam ? 8 : 1) * 32];
        _constants = constants.ToArray();
        _host = host;
        Reset();
    }

    /// <summary>
    ///  Gets what the processor connects to.
    /// </summary>
    public ref THost Host => ref _host;

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public AltoModel Model => _altoI ? AltoModel.AltoI : AltoModel.AltoII;

    /// <summary>
    ///  Gets the control store's configuration.
    /// </summary>
    public AltoControlStoreConfiguration Configuration => _configuration;

    /// <summary>
    ///  Gets the cycles run, suspended ones included.
    /// </summary>
    public ulong Cycles { get; private set; }

    /// <summary>
    ///  Gets whether the last cycle was suspended, waiting for memory or with the clock stopped after a <c>RDRAM</c> or
    ///  <c>WRTRAM</c>.
    /// </summary>
    public bool Suspended { get; private set; }

    /// <summary>
    ///  Gets whether the clock is stopped for the next cycle, after the instruction that follows a <c>RDRAM</c> or
    ///  <c>WRTRAM</c>.
    /// </summary>
    public bool IsClockStopped => _clockStopped;

    /// <summary>
    ///  Gets the current task register: the task whose micro program counter addresses the next fetch.
    /// </summary>
    public int CurrentTask => _task;

    /// <summary>
    ///  Gets the instruction the next cycle executes.
    /// </summary>
    public AltoMicroinstruction Instruction => _mir;

    /// <summary>
    ///  Gets the task the next cycle's instruction belongs to; it differs from <see cref="CurrentTask"/> in the
    ///  instruction after a <c>TASK</c> that switched.
    /// </summary>
    public int InstructionTask => _mirTask;

    /// <summary>
    ///  Gets the address the next cycle's instruction was fetched from.
    /// </summary>
    public int InstructionAddress => _mirAddress;

    /// <summary>
    ///  Gets the bank the next cycle's instruction was fetched from.
    /// </summary>
    public AltoMicrocodeBank InstructionBank => _mirBank;

    /// <summary>
    ///  Gets the R registers.
    /// </summary>
    public Span<ushort> R => _r;

    /// <summary>
    ///  Gets or sets T.
    /// </summary>
    public ushort T
    {
        get => _t;
        set => _t = value;
    }

    /// <summary>
    ///  Gets or sets L.
    /// </summary>
    public ushort L
    {
        get => _l;
        set => _l = value;
    }

    /// <summary>
    ///  Gets or sets M, the control RAM board's analog of L (section 8.7).
    /// </summary>
    public ushort M
    {
        get => _m;
        set => _m = value;
    }

    /// <summary>
    ///  Gets the ALU's carry from the last instruction that loaded L, which <c>ALUCY</c> tests.
    /// </summary>
    public bool AluCarry => _aluCarry;

    /// <summary>
    ///  Gets or sets the emulator's instruction register.
    /// </summary>
    public ushort IR
    {
        get => _ir;
        set => _ir = value;
    }

    /// <summary>
    ///  Gets or sets the emulator's SKIP flip-flop.
    /// </summary>
    public bool Skip
    {
        get => _skip;
        set => _skip = value;
    }

    /// <summary>
    ///  Gets or sets the emulator's CARRY flip-flop, the Nova's carry.
    /// </summary>
    public bool Carry
    {
        get => _carry;
        set => _carry = value;
    }

    /// <summary>
    ///  Gets MAR, the last memory reference's address.
    /// </summary>
    public ushort Mar => _mar;

    /// <summary>
    ///  Gets the reset mode register: bit N set starts task N in ROM0 at a reset, clear in RAM0 (section 8.4).
    /// </summary>
    public ushort ResetMode => _resetMode;

    /// <summary>
    ///  Gets or sets the RAM-related tasks, bit N for task N; the standard Alto wires only the emulator (section 8.1).
    /// </summary>
    public ushort RamRelatedTasks
    {
        get => _ramRelatedTasks;
        set => _ramRelatedTasks = value;
    }

    /// <summary>
    ///  Gets the ROM0 microinstructions.
    /// </summary>
    public ReadOnlySpan<uint> Rom0 => _rom0;

    /// <summary>
    ///  Gets a control RAM bank's microinstructions, in logical form.
    /// </summary>
    /// <param name="bank">The bank, 0-2; 1 and 2 only with the 3K RAM.</param>
    /// <returns>The bank.</returns>
    public Span<uint> Ram(int bank) => _ram[bank];

    /// <summary>
    ///  Gets a task's micro program counter: the address of the instruction it fetches next.
    /// </summary>
    /// <param name="task">The task.</param>
    /// <returns>The address, 0-1777B.</returns>
    public int GetMicroProgramCounter(int task) => _mpc[task];

    /// <summary>
    ///  Gets the bank a task fetches its next instruction from.
    /// </summary>
    /// <param name="task">The task.</param>
    /// <returns>The bank.</returns>
    public AltoMicrocodeBank GetMicrocodeBank(int task) => _mpcBank[task];

    /// <summary>
    ///  Gets a task's S register bank, 0-7 (always 0 without the 3K RAM).
    /// </summary>
    /// <param name="task">The task.</param>
    /// <returns>The bank.</returns>
    public int GetSRegisterBank(int task) => _sBank[task];

    /// <summary>
    ///  Gets an S register as the bus reads it: S register 0 reads as M.
    /// </summary>
    /// <param name="bank">The S register bank, 0-7 with the 3K RAM, else 0.</param>
    /// <param name="register">The register, 0-37B.</param>
    /// <returns>The value.</returns>
    /// <exception cref="ArgumentOutOfRangeException">There is no such bank or register.</exception>
    public ushort GetS(int bank, int register)
    {
        CheckS(bank, register, 0);
        return register == 0 ? _m : _s[(bank << 5) | register];
    }

    /// <summary>
    ///  Sets an S register.
    /// </summary>
    /// <param name="bank">The S register bank, 0-7 with the 3K RAM, else 0.</param>
    /// <param name="register">The register, 1-37B; 0 is M.</param>
    /// <param name="value">The value.</param>
    /// <exception cref="ArgumentOutOfRangeException">There is no such bank or register.</exception>
    public void SetS(int bank, int register, ushort value)
    {
        CheckS(bank, register, 1);
        _s[(bank << 5) | register] = value;
    }

    private void CheckS(int bank, int register, int lowestRegister)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan((uint)bank, (uint)(_s.Length >> 5) - 1, nameof(bank));
        ArgumentOutOfRangeException.ThrowIfLessThan(register, lowestRegister, nameof(register));
        ArgumentOutOfRangeException.ThrowIfGreaterThan(register, 0x1F, nameof(register));
    }

    /// <summary>
    ///  Resets the processor, as the boot button or <c>STARTF</c> with bus bit 0 does (sections 2.4, 3.3, 8.4, 8.7):
    ///  each task's micro program counter becomes its number, in ROM0 or RAM0 as the reset mode register says, which
    ///  then becomes all ones; the S register banks become 0 and the emulator runs. The emulator's instruction at 0 is
    ///  fetched at once, so its micro program counter is then that instruction's NEXT. Registers, the control RAM and
    ///  memory are kept. Called during a cycle (from the host), it takes effect at the cycle's end.
    /// </summary>
    public void Reset()
    {
        if (_inStep)
        {
            _resetPending = true;
            return;
        }

        for (int task = 0; task < AltoTasks.Count; task++)
        {
            _mpc[task] = task;
            _mpcBank[task] = (_resetMode & (1 << task)) != 0 ? AltoMicrocodeBank.Rom0 : AltoMicrocodeBank.Ram0;
            _sBank[task] = 0;
        }

        _resetMode = 0xFFFF;
        _memoryCycle = MemoryIdle;
        _readRamPending = false;
        _writeRamPending = false;
        _clockStopped = false;
        _stopWaited = false;
        _stoppedTask = false;

        // The emulator's reset location is the first instruction run.
        _task = AltoTasks.Emulator;
        _mirAddress = _mpc[_task];
        _mirBank = _mpcBank[_task];
        _mir = Fetch(_mirBank, _mirAddress);
        _mirTask = _task;
        _mpc[_task] = _mir.Next;
    }

    /// <summary>
    ///  Runs one microinstruction cycle: executes <see cref="Instruction"/> and fetches the next, or, if memory is not
    ///  ready for it or the clock is stopped, suspends.
    /// </summary>
    public void Step()
    {
        try
        {
            StepCore();
        }
        catch
        {
            // A host that throws leaves the instruction partly carried out; a reset it asked for is dropped.
            _inStep = false;
            _resetPending = false;
            throw;
        }
    }

    private void StepCore()
    {
        Cycles++;
        if (_clockStopped)
        {
            _clockStopped = false;
            Suspended = true;
            if (_memoryCycle is > 1 and < MemoryIdle) { _memoryCycle++; }
            if (_stoppedTask)
            {
                _stoppedTask = false;
                _task = WakenTask();
            }

            return;
        }

        if (_memoryCycle < MemoryIdle)
        {
            _memoryCycle++;
        }

        AltoMicroinstruction mi = _mir;
        int task = _mirTask;
        int f1 = mi.Function1;
        int f2 = mi.Function2;
        int bs = mi.BusSource;
        bool constant = f1 == AltoFunction1.Constant || f2 == AltoFunction2.Constant;
        bool loadsMar = f1 == AltoFunction1.LoadMar;
        bool fetchesMd = !constant && bs == AltoBusSource.ReadMemoryData;
        bool storesMd = f2 == AltoFunction2.StoreMemoryData && !loadsMar;

        bool waits = _altoI
            ? (loadsMar && _memoryCycle is 3 or 4) || ((fetchesMd || storesMd) && _memoryCycle < AltoIDataCycle)
            : (loadsMar && _memoryCycle < 6) || (fetchesMd && _memoryCycle < 5) || (storesMd && _memoryCycle < 3);

        if (waits)
        {
            Suspended = true;
            _stopWaited = _readRamPending || _writeRamPending;
            return;
        }

        Suspended = false;
        _inStep = true;
        Execute(mi, task, f1, f2, bs, constant, loadsMar, fetchesMd, storesMd);
        _inStep = false;

        if (_resetPending)
        {
            _resetPending = false;
            Reset();
        }
    }

    // The highest task that asks to run; the emulator always does.
    private int WakenTask() => BitOperations.Log2((uint)(_host.WakeupRequests | 1));

    // Stops the clock for the cycle after the instruction that a RDRAM's data or a WRTRAM's low half comes with.
    private void StopClock()
    {
        _clockStopped = !_stopWaited;
        _stopWaited = false;
    }

    /// <summary>
    ///  Executes an instruction that memory is ready for, and fetches the next.
    /// </summary>
    private void Execute(
        AltoMicroinstruction mi,
        int task,
        int f1,
        int f2,
        int bs,
        bool constant,
        bool loadsMar,
        bool fetchesMd,
        bool storesMd)
    {
        bool emulator = task == AltoTasks.Emulator;
        bool ramRelated = (_ramRelatedTasks & (1 << task)) != 0;

        // The emulator has the control RAM's functions, M and the S registers whether or not it is wired as
        // RAM-related (appendix A).
        bool controlRam = ramRelated || emulator;
        int rSelect = mi.RSelect;
        int emulatorF2 = emulator && f2 >= 8 ? f2 : 0;

        // ACSOURCE, ACDEST and DNS replace RSELECT's low bits for the R registers only (3.4).
        int rRegister = emulatorF2 switch
        {
            AltoFunction2.AcSource => (rSelect & ~3) | (((_ir >> 13) & 3) ^ 3),
            AltoFunction2.AcDestination or AltoFunction2.DoNovaShift => (rSelect & ~3) | (((_ir >> 11) & 3) ^ 3),
            _ => rSelect,
        };

        // The task's device's functions.
        int hostBusSource = !constant && !controlRam && bs is AltoBusSource.TaskSpecific3 or AltoBusSource.TaskSpecific4
            ? bs
            : 0;

        int hostF1 = f1 == AltoFunction1.Block || (f1 >= 8 && f1 >= FirstHostFunction1(emulator, ramRelated)) ? f1 : 0;
        int hostF2 = !emulator && f2 >= 8 ? f2 : 0;
        if (storesMd && !constant && bs == AltoBusSource.None)
        {
            hostBusSource = bs;
            hostF2 = f2;
        }

        AltoTaskFunctions functions = new(task, hostBusSource, hostF1, hostF2);

        // The bus: the AND of every source gated to it (2.1, 2.2). The constant ROM is gated by F1 or F2 = 7 and by
        // BS >= 4, as the printed page of 2.2 reads (its text scan reads it as "BS>4").
        ushort bus = 0xFFFF;
        if (constant || bs >= AltoBusSource.TaskSpecific4)
        {
            bus &= _constants[(rSelect << 3) | bs];
        }

        if (!constant)
        {
            switch (bs)
            {
                case AltoBusSource.ReadR:
                    bus &= _r[rRegister];
                    break;
                case AltoBusSource.LoadR:
                    bus = 0;
                    break;
                case AltoBusSource.TaskSpecific3:
                    if (controlRam)
                    {
                        bus &= rSelect == 0 ? _m : _s[(_sBank[task] << 5) | rSelect];
                    }

                    break;
                case AltoBusSource.ReadMemoryData:
                    bus &= ReadMemoryData();
                    break;
                case AltoBusSource.ReadMouse:
                    bus &= (ushort)(0xFFF0 | (_host.MouseBits & 0xF));
                    break;
                case AltoBusSource.ReadDisplacement:
                    bus &= Displacement;
                    break;
            }
        }

        if (_readRamPending)
        {
            bus &= _readRamData;
            _readRamPending = false;
            StopClock();
        }

        if (functions.Any)
        {
            bus &= _host.ReadTaskBus(functions);
        }

        ushort alu = AltoAlu.Compute(mi.AluFunction, bus, _t, _skip, out bool aluCarry);

        // The shifter, on L as the instruction began (2.1), modified by MAGIC and DNS (3.4).
        ushort shifter = f1 switch
        {
            AltoFunction1.LeftShift1 => (ushort)(_l << 1),
            AltoFunction1.RightShift1 => (ushort)(_l >> 1),
            AltoFunction1.LeftCycle8 => (ushort)((_l << 8) | (_l >> 8)),
            _ => _l,
        };

        bool novaCarry = false;
        bool novaSkip = false;
        if (emulatorF2 == AltoFunction2.Magic)
        {
            if (f1 == AltoFunction1.LeftShift1)
            {
                shifter |= (ushort)(_t >> 15);
            }
            else if (f1 == AltoFunction1.RightShift1)
            {
                shifter |= (ushort)((_t & 1) << 15);
            }
        }
        else if (emulatorF2 == AltoFunction2.DoNovaShift)
        {
            shifter = NovaShift(f1, out novaCarry, out novaSkip);
        }

        // NEXT modifiers, ORed into the NEXT of the instruction fetched at this cycle's end (2.4).
        int next = f2 switch
        {
            AltoFunction2.BusIsZero => bus == 0 ? 1 : 0,
            AltoFunction2.ShifterIsNegative => shifter >> 15,
            AltoFunction2.ShifterIsZero => shifter == 0 ? 1 : 0,
            AltoFunction2.Bus => bus & NextMask,
            AltoFunction2.AluCarry => _aluCarry ? 1 : 0,
            _ => 0,
        };

        next |= emulatorF2 switch
        {
            AltoFunction2.BusOdd => bus & 1,
            AltoFunction2.LoadIr => ((bus >> 12) & 8) | ((bus >> 8) & 7),
            AltoFunction2.IrDispatch => IrDispatch(),
            AltoFunction2.AcSource => AcSourceDispatch(),
            _ => 0,
        };

        if (functions.Any)
        {
            next |= _host.TaskNextModifier(functions, bus) & NextMask;
        }

        // The end of the cycle: every register loads at once from what was computed.
        ushort oldM = _m;
        // DNS itself "causes a store into R unless IR[12] is set" (3.4), whatever BS is.
        bool storesR = emulatorF2 == AltoFunction2.DoNovaShift ? !NoLoad : !constant && bs == AltoBusSource.LoadR;
        if (storesR)
        {
            _r[rRegister] = shifter;
        }

        if (!constant && controlRam && bs == AltoBusSource.TaskSpecific4 && rSelect != 0)
        {
            _s[(_sBank[task] << 5) | rSelect] = oldM;
        }

        if (mi.LoadT)
        {
            _t = AltoAlu.LoadsTFromAlu(mi.AluFunction) ? alu : bus;
            if (controlRam)
            {
                // The control RAM address register loads whenever T does (8.2); only for the tasks that use it here.
                _controlRamAddress = alu;
            }
        }

        if (mi.LoadL)
        {
            _l = alu;
            _aluCarry = aluCarry;
            if (controlRam)
            {
                _m = alu;
            }
        }

        if (_writeRamPending)
        {
            // WRTRAM's low half is this instruction's ALU output (8.2).
            WriteControlRam(_writeRamAddress, _writeRamHigh, alu);
            _writeRamPending = false;
            StopClock();
        }

        if (loadsMar)
        {
            StartMemoryReference(task, alu, f2 == AltoFunction2.StoreMemoryData, rSelect == RefreshRSelect);
        }
        else if (_altoI)
        {
            if (storesMd && AltoIWordAddress() is { } wordAddress)
            {
                _host.WriteMemory(_memoryTask, wordAddress, extended: false, bus);
            }
        }
        else if (storesMd && (_memoryCycle <= LastStoreCycle || _mar >= IoPage))
        {
            _host.WriteMemory(_memoryTask, (ushort)(_mar ^ (_otherWord ? 1 : 0)), _memoryExtended, bus);
        }

        // The I/O page's addresses have no other word; an instruction that both stores and fetches toggles nothing.
        if (!loadsMar && storesMd != fetchesMd && _mar < IoPage)
        {
            _otherWord = !_otherWord;
        }

        if (emulatorF2 == AltoFunction2.DoNovaShift)
        {
            if (!NoLoad)
            {
                _carry = novaCarry;
            }

            _skip |= novaSkip;
        }
        else if (emulatorF2 == AltoFunction2.LoadIr)
        {
            _ir = bus;
            _skip = false;
        }

        bool switchMode = false;
        bool readRam = false;
        if (controlRam && f1 >= 8)
        {
            switch (f1)
            {
                case AltoFunction1.SwitchMode:
                    switchMode = true;
                    break;
                case AltoFunction1.WriteRam:
                    _writeRamPending = true;
                    _writeRamAddress = _controlRamAddress;
                    _writeRamHigh = _m;
                    break;
                case AltoFunction1.ReadRam:
                    readRam = true;
                    break;
                case AltoFunction1.LoadResetMode:
                    if (!emulator && _configuration == AltoControlStoreConfiguration.ThreeKRam)
                    {
                        _sBank[task] = (bus >> 1) & 7;
                    }
                    else
                    {
                        _resetMode = bus;
                    }

                    break;
                case AltoFunction1.LoadEmulatorSBank:
                    if (emulator && _configuration == AltoControlStoreConfiguration.ThreeKRam)
                    {
                        _sBank[task] = (bus >> 1) & 7;
                    }

                    break;
            }
        }

        if (functions.Any)
        {
            _host.ExecuteTaskFunctions(functions, bus);
        }

        // Fetch the next instruction for the current task register's task.
        int fetchTask = _task;
        int address = _mpc[fetchTask];
        AltoMicrocodeBank bank = _mpcBank[fetchTask];
        AltoMicrocodeBank fetchedBank = bank;
        AltoMicroinstruction fetched = Fetch(bank, address);

        if (readRam)
        {
            _readRamData = ReadControlStore(_controlRamAddress, address);
            _readRamPending = true;
        }

        int nextAddress = fetched.Next | next;
        if (switchMode && fetchTask == task)
        {
            bank = AltoControlProms.SwitchBank(
                _bankSwitch, _configuration, emulator || _altoI, bank, nextAddress);
        }

        _mpc[fetchTask] = nextAddress;
        _mpcBank[fetchTask] = bank;
        _mir = fetched;
        _mirTask = fetchTask;
        _mirAddress = address;
        _mirBank = fetchedBank;

        if (f1 == AltoFunction1.Task)
        {
            _task = WakenTask();
            _stoppedTask = _clockStopped;
        }
    }
}
