// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I8086;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Tandy1000;

public sealed partial class Tandy1000Machine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IAudioSource, IMemoryInspection
{
    /// <summary>
    ///  The first <see cref="IKeyMatrix"/> code: a key's code is this plus its <see cref="Tandy1000Key"/>.
    /// </summary>
    public const int FirstMatrixKey = 0x100;

    // The CPU's 4.77 MHz, to the hertz.
    private const int ReferenceHertz = 4_772_727;

    // CS:IP after a reset, FFFF:0000.
    private const int ResetEntry = 0xFFFF0;

    private static readonly string[] s_memoryAreas = Enum.GetNames<Tandy1000MemoryArea>();

    /// <summary>
    ///  Gets the floppy drives.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the floppy drives, the fixed disk adapter's places for drives, the printer, and the serial port unless a
    ///  mouse has it.
    /// </summary>
    public IReadOnlyList<IDevice> Devices =>
    [
        .. Drives,
        .. Bus.FixedDisks?.Drives ?? [],
        Bus.PrinterPort.Device,
        .. Bus.Serial is { Mouse: null } serial ? (IDevice[])[serial.Device] : [],
        .. Bus.Midi is { } midi ? (IDevice[])[midi.Device] : []
    ];

    /// <summary>
    ///  Gets the last clock, with the byte that the bus moved in it: a cycle's T3 moves it, however many wait states
    ///  follow. A fetch for the instruction queue is an opcode fetch, whichever byte of an instruction it brings.
    /// </summary>
    public ProcessorCycle LastCycle
    {
        get
        {
            BusOperation operation = Processor.BusState != I8086BusState.T3 ? BusOperation.None : Processor.BusCycle switch
            {
                I8086BusCycle.Fetch or I8086BusCycle.MemoryRead => BusOperation.Read,
                I8086BusCycle.MemoryWrite => BusOperation.Write,
                I8086BusCycle.IoRead => BusOperation.IoRead,
                I8086BusCycle.IoWrite => BusOperation.IoWrite,
                I8086BusCycle.InterruptAcknowledge => BusOperation.InterruptAcknowledge,
                _ => BusOperation.None
            };

            return new()
            {
                Number = Processor.ClockCount,
                Address = Processor.BusAddress,
                Value = (byte)Processor.BusData,
                Operation = operation,
                IsOpcodeFetch = operation == BusOperation.Read && Processor.BusCycle == I8086BusCycle.Fetch
            };
        }
    }

    /// <summary>
    ///  Runs to the end of the instruction or interrupt response, or until the halted CPU waits for an interrupt.
    /// </summary>
    /// <param name="maximumCycles">The most clocks to run.</param>
    /// <returns>What happened.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 1024)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.ClockCount;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            bool wasHalted = Processor.IsHalted;
            bool wasStarting = Processor.IsStarting;
            StepCycle();

