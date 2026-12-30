// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6502;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Atari;

/// <summary>
///  A caller-clocked Atari 400, 800, XL or XE, independent of UI and debugger protocols.
/// </summary>
/// <remarks>
///  <para>
///   An NMOS 6502 at 1.79 MHz (NTSC) or 1.77 MHz (PAL) sharing its bus with ANTIC, which takes whole cycles for
///   DMA and holds the CPU's RDY line for <c>WSYNC</c>. ANTIC's NMIs and the IRQs of POKEY and the PIA go to the
///   CPU. SYSTEM RESET on the 400 and 800 is an NMI through ANTIC (<see cref="AtariKeyboard.SystemReset"/>), not a
///   reset; <see cref="PowerOn"/> is the only full reset. The XL and XE's RESET key is one too, of the CPU, the PIA and ANTIC,
///   and the OS tells it from a power-on by what RAM holds. Their 6502C (SALLY) is an NMOS 6502 with the 400 and 800's
///   DMA logic on the chip.
///  </para>
/// </remarks>
public sealed class AtariMachine
    : IMachine, IVideoSource, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IKeyMatrix, IMemoryInspection
{
    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for START.
    /// </summary>
    public const int StartKey = 0xF0;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for SELECT.
    /// </summary>
    public const int SelectKey = 0xF1;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for OPTION.
    /// </summary>
    public const int OptionKey = 0xF2;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for BREAK.
    /// </summary>
    public const int BreakKey = 0xF3;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for SYSTEM RESET.
    /// </summary>
    public const int SystemResetKey = 0xF4;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for the XL and XE's HELP.
    /// </summary>
    public const int HelpKey = 0xF5;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for the 1200XL's F1; F2 to F4 follow it.
    /// </summary>
    public const int F1Key = 0xF6;

    private const int IrqSeen = 0b111;

    private static readonly string[] s_memoryAreas = Enum.GetNames<AtariMemoryArea>();

    // The CPU's latest cycles in a row on which the bus requested an IRQ, up to three, a bit each.
    private int _irq;
    private bool _nmi;

    // Whether ANTIC has begun the next cycle and left it to the CPU.
    private bool _begun;

    /// <summary>
    ///  Constructs a machine at power-on.
    /// </summary>
    /// <param name="roms">The OS ROM.</param>
    /// <param name="model">The model.</param>
    /// <param name="ramSize">
    ///  The RAM in bytes, by default the model's: 48 KB on the 800 and 16 KB on the 400, which take 8 KB to 48 KB in
    ///  8 KB steps, 16 KB on the 600XL, which also takes 64 KB, 128 KB on the 130XE and 64 KB on the others.
    /// </param>
    /// <param name="left">The left (or the 400's only) cartridge, or null.</param>
    /// <param name="right">The 800's right cartridge, or null.</param>
    /// <param name="standard">The television standard.</param>
    /// <param name="chip">GTIA or the earlier CTIA.</param>
    /// <param name="diskDrives">How many disk drives are on the serial bus, 0-4.</param>
    /// <param name="driveKind">
    ///  How the disk drives are emulated: by default as 810s, which needs the 810's firmware in <paramref name="roms"/>, as
    ///  1050s need the 1050's.
    /// </param>
    /// <param name="serialPorts">
    ///  Whether the 850 Interface Module's serial ports, <c>R1:</c> to <c>R4:</c>, are on the serial bus. With no disk
    ///  drive, the OS then boots their handler.
    /// </param>
    public AtariMachine(
        AtariRoms roms,
        AtariModel model = AtariModel.Atari800,
        int? ramSize = null,
        AtariCartridge? left = null,
        AtariCartridge? right = null,
        AtariVideoStandard standard = AtariVideoStandard.Ntsc,
        AtariGraphicsChip chip = AtariGraphicsChip.Gtia,
        int diskDrives = 0,
        AtariDiskDriveKind driveKind = AtariDiskDriveKind.Atari810,
        bool serialPorts = false)
    {
        ArgumentNullException.ThrowIfNull(roms);
        Model = model;
        Bus = new(roms, model, ramSize ?? model.DefaultRamSize, standard, chip, left, right, diskDrives, driveKind, serialPorts);
        Bus.Keyboard.ShiftLock = () => Bus.Peek(0x02BE);
        Processor = new(Bus, ProcessorVariant.Mos6502);
        if (model.IsXl) { Bus.Keyboard.ResetLine = Reset; }
        PowerOn();
    }

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public AtariModel Model { get; }

    /// <summary>
    ///  Gets the memory and chips.
    /// </summary>
    public AtariBus Bus { get; }

    /// <summary>
    ///  Gets the 6502.
    /// </summary>
    public Processor<AtariBus> Processor { get; }

    /// <summary>
    ///  Gets ANTIC.
    /// </summary>
    public Antic Antic => Bus.Antic;

    /// <summary>
    ///  Gets GTIA.
    /// </summary>
    public Gtia Gtia => Bus.Gtia;

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public AtariKeyboard Keyboard => Bus.Keyboard;

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public AtariAudio Audio => Bus.Audio;

    /// <summary>
    ///  Gets the disk drives, <c>D1:</c> first.
    /// </summary>
    public IReadOnlyList<AtariDiskDrive> Drives => Bus.Drives;

    /// <summary>
    ///  Gets the 410 Program Recorder.
    /// </summary>
    public Atari410 Cassette => Bus.Cassette;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The cassette recorder, the disk drives, the printer, then the 850's serial ports.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<IDevice> Devices =>
    [
        Bus.Cassette,
        .. Bus.Drives,
        Bus.PrinterPort.Device,
        .. Bus.SerialPorts?.Ports.Select(port => port.Device) ?? []
    ];

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Powers the machine off and on: the CPU and the PIA reset and ANTIC clears <c>NMIEN</c> and <c>DMACTL</c>. The
    ///  400's and 800's RAM keeps what it held; the XL and XE's does not, as their OS tells a power-on from RESET by it.
    /// </summary>
    public void PowerOn()
    {
        if (Model.IsXl) { Bus.ClearRam(); }
        Bus.ResetCartridges();
        Bus.Sio.PowerOn();
        Bus.SerialPorts?.PowerOn();
        Reset();
    }

    // The reset line, which the XL and XE's RESET key also pulls. It does not reach the cartridge slot.
    private void Reset()
    {
        Bus.Antic.PowerOn();
        Bus.ResetPia();
        Processor.Signals = ProcessorSignals.None;
        _irq = 0;
        _nmi = false;
        Processor.Reset();
    }

    /// <summary>
    ///  Runs machine cycles until the CPU has run one: any DMA cycles ANTIC takes first, then the CPU's (which may be
    ///  held by <c>WSYNC</c>). <see cref="LastCycle"/> then describes the CPU's bus activity.
    /// </summary>
    public void StepCycle()
    {
        while (!MachineCycle()) { }
    }

    /// <summary>
    ///  Runs an exact number of machine cycles, DMA included.
    /// </summary>
    /// <param name="cycles">The cycles.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { MachineCycle(); }
    }

    /// <summary>
    ///  Runs to the start of the next frame's vertical blank.
    /// </summary>
    public void RunFrame()
    {
        do { MachineCycle(); }
        while (!(Antic.Line == AtariTiming.VerticalBlankLine && Antic.Cycle == 0));
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The default limit allows for <c>WSYNC</c>, which can hold an instruction for more than a scan line.
    ///  </para>
    /// </remarks>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 512)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool instruction = Processor.CurrentOpCode is not null;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            instruction |= Processor.FetchedOpcode;
            if (Processor.Status != ProcessorExecutionStatus.Running)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(Processor.Status, StepStop.InstructionRetired),
                    Cycles = Processor.CycleCount - start
                };
            }

            if (instruction && Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = StepStop.InstructionRetired,
                    Cycles = Processor.CycleCount - start
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.CycleCount - start };
    }

    /// <summary>
    ///  Reads the text screen the OS's screen editor shows: 24 lines of 40 characters from <c>SAVMSC</c>.
    /// </summary>
    /// <returns>
    ///  The lines as ATASCII, with inverse video dropped and the control characters (<c>$00-$1F</c>, <c>$7D-$7F</c>)
    ///  as spaces.
    /// </returns>
    public string[] ReadTextScreen()
    {
        ushort screen = (ushort)(Bus.Peek(0x58) | (Bus.Peek(0x59) << 8));
        string[] lines = new string[24];
        Span<char> line = stackalloc char[40];
        for (int row = 0; row < 24; row++)
        {
            for (int column = 0; column < 40; column++)
            {
                int code = Bus.Peek((ushort)(screen + (row * 40) + column)) & 0x7F;

                // ANTIC's internal codes: $00-$3F are ATASCII $20-$5F, $40-$5F are $00-$1F, $60-$7F are themselves.
                int atascii = code switch
                {
                    < 0x40 => code + 0x20,
                    < 0x60 => code - 0x40,
                    _ => code
                };

                line[column] = atascii is >= 0x20 and < 0x7D ? (char)atascii : ' ';
            }

            lines[row] = new string(line);
        }

        return lines;
    }

    /// <summary>
    ///  Gets a copy of the frame, 376 × 240 RGBA.
    /// </summary>
    /// <returns>The pixels.</returns>
    public byte[] RenderBitmap() => Gtia.Frame.ToArray();

    /// <inheritdoc/>
    public int Width => Gtia.FrameWidth;

    /// <inheritdoc/>
    public int Height => Gtia.FrameHeight;

    /// <inheritdoc/>
    public int CyclesPerFrame => AtariTiming.CyclesPerFrame(Bus.Standard);

    /// <summary>
    ///  Gets the frames since the machine was made, which a power-on keeps: one each time ANTIC's beam reaches the vertical blank.
    /// </summary>
    public ulong Frames { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Both ways give the frame as the beam drew it: ANTIC's display depends on the CPU's timing (display list
    ///   interrupts, mid-line writes), so there is no frame to draw from memory alone.
    ///  </para>
    /// </remarks>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);

        Gtia.Frame.CopyTo(pixels);
    }

    /// <inheritdoc/>
    string IMachine.Id => "atari800";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => this;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((AtariMemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Keyboard.Type(code);

    // One machine cycle: returns whether the CPU ran.
    private bool MachineCycle()
    {
        bool dma = !_begun && Bus.Antic.BeginCycle();
        _begun = false;
        FinishCycle(dma);
        return !dma;
    }

    /// <summary>
    ///  Runs one machine cycle if ANTIC takes it for DMA, so that a debugger can look at what runs beside the CPU between
    ///  the cycles <see cref="StepCycle"/> runs as one.
    /// </summary>
    /// <returns>Whether it did: false when the cycle is the CPU's, which the next step runs.</returns>
    public bool RunDmaCycle()
    {
        if (_begun) { return false; }
        if (Bus.Antic.BeginCycle())
        {
            FinishCycle(dma: true);
            return true;
        }

        // The CPU's cycle goes on from here.
        _begun = true;
        return false;
    }

    // Runs the rest of a machine cycle ANTIC has begun: the CPU, unless ANTIC took the bus, and everything else.
    private void FinishCycle(bool dma)
    {
        Antic antic = Bus.Antic;
        if (antic.TakeNmi()) { _nmi = true; }
        if (!dma)
        {
            // ANTIC doesn't hold NMI down for long enough to wait for a vector's fetch, so the 6502 misses an NMI that
            // comes with it, as when BRK's or an IRQ's sequence starts on cycle 4 (Altirra 4.8, "Missed NMIs").
            if (_nmi && Processor.IsReadingVector) { _nmi = false; }

            ProcessorSignals signals = Processor.Signals;
            signals = _nmi ? signals | ProcessorSignals.NonMaskableInterrupt : signals & ~ProcessorSignals.NonMaskableInterrupt;

            // The CPU can begin an IRQ's sequence three of its cycles after the request shows in IRQST, as most machines
            // do, though some take two. A request that ends is gone on the next cycle, so a write to IRQEN two cycles before
            // the sequence would start still stops it, and one a cycle before doesn't (Altirra Hardware Reference Manual, 5.7).
            _irq = Bus.InterruptRequested ? ((_irq << 1) | 1) & IrqSeen : 0;
            signals = _irq == IrqSeen ? signals | ProcessorSignals.InterruptRequest : signals & ~ProcessorSignals.InterruptRequest;
            signals = antic.HoldsCpu ? signals | ProcessorSignals.ReadyStall : signals & ~ProcessorSignals.ReadyStall;
            if (signals != Processor.Signals) { Processor.Signals = signals; }
            Processor.StepCycle();

            // NMI is an edge: the CPU has seen it once it has run a cycle with it.
            _nmi = false;
        }

        if (antic.FetchesVirtually) { antic.EndVirtualFetch(dma ? antic.BusData : (byte)Processor.LastCycle.Value); }
        Bus.Tick();
        antic.EndCycle();
        if (antic.Cycle == 0 && antic.Line == AtariTiming.VerticalBlankLine)
        {
            Bus.Keyboard.Frame();
            Frames++;
        }
    }

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => (ulong)Bus.Cycles;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(AtariTiming.CpuHertz(Bus.Standard));

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => AtariTiming.CpuHertz(Bus.Standard);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   ANTIC's memory accesses can hold the CPU for most of a scanline, so only one cycle is sure to fit.
    ///  </para>
    /// </remarks>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => 1;

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.PowerOn;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.PowerOn, kind);
        PowerOn();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry =>
        IMachineLifecycle.AtEntry(Processor, Bus.Peek(0xFFFC) | (Bus.Peek(0xFFFD) << 8));

    /// <inheritdoc/>
    int IAudioSource.Channels => 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Audio.Flush();

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0x7F && Keyboard.Type((byte)code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => null;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is AtariMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) =>
        Bus.Area((ushort)address) is AtariMemoryArea.Ram or AtariMemoryArea.ExtendedRam;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address)) { throw new ArgumentException($"${address:X4} is not RAM."); }
        Bus.Write((ushort)address, value);
    }

    /// <inheritdoc/>
    bool IKeyMatrix.Press(int key) => Hold(key, held: true);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key) => Hold(key, held: false);

    // Holds or lets go of a console key, BREAK, SYSTEM RESET, HELP or a function key.
    private bool Hold(int key, bool held)
    {
        AtariConsoleKeys console = key switch
        {
            StartKey => AtariConsoleKeys.Start,
            SelectKey => AtariConsoleKeys.Select,
            OptionKey => AtariConsoleKeys.Option,
            _ => 0
        };

        if (console != 0)
        {
            Keyboard.ConsoleKeys = held ? Keyboard.ConsoleKeys | console : Keyboard.ConsoleKeys & ~console;
        }
        else if (key == BreakKey)
        {
            Keyboard.Break = held;
        }
        else if (key == SystemResetKey)
        {
            Keyboard.SystemReset = held;
        }
        else if (Scanned(key) is { } scanned)
        {
            if (held) { Keyboard.Press(scanned); } else { Keyboard.Release(scanned); }
        }
        else
        {
            return false;
        }

        return true;
    }

    // The key POKEY scans for a code past SYSTEM RESET's, on the models that have it.
    private AtariKey? Scanned(int key) => key switch
    {
        HelpKey when Model.IsXl => AtariKey.Help,
        F1Key when Model == AtariModel.Atari1200XL => AtariKey.F1,
        F1Key + 1 when Model == AtariModel.Atari1200XL => AtariKey.F2,
        F1Key + 2 when Model == AtariModel.Atari1200XL => AtariKey.F3,
        F1Key + 3 when Model == AtariModel.Atari1200XL => AtariKey.F4,
        _ => null
    };

    private static MemoryKind Kind(AtariMemoryArea area) => area switch
    {
        AtariMemoryArea.Ram or AtariMemoryArea.ExtendedRam => MemoryKind.Ram,
        AtariMemoryArea.Io => MemoryKind.Io,
        AtariMemoryArea.None => MemoryKind.None,
        _ => MemoryKind.Rom
    };
}
