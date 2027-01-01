// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I8086;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  An IBM Personal Computer (5150, 1981): a 4.77 MHz 8088 with up to 640K of RAM, Cassette BASIC in ROM, a
///  color/graphics, an enhanced graphics, a monochrome or a VGA adapter and up to four diskette drives, or the IBM
///  Personal Computer XT (5160, 1983), which adds a fixed disk.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one of the processor's clocks, a third of the board's 14.31818 MHz crystal. DMA
///   and the display adapter take their time by making the processor wait, so its clocks are the machine's time.
///  </para>
/// </remarks>
public sealed class PcMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IAudioSource, IMemoryInspection
{
    /// <summary>
    ///  The first <see cref="IKeyMatrix"/> code: a key's code is this plus its <see cref="PcKey"/>.
    /// </summary>
    public const int FirstMatrixKey = 0x100;

    private const int ResetEntry = 0xFFFF0;

    private static readonly string[] s_memoryAreas = Enum.GetNames<PcMemoryArea>();

    /// <summary>
    ///  Creates the machine, with its RAM cleared and its drives empty.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="options">What the machine has, or null for 640K, two drives and an 80-column color display.</param>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentException">The display adapter's ROM is missing.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The machine can't have what the options say.</exception>
    public PcMachine(PcRoms roms, PcOptions? options = null)
    {
        ArgumentNullException.ThrowIfNull(roms);
        options ??= new();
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

        bool isXt = options.Model == PcModel.Ibm5160;
        if (isXt != (roms.Bios.Length == PcRoms.XtBiosSize))
        {
            throw new ArgumentException(
                isXt ? "A PC XT takes its two ROMs, 64K." : "An IBM PC takes an 8K BIOS, not a PC XT's ROMs.",
                nameof(roms));
        }

        Model = options.Model;
        XtFixedDiskAdapter? disks = roms.FixedDisk.IsEmpty ? null : new(roms.FixedDisk, PcTiming.ClockHertz);
        Bus = new(roms, options, new(display, printer, Game, Serial, AdLib, Midi, disks));
        Bus.Speaker.Card = AdLib;
        CassetteDrive = isXt ? null : new(Bus.Cassette);

        Processor = new(I8086Model.I8088, Bus);
    }

    /// <summary>
    ///  Gets the computer.
    /// </summary>
    public PcModel Model { get; }

    /// <summary>
    ///  Gets the system board.
    /// </summary>
    public PcBus Bus { get; }

    /// <summary>
    ///  Gets the 8088.
    /// </summary>
    public I8086Processor<PcBus> Processor { get; }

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
    ///  Gets the cassette recorder as a device, or null in a PC XT, which has no port for one.
    /// </summary>
    public PcCassetteDrive? CassetteDrive { get; }

    /// <summary>
    ///  Gets the diskette drives, the places for fixed disks, the cassette recorder, and the printer and serial ports.
    /// </summary>
    public IReadOnlyList<IDevice> Devices =>
    [
        .. Bus.Diskettes.Slots,
        .. Bus.FixedDisks?.Drives ?? [],
        .. CassetteDrive is { } cassette ? (IDevice[])[cassette] : [],
        .. Printer is { } printer ? (IDevice[])[printer.Port.Device] : [],
        .. Serial is { Mouse: null } serial ? (IDevice[])[serial.Device] : [],
        .. Midi is { } midi ? (IDevice[])[midi.Device] : []
    ];

    /// <summary>
    ///  Runs one clock.
    /// </summary>
    public void StepCycle()
    {
        I8086Signals signals = Bus.Signals;
        if (Processor.Signals != signals) { Processor.Signals = signals; }
        Processor.StepCycle();
        Bus.Clock(
            Processor.BusState,
            Processor.BusCycle,
            Processor.BusAddress,
            (byte)Processor.BusData,
            Processor.IsLocked);
    }

    /// <summary>
    ///  Gets the last clock: a transfer in a bus cycle's last T3 or Tw, and nothing in the others.
    /// </summary>
    public ProcessorCycle LastCycle => new()
    {
        Number = Processor.ClockCount,
        Address = Processor.BusAddress,
        Value = Processor.BusData,
        IsOpcodeFetch = Processor.BusCycle == I8086BusCycle.Fetch,
        Operation = !Processor.IsLastDataClock ? BusOperation.None : Processor.BusCycle switch
        {
            I8086BusCycle.Fetch or I8086BusCycle.MemoryRead => BusOperation.Read,
            I8086BusCycle.MemoryWrite => BusOperation.Write,
            I8086BusCycle.IoRead => BusOperation.IoRead,
            I8086BusCycle.IoWrite => BusOperation.IoWrite,
            _ => BusOperation.None
        }
    };

    /// <summary>
    ///  Resets the processor and what the board's reset line reaches; memory keeps what it holds. The IBM PC has no reset
    ///  button: only power-on does this there.
    /// </summary>
    public void Reset()
    {
        Processor.Reset();
        Bus.Reset();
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
    ///  Runs to the end of the instruction or interrupt response, or one clock of a halted processor that no interrupt
    ///  wakes.
    /// </summary>
    /// <param name="maximumCycles">The most clocks to run.</param>
    /// <returns>What happened.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 1024)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.ClockCount;
        bool isStarting = Processor.IsStarting;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            if (Processor.IsWaiting)
            {
                return new() { Stop = StepStop.Waiting, Cycles = Processor.ClockCount - start };
            }

            if (Processor.IsInstructionBoundary)
            {
                if (!isStarting)
                {
                    return new()
                    {
                        Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                        Cycles = Processor.ClockCount - start
                    };
                }

                isStarting = false;
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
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
        int code = key - FirstMatrixKey;
        if (code is < 0 or > byte.MaxValue || !Bus.Keyboard.Has((PcKey)code)) { return false; }
        Bus.Keyboard.SetKey((PcKey)code, down);
        return true;
    }

    /// <inheritdoc/>
    string IMachine.Id => Model == PcModel.Ibm5160 ? "ibmpcxt" : "ibmpc";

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
    ClockRate IMachineClock.TicksPerSecond => PcTiming.Clock;

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => PcTiming.ClockHertz;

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
            throw new ArgumentException($"{address:X5}h is not RAM.", nameof(address));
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
