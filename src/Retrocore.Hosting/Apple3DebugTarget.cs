// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using Retrocore.Machines;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Chips.ProFile;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The Apple III as the debugger sees it: a 6502, banked memory, the screen, the keyboard and four drives.
/// </summary>
/// <remarks>
///  <para>
///   Memory views and references can name a bank: <c>system</c>, <c>bank0</c> on up, <c>rom</c>, or an X-byte from
///   <c>x80</c> to <c>x8F</c> for the 64K that X-byte reaches, as SOS writes an extended address. A breakpoint on
///   <c>bank2:$2000</c> stops only while bank 2 is switched in.
///  </para>
///  <para>
///   With the SoftCard /// in a slot, its Z80 is its own thread, and <c>z80</c> is memory as the Z80 sees it, through
///   the card's mapping PROM and then the 6502's view.
///  </para>
/// </remarks>
internal sealed partial class Apple3DebugTarget : DebugTargetBase, IZ80CardHost, IMediaSkipTarget
{
    private const byte BrkOpcode = 0x00;
    private const byte JsrOpcode = 0x20;

    private static readonly DebugRegisters s_registers = new(M6502Isa.Description);

    private readonly Apple3Machine _machine;
    private ApplePascalRuntime? _pascal;
    private ILanguageRuntime[]? _runtimes;
    private readonly DebugCallStack _calls;
    private readonly byte[] _pixels;

    // The monitor the video is shown on, which the video draws for; a monochrome one's phosphor is lit afterwards.
    private string _screen = DebugScreens.Color;
    private DebugAudioSink? _sound;
    private bool _resetPending;
    private SosDriverModules? _sosDrivers;
    private BusinessBasicModules? _basicModules;
    private bool _fastIo;

    // The beam positions scanline breakpoints stop at, as lines times 65 plus columns, and the next one due: when, by
    // the machine's time, the beam starts its column.
    private int[] _beamBreaks = [];
    private long _nextBeamTime = long.MaxValue;
    private int _nextBeamPosition;

