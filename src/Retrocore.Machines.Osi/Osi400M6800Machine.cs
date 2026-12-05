// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6800;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Osi;

/// <summary>
///  A caller-clocked Ohio Scientific Model 400 Superboard with a 6800: OSI's 413A, sold with the 68A serial monitor
///  as the 415A kit.
/// </summary>
/// <remarks>
///  <para>
///   The 6800 takes its reset vector from <c>$FFFE</c>, high byte first. OSI's 68A 8K monitor at <c>$FE00</c>
///   supplies it when its PROM answers <c>$FF00</c> too, and the 68A2, the same monitor moved to <c>$FF00</c>,
///   supplies it there, alone or as a second PROM. The terminal is an ASCII serial terminal on the ACIA. See
///   <see cref="Osi400Bus"/> for the decoding.
///  </para>
/// </remarks>
public sealed class Osi400M6800Machine : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IMemoryInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<Osi400MemoryArea>();

    /// <summary>
    ///  Builds a machine and starts its reset.
    /// </summary>
    /// <param name="configuration">The baud rate and whether the PIA is fitted.</param>
    /// <param name="roms">The PROMs.</param>
    /// <exception cref="ArgumentException">The configuration is invalid.</exception>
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
    ///  Gets the 6800.
    /// </summary>
    public M6800Processor<Osi400Bus> Processor { get; }

    /// <summary>
    ///  Gets the serial terminal.
    /// </summary>
    public SerialTerminal Terminal => Bus.Terminal;

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices => [];

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  RESET, the board's only control: resets the CPU and a fitted PIA, and drops the keys typed that the terminal
    ///  hasn't sent. RAM, the ACIA and the terminal's screen keep their state.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Processor.Reset();
    }

    /// <inheritdoc/>
    public void StepCycle()
    {
        Processor.StepCycle();
        Bus.Tick();
    }

    /// <summary>
    ///  Runs an exact number of cycles.
    /// </summary>
    /// <param name="cycles">The cycles.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <summary>
    ///  Finishes the current instruction, interrupt or reset sequence, or runs one, within a cycle limit.
    /// </summary>
    /// <param name="maximumCycles">The most cycles to run.</param>
    /// <returns>Why it stopped and the cycles it ran.</returns>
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

    /// <inheritdoc/>
    string IMachine.Id => "osi400-6800";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Terminal;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    byte IMachine.Peek(ushort address) => Bus.Peek(address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(ushort address) => (int)Bus.Area(address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Osi400Machines.Kind((Osi400MemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Terminal.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.CycleCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(Osi400Timing.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => Osi400Timing.ClockHertz;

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
    bool IMachineLifecycle.AtResetEntry =>
        IMachineLifecycle.AtEntry(Processor, (Bus.Peek(0xFFFE) << 8) | Bus.Peek(0xFFFF));

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => Osi400Machines.Type(Bus, code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => Osi400Machines.Pending(Bus);

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(ushort address) => Bus.Area(address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(ushort address) => Bus.Area(address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(ushort address) => Osi400Machines.Kind(Bus.Area(address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) =>
        area is Osi400MemoryArea typed ? Osi400Machines.Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(ushort address) => Bus.Area(address) == Osi400MemoryArea.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(ushort address, byte value) => Osi400Machines.Poke(Bus, address, value);
}
