// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I8080;
using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;

namespace Retrocore.Machines.Altair;

/// <summary>
///  A MITS Altair 8800: the 8080 at 2 MHz, RAM, the 88-2SIO serial board with a terminal, and the front panel.
/// </summary>
/// <remarks>
///  <para>
///   The Altair has no ROM of its own: at power-on and RESET the 8080 starts at address 0, in whatever RAM holds, and
///   programs arrive through the front panel, the serial port, a disk or a loader. Boot PROMs, when fitted
///   (<see cref="AltairRoms"/>), answer their addresses in place of RAM. The 88-2SIO's interrupt requests drive the
///   8080's INT line; with no vectored interrupt board, the acknowledge reads $FF, which is <c>RST 7</c>.
///  </para>
/// </remarks>
public sealed class AltairMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IMemoryInspection, IPortInspection
{
    // The bus's memory read status, SMEMR.
    private const byte MemoryRead = 0x80;

    private static readonly string[] s_memoryAreas = Enum.GetNames<AltairMemoryArea>();

    private readonly IS100Card? _card;

    // Whether the card holds the CPU's READY line low.
    private bool _cardHolds;

    /// <summary>
    ///  Builds a machine.
    /// </summary>
    /// <param name="configuration">Its boards and switches.</param>
    /// <param name="roms">The boot PROMs fitted, or null for none.</param>
    /// <param name="card">A card for a slot, such as a <see cref="NorthStarController"/>, or null for none.</param>
    public AltairMachine(AltairConfiguration configuration, AltairRoms? roms = null, IS100Card? card = null)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        configuration.Validate();
        Configuration = configuration;
        Roms = roms ?? new();
        Roms.Validate();
        Bus = new(configuration, Roms, card);
        _card = card;
        Processor = new(Bus, I8080Variant.I8080);
        Bus.InterruptEnable = () => Processor.InterruptEnable;
    }

    /// <summary>
    ///  Gets the boot PROMs fitted.
    /// </summary>
    public AltairRoms Roms { get; }

    /// <summary>
    ///  Gets the configuration.
    /// </summary>
    public AltairConfiguration Configuration { get; }

    /// <summary>
    ///  Gets the bus.
    /// </summary>
    public AltairBus Bus { get; }

    /// <summary>
    ///  Gets the 8080.
    /// </summary>
    public I8080Processor<AltairBus> Processor { get; }

    /// <summary>
    ///  Gets the terminal.
    /// </summary>
    public AltairTerminal Terminal => Bus.Terminal;

    /// <summary>
    ///  Gets the front panel.
    /// </summary>
    public S100FrontPanel FrontPanel => Bus.FrontPanel;

    /// <summary>
    ///  Gets what the front panel's lights show.
    /// </summary>
    public S100PanelLights Lights => FrontPanel.Lights(Processor);

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices =>
    [
        .. Bus.Disk?.Drives ?? [],
        .. _card?.Devices ?? [],
        .. Bus.Cassette is { } cassette ? (IDevice[])[cassette] : [],
        .. Bus.Printer is { } printer ? (IDevice[])[printer.Device] : []
    ];

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  RESET, as the front panel's switch: the 8080 restarts at 0 and the 88-2SIO's ACIAs master reset. RAM keeps its
    ///  contents, the floppy controller its selected drive and the card its state, and a stopped CPU stays stopped.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Processor.Reset();
    }

    /// <summary>
    ///  CLR, as the front panel's switch: the interface boards that take it reset, and the CPU does not.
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
        // A floppy controller's request is cleared by the acknowledge; the serial boards' last until their registers are read.
        if (Bus.Disk is { Interrupt: true } disk && Processor.LastCycle.Operation == BusOperation.InterruptAcknowledge)
        {
            disk.AcknowledgeInterrupt();
        }

        Bus.Tick();
        UpdateSignals();
        if (_card is not null && TickCard(_card)) { return; }
        if (Bus.FrontPanel.IsActive) { Bus.FrontPanel.Tick(Processor); }
    }

    // Advances the card a cycle. Returns whether it holds the CPU; the front panel, which works by the same READY line,
    // then does nothing until it lets go.
    private bool TickCard(IS100Card card)
    {
        bool reading = (Processor.IsAddressOut || Processor.IsHeld) && (Processor.CycleStatus & MemoryRead) != 0;
        card.Tick(Processor.AddressBus, reading);
        if (card.Holds)
        {
            _cardHolds = true;
            Processor.Signals |= I8080Signals.Wait;
            return true;
        }

        if (_cardHolds)
        {
            // A stopped front panel goes on holding the CPU here.
            _cardHolds = false;
            if (FrontPanel.Running) { Processor.Signals &= ~I8080Signals.Wait; }
        }

        return false;
    }

    private void UpdateSignals()
    {
        bool interrupt = Bus.Interrupt;
        if (interrupt != ((Processor.Signals & I8080Signals.InterruptRequest) != 0))
        {
            Processor.Signals = interrupt
                ? Processor.Signals | I8080Signals.InterruptRequest
                : Processor.Signals & ~I8080Signals.InterruptRequest;
        }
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
        bool fromBoundary = Processor.IsInstructionBoundary;
        bool tookInterrupt = false;
        for (int index = 0; index < maximumCycles; index++)
        {
            if (Processor.IsWaiting && Processor.IsInstructionBoundary)
            {
                // A bus request may have changed since the last CPU cycle; sample it before deciding to wait.
                UpdateSignals();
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

            if (fromBoundary && index == 0) { tookInterrupt = Processor.IsTakingInterrupt; }

            // A card's wait, which ends in time, can be longer than any instruction.
            if (_cardHolds)
            {
                fromBoundary = false;
                index--;
                continue;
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

    string IMachine.Id => "altair";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.Terminal;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((AltairMemoryArea)area);

    void IMachine.QueueKey(byte code) => Bus.Terminal.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.CycleCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(AltairTiming.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => AltairTiming.ClockHertz;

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
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is AltairMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.Area((ushort)address) == AltairMemoryArea.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address)) { throw new ArgumentException($"${address:X4} is not RAM."); }
        Bus.Write((ushort)address, value);
    }

    /// <inheritdoc/>
    byte IPortInspection.PeekPort(ushort port) => Bus.PeekPort((byte)port);

    // Types a key on the terminal.
    private bool Typed(int code)
    {
        Terminal.Type((byte)code);
        return true;
    }

    private static MemoryKind Kind(AltairMemoryArea area) => area switch
    {
        AltairMemoryArea.None => MemoryKind.None,
        AltairMemoryArea.Ram => MemoryKind.Ram,

        AltairMemoryArea.CardIo => MemoryKind.Io,

        // The boot loaders and a card's ROM: a write to them goes nowhere.
        _ => MemoryKind.Rom
    };
}
