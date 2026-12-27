// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Msx;

/// <summary>
///  An MSX: a 3.58 MHz Z80A with 32K of BIOS and MSX BASIC, an AY-3-8910, a cartridge slot, two joystick ports, a
///  cassette and a printer port. The Spectravideo SVI-728 (1984) has 64K of RAM and a TMS9918A video display
///  processor with 16K of its own memory. The Yamaha CX5M (1984) has 32K, a second cartridge slot and an FM synthesizer.
///  The Philips NMS 8250 (1986), an MSX2, has 16K more of ROM, 128K of RAM, a
///  V9938 with 128K, a second cartridge slot, a clock that a battery runs and a disk interface. The Panasonic FS-A1WX
///  (1988), an MSX2+, has a V9958, a YM2413, a Kanji ROM and built-in programs besides, and 64K of RAM. The Panasonic
///  FS-A1ST (1990), an MSX turbo R, adds an R800, PCM sound and a system timer, and has 256K of RAM and no cassette
///  port.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one T-state. The video display processor's interrupt, one a frame, is the Z80's
///   INT. As the standard asks, one wait state is added to every opcode fetch. The board makes it with a pair of
///   flip-flops (IC33, STM-728-002) that hold <c>WAIT</c> for one clock after <c>M1</c> falls: the acknowledge of an
///   interrupt also lowers <c>M1</c>, but samples <c>WAIT</c> two clocks later, after its two built-in wait states, and
///   gets none.
///  </para>
///  <para>
///   The SVI-728 has a TMS9118 or, for PAL, a TMS9129, which are a TMS9918A and a TMS9929A with another memory
///   interface. The NMS 8250 is a PAL machine. Its MSX engine makes the wait state, and what its manual doesn't show of
///   that is taken to be the SVI-728's, and so for the FS-A1WX, an NTSC machine. Its 5.37 MHz clock isn't modeled.
///  </para>
///  <para>
///   On the FS-A1ST the system IC holds one processor's bus while the other runs (its technical guide, page 34:
///   <c>ZBUSRQ</c> and <c>RBUSRQ</c>), and each goes on where it stopped. Here one stops at the end of the
///   instruction that chooses the other. An R800 access waits as the <i>MSX-Datapack</i> and the <i>MSX turbo R
///   Technical Handbook</i> have it (<see cref="MsxR800Waits"/>).
///  </para>
/// </remarks>
public sealed class MsxMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IAudioSource, IMemoryInspection
{
    /// <summary>
    ///  The first <see cref="IKeyMatrix"/> code: a key's code is this plus its <see cref="MsxKey"/>.
    /// </summary>
    public const int FirstMatrixKey = 0x100;

    private static readonly string[] s_memoryAreas = Enum.GetNames<MsxMemoryArea>();

    private readonly Z80Processor<MsxBus> _z80;
    private readonly bool _classicBoard;

    // The FS-A1ST's other processor, and how its accesses wait; null on another model.
    private readonly Z80Processor<MsxBus>? _r800;
    private readonly MsxR800Waits? _waits;

    // After an access the FM unit's first flip-flop takes a falling clock edge to come back, and its second the next
    // one, before they can make another wait. An access that follows at once samples WAIT three T-states after the last
    // one did, and leaves time for only one edge.
    private const int FmRearmClocks = 3;

    private bool _r800Running;
    private bool _lastRanR800;
    private bool _waited;

    // The T-states until the FM unit can make the Z80 wait again.
    private int _fmRearming;

    // The time in the R800's clocks, and whether half of one of the Z80's has passed since the board last ran.
    private ulong _clocks;
    private bool _half;
    private int _lastTicks = 1;

    /// <summary>
    ///  Creates an SVI-728 with its ROM, an empty slot and RAM cleared.
    /// </summary>
    /// <param name="roms">The BIOS and BASIC.</param>
    /// <param name="video">The video display processor: the 9918A (NTSC), or the 9929A for a PAL machine.</param>
    /// <param name="diskInterface">The disk interface on the expansion bus, or null for none.</param>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentException"><paramref name="video"/> is another model.</exception>
    public MsxMachine(
        MsxRoms roms,
        Tms9918Model video = Tms9918Model.Tms9918A,
        MsxDiskInterface? diskInterface = null)
    {
        ArgumentNullException.ThrowIfNull(roms);
        if (video is not (Tms9918Model.Tms9918A or Tms9918Model.Tms9929A))
        {
            throw new ArgumentException("An SVI-728 has a TMS9918A or a TMS9929A.", nameof(video));
        }

        Bus = new(MsxModel.Svi728, roms, video == Tms9918Model.Tms9929A, diskInterface);
        _classicBoard = true;
        _z80 = new(Bus);
        Processor = _z80;
        StartVideo();
    }

