// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I8080;
using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;

namespace Retrocore.Machines.Sol;

/// <summary>
///  A Processor Technology Sol-20 or Sol-10 Terminal Computer: the 8080A at <c>14.31818 MHz / 7</c>
///  (~2.045455 MHz), the state-exact 1-T-state onboard memory and I/O wait-state generator, the 4-<c>DBIN</c>
///  <c>PHANTOM</c> reset circuit, the 64×16 video display, the capacitive keyboard, and up to five S-100 expansion
///  cards on the Sol-20 (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §I, §8.3–§8.6; schematics
///  <c>102002</c> Sheets 1–5, pp. X-14..18, and <c>104002</c>, p. X-22).
/// </summary>
public sealed class SolMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IMemoryInspection, IPortInspection
{
    // 8080 status bits put out at T1 (Intel 8080 Microcomputer Systems User's Manual, 98-153B, p. 2-6):
    // bit 0 = INTA ($01), bit 4 = OUT ($10), bit 6 = INP ($40), bit 7 = MEMR ($80).
    private const byte InterruptAcknowledgeStatus = 0x01;
    private const byte IoCycleStatusMask = 0x50;
    private const byte MemoryReadStatus = 0x80;

    private static readonly string[] s_memoryAreas = Enum.GetNames<SolMemoryArea>();

    private readonly IS100Card[] _cards;
    private readonly IDevice[] _cardDevices;

    // Whether the onboard 1-state wait generator (U53/U54/U70/U71, 102002 Sheet 2, p. X-15) holds PRDY low for T2.
    private bool _boardWait;

    // Whether an installed S-100 expansion card holds XRDY low.
    private bool _cardHolds;

    /// <summary>
    ///  Builds a Sol-20 or Sol-10 machine.
    /// </summary>
    /// <param name="configuration">The Sol model, memory, and switch configuration.</param>
    /// <param name="roms">The personality module ROM and optional character generator ROM.</param>
    /// <param name="cards">
    ///  Optional S-100 expansion cards for a Sol-20 (up to five slots), or <see langword="null"/>.
    /// </param>
    public SolMachine(SolConfiguration configuration, SolRoms roms, IReadOnlyList<IS100Card>? cards = null)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(roms);
        configuration.Validate();
        roms.Validate();

        Configuration = configuration;
        Roms = roms;
        Bus = new(configuration, roms, cards);
        _cards = [.. Bus.Cards];
        List<IDevice> cardDevices = [];
        for (int index = 0; index < _cards.Length; index++)
        {
            cardDevices.AddRange(_cards[index].Devices);
        }

