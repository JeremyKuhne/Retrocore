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
/// </remarks>
/// <typeparam name="TBus">The external bus, used in the expanded modes.</typeparam>
/// <typeparam name="TPins">What the ports' pins connect to.</typeparam>
public sealed partial class M6801Microcomputer<TBus, TPins> : IM6801View
    where TBus : IBus<ushort, byte>
    where TPins : IM6801Pins
{
    /// <summary>
    ///  The size of the internal mask ROM.
    /// </summary>
    public const int RomSize = 0x800;

    private const ushort RomStart = 0xF800;
    private readonly byte[] _rom;
    private readonly byte[] _ram = new byte[128];
    private readonly M6800Processor<M6801InternalBus<TBus, TPins>> _cpu;
    private TBus _bus;
    private TPins _pins;
    private M6800Signals _signals;
    private int _signalKey = -1;
    private M6800Signals _lastCpuSignals;
    private ushort _lastInternalVector;

    /// <summary>
    ///  Creates a microcomputer with its on-chip parts reset and its mode read from port 2's pins. The processor
    ///  starts at an instruction boundary; <see cref="Reset"/> runs its reset sequence.
    /// </summary>
    /// <param name="bus">The external bus. A struct bus is stored by value.</param>
    /// <param name="pins">What the ports connect to. A struct is stored by value.</param>
    /// <param name="rom">The 2K mask ROM, or empty for an MC6803.</param>
    public M6801Microcomputer(TBus bus, TPins pins, ReadOnlySpan<byte> rom)
    {
        ArgumentNullException.ThrowIfNull(bus);
        ArgumentNullException.ThrowIfNull(pins);
        if (rom.Length is not (0 or RomSize))
        {
            throw new ArgumentException("The MC6801's ROM is 2K, or empty for an MC6803.", nameof(rom));
        }

        _bus = bus;
        _pins = pins;
        _rom = rom.ToArray();
        _cpu = new(new M6801InternalBus<TBus, TPins>(this), M6800Model.Mc6801);
        ResetPeripherals();
    }

    /// <summary>
    ///  Gets the processor, for its registers, debug view and cycle details.
    /// </summary>
    public M6800Processor<M6801InternalBus<TBus, TPins>> Processor => _cpu;

    /// <summary>
    ///  Gets a read-only reference to the external bus.
    /// </summary>
    public ref readonly TBus Bus => ref _bus;

    /// <summary>
    ///  Gets a read-only reference to the pins.
    /// </summary>
    public ref readonly TPins Pins => ref _pins;

    /// <summary>
    ///  Gets the operating mode, 0 to 7, latched from port 2's pins at reset.
    /// </summary>
    public int Mode { get; private set; }

    /// <summary>
    ///  Gets the 128 bytes of internal RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets elapsed E cycles.
    /// </summary>
    public ulong CycleCount => _cpu.CycleCount;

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

            _signals = value;
            UpdateSignals();
        }
    }

    /// <inheritdoc/>
    public M6800Registers Registers
    {
        get => _cpu.Registers;
        set => _cpu.Registers = value;
    }

    /// <inheritdoc/>
    public bool IsInstructionBoundary => _cpu.IsInstructionBoundary;

    /// <inheritdoc/>
    public bool IsWaiting => _cpu.IsWaiting;

    /// <inheritdoc/>
    public bool IsTakingInterrupt => _cpu.IsTakingInterrupt;

    /// <inheritdoc/>
    public bool IsResetting => _cpu.IsResetting;

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => _cpu.LastCycle;

    /// <inheritdoc/>
    public bool FetchedOpcode => _cpu.FetchedOpcode;

    /// <inheritdoc/>
    public Action? Stepped { get; set; }

    /// <summary>
    ///  Resets the processor and the on-chip peripherals, reading the mode from port 2's pins.
    /// </summary>
    public void Reset()
    {
        _cpu.Reset();
        ResetPeripherals();
    }

    /// <summary>
    ///  Advances one E cycle: the processor's cycle, then the timer and the SCI.
    /// </summary>
    public void StepCycle()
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

        Stepped?.Invoke();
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
        ulong start = CycleCount;
        bool started = !_cpu.IsInstructionBoundary;
        bool interrupt = _cpu.IsTakingInterrupt;
        bool reset = _cpu.IsResetting;
        for (int index = 0; index < maximumCycles; index++)
        {
            bool waiting = _cpu.IsWaiting && _cpu.IsInstructionBoundary;
            StepCycle();
            if (waiting && _cpu.IsWaiting)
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
        if ((_port3Control & Port3LatchEnable) != 0 && !_port3Latched)
        {
            _port3Latch = _pins.ReadPort(3);
            _port3Latched = true;
        }

        _port3Control |= Port3InputFlag;
        UpdateSignals();
    }

    private bool IsSingleChip => Mode is 4 or 7;

    /// <summary>
    ///  Reads a byte as the processor sees it, with the side effects of reading a register.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    internal byte Read(ushort address)
    {
        switch (Decode(address))
        {
            case M6801Region.Register: return ReadRegister(address);
            case M6801Region.Ram: return _ram[address & 0x7F];
            case M6801Region.Rom: return _rom[address - RomStart];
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
    public byte Peek(ushort address) => Decode(address) switch
    {
        M6801Region.Register => PeekRegister(address),
        M6801Region.Ram => _ram[address & 0x7F],
        M6801Region.Rom => _rom[address - RomStart],
        M6801Region.External when _bus is IM6801PeekBus peek => peek.Peek(address),
        _ => 0xFF
    };

    /// <inheritdoc/>
    public bool PokeRam(ushort address, byte value)
    {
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
                0x04 or 0x06 or 0x0F => Mode is not (4 or 7),
                0x05 or 0x07 => Mode <= 3,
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
            7 or 4 => M6801Region.Unusable,
            5 => address is >= 0x0100 and <= 0x01FF ? M6801Region.External : M6801Region.Unusable,
            _ => M6801Region.External
        };
    }

    // Mode 3 has no internal RAM; in mode 4 it answers for any high byte, so it also holds the vectors.
    private bool IsRam(ushort address) =>
        Mode != 3 && (_ramControl & RamEnable) != 0 && (Mode == 4 ? (address & 0xFF) >= 0x80 : address is >= 0x80 and <= 0xFF);

    // Modes 2, 3 and 4 have no internal ROM; mode 1 takes its vectors from outside.
    private bool IsRom(ushort address) =>
        address >= RomStart && _rom.Length != 0 && Mode is 0 or 1 or 5 or 6 or 7 && (Mode != 1 || address < 0xFFF0);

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