    private MsxMachine(MsxBus bus)
    {
        Bus = bus;
        _classicBoard = bus.IsFirstGeneration;
        _z80 = new(Bus);
        Processor = _z80;
        if (bus.SystemIc is not null)
        {
            _r800 = new(Bus, Z80Model.R800);
            _waits = new(bus, _r800);
        }

        StartVideo();
    }

    /// <summary>
    ///  Creates a CX5M with its ROMs, empty slots and RAM cleared.
    /// </summary>
    /// <param name="roms">The BIOS and BASIC.</param>
    /// <param name="fmUnit">Its FM unit, or null to leave it out, as in the YIS503F.</param>
    /// <param name="video">The video display processor: the 9929A (PAL), or the 9918A for the CX5MU.</param>
    /// <param name="diskInterface">A disk interface in slot 2, or null for a cartridge slot there.</param>
    /// <returns>The machine.</returns>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentException"><paramref name="video"/> is another model.</exception>
    public static MsxMachine CreateCx5m(
        MsxRoms roms,
        MsxFmUnit? fmUnit,
        Tms9918Model video = Tms9918Model.Tms9929A,
        MsxDiskInterface? diskInterface = null)
    {
        ArgumentNullException.ThrowIfNull(roms);
        if (video is not (Tms9918Model.Tms9918A or Tms9918Model.Tms9929A))
        {
            throw new ArgumentException("A CX5M has a TMS9929A or a TMS9918A.", nameof(video));
        }

        return new(new MsxBus(MsxModel.Cx5m, roms, video == Tms9918Model.Tms9929A, diskInterface, fmUnit));
    }

    /// <summary>
    ///  Creates an NMS 8250 with its ROMs, empty slots and RAM cleared.
    /// </summary>
    /// <param name="roms">The BIOS and BASIC, with their extension.</param>
    /// <param name="diskInterface">Its disk interface, or null to leave it out.</param>
    /// <returns>The machine.</returns>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentException"><paramref name="roms"/> has no extension ROM.</exception>
    public static MsxMachine CreateNms8250(MsxRoms roms, MsxDiskInterface? diskInterface = null)
    {
        ArgumentNullException.ThrowIfNull(roms);
        if (roms.SubRom.IsEmpty) { throw new ArgumentException("An MSX2 needs its extension ROM.", nameof(roms)); }
        return new(new MsxBus(MsxModel.Nms8250, roms, pal: true, diskInterface));
    }

    /// <summary>
    ///  Creates an FS-A1WX with its ROMs, empty slots, RAM cleared but for the built-in programs', and its
    ///  program switch off.
    /// </summary>
    /// <param name="roms">All its ROMs but the disk interface's.</param>
    /// <param name="diskInterface">Its disk interface, or null to leave it out.</param>
    /// <returns>The machine.</returns>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentException"><paramref name="roms"/> lacks the FS-A1WX's own ROMs.</exception>
    public static MsxMachine CreateFsA1wx(MsxRoms roms, MsxTc8566DiskInterface? diskInterface = null)
    {
        ArgumentNullException.ThrowIfNull(roms);
        if (roms.Firmware.IsEmpty) { throw new ArgumentException("An FS-A1WX needs its own ROMs.", nameof(roms)); }
        return new(new MsxBus(MsxModel.FsA1wx, roms, pal: false, diskInterface));
    }

    /// <summary>
    ///  Creates an FS-A1ST with its ROMs, empty slots, RAM cleared but for the built-in programs', and its
    ///  program switch off.
    /// </summary>
    /// <param name="roms">
    ///  Its ROMs, from <see cref="MsxRoms.CreateFsA1st"/> or <see cref="MsxRoms.CreateFsA1stWithoutPrograms"/>.
    /// </param>
    /// <param name="hasDisks">
    ///  Whether it has its disk interface, whose ROM takes some of BASIC's memory. The machine was never sold without.
    /// </param>
    /// <returns>The machine.</returns>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentException"><paramref name="roms"/> are another machine's.</exception>
    public static MsxMachine CreateFsA1st(MsxRoms roms, bool hasDisks = true)
    {
        ArgumentNullException.ThrowIfNull(roms);
        if (roms.DiskRom.IsEmpty) { throw new ArgumentException("An FS-A1ST needs its own ROMs.", nameof(roms)); }
        MsxTc8566DiskInterface? disks = hasDisks ? new(roms.DiskRom.Span) : null;
        return new(new MsxBus(MsxModel.FsA1st, roms, pal: false, disks));
    }

