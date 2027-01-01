// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I80286;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  An IBM Personal Computer AT, the 5170 of 1984: an 80286 at 6 MHz, up to 16 MB of memory, a clock that a battery
///  keeps going, 1.2 MB diskette drives, and a color/graphics, an enhanced graphics, a monochrome or a
///  VGA adapter. Or a clone of one, whose processor is faster than its expansion channel.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one of the processor's clocks, which are the machine's time.
///  </para>
/// </remarks>
public sealed class AtMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IAudioSource, IMemoryInspection
{
    private const int ResetEntry = 0xFF_FFF0;

    private static readonly string[] s_memoryAreas = Enum.GetNames<PcMemoryArea>();

    private readonly int _clockHertz;
    private readonly bool _isClone;

    /// <summary>
    ///  Creates the machine, with its RAM cleared, its drives empty and its battery's memory as IBM's Setup leaves it.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="options">What the machine has, or null for 640K, an EGA and a drive of each kind.</param>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentException">The display adapter's ROM is missing.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The machine can't have what the options say.</exception>
    public AtMachine(AtRoms roms, AtOptions? options = null)
    {
        ArgumentNullException.ThrowIfNull(roms);
        options ??= new();
        _clockHertz = options.ClockHertz;
        _isClone = options.ChannelClockHertz is not null;
        IPcCard display;
        switch (options.Adapter)
        {
            case PcAdapter.Ega:
                Ega = new(roms.EgaBios.Span, options.EgaMonitor, options.EgaKilobytes);
                Video = Ega;
                display = Ega;
                break;
            case PcAdapter.Mda:
                Mda = new(roms.Characters.Span);
                Video = Mda;
                display = Mda;
                Printer = Mda.Printer;
                break;
            case PcAdapter.Vga:
                Vga = new(roms.VgaBios.Span, options.VgaMonitor);
                Video = Vga;
                display = Vga;
                break;
            default:
                Cga = new(roms.Characters.Span, options.CgaVersion);
                Video = Cga;
                display = Cga;
                break;
        }

        PcPrinterAdapter? printer = options.HasPrinterAdapter ? new() : null;
        Printer ??= printer?.Printer;

        if (options.HasGameAdapter)
        {
            Game = new();
        }

        if (options.HasSerialAdapter)
        {
            Serial = new(options.HasSerialMouse ? new PcSerialMouse() : null);
        }

        if (options.SoundCard == PcSoundCard.AdLib)
        {
            AdLib = new();
        }

        if (options.HasMidiCard)
        {
            Midi = new(PcTiming.Clock);
        }

        Bus = new(roms, options, new(display, printer, Game, Serial, AdLib, Midi));
        Bus.Speaker.Card = AdLib;

        Processor = new(Bus);
    }

    /// <summary>
    ///  Gets the system board.
    /// </summary>
    public AtBus Bus { get; }

    /// <summary>
    ///  Gets the 80286.
    /// </summary>
    public I80286Processor<AtBus> Processor { get; }

    /// <summary>
    ///  Gets the processor's clock in hertz.
    /// </summary>
    public int ClockHertz => _clockHertz;

    /// <summary>
    ///  Gets whether this is a clone, whose expansion channel has a clock of its own.
    /// </summary>
    public bool IsClone => _isClone;

    /// <summary>
    ///  Gets the picture of the display adapter, <see cref="Cga"/>, <see cref="Ega"/>, <see cref="Mda"/> or
    ///  <see cref="Vga"/>.
    /// </summary>
    public IVideoSource Video { get; }

    /// <summary>
    ///  Gets the color/graphics adapter, or null when the machine has another.
    /// </summary>
    public Cga? Cga { get; }

    /// <summary>
    ///  Gets the Enhanced Graphics Adapter, or null when the machine has another.
    /// </summary>
    public Ega? Ega { get; }

    /// <summary>
    ///  Gets the Monochrome Display and Printer Adapter, or null when the machine has another.
    /// </summary>
    public Mda? Mda { get; }

    /// <summary>
    ///  Gets the VGA, or null when the machine has another adapter.
    /// </summary>
    public Vga? Vga { get; }

    /// <summary>
    ///  Gets the printer port that the BIOS calls the first, or null when the machine has none.
    /// </summary>
    public PcPrinterPort? Printer { get; }

    /// <summary>
    ///  Gets the Game Control Adapter, or null when the machine has none.
    /// </summary>
    public PcGameAdapter? Game { get; }

    /// <summary>
    ///  Gets the serial port's card, or null when the machine has none.
    /// </summary>
    public PcSerialAdapter? Serial { get; }

    /// <summary>
    ///  Gets the Ad Lib card, whose sound joins the speaker's, or null when the machine has none.
    /// </summary>
    public AdLibCard? AdLib { get; }

