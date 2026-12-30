// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  A caller-clocked MC6801 single-chip microcomputer (or MC6803, without the ROM): the MC6801 processor with its
///  on-chip ports, programmable timer, serial communications interface (SCI), 128 bytes of RAM and 2K of ROM, mapped
///  by the operating mode latched from port 2 at reset.
/// </summary>
/// <remarks>
///  <para>
///   Follows the MC6801 Reference Manual (second edition, 1983): chapter 2 for the modes and memory maps, chapter 3
///   for the ports, chapter 6 for the SCI and chapter 7 for the timer. The manual gives no value for the RAM control
///   register's unused bits, which read as 1s as in MAME's <c>m6801.cpp</c> (BSD-3-Clause, copyright holders Aaron
///   Giles), which Retrocore's Coleco Adam is checked against; the transmit data register (write-only, 6.1.3) and
///   the reserved addresses, for which it gives no value either, read $FF, as the direction registers do (3.1.8).
///   It follows the manual where MAME doesn't: in the single-chip modes a read of port 3's direction register reads
///   its data (3.1.8), a latched port 3 read gives the current output levels (3.2.3), and a framing error over a
///   full receive register is an overrun that keeps the byte received (6.1.2 and the SCI chapter's footnote on
///   misframed characters).
///  </para>
///  <para>
///   One <see cref="StepCycle"/> is one E cycle (a quarter of the crystal frequency). The timer and the SCI advance at
///   the end of each cycle, after the processor's bus access. Not modeled: the SCI's bi-phase format (RMCR clock
///   control 00, the reset value, which leaves the SCI unclocked), the expanded modes' bus strobes (the external
///   <typeparamref name="TBus"/> sees whole reads and writes), mode 0's external reset vector during the first two
///   cycles, and standby power.
///  </para>
///  <para>
///   As <see cref="M6800Model.Hd6301V1"/> it is Hitachi's HD6301V1 (or HD6303R, without the ROM), from the HD6301V1's
///   chapters of the HD6301/HD6303 Series Handbook (1989): 4K of ROM at $F000, its own processor, a counter that a
///   double-byte store sets to any value, an overflow flag set at $0000, and a compare held off for one cycle
///   longer (2.5). Its mode 1 has no internal ROM and puts the address's low byte on port 1, and its mode 4 is its
///   mode 2 (Table 2-1-1). The MC6801's behavior stands where the handbook adds nothing.
///  </para>
/// </remarks>
/// <typeparam name="TBus">The external bus, used in the expanded modes.</typeparam>
/// <typeparam name="TPins">What the ports' pins connect to.</typeparam>
public sealed partial class M6801Microcomputer<TBus, TPins> : IM6801View
    where TBus : IBus<ushort, byte>
    where TPins : IM6801Pins
{
    /// <summary>
    ///  The size of the MC6801's internal mask ROM, at $F800.
    /// </summary>
    public const int RomSize = 0x800;

    /// <summary>
    ///  The size of the HD6301V1's internal mask ROM, at $F000.
    /// </summary>
    public const int Hd6301V1RomSize = 0x1000;

    private readonly byte[] _rom;
    private readonly int _romStart;
    private readonly bool _isHd6301;
    private readonly bool _hasCaptureInput;
    private readonly byte[] _ram = new byte[128];
    private readonly M6800Processor<M6801InternalBus<TBus, TPins>> _cpu;
    private TBus _bus;
    private TPins _pins;
    private bool _romMapped;
    private M6800Signals _signals;
    private int _signalKey = -1;
    private M6800Signals _lastCpuSignals;
    private ushort _lastInternalVector;
    private readonly M6801EventState? _events;

    /// <summary>
    ///  Creates a microcomputer with its on-chip parts reset and its mode read from port 2's pins. The processor
    ///  starts at an instruction boundary; <see cref="Reset"/> runs its reset sequence.
    /// </summary>
    /// <param name="bus">The external bus. A struct bus is stored by value.</param>
    /// <param name="pins">What the ports connect to. A struct is stored by value.</param>
    /// <param name="rom">The 2K mask ROM, or empty for an MC6803.</param>
    public M6801Microcomputer(TBus bus, TPins pins, ReadOnlySpan<byte> rom)
        : this(bus, pins, rom, M6800Model.Mc6801)
    {
    }

    /// <summary>
    ///  Creates a microcomputer of the given model, as the other constructor does.
    /// </summary>
    /// <param name="bus">The external bus. A struct bus is stored by value.</param>
    /// <param name="pins">What the ports connect to. A struct is stored by value.</param>
    /// <param name="rom">The mask ROM: 2K for an MC6801, 4K for an HD6301V1, or empty for an MC6803 or HD6303R.</param>
    /// <param name="model"><see cref="M6800Model.Mc6801"/> or <see cref="M6800Model.Hd6301V1"/>.</param>
    public M6801Microcomputer(TBus bus, TPins pins, ReadOnlySpan<byte> rom, M6800Model model)
    {
        ArgumentNullException.ThrowIfNull(bus);
        ArgumentNullException.ThrowIfNull(pins);
        if (model is not (M6800Model.Mc6801 or M6800Model.Hd6301V1))
        {
            throw new ArgumentOutOfRangeException(nameof(model), "The MC6800 is not a microcomputer.");
        }

        _isHd6301 = model == M6800Model.Hd6301V1;
        int size = _isHd6301 ? Hd6301V1RomSize : RomSize;
        if (rom.Length != 0 && rom.Length != size)
        {
            throw new ArgumentException(
                _isHd6301
                    ? "The HD6301V1's ROM is 4K, or empty for an HD6303R."
                    : "The MC6801's ROM is 2K, or empty for an MC6803.",
                nameof(rom));
        }

        _romStart = 0x10000 - size;

        _bus = bus;
        _pins = pins;
        _hasCaptureInput = _pins.HasCaptureInput;
        _rom = rom.ToArray();
        _cpu = new(new M6801InternalBus<TBus, TPins>(this), model);
        ResetPeripherals();
        if (!_hasCaptureInput)
        {
            M6801EventState events = new();
            if (_pins.TrySubscribeSerialInput(events.SerialInputChanged)) { _events = events; }
        }
    }

    /// <summary>
    ///  Gets the processor, for its registers, debug view and cycle details.
    /// </summary>
    public M6800Processor<M6801InternalBus<TBus, TPins>> Processor
    {
        get
        {
            StayAwake();
            return _cpu;
        }
    }

    /// <summary>
    ///  Gets a read-only reference to the external bus.
    /// </summary>
    public ref readonly TBus Bus
    {
        get
        {
            StayAwake();
            return ref _bus;
        }
    }

    /// <summary>
    ///  Gets a read-only reference to the pins.
    /// </summary>
    public ref readonly TPins Pins
    {
        get
        {
            StayAwake();
            return ref _pins;
        }
    }

    /// <summary>
    ///  Gets the operating mode, 0 to 7, latched from port 2's pins at reset.
    /// </summary>
    public int Mode
    {
        get;
        private set
        {
            field = value;
            _romMapped = _rom.Length != 0 && value is 0 or 5 or 6 or 7;
        }
    }

    /// <summary>
    ///  Gets the 128 bytes of internal RAM.
    /// </summary>
    public Span<byte> Ram
    {
        get
        {
            StayAwake();
            return _ram;
        }
    }

    /// <summary>
    ///  Gets elapsed E cycles.
    /// </summary>
    public ulong CycleCount => _idle is { IsAsleep: true } idle ? _cpu.CycleCount + (ulong)idle.Slept : _cpu.CycleCount;

    /// <summary>
    ///  Gets or sets the asserted RESET, IRQ1 and NMI pins, sampled on the next cycle.
    /// </summary>
    public M6800Signals Signals
    {
        get => _signals;
        set
        {
            if ((value & ~(M6800Signals.Reset | M6800Signals.InterruptRequest | M6800Signals.NonMaskableInterrupt)) != 0)
            {
                throw new ArgumentOutOfRangeException(nameof(value), "The MC6801 has no HALT pin.");
            }

            WakeForChange();
            _signals = value;
            UpdateSignals();
        }
    }

    /// <inheritdoc/>
    public M6800Registers Registers
    {
        get => Awake.Registers;
        set
        {
            WakeForChange();
            _cpu.Registers = value;
        }
    }

    /// <inheritdoc/>
    public bool IsInstructionBoundary => Awake.IsInstructionBoundary;

    /// <inheritdoc/>
    public bool IsWaiting => Awake.IsWaiting;

    /// <inheritdoc/>
    public bool IsTakingInterrupt => Awake.IsTakingInterrupt;

    /// <inheritdoc/>
    public bool IsResetting => Awake.IsResetting;

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Awake.LastCycle;

    /// <inheritdoc/>
    public bool FetchedOpcode => Awake.FetchedOpcode;

    /// <inheritdoc/>
    public Action? Stepped { get; set; }

    /// <inheritdoc/>
    public bool IsAsleep => _idle is { IsAsleep: true };

    /// <summary>
    ///  Resets the processor and the on-chip peripherals, reading the mode from port 2's pins.
    /// </summary>
    public void Reset()
    {
        WakeForChange();
        _cpu.Reset();
        ResetPeripherals();
    }

    /// <summary>
    ///  Advances one E cycle: the processor's cycle, then the timer and the SCI.
    /// </summary>
    public void StepCycle()
    {
        WakeForChange();
        if (_events is { } events) { StepEventCycle(events); }
        else { StepClockedCycle(); }
    }

    private void StepClockedCycle()
    {
        bool resetting = (_signals & M6800Signals.Reset) != 0;
        _cpu.StepCycle();
        if (resetting)
        {
            ResetPeripherals();
        }
        else
        {
            TickTimer();
            TickSerial();
            UpdateSignals();
        }

        if (Stepped is { } stepped
            && (_cpu.IsInstructionBoundary || _cpu.FetchedOpcode || _cpu.IsTakingInterrupt || _cpu.IsResetting))
        {
            stepped();
        }
    }

    /// <summary>
    ///  Runs exactly the requested number of E cycles.
    /// </summary>
    /// <param name="cycles">The number of cycles.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++)
        {
            StepCycle();
        }
    }

    /// <summary>
    ///  Runs until one instruction or interrupt sequence ends, or the budget is exhausted.
    /// </summary>
    /// <param name="maximumCycles">Maximum cycles to run.</param>
    /// <returns>The reason for stopping and the cycles run.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 64)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        Wake();
        ulong start = CycleCount;
        bool started = !_cpu.IsInstructionBoundary;
        bool interrupt = _cpu.IsTakingInterrupt;
        bool reset = _cpu.IsResetting;
        for (int index = 0; index < maximumCycles; index++)
        {
            bool waiting = (_cpu.IsWaiting && _cpu.IsInstructionBoundary) || _cpu.IsSleeping;
            StepCycle();
            if (waiting && (_cpu.IsWaiting || _cpu.IsSleeping))
            {
                return new() { Stop = StepStop.Waiting, Cycles = CycleCount - start };
            }

            started |= _cpu.FetchedOpcode || !_cpu.IsInstructionBoundary;
            interrupt |= _cpu.IsTakingInterrupt;
            reset |= _cpu.IsResetting;
            if (started && _cpu.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(_cpu.Status, ProcessorExecutionResult.SequenceStop(interrupt, reset)),
                    Cycles = CycleCount - start
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = CycleCount - start };
    }

    /// <summary>
    ///  Signals the port 3 input strobe (IS3, the SC1 pin in single-chip mode): latches port 3's pins when the
    ///  port 3 control and status register enables the latch, and sets the IS3 flag.
    /// </summary>
    public void StrobeInput()
    {
        if (!IsSingleChip) { return; }
        WakeForChange();
        if ((_port3Control & Port3LatchEnable) != 0 && !_port3Latched)
        {
            _port3Latch = _pins.ReadPort(3);
            _port3Latched = true;
        }

        _port3Control |= Port3InputFlag;
        UpdateSignals();
    }

    private bool IsSingleChip => Mode == 7 || IsRamTest;

    // The MC6801's mode 4 is a single-chip test of its RAM. The HD6301V1's is the same as its mode 2.
    private bool IsRamTest => Mode == 4 && !_isHd6301;

    // The HD6301V1's mode 1 puts the address's low byte on port 1, so port 1 and its registers are not the chip's.
    private bool HasPort1 => Mode != 1 || !_isHd6301;

    /// <summary>
    ///  Gets whether an opcode can be fetched from an address. The HD6301V1 traps one from its registers' addresses or
    ///  from those its mode leaves unused (the handbook's Table 2-13-1).
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether the address is memory, inside or outside the chip.</returns>
    internal bool CanFetch(ushort address) => address >= 0x20 && Decode(address) != M6801Region.Unusable;

    /// <summary>
    ///  Reads a byte as the processor sees it, with the side effects of reading a register.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    internal byte Read(ushort address)
    {
        if (address >= _romStart && _romMapped) { return _rom[address - _romStart]; }

        switch (Decode(address))
        {
            case M6801Region.Register: return ReadRegister(address);
            case M6801Region.Ram: return _ram[address & 0x7F];
            case M6801Region.Rom: return _rom[address - _romStart];
            case M6801Region.External: return _bus.Read(address);
            default: return 0xFF;
        }
    }

    /// <summary>
    ///  Reads a byte as the processor would, without a read's side effects: for a debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>
    ///  The byte: a register's value as reading it would give it, but flags stay armed and counters unlatched;
    ///  outside the chip, the bus's byte when the bus implements <see cref="IM6801PeekBus"/>, else $FF.
    /// </returns>
    public byte Peek(ushort address)
    {
        Wake();
        return Decode(address) switch
        {
            M6801Region.Register => PeekRegister(address),
            M6801Region.Ram => _ram[address & 0x7F],
            M6801Region.Rom => _rom[address - _romStart],
            M6801Region.External when _bus is IM6801PeekBus peek => peek.Peek(address),
            _ => 0xFF
        };
    }

    /// <inheritdoc/>
    public bool PokeRam(ushort address, byte value)
    {
        WakeForChange();
        if (Decode(address) != M6801Region.Ram) { return false; }
        _ram[address & 0x7F] = value;
        return true;
    }

    /// <summary>
    ///  Writes a byte as the processor does.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal void Write(ushort address, byte value)
    {
        switch (Decode(address))
        {
            case M6801Region.Register: WriteRegister(address, value); break;
            case M6801Region.Ram: _ram[address & 0x7F] = value; break;
            case M6801Region.External: _bus.Write(address, value); break;
        }
    }

    private M6801Region Decode(ushort address)
    {
        if (address < 0x20)
        {
            bool external = address switch
            {
                0x00 or 0x02 => !HasPort1,
                0x04 or 0x06 or 0x0F => !IsSingleChip,
                0x05 or 0x07 => Mode <= 4 && !IsRamTest,
                _ => false
            };

            if (!external) { return M6801Region.Register; }
        }
        else if (IsRam(address))
        {
            return M6801Region.Ram;
        }
        else if (IsRom(address))
        {
            return M6801Region.Rom;
        }

        return Mode switch
        {
            _ when IsSingleChip => M6801Region.Unusable,
            5 => address is >= 0x0100 and <= 0x01FF ? M6801Region.External : M6801Region.Unusable,
            _ => M6801Region.External
        };
    }

    // Mode 3 has no internal RAM; in the MC6801's mode 4 it answers for any high byte, so it also holds the vectors.
    private bool IsRam(ushort address) =>
        Mode != 3 && (_ramControl & RamEnable) != 0 && (IsRamTest ? (address & 0xFF) >= 0x80 : address is >= 0x80 and <= 0xFF);

    // Modes 2, 3 and 4 have no internal ROM; mode 1 takes its vectors from outside, and has no
    // internal ROM at all on the HD6301V1.
    private bool IsRom(ushort address) =>
        address >= _romStart && (_romMapped || (Mode == 1 && !_isHd6301 && address < 0xFFF0 && _rom.Length != 0));

    private void UpdateSignals()
    {
        int key = (int)_signals | (_port3Control << 4) | (_timerControl << 12) | (_serialStatus << 20) | (Mode << 28);
        if (key == _signalKey
            && _cpu.Signals == _lastCpuSignals
            && _cpu.InternalInterruptVector == _lastInternalVector)
        {
            return;
        }

        _signalKey = key;
        M6800Signals signals = _signals;
        if (IsSingleChip && (_port3Control & (Port3InputFlag | Port3InterruptEnable)) == (Port3InputFlag | Port3InterruptEnable))
        {
            signals |= M6800Signals.InterruptRequest;
        }

        if (signals != _cpu.Signals)
        {
            _cpu.Signals = signals;
        }

        ushort vector = InternalVector();
        _cpu.InternalInterruptVector = vector;
        _lastCpuSignals = signals;
        _lastInternalVector = vector;
    }

    private ushort InternalVector()
    {
        if ((_timerControl & (InputCaptureFlag | EnableInputCaptureInterrupt)) == (InputCaptureFlag | EnableInputCaptureInterrupt))
        {
            return 0xFFF6;
        }

        if ((_timerControl & (OutputCompareFlag | EnableOutputCompareInterrupt)) == (OutputCompareFlag | EnableOutputCompareInterrupt))
        {
            return 0xFFF4;
        }

        if ((_timerControl & (OverflowFlag | EnableOverflowInterrupt)) == (OverflowFlag | EnableOverflowInterrupt))
        {
            return 0xFFF2;
        }

        bool receive = (_serialStatus & ReceiveInterruptEnable) != 0 && (_serialStatus & (ReceiveFull | OverrunFramingError)) != 0;
        bool transmit = (_serialStatus & (TransmitInterruptEnable | TransmitEmpty)) == (TransmitInterruptEnable | TransmitEmpty);
        return receive || transmit ? (ushort)0xFFF0 : (ushort)0;
    }
}