    /// <summary>
    ///  Gets the memory and I/O.
    /// </summary>
    public MsxBus Bus { get; }

    /// <summary>
    ///  Gets the processor that runs: the Z80, or on the FS-A1ST the R800 while a program has chosen it
    ///  (<see cref="Z80Processor{TBus}.Model"/> tells which).
    /// </summary>
    public Z80Processor<MsxBus> Processor { get; private set; }

    /// <summary>
    ///  Gets the cartridge slots, the cassette recorder where there is one, the disk interface's drives and the printer.
    /// </summary>
    public IReadOnlyList<IDevice> Devices =>
    [
        Bus.CartridgeSlot,
        .. Bus.SecondCartridgeSlot is { } second ? [second] : Array.Empty<IDevice>(),
        .. Bus.HasCassette ? [Bus.CassetteDrive] : Array.Empty<IDevice>(),
        .. Bus.DiskInterface?.Drives ?? [],
        .. Bus.FmUnit is { } fm ? [fm.Midi] : Array.Empty<IDevice>(),
        Bus.PrinterPort.Device
    ];

    /// <summary>
    ///  Runs one T-state of the Z80, or one clock of the R800.
    /// </summary>
    public void StepCycle()
    {
        UpdateSignals();
        bool wait = Processor == _z80 ? BoardWaits() : _waits?.Take(_clocks) == true;
        if (wait) { Processor.Signals |= Z80Signals.Wait; }
        Processor.StepCycle();
        if (wait) { Processor.Signals &= ~Z80Signals.Wait; }
        TickBoard();
    }