    /// <summary>
    ///  Gets the MIDI card, or null when the machine has none.
    /// </summary>
    public Mpu401Card? Midi { get; }

    /// <summary>
    ///  Gets the diskette drives, the places for fixed disks, and the printer and serial ports.
    /// </summary>
    public IReadOnlyList<IDevice> Devices =>
    [
        .. Bus.Diskettes.Slots,
        .. Bus.FixedDisks.Drives,
        .. Printer is { } printer ? (IDevice[])[printer.Port.Device] : [],
        .. Serial is { Mouse: null } serial ? (IDevice[])[serial.Device] : [],
        .. Midi is { } midi ? (IDevice[])[midi.Device] : []
    ];

    /// <summary>
    ///  Runs one clock.
    /// </summary>
    public void StepCycle()
    {
        I80286Signals signals = Bus.Signals;
        if (signals != Processor.Signals) { Processor.Signals = signals; }
        Processor.StepCycle();
        Bus.StepClock(Processor.IsHoldAcknowledged, Processor.IsShutDown);
    }

    /// <summary>
    ///  Runs clocks.
    /// </summary>
    /// <param name="cycles">The clocks.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <summary>
    ///  Resets the processor and what the board's reset line reaches; memory and the battery's time keep what they
    ///  hold.
    /// </summary>
    public void Reset()
    {
        Processor.Reset();
        Bus.Reset();
    }

    /// <summary>
    ///  Gets the last clock: a transfer in a bus cycle's last clock, and nothing in the others.
    /// </summary>
    public ProcessorCycle LastCycle => new()
    {
        Number = Processor.ClockCount,
        Address = Processor.BusAddress,
        Value = Processor.BusData,
        IsOpcodeFetch = Processor.BusCycle == I80286BusCycle.Fetch,
        Operation = !Processor.IsLastDataClock ? BusOperation.None : Processor.BusCycle switch
        {
            I80286BusCycle.Fetch or I80286BusCycle.MemoryRead => BusOperation.Read,
            I80286BusCycle.MemoryWrite => BusOperation.Write,
            I80286BusCycle.IoRead => BusOperation.IoRead,
            I80286BusCycle.IoWrite => BusOperation.IoWrite,
            _ => BusOperation.None
        }
    };

    /// <summary>
    ///  Runs to the end of the instruction or interrupt response, or one clock of a processor that is halted, with no
    ///  interrupt to wake it, or held by RESET.
    /// </summary>
    /// <param name="maximumCycles">The most clocks to run.</param>
    /// <returns>What happened.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 1024)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.ClockCount;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        bool started = !Processor.IsInstructionBoundary;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            if (Processor.IsWaiting)
            {
                return new() { Stop = StepStop.Waiting, Cycles = Processor.ClockCount - start };
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
            started |= Processor.IsInstructionEnd || !Processor.IsInstructionBoundary;
            if (started && Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = Processor.ClockCount - start
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.ClockCount - start };
    }

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => PcTyping.LastCode;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => Bus.Typing.Type(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => Bus.Typing.Pending;

    /// <inheritdoc/>
    bool IKeyMatrix.Press(int key) => Hold(key, down: true);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key) => Hold(key, down: false);

    private bool Hold(int key, bool down)
    {
        int code = key - PcMachine.FirstMatrixKey;
        if (code is < (int)PcKey.Escape or > (int)AtKeyboardController.SystemRequest) { return false; }
        Bus.Keyboard.Keyboard.SetKey((PcKey)code, down);
        return true;
    }

    /// <inheritdoc/>
    string IMachine.Id => _isClone ? "clone286" : "ibmpcat";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    byte IMachine.Peek(uint address) => Bus.Peek(address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.AreaAt(address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((PcMemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Typing.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.ClockCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(_clockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => _clockHertz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => IMachineClock.OneCycleATick(ticks, maximum);

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        Reset();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Processor, ResetEntry);

    /// <inheritdoc/>
    int IAudioSource.Channels => Midi is { Modules.Count: > 0 } ? 2 : 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.Speaker.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Speaker.Sink = Midi is { } midi ? midi.Join(sink) : sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Speaker.Flush();

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.AreaAt(address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.AreaAt(address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.AreaAt(address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is PcMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => area is PcMemoryArea.Video;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.AreaAt(address) is PcMemoryArea.Ram or PcMemoryArea.Video;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"{address:X6}h is not RAM.", nameof(address));
        }

        Bus.Poke(address, value);
    }

    private static MemoryKind Kind(PcMemoryArea area) => area switch
    {
        PcMemoryArea.Ram or PcMemoryArea.Video => MemoryKind.Ram,
        PcMemoryArea.Rom or PcMemoryArea.AdapterRom => MemoryKind.Rom,
        _ => MemoryKind.None
    };
}
