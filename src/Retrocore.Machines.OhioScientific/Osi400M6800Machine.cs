// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6800;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.OhioScientific;

/// <summary>
///  A caller-clocked Model 400 in its 6800-based 413A configuration.
/// </summary>
public sealed class Osi400M6800Machine : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IMemoryInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<Osi400MemoryArea>();

    /// <summary>
    ///  Constructs a machine and starts its reset sequence.
    /// </summary>
    /// <param name="configuration">The interface configuration.</param>
    /// <param name="roms">The PROMs.</param>
    public Osi400M6800Machine(Osi400Configuration configuration, Osi400Roms roms)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(roms);
        configuration.Validate();
        Configuration = configuration;
        Bus = new(configuration, roms);
        Processor = new(Bus);
        if (Bus.Pia is { } pia) { pia.CycleCount = () => Processor.CycleCount; }
        Processor.Reset();
    }

    /// <summary>
    ///  Gets the configuration.
    /// </summary>
    public Osi400Configuration Configuration { get; }

    /// <summary>
    ///  Gets the memory and interfaces.
    /// </summary>
    public Osi400Bus Bus { get; }

    /// <summary>
    ///  Gets the MC6800.
    /// </summary>
    public M6800Processor<Osi400Bus> Processor { get; }

    /// <summary>
    ///  Gets the external serial terminal.
    /// </summary>
    public SerialTerminal Terminal => Bus.Terminal;

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices => [];

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Resets the processor; RAM and the external terminal retain their contents.
    /// </summary>
    public void Reset() => Processor.Reset();

    /// <inheritdoc/>
    public void StepCycle()
    {
        bool irq = Bus.Interrupt;
        M6800Signals signals = Processor.Signals;
        if (irq != ((signals & M6800Signals.InterruptRequest) != 0))
        {
            Processor.Signals = irq
                ? signals | M6800Signals.InterruptRequest
                : signals & ~M6800Signals.InterruptRequest;
        }

        Processor.StepCycle();
        Bus.Tick();
    }

    /// <inheritdoc/>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <inheritdoc/>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 64)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool started = !Processor.IsInstructionBoundary;
        bool interrupt = Processor.IsTakingInterrupt;
        bool reset = Processor.IsResetting;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            started |= Processor.LastCycle.IsOpcodeFetch || !Processor.IsInstructionBoundary;
            interrupt |= Processor.IsTakingInterrupt;
            reset |= Processor.IsResetting;
            if (Processor.IsWaiting)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(Processor.Status, StepStop.InstructionRetired),
                    Cycles = Processor.CycleCount - start
                };
            }

            if (started && Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(interrupt, reset),
                    Cycles = Processor.CycleCount - start
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.CycleCount - start };
    }

    string IMachine.Id => "osi400";
    ICpuDebugView IMachine.Cpu => Processor;
    IVideoSource IMachine.Video => Terminal;
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;
    byte IMachine.Peek(ushort address) => Bus.Peek(address);
    int IMachine.MemoryArea(ushort address) => (int)Bus.Area(address);
    MemoryKind IMachine.AreaKind(int area) => Kind((Osi400MemoryArea)area);
    void IMachine.QueueKey(byte code) => Terminal.Type(code);
    ulong IMachineClock.Ticks => Processor.CycleCount;
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(Osi400Timing.ClockHertz);
    int IMachineClock.ReferenceHertz => Osi400Timing.ClockHertz;
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => IMachineClock.OneCycleATick(ticks, maximum);
    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        Reset();
    }

    bool IMachineLifecycle.AtResetEntry =>
        IMachineLifecycle.AtEntry(Processor, (Bus.Peek(0xFFFE) << 8) | Bus.Peek(0xFFFF));

    int IKeyboard.MaximumCode => 0x7F;
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0x7F && Typed(code);
    int? IKeyboard.Pending => Terminal.PendingKeys + ((Bus.Acia.Status & Acia6850.ReceiveFull) != 0 ? 1 : 0);
    Enum IMemoryInspection.ReadArea(ushort address) => Bus.Area(address);
    Enum IMemoryInspection.WriteArea(ushort address) => Bus.Area(address);
    MemoryKind IMemoryInspection.KindAt(ushort address) => Kind(Bus.Area(address));
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is Osi400MemoryArea typed ? Kind(typed) : MemoryKind.None;
    bool IMemoryInspection.IsVideo(Enum area) => false;
    bool IMemoryInspection.CanPoke(ushort address) => Bus.Area(address) == Osi400MemoryArea.Ram;

    void IMemoryInspection.Poke(ushort address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address)) { throw new ArgumentException($"${address:X4} is not RAM."); }
        Bus.Write(address, value);
    }

    private bool Typed(int code)
    {
        Terminal.Type((byte)code);
        return true;
    }

    private static MemoryKind Kind(Osi400MemoryArea area) => area switch
    {
        Osi400MemoryArea.None => MemoryKind.None,
        Osi400MemoryArea.Ram => MemoryKind.Ram,
        Osi400MemoryArea.Acia or Osi400MemoryArea.Pia => MemoryKind.Io,
        _ => MemoryKind.Rom
    };
}