    // Runs the rest of the machine for the processor's clock, of which the R800 has two to the board's one, and then
    // changes processors if the system IC says so.
    private void TickBoard()
    {
        if (_classicBoard)
        {
            Bus.Tick();
            return;
        }

        TickEnhancedBoard();
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void TickEnhancedBoard()
    {
        if (_r800 is null)
        {
            Bus.TickEnhanced();
            return;
        }

        _lastRanR800 = _r800Running;
        ulong start = _clocks;
        if (_r800Running)
        {
            _clocks++;
            _half = !_half;
            if (!_half) { Bus.TickEnhanced(); }
        }
        else
        {
            _clocks += 2;
            Bus.TickEnhanced();
        }

        bool selected = Bus.SystemIc?.IsR800Selected == true;
        if (selected != _r800Running && Processor.IsInstructionBoundary)
        {
            // The Z80 starts with a clock of the board's.
            if (_half)
            {
                _clocks++;
                _half = false;
                Bus.TickEnhanced();
            }

            _r800Running = selected;
            Processor = selected ? _r800 : _z80;
        }

        _lastTicks = (int)(_clocks - start);
    }

    private void UpdateSignals()
    {
        Z80Signals current = Processor.Signals;
        Z80Signals signals = Bus.InterruptRequest
            ? current | Z80Signals.InterruptRequest
            : current & ~Z80Signals.InterruptRequest;

        if (signals != current) { Processor.Signals = signals; }
        if (Bus.FmUnit is { } unit) { _z80.InterruptData = unit.Interface.InterruptData; }
    }

    // Whether WAIT holds the Z80's next T-state: once in each opcode fetch, once in an access to the CX5M's FM unit's
    // registers, and while PAUSE does.
    private bool BoardWaits()
    {
        if (Bus.SystemIc?.HoldsZ80 == true) { return true; }
        bool rearming = _fmRearming > 0;
        if (rearming) { _fmRearming--; }
        Z80MemoryAccess access = Processor.AccessSamplingWait;
        if (access == Z80MemoryAccess.OpcodeFetch)
        {
            _waited = !_waited;
            return _waited;
        }

        if (access == Z80MemoryAccess.None || !Bus.ReachesFmRegisters(Processor.NextAddress))
        {
            _waited = false;
            return false;
        }

        _waited = !_waited && !rearming;
        if (!_waited) { _fmRearming = FmRearmClocks; }
        return _waited;
    }

    /// <summary>
    ///  Gets the last T-state, of the processor that ran it, which may have chosen the other in it.
    /// </summary>
    public ProcessorCycle LastCycle => _r800 is null
        ? _z80.LastCycle
        : (_lastRanR800 ? _r800 : _z80).LastCycle with { Number = _clocks };

    /// <summary>
    ///  Gets whether the last <see cref="StepCycle"/> ended an instruction that chose the FS-A1ST's other processor, which
    ///  is <see cref="Processor"/> now.
    /// </summary>
    public bool ChangedProcessor => _lastRanR800 != _r800Running;

    /// <summary>
    ///  Gets how many of the clock's <see cref="IMachineClock.Ticks"/> the last <see cref="StepCycle"/> took: on the FS-A1ST
    ///  one for the R800's and two for the Z80's.
    /// </summary>
    public int LastTicks => _lastTicks;

    /// <summary>
    ///  Resets the Z80, which then runs, the FS-A1ST's R800, and what the board's reset line reaches; the RAM and the
    ///  video display processor's memory keep what they hold. The SVI-728 and the CX5M have no reset button: only
    ///  power-on does this there. The others have one.
    /// </summary>
    public void Reset()
    {
        _z80.Reset();
        _r800?.Reset();
        _waits?.Reset();
        _r800Running = false;
        Processor = _z80;
        Bus.Reset();

        // The NMS 8250's goes on through a reset.
        if (Bus.Model != MsxModel.Nms8250) { StartVideo(); }
        _waited = false;
        _fmRearming = 0;
    }

    // The video display processor starts a Z80 clock on, so that an interrupt raised within an instruction's last
    // T-state is seen at its end.
    private void StartVideo() => Bus.RunVideo();

    /// <summary>
    ///  Runs T-states, or the R800's clocks, two of which take as long as one.
    /// </summary>
    /// <param name="cycles">How many.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <summary>
    ///  Runs to the end of the instruction or interrupt response, or until the halted Z80 waits for an interrupt.
    /// </summary>
    /// <param name="maximumCycles">The most T-states to run.</param>
    /// <returns>What happened.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 128)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong cycles = 0;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            bool isHalted = Processor.IsWaiting && Processor.IsInstructionBoundary;
            if (isHalted) { UpdateSignals(); }

            // The R800's acknowledge of an interrupt that ends HALT waits, as StepCycle has it.
            if (isHalted && (Processor == _z80 || Processor.NextPhase == Z80BusPhase.Idle))
            {
                if (Processor.StepInstruction(1).Stop == StepStop.Waiting)
                {
                    return new() { Stop = StepStop.Waiting, Cycles = cycles };
                }

                TickBoard();
            }
            else
            {
                StepCycle();
            }

            cycles++;
            if (Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = cycles
                };
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = cycles };
    }

    int IKeyboard.MaximumCode => Bus.SystemIc is null ? MsxTyping.CancelKey : MsxTyping.PauseKey;

    bool IKeyboard.Type(int code) => Type(code);

    int? IKeyboard.Pending => Bus.Typing.Pending;

    /// <inheritdoc/>
    bool IKeyMatrix.Press(int key) => Hold(key, down: true);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key) => Hold(key, down: false);

    // The FS-A1ST's PAUSE isn't in the matrix: the system IC changes at once.
    private bool Type(int code)
    {
        if (code != MsxTyping.PauseKey) { return Bus.Typing.Type(code); }
        if (Bus.SystemIc is not { } system) { return false; }
        system.IsPaused = !system.IsPaused;
        return true;
    }

    private bool Hold(int key, bool down)
    {
        MsxKey matrix = (MsxKey)(key - FirstMatrixKey);
        if (key < FirstMatrixKey || key > FirstMatrixKey + 0xFF || !Bus.Keyboard.Has(matrix)) { return false; }
        Bus.Keyboard.SetKey(matrix, down);
        return true;
    }

    string IMachine.Id => "msx";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.Video;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((MsxMemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Type(code);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Z80's clocks, or on the FS-A1ST the R800's, of which one of the Z80's is two.
    ///  </para>
    /// </remarks>
    ulong IMachineClock.Ticks => _r800 is null ? _z80.CycleCount : _clocks;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => ClockHertz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) =>
        IMachineClock.OneCycleATick(_r800 is not null && Processor == _z80 ? ticks / 2 : ticks, maximum);

    private int ClockHertz => _r800 is null ? MsxTiming.ClockHertz : MsxTiming.R800ClockHertz;

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        Reset();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Processor, 0);

    /// <inheritdoc/>
    int IAudioSource.Channels => 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Audio.Flush();

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.AreaAt((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is MsxMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.TakesRamWrite((ushort)address);

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"${address:X4} is not RAM.", nameof(address));
        }

        Bus.Write((ushort)address, value);
    }

    private static MemoryKind Kind(MsxMemoryArea area) => area switch
    {
        MsxMemoryArea.Ram => MemoryKind.Ram,
        MsxMemoryArea.Empty => MemoryKind.None,
        MsxMemoryArea.SlotRegister or MsxMemoryArea.FmRegisters => MemoryKind.Io,
        _ => MemoryKind.Rom
    };
}
