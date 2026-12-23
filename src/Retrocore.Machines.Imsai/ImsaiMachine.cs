// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I8080;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  An IMSAI 8080: the 8080 at 2 MHz (the MPU-A), RAM, the SIO 2 serial board with a terminal, and the CP-A front
///  panel.
/// </summary>
/// <remarks>
///  <para>
///   It has no ROM but the VIO-C's, which nothing starts by itself: programs arrive through the front panel, the serial
///   port or a disk. The VIO-C takes the terminal's place as the screen, and the terminal is then the keyboard. At
///   power-on and after RESET the machine is stopped at address 0 until RUN, as machines with IMSAI's Rev. 4 front panel modification (March 1977) are;
///   <see cref="FrontPanel"/>'s <see cref="S100FrontPanel.Run"/> starts it. The SIO 2's interrupts go to the bus's
///   vectored lines, as the memory boards' do, and only the PIC-8 takes those to the CPU. A RAM 4A's
///   jumper to the CPU's own line, PINT, for a machine without a PIC-8, is not emulated.
///  </para>
/// </remarks>
public sealed class ImsaiMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IMemoryInspection, IPortInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<ImsaiMemoryArea>();

    /// <summary>
    ///  Builds a machine.
    /// </summary>
    /// <param name="configuration">Its boards and switches.</param>
    public ImsaiMachine(ImsaiConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        configuration.Validate();
        Configuration = configuration;
        Bus = new(configuration);
        Processor = new(Bus, I8080Variant.I8080);
        Devices =
        [
            .. Bus.Floppy?.Interface.Drives ?? [],
            .. Bus.Mio is { } mio ? (IDevice[])[mio.Cassette] : [],
            .. Bus.Printer is { } printer ? (IDevice[])[printer.Device] : []
        ];
    }

    /// <summary>
    ///  Gets the configuration.
    /// </summary>
    public ImsaiConfiguration Configuration { get; }

    /// <summary>
    ///  Gets the bus.
    /// </summary>
    public ImsaiBus Bus { get; }

    /// <summary>
    ///  Gets the 8080.
    /// </summary>
    public I8080Processor<ImsaiBus> Processor { get; }

    /// <summary>
    ///  Gets the terminal.
    /// </summary>
    public SerialTerminal Terminal => Bus.Terminal;

    /// <summary>
    ///  Gets the front panel.
    /// </summary>
    public S100FrontPanel FrontPanel => Bus.FrontPanel;

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices { get; }

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Gets what the front panel's lights show. The PROGRAMMED OUTPUT lights are apart, in
    ///  <see cref="ImsaiBus.ProgrammedOutput"/>.
    /// </summary>
    public S100PanelLights Lights => FrontPanel.Lights(Processor);

    /// <summary>
    ///  RESET, as the front panel's switch: the boards reset, and the CPU stops at address 0. RAM keeps its contents.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Processor.Reset();
    }

    /// <summary>
    ///  EXTERNAL CLEAR, as the front panel's switch: the interface boards reset, and the CPU does not.
    /// </summary>
    public void ExternalClear() => Bus.ExternalClear();

    /// <inheritdoc/>
    public void StepCycle()
    {
        Processor.StepCycle();
        CompleteCycle();
    }

    private void CompleteCycle()
    {
        Bus.Tick();
        Bus.TickInterrupts(Processor);
        if (FrontPanel.IsActive) { FrontPanel.Tick(Processor); }
        Bus.Floppy?.Tick(Processor);
    }

    /// <summary>
    ///  Runs a number of CPU cycles.
    /// </summary>
    /// <param name="cycles">The cycles.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <inheritdoc/>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 32)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        // Only the 8080's first state after a boundary tells a response from an RST, whose internal cycle looks the
        // same.
        bool first = Processor.IsInstructionBoundary;
        bool tookInterrupt = false;
        for (int index = 0; index < maximumCycles; index++)
        {
            if (Processor.IsWaiting && Processor.IsInstructionBoundary)
            {
                if (Processor.StepInstruction(1).Stop == StepStop.Waiting)
                {
                    return new() { Stop = StepStop.Waiting, Cycles = Processor.CycleCount - start };
                }

                CompleteCycle();
            }
            else
            {
                StepCycle();
            }

            // A state the FIF's HOLD takes doesn't move the processor, so it reaches no boundary.
            if (Processor.IsHolding) { continue; }
            if (first)
            {
                tookInterrupt = Processor.IsTakingInterrupt;
                first = false;
            }

            if (Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = Processor.CycleCount - start
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.CycleCount - start };
    }

    string IMachine.Id => "imsai";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.Vio ?? (IVideoSource)Bus.Terminal;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((ImsaiMemoryArea)area);

    void IMachine.QueueKey(byte code) => Bus.Terminal.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.CycleCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(ImsaiTiming.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => ImsaiTiming.ClockHertz;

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
    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Processor, 0);

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0x7F && Typed(code);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Unknown: the terminal counts the keys it has yet to send, but not the one the serial board holds.
    ///  </para>
    /// </remarks>
    int? IKeyboard.Pending => null;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is ImsaiMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => area is ImsaiMemoryArea.VioScreen;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => ((IMemoryInspection)this).KindAt(address) == MemoryKind.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address)) { throw new ArgumentException($"${address:X4} is not RAM."); }
        Bus.Poke((ushort)address, value);
    }

    /// <inheritdoc/>
    byte IPortInspection.PeekPort(ushort port) => Bus.PeekPort((byte)port);

    // Types a key on the terminal.
    private bool Typed(int code)
    {
        Terminal.Type((byte)code);
        return true;
    }

    private static MemoryKind Kind(ImsaiMemoryArea area) => area switch
    {
        ImsaiMemoryArea.Ram or ImsaiMemoryArea.VioScreen => MemoryKind.Ram,
        ImsaiMemoryArea.VioFirmware => MemoryKind.Rom,
        _ => MemoryKind.None
    };
}
