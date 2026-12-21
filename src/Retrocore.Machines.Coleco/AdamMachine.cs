// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The Coleco Adam (1983): the ColecoVision's Z80, video display processor and sound chip with 64K of RAM, SmartWriter
///  and EOS in ROM, and ADAMnet, a serial network of 6801s: the master on the board, which moves the Z80's requests to
///  the devices and their data into its RAM by DMA, and a 6801 in each device. This has the keyboard, the 64K memory
///  expander and, with their ROMs, the Digital Data Pack drive, the disk drives and the printer.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one Z80 T-state (3.579545 MHz). The 6801s run at E = 1 MHz (a 4 MHz crystal),
///   stepped as the Z80's T-states accumulate a microsecond. The video display processor's interrupt is the Z80's
///   NMI. While the master's _DMA is low the MIOC holds the Z80's BUSRQ (Technical Reference Manual, section 2), unless
///   <see cref="BusRequests"/> is off, as MAME has it.
///  </para>
///  <para>
///   Follows MAME 0.289's <c>adam.cpp</c>, <c>adamnet.cpp</c>, <c>kb.cpp</c> and <c>bus/adam/ram.cpp</c>
///   (BSD-3-Clause, copyright holder Curt Coder), whose license THIRD-PARTY-NOTICES carries: as there, the Z80 gets no
///   wait states (MAME leaves the sound chip's READY unconnected on the Adam), the network's devices reset on the
///   ADAMnet port's falling bit 0, and the master's DMA reaches the board's RAM, never the expander's.
///  </para>
/// </remarks>
public sealed class AdamMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IAudioSource, IMemoryInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<AdamMemoryArea>();

    /// <summary>
    ///  The 6801s' E clock, in hertz.
    /// </summary>
    public const int NetClockHertz = 1_000_000;

    private int _netPhase;

    /// <summary>
    ///  Creates the machine, powered on.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="memoryExpander">
    ///  Whether the 64K memory expander is in the right expansion slot, as MAME's Adam has it by default.
    /// </param>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    public AdamMachine(AdamRoms roms, bool memoryExpander = true)
    {
        ArgumentNullException.ThrowIfNull(roms);
        Bus = new(roms, memoryExpander);
        Processor = new(Bus);
        Bus.Reset(game: false);
        List<IDevice> devices = [.. Bus.DataPack?.Drives ?? []];
        if (Bus.Disk is { } disk) { devices.Add(disk.Drive); }
        if (Bus.Disk2 is { } disk2) { devices.Add(disk2.Drive); }
        if (Bus.Printer is { } printer) { devices.Add(printer.Output); }
        Devices = devices;

        // As on the ColecoVision, the video display processor starts a Z80 clock on, where MAME's does.
        Bus.Video.Run(ColecoTiming.VideoClocksPerCycle);
    }

    /// <summary>
    ///  Gets the memory, I/O and devices.
    /// </summary>
    public AdamBus Bus { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<AdamBus> Processor { get; }

    /// <summary>
    ///  Gets or sets whether the master's DMA holds the Z80 off the bus (BUSRQ), as the board does. MAME doesn't, so
    ///  its oracle runs turn it off.
    /// </summary>
    public bool BusRequests { get; set; } = true;

    /// <summary>
    ///  Gets the devices the hosts show: the Data Pack drives, the disk drives and the printer, where the Adam has
    ///  them.
    /// </summary>
    public IReadOnlyList<IDevice> Devices { get; }

    /// <summary>
    ///  Gets the last T-state.
    /// </summary>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Runs one Z80 T-state, and the 6801s' E cycles that fall in it.
    /// </summary>
    public void StepCycle()
    {
        Z80Signals current = Processor.Signals;
        Z80Signals signals = current & ~(Z80Signals.NonMaskableInterrupt | Z80Signals.BusRequest);
        if (Bus.Video.InterruptRequest) { signals |= Z80Signals.NonMaskableInterrupt; }
        if (BusRequests && Bus.MasterPins.DmaRequested) { signals |= Z80Signals.BusRequest; }
        if (signals != current) { Processor.Signals = signals; }
        Processor.StepCycle();
        Bus.Tick();
        _netPhase += NetClockHertz;
        if (_netPhase >= ColecoTiming.ClockHertz)
        {
            _netPhase -= ColecoTiming.ClockHertz;
            Bus.TickNet();
        }
    }

    /// <summary>
    ///  Runs T-states.
    /// </summary>
    /// <param name="cycles">The T-states.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <summary>
    ///  Runs to the end of the instruction or interrupt response, or until the halted Z80 waits for an interrupt.
    /// </summary>
    /// <param name="maximumCycles">The most T-states to run.</param>
    /// <returns>What happened.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 1024)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            bool released = Processor.IsBusReleased;
            if (Processor.IsWaiting && Processor.IsInstructionBoundary && !released && !Bus.Video.InterruptRequest)
            {
                return new() { Stop = StepStop.Waiting, Cycles = Processor.CycleCount - start };
            }

            StepCycle();
            if (Processor.IsInstructionBoundary && !released)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = Processor.CycleCount - start
                };
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.CycleCount - start };
    }

    /// <summary>
    ///  Presses the computer reset switch: the Z80, the master 6801, the MIOC (to SmartWriter's map, with the ADAMnet
    ///  port cleared), the video display processor and the cartridge's bank reset.
    /// </summary>
    public void Reset() => Reset(game: false);

    /// <summary>
    ///  Presses the cartridge reset switch: as <see cref="Reset()"/>, but to the ColecoVision's map, OS7 and the
    ///  cartridge.
    /// </summary>
    public void ResetToCartridge() => Reset(game: true);

    private void Reset(bool game)
    {
        Processor.Reset();
        Bus.Reset(game);
    }

    // Typed characters and keys go to the keyboard: printable ASCII and the control characters AdamTyping takes, and
    // from AdamTyping.KeyCodes each key by its place in the matrix.
    int IKeyboard.MaximumCode => 0xFF;

    bool IKeyboard.Type(int code) => Bus.Typing.Type(code);

    int? IKeyboard.Pending => Bus.Typing.Pending;

    string IMachine.Id => "adam";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.Video;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((AdamMemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Typing.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.CycleCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(ColecoTiming.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => ColecoTiming.ClockHertz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => IMachineClock.OneCycleATick(ticks, maximum);

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The computer reset switch: see <see cref="Reset()"/>.
    ///  </para>
    /// </remarks>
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
    /// <remarks>
    ///  <para>
    ///   The slot reads nothing without a cartridge, or past the end of a cartridge without bank switching.
    ///  </para>
    /// </remarks>
    MemoryKind IMemoryInspection.KindAt(uint address)
    {
        AdamMemoryArea area = Bus.AreaAt((ushort)address);
        bool empty = area == AdamMemoryArea.Cartridge
            && (Bus.Cartridge is not { } cartridge
                || (!cartridge.IsBanked && (ushort)address - 0x8000 >= cartridge.Size));

        return empty ? MemoryKind.None : Kind(area);
    }

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is AdamMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) =>
        Bus.AreaAt((ushort)address) is AdamMemoryArea.Ram or AdamMemoryArea.ExpanderRam;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"${address:X4} is not RAM.", nameof(address));
        }

        Bus.Write((ushort)address, value);
    }

    private static MemoryKind Kind(AdamMemoryArea area) => area switch
    {
        AdamMemoryArea.Ram or AdamMemoryArea.ExpanderRam => MemoryKind.Ram,
        AdamMemoryArea.Expansion => MemoryKind.None,
        _ => MemoryKind.Rom
    };
}