        _cardDevices = [.. cardDevices];
        Processor = new(Bus, I8080Variant.I8080);
        Bus.Keyboard.RestartRequested = Reset;
    }

    /// <summary>
    ///  Gets the machine configuration.
    /// </summary>
    public SolConfiguration Configuration { get; }

    /// <summary>
    ///  Gets the fitted ROM images.
    /// </summary>
    public SolRoms Roms { get; }

    /// <summary>
    ///  Gets the Sol memory and I/O bus.
    /// </summary>
    public SolBus Bus { get; }

    /// <summary>
    ///  Gets the 8080A processor.
    /// </summary>
    public I8080Processor<SolBus> Processor { get; }

    /// <summary>
    ///  Gets the onboard video display section.
    /// </summary>
    public SolDisplay Display => Bus.Display;

    /// <summary>
    ///  Gets the capacitive keyboard.
    /// </summary>
    public SolKeyboard Keyboard => Bus.Keyboard;

    /// <summary>
    ///  Gets the onboard serial interface (ports <c>$F8</c> and <c>$F9</c>).
    /// </summary>
    public SolSerial Serial => Bus.Serial;

    /// <summary>
    ///  Gets the onboard parallel data interface (ports <c>$FA</c> and <c>$FD</c>).
    /// </summary>
    public SolParallel Parallel => Bus.Parallel;

    /// <summary>
    ///  Gets the onboard CUTS cassette interface (ports <c>$FA</c> and <c>$FB</c>).
    /// </summary>
    public SolCassette Cassette => Bus.Cassette;

    /// <summary>
    ///  Gets cassette Recorder 1 (<c>TAPE 1</c>).
    /// </summary>
    public SolCassetteDrive Cassette1 => Bus.Cassette1;

    /// <summary>
    ///  Gets cassette Recorder 2 (<c>TAPE 2</c>).
    /// </summary>
    public SolCassetteDrive Cassette2 => Bus.Cassette2;

    /// <summary>
    ///  Gets the S-100 expansion cards fitted in the backplane.
    /// </summary>
    public IReadOnlyList<IS100Card> Cards => Bus.Cards;

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices =>
        [Bus.Cassette1, Bus.Cassette2, .. _cardDevices, Bus.Parallel.Device, Bus.Serial.Device];

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Resets the machine (<c>POC*</c> / <c>UPPER CASE</c> + <c>REPEAT</c> restart): rearms the 4-<c>DBIN</c>
    ///  <c>PHANTOM</c> overlay at <c>$0000</c>, resets the 8080A to <c>$0000</c>, and clears onboard transient latches
    ///  while preserving S-100 RAM, onboard system RAM, and display RAM (§8.5.1 p. VIII-13; <c>102002</c> Sheet 1,
    ///  p. X-14).
    /// </summary>
    public void Reset()
    {
        _boardWait = false;
        _cardHolds = false;
        Bus.Reset();
        Processor.Signals &= ~(I8080Signals.Wait | I8080Signals.Hold);
        Processor.Reset();
    }

    /// <inheritdoc/>
    public void StepCycle()
    {
        Processor.StepCycle();
        CompleteCycle();
    }

    /// <summary>
    ///  Runs a number of 8080A clock states.
    /// </summary>
    /// <param name="cycles">The clock states to run.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++)
        {
            StepCycle();
        }
    }

    /// <inheritdoc/>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 32)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;

        // Only the 8080's first state after a boundary distinguishes an interrupt acknowledge from an RST's internal cycle.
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

            // A state an S-100 DMA card's HOLD takes does not advance the CPU, so it neither leaves nor reaches a boundary.
            if (Processor.IsHolding)
            {
                index--;
                continue;
            }

            if (first)
            {
                tookInterrupt = Processor.IsTakingInterrupt;
                first = false;
            }

            // An S-100 card's READY wait (such as a disk controller awaiting a byte) can outlast an instruction budget.
            if (_cardHolds)
            {
                index--;
                continue;
            }

            if (Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = Processor.CycleCount - start,
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.CycleCount - start };
    }

    string IMachine.Id => "sol";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Display;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) =>
        (uint)area < (uint)s_memoryAreas.Length ? Kind((SolMemoryArea)area) : MemoryKind.None;

    void IMachine.QueueKey(byte code) => Keyboard.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.CycleCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => SolTiming.ClockRate;

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => SolTiming.ClockHertz;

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
    int IKeyboard.MaximumCode => SolKeyboard.MaximumTypedCode;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => Keyboard.Type(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => Keyboard.Pending;

    /// <inheritdoc/>
    bool IKeyMatrix.Press(int key) => Keyboard.Press(key);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key) => Keyboard.Release(key);

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is SolMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => area is SolMemoryArea.DisplayRam;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) =>
        Bus.Area((ushort)address) is SolMemoryArea.Ram or SolMemoryArea.SystemRam or SolMemoryArea.DisplayRam;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"${(ushort)address:X4} is not RAM.", nameof(address));
        }

        Bus.Poke((ushort)address, value);
    }

    /// <inheritdoc/>
    byte IPortInspection.PeekPort(ushort port) => Bus.PeekPort((byte)port);

    private void CompleteCycle()
    {
        // U53/U54/U70/U71 (102002 Sheet 2, p. X-15; §8.5.2 p. VIII-16) insert exactly one wait state on every I/O
        // machine cycle (SINP or SOUT, any port $00-$FF) and on every onboard memory machine cycle (MEM SEL).
        // U75 (102002 Sheet 4, p. X-17; §8.5.4 p. VIII-29) clocks MEM GO high at T1 when PAGE CC* is active.
        if (_boardWait)
        {
            _boardWait = false;
        }
        else if (Processor.IsAddressOut && !Processor.IsHeld && !Processor.IsBusReleased)
        {
            byte status = Processor.CycleStatus;
            if ((status & InterruptAcknowledgeStatus) == 0)
            {
                if ((status & IoCycleStatusMask) != 0)
                {
                    _boardWait = true;
                }
                else
                {
                    ushort address = Processor.AddressBus;
                    if (Bus.IsOnboardMemory(address))
                    {
                        _boardWait = true;
                        if (Bus.IsDisplayRam(address))
                        {
                            Bus.BeginDisplayRamCycle();
                        }
                    }
                }
            }
        }

        Bus.Tick();

        if (_cards.Length != 0)
        {
            TickCards();
        }

        bool wait = _boardWait || _cardHolds;
        if (wait != ((Processor.Signals & I8080Signals.Wait) != 0))
        {
            Processor.Signals = wait
                ? (Processor.Signals | I8080Signals.Wait)
                : (Processor.Signals & ~I8080Signals.Wait);
        }
    }

    private void TickCards()
    {
        bool busReleased = Processor.IsBusReleased;
        ushort address = Processor.AddressBus;
        bool reading = !busReleased
            && (Processor.IsAddressOut || Processor.IsHeld)
            && (Processor.CycleStatus & MemoryReadStatus) != 0
            && !Bus.IsOnboardMemory(address);

        bool holds = false;
        bool holdRequested = false;
        for (int index = 0; index < _cards.Length; index++)
        {
            IS100Card card = _cards[index];
            card.Tick(address, reading);
            if (card.Holds)
            {
                holds = true;
            }

            if (card.RequestsHold || busReleased)
            {
                card.StepDma(busReleased, Bus);
            }

            if (card.RequestsHold)
            {
                holdRequested = true;
            }
        }

        _cardHolds = holds;
        if (holdRequested != ((Processor.Signals & I8080Signals.Hold) != 0))
        {
            Processor.Signals = holdRequested
                ? (Processor.Signals | I8080Signals.Hold)
                : (Processor.Signals & ~I8080Signals.Hold);
        }
    }

    private static MemoryKind Kind(SolMemoryArea area) => area switch
    {
        SolMemoryArea.None => MemoryKind.None,
        SolMemoryArea.Ram or SolMemoryArea.SystemRam or SolMemoryArea.DisplayRam => MemoryKind.Ram,
        SolMemoryArea.PersonalityRom or SolMemoryArea.CardRom => MemoryKind.Rom,
        SolMemoryArea.CardIo => MemoryKind.Io,
        _ => MemoryKind.None,
    };
}