            // After a reset the first instruction is still to come, and taking it ends none.
            if (Processor.IsInstructionBoundary && !wasStarting)
            {
                return Result(ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false));
            }

            if (wasHalted && Processor.IsHalted && !IsWaking) { return Result(StepStop.Waiting); }
            tookInterrupt |= Processor.IsTakingInterrupt;
        }

        return Result(StepStop.BudgetExhausted);

        ProcessorExecutionResult Result(StepStop stop) => new() { Stop = stop, Cycles = Processor.ClockCount - start };
    }

    // Whether an interrupt will end HLT.
    private bool IsWaking => Bus.Interrupts.Interrupt && Processor.Registers.Flags.HasFlag(I8086Flags.InterruptEnable);

    string IMachine.Id => "tandy1000";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Vga is { } vga ? vga : Bus.Video;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek(address);

    int IMachine.MemoryArea(uint address) => (int)Bus.AreaAt(address);

    MemoryKind IMachine.AreaKind(int area) => Kind((Tandy1000MemoryArea)area);

    void IMachine.QueueKey(byte code) => Bus.Typing.Type(code);

    ulong IMachineClock.Ticks => Bus.Dots;

    ClockRate IMachineClock.TicksPerSecond => Tandy1000Timing.Dots;

    int IMachineClock.ReferenceHertz => ReferenceHertz;

    int IMachineClock.CyclesWithin(ulong ticks, int maximum) =>
        IMachineClock.OneCycleATick(ticks / (ulong)Bus.DotsPerClock, maximum);

    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        Reset();
    }

    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Processor, ResetEntry);

    int IKeyboard.MaximumCode => 0x7F;

    bool IKeyboard.Type(int code) => Bus.Typing.Type(code);

    int? IKeyboard.Pending => Bus.Typing.Pending;

    bool IKeyMatrix.Press(int key) => Hold(key, down: true);

    void IKeyMatrix.Release(int key) => Hold(key, down: false);

    private bool Hold(int key, bool down)
    {
        Tandy1000Key code = (Tandy1000Key)(key - FirstMatrixKey);
        if (key is < FirstMatrixKey or > FirstMatrixKey + 0xFF || !Enum.IsDefined(code)) { return false; }
        Bus.Keyboard.SetKey(code, down);
        return true;
    }

    int IAudioSource.Channels => Bus.Midi?.Module is null ? 1 : 2;

    int IAudioSource.SampleRate => Bus.Sound.SampleRate;

    void IAudioSource.Attach(IAudioSink? sink) => Bus.Sound.Sink = Bus.Midi?.Module is { } module ? module.Join(sink) : sink;

    void IAudioSource.Flush() => Bus.Sound.Flush();

    Enum IMemoryInspection.ReadArea(uint address) => Bus.AreaAt(address);

    Enum IMemoryInspection.WriteArea(uint address) => Bus.AreaAt(address);

    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.AreaAt(address));

    MemoryKind IMemoryInspection.KindOf(Enum area) => area is Tandy1000MemoryArea typed ? Kind(typed) : MemoryKind.None;

    bool IMemoryInspection.IsVideo(Enum area) => area is Tandy1000MemoryArea.VideoWindow
        or Tandy1000MemoryArea.DisplayCard;

    bool IMemoryInspection.CanPoke(uint address) => Kind(Bus.AreaAt(address)) == MemoryKind.Ram;

    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"${address & 0xFFFFF:X5} is not RAM.", nameof(address));
        }

        Bus.Poke(address, value);
    }

    private static MemoryKind Kind(Tandy1000MemoryArea area) => area switch
    {
        Tandy1000MemoryArea.Rom
            or Tandy1000MemoryArea.AdapterRom
            or Tandy1000MemoryArea.DisplayCardRom => MemoryKind.Rom,
        Tandy1000MemoryArea.Empty => MemoryKind.None,
        _ => MemoryKind.Ram
    };

    private FloppyDrive Drive(int number, Upd765DriveKind kind)
    {
        // The heads of a 40-track drive go a track or two further.
        bool isForty = kind.LastCylinder < 60;
        string letter = number == 0 ? "A" : "B";
        return new(
            Bus.Floppy,
            number,
            new DeviceInfo
            {
                Name = $"Drive {letter}",
                ShortName = $"{letter}:",
                Description = isForty ? "5¼-inch double-sided floppy drive, 360K" : "3½-inch double-sided floppy drive, 720K",
                FloppySize = isForty ? FloppySize.Inch525 : FloppySize.Inch35,
                Controller = "μPD765",
                Formats = ["img", "ima", "dmk", "imd", "td0", "hfe", "a2r", "scp", "raw"],
                SaveFormats = ["img", "ima", "dmk", "imd", "hfe"],
                Operations = MediaOperations.Insert
                    | MediaOperations.Eject
                    | MediaOperations.WriteProtect
                    | MediaOperations.Save,
                Tracks = isForty ? 40 : 80,
                Sides = kind.Sides
            });
    }
}
