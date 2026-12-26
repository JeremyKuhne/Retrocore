// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.W65C816;

namespace Retrocore.Machines.Apple2gs;

public sealed partial class Apple2gsMachine
    : IMachine, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IMemoryInspection
{
    // The fast rate, before the RAM's refresh and the slow cycles take their share.
    private const int ReferenceHertz = 2_863_636;
    private static readonly string[] s_memoryAreas = Enum.GetNames<Apple2gsMemoryArea>();
    private IReadOnlyList<Devices.IDevice> _devices = [];
    private IReadOnlyList<Devices.IDevice>? _cardDevices;
    private IReadOnlyList<Devices.IDevice>? _diskDevices;

    /// <summary>
    ///  Connects a printer to the printer port, before the machine starts.
    /// </summary>
    /// <param name="printer">
    ///  The printer, or the serial interface of one, made for the <see cref="Apple2gsClock.Rate"/>.
    /// </param>
    /// <exception cref="InvalidOperationException">There is one already.</exception>
    public void ConnectPrinter(Devices.ISerialPrinter printer)
    {
        ArgumentNullException.ThrowIfNull(printer);
        Bus.MegaII.ConnectPrinter(printer);
        _cardDevices = null;
    }

    /// <summary>
    ///  Runs a number of processor clocks.
    /// </summary>
    /// <param name="cycles">The clocks.</param>
    public void Run(ulong cycles)
    {
        for (ulong i = 0; i < cycles; i++) { StepCycle(); }
    }

    /// <summary>
    ///  Runs to the end of the current or next instruction, or interrupt's or reset's sequence, within a budget.
    /// </summary>
    /// <param name="maximumCycles">The most processor clocks to run.</param>
    /// <returns>Why it stopped, and the clocks run.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 256)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        bool tookInterrupt = Processor.IsTakingInterrupt;
        bool reset = Processor.Sequence == W65C816Sequence.Reset && !Processor.IsInstructionBoundary;
        for (int i = 1; i <= maximumCycles; i++)
        {
            StepCycle();
            tookInterrupt |= Processor.Sequence == W65C816Sequence.Interrupt;
            reset |= Processor.Sequence == W65C816Sequence.Reset;
            if (Processor.Status != ProcessorExecutionStatus.Running || Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(
                        Processor.Status,
                        ProcessorExecutionResult.SequenceStop(tookInterrupt, reset)),
                    Cycles = (ulong)i
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = (ulong)maximumCycles };
    }

    /// <inheritdoc/>
    string IMachine.Id => "apple2gs";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Bus.Video;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    IReadOnlyList<Devices.IDevice> IMachine.Devices
    {
        get
        {
            MegaII megaII = Bus.MegaII;
            if (!ReferenceEquals(_cardDevices, megaII.Slots.Devices) || !ReferenceEquals(_diskDevices, megaII.Disks.Devices))
            {
                _diskDevices = megaII.Disks.Devices;
                _cardDevices = megaII.Slots.Devices;
                _devices =
                [
                    .. _diskDevices,
                    .. _cardDevices,
                    megaII.PrinterPort.Device,
                    megaII.ModemPort.Device,
                    .. megaII.Printer is { } printer ? (IReadOnlyList<Devices.IDevice>)[printer.Device] : []
                ];
            }

            return _devices;
        }
    }

    /// <inheritdoc/>
    ProcessorCycle IMachine.LastCycle => Processor.LastCycle;

    /// <inheritdoc/>
    byte IMachine.Peek(uint address) => Bus.Peek(address & 0xFF_FFFF);

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.ReadArea(address & 0xFF_FFFF);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((Apple2gsMemoryArea)area);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Bus.Clock.Now;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => Apple2gsClock.Rate;

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => ReferenceHertz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) =>
        IMachineClock.OneCycleATick(ticks / Apple2gsClock.FastCyclePeriods, maximum);

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        Reset();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry =>
        IMachineLifecycle.AtEntry(Processor, Bus.Peek(0xFF_FFFC) | (Bus.Peek(0xFF_FFFD) << 8));

    /// <inheritdoc/>
    int IAudioSource.Channels => 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.MegaII.Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.MegaII.Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.MegaII.Audio.Flush();

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code)
    {
        if (code is < 0 or > 0x7F) { return false; }
        QueueKey((byte)code);
        return true;
    }

    /// <inheritdoc/>
    int? IKeyboard.Pending => _adb.KeysWaiting;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.ReadArea(address & 0xFF_FFFF);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.WriteArea(address & 0xFF_FFFF);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.ReadArea(address & 0xFF_FFFF));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is Apple2gsMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Kind(Bus.ReadArea(address & 0xFF_FFFF)) == MemoryKind.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!Bus.Poke(address & 0xFF_FFFF, value)) { throw new ArgumentException($"${address:X6} is not RAM."); }
    }

    private static MemoryKind Kind(Apple2gsMemoryArea area) => area switch
    {
        Apple2gsMemoryArea.FastRam or Apple2gsMemoryArea.SlowRam => MemoryKind.Ram,
        Apple2gsMemoryArea.Rom => MemoryKind.Rom,
        Apple2gsMemoryArea.Io or Apple2gsMemoryArea.Card => MemoryKind.Io,
        _ => MemoryKind.None
    };
}
