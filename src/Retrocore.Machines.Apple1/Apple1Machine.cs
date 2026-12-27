// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6502;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Apple1;

/// <summary>
///  A caller-clocked Apple-1, independent of UI and debugger protocols.
/// </summary>
public sealed class Apple1Machine : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IMemoryInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<Apple1MemoryArea>();

    /// <summary>
    ///  Constructs a machine and resets it.
    /// </summary>
    /// <param name="configuration">The memory and cards.</param>
    /// <param name="roms">Caller-supplied firmware.</param>
    /// <exception cref="ArgumentException">
    ///  The configuration is invalid, or it has the cassette interface and the ROMs have no PROM for it.
    /// </exception>
    public Apple1Machine(Apple1Configuration configuration, Apple1Roms roms)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(roms);
        configuration.Validate();
        if (configuration.CassetteInterface && roms.Cassette.IsEmpty)
        {
            throw new ArgumentException("The cassette interface needs its PROM.", nameof(roms));
        }

        Configuration = configuration;
        Bus = new(configuration, roms);
        Processor = new(Bus);
        Bus.Pia.CycleCount = () => Processor.CycleCount;
        Processor.Reset();
        CassetteDrive = Bus.Cassette is { } cassette ? new(cassette) : null;
        Devices = CassetteDrive is null ? [] : [CassetteDrive];
    }

    /// <summary>
    ///  Gets the configuration.
    /// </summary>
    public Apple1Configuration Configuration { get; }

    /// <summary>
    ///  Gets the memory and devices.
    /// </summary>
    public Apple1Bus Bus { get; }

    /// <summary>
    ///  Gets the 6502.
    /// </summary>
    public Processor<Apple1Bus> Processor { get; }

    /// <summary>
    ///  Gets the cassette recorder, or null without the cassette interface.
    /// </summary>
    public Apple1CassetteDrive? CassetteDrive { get; }

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices { get; }

    /// <summary>
    ///  Gets the terminal.
    /// </summary>
    public Apple1Terminal Terminal => Bus.Terminal;

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public Apple1Keyboard Keyboard => Bus.Keyboard;

    /// <summary>
    ///  Presses RESET, which resets the 6502 and the PIA; RAM and the screen are kept.
    /// </summary>
    public void Reset()
    {
        Bus.Pia.Reset();
        Bus.Terminal.Reset();
        Processor.Reset();
    }

    /// <summary>
    ///  Presses CLEAR SCREEN.
    /// </summary>
    public void ClearScreen() => Bus.Terminal.ClearScreen();

    /// <summary>
    ///  Advances the CPU one cycle and the devices with it; <see cref="LastCycle"/> then describes the CPU's bus
    ///  activity. A cycle that the RAM's refresh follows takes the refresh's cycle too, as the board holds the 6502's
    ///  clock for it.
    /// </summary>
    public void StepCycle()
    {
        Processor.StepCycle();
        Bus.Tick();
        Refresh();
    }

    private void Refresh()
    {
        if (!Terminal.IsRefreshCycle) { return; }
        Terminal.TakeRefresh();
        Bus.Tick();
    }

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Runs an exact number of CPU cycles.
    /// </summary>
    /// <param name="cycles">The cycles.</param>
    public void Run(ulong cycles)
    {
        while (cycles > 0)
        {
            // Up to the next refresh nothing holds the 6502, so there is nothing to check.
            int free = (int)Math.Min(cycles, (ulong)Terminal.CyclesToRefresh);
            for (int index = 0; index < free; index++)
            {
                Processor.StepCycle();
                Bus.Tick();
            }

            cycles -= (ulong)free;
            Refresh();
        }
    }

    /// <summary>
    ///  Finishes the current instruction, or runs one, within a cycle limit.
    /// </summary>
    /// <param name="maximumCycles">The most cycles to run.</param>
    /// <returns>Why it stopped and the cycles it ran.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 32)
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

    /// <inheritdoc/>
    string IMachine.Id => "apple1";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Bus.Terminal;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((Apple1MemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Keyboard.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Terminal.Cycles;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(Apple1Timing.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => Apple1Timing.ClockHertz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => IMachineClock.OneCycleATick(ticks, maximum);

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);

        // The keys typed before the reset are dropped, as the debugger's reset always has.
        Bus.Keyboard.Clear();
        Reset();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry =>
        IMachineLifecycle.AtEntry(Processor, Bus.Peek(0xFFFC) | (Bus.Peek(0xFFFD) << 8));

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0x7F && Typed(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => Bus.Keyboard.Pending + ((Bus.Pia.ControlA & 0x80) != 0 ? 1 : 0);

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is Apple1MemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.Area((ushort)address) == Apple1MemoryArea.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address)) { throw new ArgumentException($"${address:X4} is not RAM."); }
        Bus.Write((ushort)address, value);
    }

    // Types a key: the keyboard has every ASCII key, but no lowercase, and a lowercase letter types its capital.
    private bool Typed(int code)
    {
        Bus.Keyboard.Type((byte)code);
        return true;
    }

    private static MemoryKind Kind(Apple1MemoryArea area) => area switch
    {
        Apple1MemoryArea.None => MemoryKind.None,
        Apple1MemoryArea.Ram => MemoryKind.Ram,
        Apple1MemoryArea.CassetteInterface or Apple1MemoryArea.Pia => MemoryKind.Io,
        _ => MemoryKind.Rom
    };
}