    /// <summary>
    ///  Creates the target for a launched Apple III.
    /// </summary>
    /// <param name="machine">The machine.</param>
    internal Apple3DebugTarget(Apple3Machine machine)
    {
        _machine = machine;
        Apple3Bus bus = machine.Bus;
        _calls = new(() => bus.StackOffset, (page, offset) => bus.Ram[page + offset]);
        _pixels = new byte[machine.Video.Width * machine.Video.Height * 4];
        Screen = Screens[0];
        Requests = new Dictionary<string, Func<JsonObject, JsonObject>>
        {
            ["retro/video"] = args => VideoFrame(args.Bool("scanned") ?? false),
            ["apple3/beam"] = _ => Beam(),
            ["apple3/disk"] = _ => DiskState(),
            ["apple3/sound"] = args =>
            {
                SetSound(args.String("mode") ?? throw new ArgumentException("mode is required."));
                return new JsonObject { ["mode"] = _sound is null ? "off" : "speaker" };
            },
            ["apple3/button"] = args =>
            {
                int button = args.Int("button") ?? throw new ArgumentException("button is required.");
                bool pressed = args.Bool("pressed") ?? throw new ArgumentException("pressed is required.");
                Apple3Modifiers key = button == 0 ? Apple3Modifiers.OpenApple : Apple3Modifiers.SolidApple;
                machine.Bus.Modifiers = pressed ? machine.Bus.Modifiers | key : machine.Bus.Modifiers & ~key;
                return new JsonObject { ["button"] = button, ["pressed"] = pressed };
            },
            ["apple3/fastDisk"] = args =>
            {
                FastDisk = args.Bool("enabled") ?? throw new ArgumentException("enabled is required.");
                return new JsonObject { ["fastDisk"] = FastDisk };
            }
        };
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal Apple3Machine Machine => _machine;

    /// <summary>
    ///  Gets the built-in drive, .D1, which the boot ROM boots.
    /// </summary>
    internal Apple2FloppyDrive BootDrive => _machine.Drives[0];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Its BASIC, then Apple III Pascal.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<ILanguageRuntime> Runtimes => _runtimes ??= [.. base.Runtimes, Pascal];

    /// <summary>
    ///  Gets Apple III Pascal's p-machine on this machine, which <see cref="Runtimes"/> lists after its BASIC.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>SOS.INTERP</c> loads below the SOS kernel, in the bank switched in at <c>$2000-$9FFF</c> and above.
    ///  </para>
    /// </remarks>
    internal ApplePascalRuntime Pascal => _pascal ??= new ApplePascalRuntime(
        this,
        "Apple III Pascal",
        new Apple3PascalMemory(_machine.Bus),
        _machine.Bus.Peek,
        [],
        (0x2000, 0xC000),
        extended: true,
        () => (ushort)(_machine.Bus.ZeroPage << 8),
        () => _machine.Drives.Select(drive => drive.Disk).OfType<WozDisk>(),
        () => CycleCount);

    /// <summary>
    ///  Gets or sets whether running outpaces the clock while a drive's motor turns.
    /// </summary>
    internal bool FastDisk { get; set; } = true;

    /// <summary>
    ///  Gets the directory of the SDK's Apple III sources the launch named, or null for the copy beside the host.
    /// </summary>
    internal string? SdkRoms { get; init; }

    /// <summary>
    ///  Gets whether the boot ROM is the SDK's build, or a dump of the same bytes, so its source applies.
    /// </summary>
    internal bool RomMatchesSource { get; init; } = true;

    /// <summary>
    ///  Gets whether the boot ROM was built from the SDK's sources rather than loaded from MAME's dump.
    /// </summary>
    internal bool BuiltRom { get; init; }

    /// <inheritdoc/>
    public override string ThreadName => "Apple III 6502";

    /// <inheritdoc/>
    public override string Cpu => nameof(ProcessorVariant.Mos6502);

    /// <inheritdoc/>
    public override InstructionSet InstructionSet => M6502Isa.Get(ProcessorVariant.Mos6502);

    /// <inheritdoc cref="IProgramService.CharacterSet"/>
    public override Machines.ICharacterSet? CharacterSet => _machine.Video;

    /// <inheritdoc/>
    public override DebugRegisters Registers => s_registers;

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => _machine.LastCycle;

    /// <inheritdoc/>
    public override DebugFrame Frame => M6502Frames.Of(_machine.Processor.Registers);

    /// <inheritdoc/>
    public override int StackPointer => _machine.Processor.Registers.StackPointer;

    /// <inheritdoc/>
    public override uint ProgramCounter
    {
        get => _machine.Processor.Registers.ProgramCounter;
        set
        {
            ProcessorRegisters registers = _machine.Processor.Registers;
            registers.ProgramCounter = (ushort)value;
            _machine.Processor.Registers = registers;
        }
    }

    /// <inheritdoc/>
    public override bool IsInstructionBoundary => _machine.Processor.IsInstructionBoundary && !IsIdle;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A 6502 waiting in WAI for an interrupt. The Apple III's 6502 has no WAI, so it is never idle; the check keeps
    ///   the stop rule the other 6502 targets have.
    ///  </para>
    /// </remarks>
    public override bool IsIdle => _machine.Processor.Status == ProcessorExecutionStatus.Waiting;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While the SoftCard ///'s Z80 has the bus, the card holds the 6502 at its next opcode fetch.
    ///  </para>
    /// </remarks>
    public override bool IsHeld =>
        _machine.Bus.SoftCard is { OwnsBus: true } && _machine.Processor.IsInstructionBoundary;

    /// <inheritdoc/>
    public override bool IsTakingInterrupt => _machine.Processor.IsTakingInterrupt;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   S is a byte: the stack is page one.
    ///  </para>
    /// </remarks>
    public override int StackMask => 0xFF;

    /// <inheritdoc/>
    public override bool InInstruction => _machine.Processor.CurrentOpCode is not null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The machine's cycles, which go on while the SoftCard /// holds the 6502.
    ///  </para>
    /// </remarks>
    public override ulong CycleCount => _machine.Cycles;

    /// <inheritdoc/>
    public override IMachineClock Clock => _machine;

    /// <inheritdoc/>
    public override IMemoryInspection MemoryInspection => _machine;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 1.4 MHz the Service Reference Manual gives as the III's average, which cycle budgets, typing and
    ///   throughput count in. The 6502 runs at 1 or 2 MHz as the environment register and the beam allow, so pacing
    ///   uses <see cref="MachineHertz"/>, and <see cref="CyclesWithin"/> counts from the master clock.
    ///  </para>
    /// </remarks>
    public override int ClockHertz => Clock.ReferenceHertz;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The slot clock's ticks, which the VIAs and the sound run at.
    ///  </para>
    /// </remarks>
    public override ulong MachineTicks => Clock.Ticks;

    /// <inheritdoc/>
    public override double MachineHertz => Clock.TicksPerSecond.Hertz;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Counted from the master clock, as a 2 MHz cycle is shorter than a tick and <see cref="MachineTicks"/> leaves
    ///   out the part of the current one already gone.
    ///  </para>
    /// </remarks>
    public override int CyclesWithin(ulong ticks, int maximum) => Clock.CyclesWithin(ticks, maximum);

    /// <inheritdoc/>
    public override bool Accelerated => FastDisk && _machine.Drives.Any(drive => drive.Head.Motor);

    /// <inheritdoc/>
    public override IDebugCallStack CallStack => _calls;

    /// <inheritdoc cref="IProgramLoader.DefaultLoadAddress"/>
    public override int DefaultLoadAddress => 0x2000;

    /// <inheritdoc cref="IProgramLoader.ProgramArea"/>
    public override Enum ProgramArea => Apple3MemoryArea.Bank0;

    /// <inheritdoc cref="IProgramService.ContractModel"/>
    public override string ContractModel => "Apple3";

    /// <inheritdoc/>
    public override IReadOnlyList<string> UsedRegisters { get; } = ["A", "X", "Y"];

    /// <inheritdoc/>
    public override (string Name, ushort Start, int Length) MemoryScope => ("Zero page", 0, 256);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   With the SoftCard ///, <c>z80</c> is memory as its Z80 sees it.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugMemoryBank> Banks
    {
        get
        {
            _banks ??= CreateBanks();
            if (SoftCard is not { } softCard) { return _banks; }
            if (_softCardBanks?[^1] != softCard.Bank) { _softCardBanks = [.. _banks, softCard.Bank]; }
            return _softCardBanks;
        }
    }

    private List<DebugMemoryBank>? _banks;
    private DebugMemoryBank[]? _softCardBanks;
    private SoftCardDebugProcessor? _softCard;

    /// <summary>
    ///  Gets the SoftCard Z80's view of the machine while a SoftCard is installed, else null.
    /// </summary>
    internal SoftCardDebugProcessor? SoftCard
    {
        get
        {
            if (_machine.Bus.SoftCard is not { } card) { return null; }
            if (_softCard?.Card != card)
            {
                _softCard = new(this, card, "SoftCard /// Z80", "The memory the SoftCard ///'s Z80 sees");
            }

            return _softCard;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   This CPU, then the SoftCard's Z80 while one is installed.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDebugProcessor> Processors
    {
        get
        {
            SoftCardDebugProcessor? z80 = SoftCard;
            if (_processors is null || (_processors.Length == 2 ? _processors[1] != z80 : z80 is not null))
            {
                _processors = z80 is null ? [this] : [this, z80];
            }

            return _processors;
        }
    }

    // The last list of processors, kept while the SoftCard's Z80 is the same.
    private IDebugProcessor[]? _processors;

    /// <inheritdoc/>
    public override IDebugProcessor ActiveProcessor =>
        _machine.Bus.SoftCard is { OwnsBus: true } && SoftCard is { } z80 ? z80 : this;

    /// <inheritdoc/>
    public Z80Card? InstalledZ80Card => _machine.Bus.SoftCard;

    /// <inheritdoc cref="IDeviceService.Requests"/>
    public override IReadOnlyDictionary<string, Func<JsonObject, JsonObject>> Requests { get; }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<Machines.Devices.IDevice> InstalledDevices => _machine.Devices;

    /// <inheritdoc/>
    public override byte Peek(uint address) => _machine.Bus.Peek((ushort)address);

    /// <inheritdoc/>
    public override Enum ReadArea(uint address) => _machine.Bus.ReadArea((ushort)address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack pointer points into the stack page, which the debugger shows as page one.
    ///  </para>
    /// </remarks>
    public override int? PointsTo(IsaRegister register, long value) => register.Name == "S"
        ? 0x100 | (int)(value & 0xFF)
        : base.PointsTo(register, value);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Finishing a cycle the Z80's view started may run no 6502 cycle, and fetches no opcode.
    ///  </para>
    /// </remarks>
    public override bool StepCycle()
    {
        Advance(tState: false);
        return Stepped && _machine.Processor.FetchedOpcode;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Z80 keeps its own clock, twice the slots', so a cycle holds one to three of its T-states.
    ///  </para>
    /// </remarks>
    public void StepTState() => Advance(tState: true);

    /// <inheritdoc/>
    public bool StartsCycle => !_machine.MidCycle;

    /// <inheritdoc/>
    public bool Stepped { get; private set; }

    // Steps the machine and observes what the 6502 ran, if it stepped: while the SoftCard /// holds it, it runs no
    // cycle, but it runs beside the Z80 while the Z80 finishes an instruction after giving the bus back.
    private void Advance(bool tState)
    {
        ProcessorRegisters before = _machine.Processor.Registers;
        bool wasBoundary = _machine.Processor.IsInstructionBoundary;
        ulong cycles = _machine.Processor.CycleCount;
        if (tState)
        {
            _machine.StepTState();
        }
        else
        {
            _machine.StepCycle();
        }

        Stepped = _machine.Processor.CycleCount != cycles;
        if (Stepped)
        {
            _calls.Observe(_machine.LastCycle, before, _machine.Processor.Registers, wasBoundary, _machine.Processor.IsInstructionBoundary);
        }

        IMos6502Core.ThrowIfStopped(_machine.Processor.Status, _machine.Processor.IsJammed);
    }

    /// <inheritdoc/>
    public override void RunCycles(int cycles)
    {
        for (int count = 0; count < cycles; count++) { _machine.StepCycle(); }
        _calls.Reset();
        FindNextBeamBreak();
        IMos6502Core.ThrowIfStopped(_machine.Processor.Status, _machine.Processor.IsJammed);
    }

    /// <inheritdoc/>
    public IDevice? RunMediaCycles(int cycles, MediaSpeedPolicy speed)
    {
        IDevice? skipped = null;
        for (int count = 0; count < cycles; count++)
        {
            speed.TrySkip(out IDevice? device);
            skipped = device ?? skipped;
            _machine.StepCycle();
        }

        // This forgets the calls, looks for the next beam stop, and throws if the processor has stopped.
        RunCycles(cycles: 0);
        return skipped;
    }

    /// <inheritdoc/>
    public override bool HasBeam => true;

    /// <summary>
    ///  Gets the machine's name: the Apple III or the Apple III Plus.
    /// </summary>
    private string ModelName => _machine.IsPlus ? "Apple III Plus" : "Apple III";

    /// <inheritdoc/>
    public override int BeamLines => _machine.LinesPerFrame;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A frame is counted in the slot clock's ticks. An interlaced picture's second field is a line shorter
    ///   than its first, so their mean, half a line shorter than the first, is taken.
    ///  </para>
    /// </remarks>
    public override double FramesPerSecond =>
        MachineHertz / (_machine.Video.CyclesPerFrame * (1 - (_machine.Interlaced ? 0.5 / _machine.LinesPerFrame : 0)));

    /// <inheritdoc/>
    public override void SetBeamBreaks(IReadOnlyCollection<int> positions)
    {
        _beamBreaks = [.. positions.Distinct()];
        FindNextBeamBreak();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A column is a state of the slot clock and the 6502's cycles are not in step with it, so the break comes at the
    ///   first cycle that starts once the beam has reached the column. A cycle that spans the start of two positions'
    ///   columns gives the second at the next call, a cycle later when the first did not stop. A break two
    ///   cycles late was passed by cycles stepped without asking, as to finish a BASIC statement, and is not reported.
    ///  </para>
    /// </remarks>
    public override int? CycleBreak()
    {
        if (_machine.Time < _nextBeamTime) { return null; }
        if (_machine.Time - _nextBeamTime > 2 * Apple3Machine.SlowCycle)
        {
            FindNextBeamBreak();
            return null;
        }

        int position = _nextBeamPosition;
        FindNextBeamBreak(_nextBeamTime);
        return position;
    }

    // Finds the position the beam next reaches after a time, by default now.
    private void FindNextBeamBreak(long? after = null)
    {
        long now = _machine.Time;
        long from = after ?? now;
        _nextBeamTime = long.MaxValue;
        foreach (int position in _beamBreaks)
        {
            // From now, or before that when it passed since the time asked about.
            long time = now + _machine.TimeToBeam(
                position / Apple3Machine.LineColumns,
                position % Apple3Machine.LineColumns,
                since: now - from);

            if (time < _nextBeamTime)
            {
                _nextBeamTime = time;
                _nextBeamPosition = position;
            }
        }
    }

    /// <inheritdoc/>
    public override (uint Target, int Length)? CallAt(uint address) =>
        Peek(address) == JsrOpcode ? ((ushort)(Peek((ushort)(address + 1)) | (Peek((ushort)(address + 2)) << 8)), 3) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A BRK traps unless it is an SOS call: see <see cref="SosCalls"/>. SOS's debug call, <c>BRK $FE</c>, traps
    ///   too, since a program makes it to be stopped.
    ///  </para>
    /// </remarks>
    public override string? Trap(uint address)
    {
        if (Peek(address) != BrkOpcode) { return null; }
        byte zeroPage = _machine.Bus.ZeroPage;
        byte number = Peek((ushort)(address + 1));
        return zeroPage != SosCalls.CallerZeroPage
            ? $"BRK at ${address:X4}, with zero page at ${zeroPage:X2}00 rather than an SOS caller's ${SosCalls.CallerZeroPage:X2}00."
            : number == SosCalls.DebugCall
                ? $"SOS debug call (BRK ${number:X2}) at ${address:X4}."
                : SosCalls.Name(number) is null ? $"BRK at ${address:X4}: ${number:X2} is not an SOS call." : null;
    }

    /// <inheritdoc/>
    public override IReadOnlyList<SystemCallSet> SystemCallSets { get; } = [SosCalls.Set];

    /// <inheritdoc/>
    public override SystemCall? SystemCall(uint address)
    {
        if (Peek(address) != BrkOpcode || _machine.Bus.ZeroPage != SosCalls.CallerZeroPage) { return null; }
        byte number = Peek((ushort)(address + 1));
        return SosCalls.Name(number) is null ? null : new(SosCalls.Set, number);
    }

    /// <inheritdoc/>
    public override string? DescribeSystemCall(uint address) =>
        SystemCall(address) is { } call ? SosCalls.Describe((byte)call.Number, (ushort)address, ReadFar) : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Extended addressing applies above the zero page; with X-byte 0, or below $0100, the address is as mapped now.
    ///  </para>
    /// </remarks>
    public override byte PeekFar(byte xByte, uint address) => ReadFar(xByte, (ushort)address);

    /// <inheritdoc/>
    public override void PokeFar(byte xByte, uint address, byte value)
    {
        if ((xByte & 0x80) != 0 && address >= 0x100)
        {
            _machine.Bus.Ram[_machine.Bus.ExtendedOffset(xByte, (ushort)address)] = value;
        }
        else
        {
            Poke(address, value);
        }
    }

    // Reads through an X-byte, as extended addressing does above the zero page, or with X-byte 0 as mapped now.
    private byte ReadFar(byte xByte, ushort address) =>
        (xByte & 0x80) != 0 && address >= 0x100 ? _machine.Bus.Ram[_machine.Bus.ExtendedOffset(xByte, address)] : Peek(address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   What plays the ROM's part: the boot ROM, SOS's kernel from $B800 up ($C000 for 1.0), and Business BASIC's interpreter, while it
    ///   is in memory. Invokable modules and drivers, in the switchable banks, are machine code: below <c>$A000</c>
    ///   the interpreter counts only while its own bank is in the window, not a module's that PERFORM or EXFN switched
    ///   in.
    ///  </para>
    /// </remarks>
    // No version of Business BASIC starts below 1.3's address, which spares the look for one in memory.
    public override bool InRom(uint address) => ReadArea(address) is Apple3MemoryArea.Rom
        || address >= Sos10KernelStart
        || (address >= SosKernelStart && SosInMemory != 100)
        || (address >= Apple3SdkModules.BusinessBasic13Origin && InBusinessBasic(address));

    /// <inheritdoc/>
    /// <exception cref="ArgumentException">The address reads ROM, I/O or nothing.</exception>
    public override void Poke(uint address, byte value)
    {
        Apple3Bus bus = _machine.Bus;
        if (!CanPoke(address))
        {
            throw new ArgumentException($"${address:X4} reads {bus.ReadArea((ushort)address)} now, not RAM.");
        }

        MemoryInspection.Poke(address, value);
    }

    /// <inheritdoc/>
    public override bool CanPoke(uint address) => MemoryInspection.CanPoke(address);

    /// <inheritdoc cref="IProgramLoader.Load"/>
    public override void Load(int address, ReadOnlySpan<byte> bytes)
    {
        if (address < 0x0200 || address + bytes.Length > 0xC000)
        {
            throw new ArgumentException("A program must fit in RAM, $0200-$BFFF.");
        }

        for (int i = 0; i < bytes.Length; i++) { Poke((ushort)(address + i), bytes[i]); }
    }

    /// <inheritdoc cref="IProgramService.AddSdkModules"/>
    /// <remarks>
    ///  <para>
    ///   The boot ROM's source, <c>BootRom.asm</c>, applies where the ROM is mapped and has the source's bytes. A dump that
    ///   differs only in the copyright notice, and a boot ROM whose source isn't there, have the symbol file's names, and a
    ///   source of the user's own comes before both. SOS's kernel,
    ///   <c>Sos/SosKernel.asm</c>, 1.3, 1.1 of either date or 1.0, applies wherever memory holds its bytes: the loader
    ///   and INIT while they run, and the rest of the kernel in the system bank once the loader has moved it there.
    ///   Business BASIC's interpreter, <c>BusinessBasic/BusinessBasic.asm</c>, 1.23, 1.0, 1.1, 1.2 or 1.3, applies where
    ///   SOS loaded it, at <c>$5200</c>, <c>$5F00</c>, <c>$5500</c>, <c>$5400</c> or <c>$5000</c> in the bank the window
    ///   shows while it runs.
    ///  </para>
    /// </remarks>
    public override void AddSdkModules(DebugInfo debug, string? directory)
    {
        string roms = Apple3SdkModules.Directory(directory ?? SdkRoms);
        AssemblyResult? bootRom = SdkRomPart.Find(
            debug,
            Apple3SdkModules.Symbols,
            roms,
            Apple3SdkModules.BootRomSource,
            Apple3SdkModules.AssembleBootRom,
            Apple3MemoryArea.Rom,
            _machine.Bus.Rom,
            Apple3SdkModules.BootRomOrigin,
            "Mos6502");

        if (bootRom is not null) { debug.Add(new SourceMapModule(bootRom, Apple3MemoryArea.Rom)); }

        // The bootstrap loader runs from $A000, where the boot ROM reads block 0: Apple's, the System Demo's copy, or
        // On Three's revision.
        string boot = Path.Join(roms, "Sos", "SosBoot.asm");
        if (SdkFiles.Exists(boot))
        {
            foreach (string symbol in (ReadOnlySpan<string>)["", "SYSTEM_DEMO", "ON_THREE"])
            {
                debug.Add(new SourceMapModule(Apple3SdkModules.AssembleSosBoot(boot, symbol), area: null));
            }
        }

        string kernel = Path.Join(roms, "Sos", "SosKernel.asm");
        if (SdkFiles.Exists(kernel))
        {
            _sosDrivers = new SosDriverModules(this, AddSosKernels(debug, kernel), Path.Join(roms, "Sos", "Drivers"));
        }

        // Business BASIC runs where SOS loaded it, in the bank the window shows while it runs. 1.23 is first, so a
        // name several versions define is 1.23's until AddLoadedModules finds another in memory.
        string basic = Path.Join(roms, "BusinessBasic", "BusinessBasic.asm");
        if (SdkFiles.Exists(basic))
        {
            AssemblyResult usual = Apple3SdkModules.AssembleBusinessBasic(basic);
            AddBusinessBasic(debug, usual, Apple3SdkModules.BusinessBasicOrigin, Apple3SdkModules.BusinessBasicSize);
            AssemblyResult original = Apple3SdkModules.AssembleBusinessBasic10(basic);
            AddBusinessBasic(debug, original, Apple3SdkModules.BusinessBasic10Origin, Apple3SdkModules.BusinessBasic10Size);
            AssemblyResult first = Apple3SdkModules.AssembleBusinessBasic11(basic);
            AddBusinessBasic(debug, first, Apple3SdkModules.BusinessBasic11Origin, Apple3SdkModules.BusinessBasic11Size);
            AssemblyResult second = Apple3SdkModules.AssembleBusinessBasic12(basic);
            AddBusinessBasic(debug, second, Apple3SdkModules.BusinessBasic12Origin, Apple3SdkModules.BusinessBasic12Size);
            AssemblyResult last = Apple3SdkModules.AssembleBusinessBasic13(basic);
            AddBusinessBasic(debug, last, Apple3SdkModules.BusinessBasic13Origin, Apple3SdkModules.BusinessBasic13Size);
            _basicModules = new BusinessBasicModules(_machine.Bus, Path.Join(roms, "BusinessBasic", "Modules"));
        }
    }

    /// <inheritdoc cref="IProgramService.AddLoadedModules"/>
    /// <remarks>
    ///  <para>
    ///   SOS's drivers map to the SDK's sources as SOS loads them, as Business BASIC's invokable modules do as
    ///   <c>INVOKE</c> loads them, and names that several versions of SOS's kernel or Business BASIC define become
    ///   those of the one in memory.
    ///  </para>
    /// </remarks>
    public override bool AddLoadedModules(DebugInfo debug)
    {
        bool added = _sosDrivers?.Scan(debug) ?? false;
        bool changed = PreferActiveSos(debug) | PreferActiveBusiness(debug);
        return ScanBasicModules(debug) || changed || added;
    }

    /// <inheritdoc cref="IProgramService.LoadPoints"/>
    /// <remarks>
    ///  <para>
    ///   Where each version of Business BASIC calls an invokable module's procedure.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<uint> LoadPoints =>
        [.. _businessInterpreters.Select(interpreter => (uint)interpreter.Modules.Call)];

    /// <inheritdoc cref="IInputService.Key"/>
    public override bool Key(int code) => ((IKeyboard)_machine).Type(code);

    /// <inheritdoc cref="IInputService.MaximumKey"/>
    public override int MaximumKey => ((IKeyboard)_machine).MaximumCode;

    /// <inheritdoc cref="IInputService.SupportsGuestInput"/>
    public override bool SupportsGuestInput => true;

    /// <inheritdoc cref="IInputService.PendingKeys"/>
    public override int? PendingKeys => ((IKeyboard)_machine).Pending;

    /// <inheritdoc cref="IInputService.WaitingForInput"/>
    public override GuestInputPath? WaitingForInput() => _sosDrivers?.Console?.Waiting();

    /// <summary>
    ///  Gets whether to discover drivers now rather than waiting for the host's periodic display update.
    /// </summary>
    internal bool MayBeUnmappedConsoleWait
    {
        get
        {
            // This branch shape only requests a scan; it does not establish keyboard demand.
            ushort pc = (ushort)ProgramCounter;
            return _sosDrivers is { Console: null }
                && pc is >= 0x2000 and <= 0x9FFB
                && Peek(pc) == 0xAD
                && Peek((ushort)(pc + 3)) == 0xF0
                && Peek((ushort)(pc + 4)) == 0xFB;
        }
    }

    /// <inheritdoc cref="IInputService.TypingPace"/>
    /// <remarks>
    ///  <para>
    ///   About 43 ms a key and 430 ms after a line by the master clock, whatever speed the 6502 runs at, as hosts count
    ///   them at the 1.4 MHz <see cref="ClockHertz"/>: SOS takes each key into its type-ahead buffer at once, which
    ///   overflows if a pasted program comes faster than Apple III Pascal's Editor reads it.
    ///  </para>
    /// </remarks>
    public override (ulong Key, ulong Line)? TypingPace => _fastIo ? (30_000UL, 600_000UL) : (60_000UL, 600_000UL);

    /// <inheritdoc cref="IInputService.SetFastIo"/>
    public override bool SetFastIo(bool enabled)
    {
        _fastIo = enabled;
        _machine.Bus.FastTyping = enabled;
        return true;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   CONTROL-RESET: the processor and the devices a reset reaches restart, keeping RAM and the VIAs.
    ///  </para>
    /// </remarks>
    public override void Reset()
    {
        // In Apple II emulation CONTROL-RESET is an NMI, the alternate reset, and the processor is not reset; while the
        // environment's NMI enable is off, the key does nothing.
        IMachineLifecycle lifecycle = _machine;
        if (_machine.Bus.AppleIIMode)
        {
            if ((lifecycle.Supported & ResetKind.Alternate) != 0) { lifecycle.Reset(ResetKind.Alternate); }
            return;
        }

        lifecycle.Reset(ResetKind.Warm);
        _resetPending = true;
    }

    /// <inheritdoc/>
    public override bool TakeResetStop()
    {
        if (!_resetPending || !IsInstructionBoundary || !((IMachineLifecycle)_machine).AtResetEntry) { return false; }
        _resetPending = false;
        return true;
    }

    /// <inheritdoc/>
    internal override (int Rate, int Channels)? AudioFormat => _sound?.Format;

    /// <inheritdoc cref="IAudioOutput.Take()"/>
    public override JsonObject? TakeAudio() => TakeAudio(out PcmBlock block) ? block.ToJson() : null;

    /// <inheritdoc cref="IAudioOutput.Take(out PcmBlock)"/>
    public override bool TakeAudio(out PcmBlock block)
    {
        if (_sound is null)
        {
            block = default;
            return false;
        }

        return _sound.Take(_machine, out block);
    }

    /// <summary>
    ///  Turns the sound on or off: <c>speaker</c> mixes the speaker and the DAC, in mono.
    /// </summary>
    /// <param name="mode">off or speaker.</param>
    internal void SetSound(string mode)
    {
        _sound = mode switch
        {
            "off" => null,
            "speaker" => new DebugAudioSink(channels: 1, _machine.Bus.Audio.SampleRate),
            _ => throw new ArgumentException("sound must be off or speaker.")
        };

        _machine.Bus.Audio.Sink = _sound;
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(Machines.Devices.IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (Apple2FloppyDrive drive, "insert"):
                string path = Path.GetFullPath(args.String("path") ?? throw new ArgumentException("path is required."));
                Apple2Loader.Insert(drive, path);
                break;
            case (Apple2FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (Apple2FloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            case (ProFileDrive drive, "insert"):
                ProFileMedia.Insert(drive, args.String("path") ?? throw new ArgumentException("path is required."));
                break;
            case (ProFileDrive drive, "eject"):
                drive.Eject();
                break;
            case (ProFileDrive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("apple3/disk", DiskState());
    }

    /// <inheritdoc/>
    public override JsonObject MachineState() => new()
    {
        ["machine"] = DebugMachines.Apple3,
        ["model"] = ModelName,
        ["cycles"] = CycleCount
    };

    /// <inheritdoc cref="IDisplay.State"/>
    public override JsonObject ScreenState()
    {
        string[] rows = _machine.ReadTextScreen();
        return new JsonObject
        {
            ["columns"] = rows[0].Length,
            ["rows"] = rows.ToJsonArray(),
            ["scanline"] = _machine.Line,
            ["video"] = VideoState(),
            ["screen"] = _screen,
            ["screens"] = Screens.ToJsonArray()
        };
    }

    /// <inheritdoc cref="IDeviceService.State"/>
    public override JsonObject DeviceState() => new()
    {
        ["disk"] = DiskState(),
        ["fastDisk"] = FastDisk
    };

    /// <inheritdoc/>
    public override JsonNode? SoundState => _sound is null ? "off" : "speaker";

    /// <inheritdoc cref="IDisplay.ReadTextSurface"/>
    public override DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface is not ("visibleText" or "textMemory")) { return null; }
        Apple3Bus bus = _machine.Bus;
        bool appleII = bus.AppleIIMode;

        // In Apple II emulation the first switch is TEXT, and MIX shows the last four rows.
        bool graphics = appleII ? (bus.VideoSwitches & 1) == 0 : (bus.VideoSwitches & 8) != 0;
        bool mix = (bus.VideoSwitches & 2) != 0;
        int columns = !appleII && !graphics && mix ? 80 : 40;
        bool blanked = (bus.Environment & Apple3Bus.VideoEnable) == 0;
        string mode = blanked ? "blank" : !graphics ? "text" : appleII && mix ? "mixed" : "graphics";
        int first = surface == "visibleText" && mode == "mixed" ? 20 : 0;
        string[] rows = surface == "textMemory" || mode is "text" or "mixed" ? _machine.ReadTextScreen()[first..] : [];
        return new(DebugMachines.Apple3, ModelName, mode, columns, 24, first, rows,
            appleII ? "apple3Apple2CodeConvention" : "apple3SosCodeConvention");
    }

    /// <inheritdoc cref="IDisplay.Monitors"/>
    public override IReadOnlyList<string> Screens => DebugScreens.CompositeFirst;

    /// <inheritdoc cref="IDisplay.Monitor"/>
    public override string Screen
    {
        get => _screen;
        set
        {
            _screen = DebugScreens.Require(value, Screens);
            _machine.Video.Monitor = _screen switch
            {
                DebugScreens.Color => Apple3Monitor.Color,
                DebugScreens.Composite => Apple3Monitor.Composite,
                DebugScreens.Television => Apple3Monitor.Television,
                _ => Apple3Monitor.Monochrome
            };
        }
    }

    /// <inheritdoc cref="IDisplay.Render"/>
    public override ReadOnlySpan<byte> RenderVideo()
    {
        _machine.Video.Render(_pixels, scanned: true);
        DebugScreens.Show(_pixels, _screen);
        return _pixels;
    }

    /// <inheritdoc cref="IDisplay.Size"/>
    public override (int Width, int Height) VideoSize => (_machine.Video.Width, _machine.Video.Height);

    /// <inheritdoc cref="IDeviceService.Hardware"/>
    public override IReadOnlyList<HardwareRow> Hardware()
    {
        Apple3Bus bus = _machine.Bus;
        return
        [
            new(
                "model",
                ModelName,
                "6502A at 1 or 2 MHz",
                "The main board's processor, 1.4 MHz on average with the screen on. The launch's model "
                    + "option: iiiplus is the Apple III Plus."),
            .. PlusVideo(),
            new(
                "memory",
                "Memory",
                $"{bus.RamKilobytes} KB, {bus.SwitchableBanks} switchable banks",
                "The launch's ramKilobytes option: 128, 256 (the default) or 512."),
            new(
                "rom",
                "Boot ROM",
                "Apple III boot ROM"
                    + (BuiltRom ? ", from the SDK's sources" : RomMatchesSource ? "" : ", a dump that differs from BootRom.asm"),
                "Diagnostics, then SOS from the built-in drive. The launch's roms option: MAME's apple3 set (romDirectory, "
                    + "RETROCORE_APPLE3_ROMS or the cache's apple3-roms/mame/apple3) or the SDK's build of it."),
            new(
                "disk",
                "Disk controller",
                "built in, four drives",
                "The built-in drive, .D1, and three external ones, .D2-.D4: the launch's disks option.",
                [.. _machine.Drives.Select(drive => drive.Id)]),
            new(
                "environment",
                "Environment register",
                bus.AppleIIMode ? $"${bus.Environment:X2}, Apple II mode" : $"${bus.Environment:X2}",
                "VIA 0 port A: 1 MHz, I/O, video, reset, write protection, the primary stack and the ROM. Apple II mode, "
                    + "set by the Apple II Emulation disk, hides the VIAs, so only turning the machine off leaves it."),
            JoystickRow(),
            Slot(1),
            Slot(2),
            Slot(3),
            Slot(4)
        ];
    }

    // The Apple III Plus's video, with its interlace switch.
    private IEnumerable<HardwareRow> PlusVideo()
    {
        if (!_machine.IsPlus) { yield break; }
        yield return new(
            "video",
            "Video",
            _machine.Interlaced ? "interlaced, 384 rows" : "192 lines",
            "The Apple III Plus's video, as Apple's Interlace Kit gives an Apple III. The launch's interlace option "
                + "sets the switch.",
            Settings:
            [
                new(
                    "interlace",
                    "Interlace",
                    _machine.Interlaced,
                    "The switch on the back. On, page 1 fills the rows between the lines, so a program that shows page "
                        + "2 has both pages in a picture of 384 rows.")
            ]);
    }

    // A slot: its ProFile card and the ProFile cabled to it, the SoftCard ///, or empty.
    private HardwareRow Slot(int slot)
    {
        if (_machine.Bus.SoftCard is { } softCard && softCard.Slot == slot)
        {
            return new(
                $"slot{slot}",
                $"Slot {slot}",
                "SoftCard ///",
                "Microsoft's Z80 card, for CP/M: boot its own CP/M disk. A 6502 read of $FFFC, once the card is told to "
                    + "answer it, hands the bus to the Z80, which shows as its own thread. The launch's softCard3 installs "
                    + "it; Remove Card takes it out.",
                [],
                ["removeCard"]);
        }

        if (_machine.Bus.ProFileIn(slot) is not { } card)
        {
            return HardwareRow.Empty(
                slot,
                _machine.Bus.SoftCard is null
                    ? "Add Card puts a ProFile interface card or the SoftCard /// here; so do the launch's proFiles and "
                        + "softCard3."
                    : "Add Card puts a ProFile interface card here; so does the launch's proFiles. The SoftCard /// is in "
                        + "another slot.",
                free: true);
        }

        return new(
            $"slot{slot}",
            $"Slot {slot}",
            "ProFile interface card",
            "Apple's ProFile hard disk, which SOS reaches through the .PROFILE driver in SOS.DRIVER (the System "
                + "Utilities disk's is set for slot 4). Insert a .po, .hdv or .chd image of a SOS volume, up to 65535 blocks; "
                + ".PROFILE as Apple shipped it uses the first 9728. The launch's proFiles installs it; Remove Card takes "
                + "it out.",
            [card.Drive.Id],
            ["removeCard"]);
    }

    /// <inheritdoc cref="IDeviceService.HardwareAction"/>
    public override void HardwareAction(string id, string action, JsonObject args)
    {
        int slot = id is ['s', 'l', 'o', 't', >= '1' and <= '4' and var digit] ? digit - '0' : 0;
        switch (action)
        {
            case "addProFile" when slot != 0 && _machine.Bus.Card(slot) is null:
                _machine.Bus.InstallProFile(slot);
                break;
            case "removeCard" when slot != 0 && _machine.Bus.ProFileIn(slot) is not null:
                _machine.Bus.RemoveProFile(slot);
                break;
            case "addSoftCard3" when slot != 0 && _machine.Bus.Card(slot) is null && _machine.Bus.SoftCard is null:
                _machine.Bus.InstallSoftCard(slot, SoftCard3Prom());
                break;
            case "removeCard" when slot != 0 && _machine.Bus.SoftCard?.Slot == slot:
                _machine.Bus.RemoveCard(slot);
                break;
            case "setSetting" when id == "video" && _machine.IsPlus:
                if (args.String("setting") is not "interlace")
                {
                    throw new ArgumentException($"The video has no setting '{args.String("setting")}'.");
                }

                _machine.Interlaced = args.Bool("value") ?? throw new ArgumentException("value is required.");

                // The frame under way may now end a line sooner or later.
                FindNextBeamBreak();
                break;
            default:
                throw new ArgumentException($"The {id} hardware does not support {action}.");
        }
    }

    /// <inheritdoc cref="IDeviceService.Cards"/>
    public override JsonObject? Cards()
    {
        JsonObject cards = [];
        for (int slot = 1; slot <= 4; slot++) { cards[$"{slot}"] = CardIn(slot); }
        return cards;
    }

    // The card in a slot, as the machine state names it.
    private string CardIn(int slot) => _machine.Bus.ProFileIn(slot) is not null
        ? "proFile"
        : _machine.Bus.SoftCard?.Slot == slot ? "softCard3" : "empty";

    // The SoftCard ///'s mapping PROM, assembled from the SDK's source once. A source that is missing or does not
    // assemble is the launch's problem, reported as the other bad arguments are.
    private byte[] SoftCard3Prom()
    {
        if (_softCard3Prom is { } prom) { return prom; }
        string path = Path.Join(Apple3SdkModules.Directory(SdkRoms), "SoftCard3Prom.asm");
        try
        {
            return _softCard3Prom = Apple3SdkModules.AssembleSoftCard3Prom(path);
        }
        catch (Exception error) when (error is IOException or InvalidDataException or UnauthorizedAccessException)
        {
            throw new ArgumentException($"The SoftCard /// needs the SDK's {path}: {error.Message}", error);
        }
    }

    private byte[]? _softCard3Prom;

    /// <inheritdoc cref="IDeviceService.RestoreCards"/>
    public override IEnumerable<string> RestoreCards(JsonObject cards)
    {
        List<string> problems = [];
        foreach ((string key, JsonNode? node) in cards)
        {
            string? card = node?.GetValueKind() == System.Text.Json.JsonValueKind.String ? node.GetValue<string>() : null;
            if (!int.TryParse(key, out int slot) || slot is < 1 or > 4 || card is not ("proFile" or "softCard3" or "empty"))
            {
                problems.Add($"Slot {key} cannot take the saved card '{node}'.");
                continue;
            }

            string current = CardIn(slot);
            if (card == current) { continue; }
            string id = $"slot{slot}";
            try
            {
                if (current != "empty") { HardwareAction(id, "removeCard", []); }
                switch (card)
                {
                    case "proFile":
                        HardwareAction(id, "addProFile", []);
                        break;
                    case "softCard3":
                        // The machine has one SoftCard ///: the saved slot wins over the launch's.
                        if (_machine.Bus.SoftCard is { } softCard)
                        {
                            HardwareAction($"slot{softCard.Slot}", "removeCard", []);
                        }

                        HardwareAction(id, "addSoftCard3", []);
                        break;
                }
            }
            catch (ArgumentException error)
            {
                problems.Add(error.Message);
            }
        }

        return problems;
    }

    /// <inheritdoc cref="IDisplay.Video"/>
    public override JsonObject VideoState() => new JsonObject
    {
        ["width"] = _machine.Video.Width,
        ["height"] = _machine.Video.Height,
        ["pixelFormat"] = "rgba",
        ["cycles"] = CycleCount
    };

    // Where the beam is: the line, and the column of it the slot clock is in.
    private JsonObject Beam() => new()
    {
        ["scanline"] = _machine.Line,
        ["column"] = _machine.Column,
        ["position"] = (_machine.Line * Apple3Machine.LineColumns) + _machine.Column,
        ["horizontalBlank"] = _machine.Column >= Apple3Machine.VisibleColumns,
        ["verticalBlank"] = _machine.Line >= Apple3Machine.VisibleLines,
        ["cycles"] = CycleCount
    };

    private JsonObject VideoFrame(bool scanned)
    {
        _machine.Video.Render(_pixels, scanned);
        DebugScreens.Show(_pixels, _screen);
        return new JsonObject
        {
            ["width"] = _machine.Video.Width,
            ["height"] = _machine.Video.Height,
            ["pixelFormat"] = "rgba",
            ["pixels"] = Convert.ToBase64String(_pixels),
            ["cycles"] = CycleCount
        };
    }

    private JsonObject DiskState() => new JsonObject
    {
        ["dataLatch"] = _machine.Bus.Disk.DataLatch,
        ["writeMode"] = _machine.Bus.Disk.WriteMode,
        ["drives"] = _machine.Drives.Select(drive =>
        {
            DiskDriveState state = _machine.Bus.Disk.State(drive.Drive);
            return new JsonObject
            {
                ["drive"] = drive.Drive,
                ["path"] = drive.Media?.Label,
                ["quarterTrack"] = state.QuarterTrack,
                ["track"] = state.QuarterTrack / 4.0,
                ["motor"] = state.Motor,
                ["mounted"] = state.Mounted,
                ["writeProtected"] = state.WriteProtected,
                ["dirty"] = state.Dirty
            };
        }).ToJsonArray()
    };

    private List<DebugMemoryBank> CreateBanks()
    {
        Apple3Bus bus = _machine.Bus;
        int system = bus.Ram.Length - 0x8000;
        // The CPU reads a bank's byte where it reads RAM at the same offset: the zero page and stack move, so the
        // areas alone do not say.
        bool Reads(ushort address, int offset)
        {
            bool ram = bus.ReadArea(address) is Apple3MemoryArea.SystemBank or >= Apple3MemoryArea.Bank0;
            return ram && bus.RamOffset(address) == offset;
        }

        // Whether the CPU's write at an address changes a RAM offset now, which it does under the ROM unless write
        // protection is on, and not where I/O or the VIAs take it.
        bool Writes(ushort address, int offset) => bus.WriteOffset(address) == offset;

        // An access's address in a bank, by the RAM offset it used and the bank's address of that.
        Func<ushort, bool, bool, ushort?> ReachedAt(Func<int, ushort?> inBank) =>
            (address, write, isDma) => bus.AccessedOffset(address, write, isDma) is { } offset ? inBank(offset) : null;

        ushort? SystemAddress(int offset)
        {
            int within = offset - system;
            return within < 0 ? null : (ushort)(within < 0x2000 ? within : within + 0x8000);
        }

        List<DebugMemoryBank> banks =
        [
            new(
                "system",
                "System bank",
                [Apple3MemoryArea.SystemBank],
                [(0x0000, 0x2000), (0xA000, 0x6000)],
                address => bus.Ram[system + (address < 0x2000 ? address : address - 0x8000)],
                (address, value) =>
                {
                    bus.Ram[system + (address < 0x2000 ? address : address - 0x8000)] = value;
                    return true;
                },
                ReadsHere: address => Reads(address, system + (address < 0x2000 ? address : address - 0x8000)),
                WritesHere: address => Writes(address, system + (address < 0x2000 ? address : address - 0x8000)),
                Reached: ReachedAt(SystemAddress))
        ];

        for (int bank = 0; bank < bus.SwitchableBanks; bank++)
        {
            int offset = bank * 0x8000;
            banks.Add(new(
                $"bank{bank}",
                bank == 0 ? "Bank 0 (graphics)" : $"Bank {bank}",
                [Apple3MemoryArea.Bank0 + bank],
                [(0x2000, 0x8000)],
                address => bus.Ram[offset + address - 0x2000],
                (address, value) =>
                {
                    bus.Ram[offset + address - 0x2000] = value;
                    return true;
                },
                ReadsHere: address => Reads(address, offset + address - 0x2000),
                WritesHere: address => Writes(address, offset + address - 0x2000),
                Reached: ReachedAt(reached => reached >= offset && reached < offset + 0x8000 ? (ushort)(reached - offset + 0x2000) : null)));
        }

        banks.Add(new(
            "rom",
            "Boot ROM",
            [Apple3MemoryArea.Rom],
            [(0xF000, 0x1000)],
            address => RomByte(address),
            Poke: null,
            Reached: (address, write, isDma) => bus.AccessedRom(address, write, isDma) ? address : null));

        // The 64K an X-byte reaches, from $0100: SOS's extended addresses, such as x81:$3000.
        for (int xByte = 0x80; xByte <= 0x8F; xByte++)
        {
            byte value = (byte)xByte;
            banks.Add(new(
                $"x{xByte:x2}",
                $"Extended addressing, X-byte ${xByte:X2}",
                [Apple3MemoryArea.SystemBank],
                [(0x0100, 0xFF00)],
                address => bus.Ram[bus.ExtendedOffset(value, address)],
                (address, data) =>
                {
                    bus.Ram[bus.ExtendedOffset(value, address)] = data;
                    return true;
                },
                ReadsHere: address => Reads(address, bus.ExtendedOffset(value, address)),
                WritesHere: address => Writes(address, bus.ExtendedOffset(value, address)),
                Reached: ReachedAt(offset => bus.ExtendedAddress(value, offset))));
        }

        return banks;
    }

    // The boot ROM's byte, whether or not the ROM is mapped in now.
    private byte? RomByte(ushort address)
    {
        Apple3Bus bus = _machine.Bus;
        return bus.Rom[address - 0xF000];
    }

    // MAME's apple3 set: the boot ROM, and the disk sequencer where the folder has it, else null for the SDK's build.
    private static (byte[] Boot, byte[]? Sequencer) LoadRoms(string folder)
    {
        string sequencer = Path.Join(folder, Apple3Roms.SequencerFile);
        byte[] boot = File.ReadAllBytes(Path.Join(folder, Apple3Roms.BootRomFile));
        byte[]? disk = File.Exists(sequencer) ? File.ReadAllBytes(sequencer) : null;
        if (disk is { Length: not 256 })
        {
            throw new InvalidDataException($"{Apple3Roms.SequencerFile} is {disk.Length} bytes, not 256.");
        }

        // The firmware checks the sizes, so a bad set fails here, where auto falls back from it.
        _ = new Apple3Roms(boot, disk ?? new byte[256]);
        return (boot, disk);
    }

    /// <summary>
    ///  Launches an Apple III from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The boot ROM is MAME's dump or the SDK's build of the same chip from <c>BootRom.asm</c>, by
    ///   <see cref="LaunchRoms"/>' rule: <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_APPLE3_ROMS</c> or the
    ///   cache's <c>apple3-roms/mame/apple3</c>, each holding MAME's <c>apple3</c> set, <c>apple3.rom</c>. The disk
    ///   sequencer is <c>341-0028-a.rom</c> in the same folder where it is there, else the SDK's Disk II
    ///   <c>Sequencer16.asm</c>, the same chip.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, at power-on.</returns>
    /// <exception cref="ArgumentException">An argument is invalid.</exception>
    internal static Apple3DebugTarget Launch(JsonObject args)
    {
        int ram = args.Int("ramKilobytes") ?? 256;
        if (ram is not (128 or 256 or 512)) { throw new ArgumentException("ramKilobytes must be 128, 256 or 512."); }
        bool plus = args.String("model") switch
        {
            null or "iii" => false,
            "iiiplus" => true,
            string model => throw new ArgumentException($"Unknown Apple III model '{model}': iii or iiiplus.")
        };

        bool interlaced = args.Bool("interlace") ?? false;
        if (interlaced && !plus)
        {
            throw new ArgumentException("interlace: only the Apple III Plus (model iiiplus) has the switch.");
        }

        string? sdk = args.FullPath("sdkRoms");

        // The Disk II's sources sit beside the Apple III's in the SDK.
        string sources = Apple3SdkModules.Directory(sdk);
        string? root = Path.GetDirectoryName(sources);

        // A launch can name the repository's Apple III folder, which has no Disk II sources beside it; the host's
        // copy has them.
        string sequencerSource = SdkModules.DiskIIPath("Sequencer16.asm", root);
        if (!SdkFiles.Exists(sequencerSource)) { sequencerSource = SdkModules.DiskIIPath("Sequencer16.asm"); }
        byte[] BuildSequencer() => SdkModules.AssembleDiskII(sequencerSource, origin: 0).Sections[0].Bytes.ToArray();

        string bootSource = Path.Join(sources, "BootRom.asm");
        byte[] BuildBoot() => Apple3SdkModules.AssembleBootRom(bootSource).Sections[0].Bytes.ToArray();

        // The SDK's builds are made outside the dumps' load, so a build's own error is not taken for a bad dump.
        ((byte[] boot, byte[]? sequencer), string? dumps) = LaunchRoms.Choose(
            args,
            "RETROCORE_APPLE3_ROMS",
            "apple3-roms/mame/apple3",
            folder => LaunchRoms.Load(() => LoadRoms(folder), "MAME's apple3 set"),
            () => (BuildBoot(), (byte[]?)null));

        // Archived sets of MAME's apple3 read $FFC0-$FFEF differently from the chip BootRom.asm builds, so a dump's
        // source maps apply only when its bytes are the build's.
        bool matches = dumps is null || !SdkFiles.Exists(bootSource) || boot.AsSpan().SequenceEqual(BuildBoot());
        Apple3Machine machine = new(new Apple3Roms(boot, sequencer ?? BuildSequencer()), ram, plus)
        {
            Interlaced = interlaced
        };

        // The reset sequence runs to the first instruction, the reset vector's target, where a breakpoint can stop.
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        Apple3DebugTarget target = new(machine)
        {
            SdkRoms = sdk,
            BuiltRom = dumps is null,
            RomMatchesSource = matches,
            FastDisk = args.Bool("fastDisk") ?? true
        };

        target.SetSound(args.String("sound") ?? "speaker");
        foreach ((int slot, string? image) in ProFileMedia.LaunchCards(args, "1 to 4"))
        {
            target.HardwareAction($"slot{slot}", "addProFile", []);
            if (image is not null && machine.Bus.ProFileIn(slot) is { } card)
            {
                ProFileMedia.Insert(card.Drive, image);
            }
        }

        if (args.Int("softCard3") is { } softCard)
        {
            if (softCard is < 1 or > 4)
            {
                throw new ArgumentException($"softCard3: the Apple III's slots are 1-4, not {softCard}.");
            }

            if (machine.Bus.Card(softCard) is not null)
            {
                throw new ArgumentException($"softCard3: slot {softCard} is not free for the SoftCard ///.");
            }

            target.HardwareAction($"slot{softCard}", "addSoftCard3", []);
        }

        string?[] disks = args.ImagePaths("disks", "game.dsk");
        if (disks.Length > machine.Drives.Count) { throw new ArgumentException("The Apple III has four drives."); }
        for (int drive = 0; drive < disks.Length; drive++)
        {
            if (disks[drive] is { } disk)
            {
                Apple2Loader.Insert(machine.Drives[drive], Path.GetFullPath(disk));
            }
        }

        target.StartControllers(args);
        return target;
    }
}
