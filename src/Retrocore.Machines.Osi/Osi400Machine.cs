// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using System.Runtime.CompilerServices;

namespace Retrocore.Machines.Osi;

/// <summary>
///  A caller-clocked Ohio Scientific Model 400 Superboard: the board both CPUs share, with its RAM, ACIA, optional PIA
///  and PROMs, and the serial terminal on the ACIA. <see cref="Osi400M6502Machine"/> and
///  <see cref="Osi400M6800Machine"/> add the CPU.
/// </summary>
/// <remarks>
///  <para>
///   See <see cref="Osi400Bus"/> for the decoding.
///  </para>
/// </remarks>
public abstract class Osi400Machine : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IMemoryInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<Osi400MemoryArea>();

    // Half microseconds run, and whether the devices are half a microsecond behind them.
    private ulong _ticks;
    private bool _half;

    /// <summary>
    ///  Builds the board; the CPU's class then builds the CPU and calls <see cref="Start"/>.
    /// </summary>
    /// <param name="configuration">The baud rate and whether the PIA is fitted.</param>
    /// <param name="roms">The PROMs.</param>
    /// <exception cref="ArgumentException">The configuration is invalid.</exception>
    private protected Osi400Machine(Osi400Configuration configuration, Osi400Roms roms)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(roms);
        configuration.Validate();
        Configuration = configuration;
        Bus = new(configuration, roms);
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
    ///  Gets the serial terminal.
    /// </summary>
    public SerialTerminal Terminal => Bus.Terminal;

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices => [];

    /// <inheritdoc/>
    public abstract ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Gets the CPU cycles run.
    /// </summary>
    private protected abstract ulong CycleCount { get; }

    /// <summary>
    ///  Gets the CPU's view for the debugger.
    /// </summary>
    private protected abstract ICpuDebugView Cpu { get; }

    /// <summary>
    ///  Gets the address the CPU's reset vector holds, in the CPU's byte order.
    /// </summary>
    private protected abstract int ResetEntry { get; }

    /// <summary>
    ///  Gets the machine's identifier.
    /// </summary>
    private protected abstract string Id { get; }

    /// <summary>
    ///  RESET, the board's only control: resets the CPU and a fitted PIA. As on Retrocore's other serial machines, it
    ///  also drops the keys typed that the terminal hasn't sent, a modeling choice: the terminal is a separate device
    ///  the reset line doesn't reach. RAM, the ACIA and the terminal's screen keep their state.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        ResetProcessor();
    }

    /// <inheritdoc/>
    public void StepCycle() => Advance(StepProcessor());

    /// <summary>
    ///  Runs the devices for a cycle that the CPU has run.
    /// </summary>
    /// <param name="isStretched">Whether the board's clock stretched the cycle by half.</param>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private protected void Advance(bool isStretched)
    {
        _ticks += isStretched ? 3UL : 2UL;
        Bus.Tick();
        if (!isStretched) { return; }

        // The devices' clock runs on through a long cycle: two of those are three of its microseconds.
        _half = !_half;
        if (!_half) { Bus.Tick(); }
    }

    /// <summary>
    ///  Runs an exact number of cycles.
    /// </summary>
    /// <param name="cycles">The cycles.</param>
    public abstract void Run(ulong cycles);

    /// <inheritdoc/>
    public abstract ProcessorExecutionResult StepInstruction(int maximumCycles);

    /// <summary>
    ///  Connects the PIA to the CPU's cycle count and starts the CPU's reset, once the CPU's class has built it.
    /// </summary>
    private protected void Start()
    {
        if (Bus.Pia is { } pia) { pia.CycleCount = () => CycleCount; }
        ResetProcessor();
    }

    /// <summary>
    ///  Runs the CPU one cycle.
    /// </summary>
    /// <returns>Whether the board's clock stretched the cycle by half.</returns>
    private protected abstract bool StepProcessor();

    /// <summary>
    ///  Starts the CPU's reset.
    /// </summary>
    private protected abstract void ResetProcessor();

    private static MemoryKind Kind(Osi400MemoryArea area) => area switch
    {
        Osi400MemoryArea.Ram => MemoryKind.Ram,
        Osi400MemoryArea.Acia or Osi400MemoryArea.Pia => MemoryKind.Io,
        Osi400MemoryArea.Prom or Osi400MemoryArea.SecondProm => MemoryKind.Rom,
        _ => MemoryKind.None
    };

    /// <inheritdoc/>
    string IMachine.Id => Id;

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Cpu;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Terminal;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((Osi400MemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Terminal.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => _ticks;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(Osi400Timing.TickHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => Osi400Timing.ClockHertz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) =>
        IMachineClock.OneCycleATick(ticks / 2, maximum);

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        Reset();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Cpu, ResetEntry);

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code)
    {
        if (code is < 0 or > 0x7F) { return false; }
        Terminal.Type((byte)code);
        return true;
    }

    /// <inheritdoc/>
    int? IKeyboard.Pending => Terminal.PendingKeys + ((Bus.Acia.Status & Acia6850.ReceiveFull) != 0 ? 1 : 0);

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is Osi400MemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.Area((ushort)address) == Osi400MemoryArea.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (Bus.Area((ushort)address) != Osi400MemoryArea.Ram)
        {
            throw new ArgumentException($"${address:X4} is not RAM.");
        }

        Bus.Write((ushort)address, value);
    }
}
