// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  A Sinclair ZX Spectrum: a 3.5 MHz Z80A, 16K of ROM with Sinclair BASIC, 16K or 48K of RAM, and the ULA, which makes
///  the picture and reads the keyboard and the tape; or a Spectrum 128 or +2, with 128K of RAM, 32K of ROM and a sound
///  chip; or a +2A or +3, with 64K of ROM, a printer port and, in the +3, a disk drive besides.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one T-state of the clock that the ULA makes. The ULA stops the Z80's clock while
///   it reads the RAM that the Z80 is about to use (<see cref="SpectrumUla"/>), so the Z80 can have run fewer
///   (<see cref="Z80Processor{TBus}.CycleCount"/>) than have passed (<see cref="Clock"/>). The +2A's and +3's gate
///   array makes the Z80 wait instead.
///  </para>
/// </remarks>
public sealed class SpectrumMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IAudioSource, IMemoryInspection
{
    /// <summary>
    ///  The first <see cref="IKeyMatrix"/> code: a key's code is this plus its <see cref="SpectrumKey"/>.
    /// </summary>
    public const int FirstMatrixKey = 0x100;

    private static readonly string[] s_memoryAreas = Enum.GetNames<SpectrumMemoryArea>();

    /// <summary>
    ///  Creates the machine with its ROM and RAM cleared.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">Its ROM or ROMs.</param>
    /// <exception cref="ArgumentException"><paramref name="roms"/> has too many or too few ROMs.</exception>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="model"/> isn't a model.</exception>
    public SpectrumMachine(SpectrumModel model, SpectrumRoms roms)
        : this(model, roms, TimingOf(model))
    {
    }

    private static SpectrumTiming TimingOf(SpectrumModel model) => model switch
    {
        SpectrumModel.Plus2A or SpectrumModel.Plus3 => SpectrumTiming.Plus3,
        SpectrumModel.Spectrum128 or SpectrumModel.Plus2 => SpectrumTiming.Spectrum128,
        _ => SpectrumTiming.Spectrum48K
    };

    /// <summary>
    ///  Creates the machine with another timing than its model's.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">Its ROM or ROMs.</param>
    /// <param name="timing">The timing.</param>
    internal SpectrumMachine(SpectrumModel model, SpectrumRoms roms, SpectrumTiming timing)
    {
        ArgumentNullException.ThrowIfNull(roms);
        Model = Enum.IsDefined(model) ? model : throw new ArgumentOutOfRangeException(nameof(model));
        Bus = new(model, roms, timing);
        Processor = new(Bus);
        Bus.Typing.IsBasicBusy = () => IsBasicBusy;
    }

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public SpectrumModel Model { get; }

    /// <summary>
    ///  Gets the memory and I/O.
    /// </summary>
    public SpectrumBus Bus { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<SpectrumBus> Processor { get; }

    /// <summary>
    ///  Gets the T-states that have passed, those for which the ULA stopped the Z80's clock included.
    /// </summary>
    public ulong Clock { get; private set; }

    /// <summary>
    ///  Gets whether the ULA stopped the Z80's clock, or the gate array made it wait, in the last T-state.
    /// </summary>
    public bool IsHeld { get; private set; }

    /// <summary>
    ///  Gets the cassette recorder, the cartridge slot, and in its place a +2A's and +3's printer port, after a +3's
    ///  drives, a ZX Printer, and a ZX Interface 1's Microdrives and serial port, with the port's printer.
    /// </summary>
    public IReadOnlyList<IDevice> Devices =>
    [
        Bus.CassetteDrive,
        .. Bus.TakesCartridges ? [Bus.CartridgeSlot] : Array.Empty<IDevice>(),
        .. Bus.Drives,
        .. Bus.PrinterPort is { } printer ? [printer.Device] : Array.Empty<IDevice>(),
        .. Bus.ZxPrinter is { } zxPrinter ? [zxPrinter.Device] : Array.Empty<IDevice>(),
        .. Bus.Interface1?.Drives ?? [],
        .. Bus.Interface1 is { } interface1 ? [interface1.Serial.Device] : Array.Empty<IDevice>(),
        .. Bus.Interface1?.Serial.Printer is { } serialPrinter ? [serialPrinter.Device] : Array.Empty<IDevice>()
    ];

    /// <summary>
    ///  Connects a ZX Printer to the expansion port.
    /// </summary>
    /// <param name="printer">The printer, for this machine's clock.</param>
    /// <exception cref="InvalidOperationException">
    ///  There is one, or the machine is a +2A or +3, which has a printer port.
    /// </exception>
    public void AddPrinter(ZxPrinter printer)
    {
        ArgumentNullException.ThrowIfNull(printer);
        if (Bus.ZxPrinter is not null || Bus.PrinterPort is not null)
        {
            throw new InvalidOperationException("The Spectrum has a printer or a port for one.");
        }

        Bus.ZxPrinter = printer;
    }

    /// <summary>
    ///  Connects a ZX Interface 1 to the expansion port.
    /// </summary>
    /// <param name="interface1">The interface, for this machine's clock.</param>
    /// <exception cref="InvalidOperationException">
    ///  There is one, or the machine is a +2A or +3, whose expansion port hasn't the line that takes the ROM away.
    /// </exception>
    public void AddInterface1(SpectrumInterface1 interface1)
    {
        ArgumentNullException.ThrowIfNull(interface1);
        if (Bus.Interface1 is not null || !Bus.TakesCartridges)
        {
            throw new InvalidOperationException("The Spectrum has a ZX Interface 1 or doesn't take one.");
        }

        Bus.Interface1 = interface1;
    }

    /// <summary>
    ///  Runs one T-state.
    /// </summary>
    public void StepCycle()
    {
        ushort address = Processor.NextAddress;
        IsHeld = Bus.Ula.Timing.HasGateArray
            ? Processor.StartsMemoryCycle && Bus.IsShared(address) && Bus.Ula.HoldsMemory(IsHeld)
            : Bus.Ula.HoldsClock(Processor.NextPhase, Bus.IsShared(address), (address & 1) == 0);

        if (!IsHeld)
        {
            UpdateSignals();
            Processor.StepCycle();
            if (Bus.Ula.Timing.HasGateArray && Bus.IsShared(address)) { FollowMemory(); }
            if (Bus.Interface1 is not null) { FollowFetch(); }
            if (Bus.UlaWasRead)
            {
                Bus.UlaWasRead = false;
                Bus.Cassette.Read(Processor.Registers.Iff1);
            }
        }

        Bus.Tick();
        Clock++;
    }

    // The +2A's and +3's gate array keeps what the Z80 reads and writes in its RAM.
    private void FollowMemory()
    {
        ProcessorCycle cycle = Processor.LastCycle;
        if (cycle.Operation is BusOperation.Read or BusOperation.Write)
        {
            Bus.Ula.Latch((byte)cycle.Value);
        }
    }

    // The ZX Interface 1 has M1, MREQ, which an interrupt's acknowledge doesn't, and the address.
    private void FollowFetch()
    {
        bool isRead = Processor.FetchedOpcode && !Processor.IsTakingInterrupt;
        if (isRead || Processor.IsAddressingOpcode) { Bus.FollowFetch(Processor.NextAddress, isRead); }
    }

    private void UpdateSignals()
    {
        Z80Signals current = Processor.Signals;
        Z80Signals signals = Bus.Ula.InterruptRequest
            ? current | Z80Signals.InterruptRequest
            : current & ~Z80Signals.InterruptRequest;

        if (Bus.Interface1 is { } interface1)
        {
            signals &= ~Z80Signals.Wait;
            if (Processor.NextPhase == Z80BusPhase.Port && interface1.Holds(Processor.NextAddress))
            {
                signals |= Z80Signals.Wait;
            }
        }

        if (signals != current) { Processor.Signals = signals; }
    }

    // Whether BASIC may be taking a line that was typed, or showing the program after it, and so doesn't look for a key.
    // Its editors look for one where they test FLAGS' bit for a new key: with BIT 5,(IY+$01) in the 48K's KEY_INPUT, and
    // BIT 5,(HL) in the 128's. It isn't taking a line while it runs a program or a command, nor in another interrupt mode
    // or with another IY. Other code can be taken for it, such as the 128's tape tester, which reads the keyboard's port.
    private bool IsBasicBusy
    {
        get
        {
            const ushort ErrorNumber = 0x5C3A;
            const ushort Flags = 0x5C3B;
            const byte NewKey = 1 << 5;
            const byte Running = 1 << 7;
            byte flags = Bus.Read(Flags);
            if ((flags & Running) != 0) { return false; }
            Z80Registers registers = Processor.Registers;
            if (registers.InterruptMode != 1 || registers.IY != ErrorNumber) { return false; }
            if ((flags & NewKey) != 0 || !Processor.IsInstructionBoundary) { return true; }
            ushort address = registers.PC;
            ReadOnlySpan<byte> opcode =
                [Bus.Read(address), Bus.Read(++address), Bus.Read(++address), Bus.Read(++address)];

            return opcode is not [0xFD, 0xCB, 0x01, 0x6E] && (opcode is not [0xCB, 0x6E, ..] || registers.HL != Flags);
        }
    }

    /// <summary>
    ///  Gets the last T-state.
    /// </summary>
    public ProcessorCycle LastCycle => IsHeld
        ? new() { Number = Clock, Address = Processor.NextAddress, IsStalled = true }
        : Processor.LastCycle with { Number = Clock };

    /// <summary>
    ///  Resets the Z80, a 128's bank registers and sound chip, a +3's disk controller and a ZX Interface 1, as power-on does; the RAM keeps
    ///  what it holds, and the ULA, which has no reset, goes on. The first Spectrums have no reset button, but their
    ///  expansion port has the line, and the others a button on it.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Bus.MapCartridge();
        Processor.Reset();
        IsHeld = false;
    }

    /// <summary>
    ///  Puts the machine in the state a snapshot has, with its own ROM in place until the next reset if a cartridge is
    ///  in. A 128 runs a 48K machine's with 48K BASIC's ROM and its bank register locked, and a +2A or +3 a 128's with
    ///  its own +3DOS and 48K BASIC in place of the 128's two ROMs.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    /// <exception cref="ArgumentException">It is of a machine with more RAM or another gate array.</exception>
    public void Load(SpectrumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (!Bus.Ula.Timing.HasGateArray && snapshot.SecondBankRegister is not null)
        {
            throw new ArgumentException("The snapshot is of a Spectrum +2A or +3.", nameof(snapshot));
        }

        if (!Bus.Is128 && snapshot.BankRegister is not null)
        {
            throw new ArgumentException("The snapshot is of a Spectrum 128.", nameof(snapshot));
        }

        if (Model == SpectrumModel.Spectrum16K && !snapshot.Is16K)
        {
            throw new ArgumentException("The snapshot is of a 48K Spectrum.", nameof(snapshot));
        }

        Processor.Reset();
        IsHeld = false;
        Bus.Reset();
        Bus.MapRom();
        for (int page = 0; page < 8; page++) { snapshot.Page(page).Span.CopyTo(Bus.Page(page)); }
        if (Bus.Ula.Timing.HasGateArray)
        {
            Bus.SetSecondBank(snapshot.SecondBankRegister ?? SpectrumBus.BasicSecondBank, isWritten: false);
        }

        if (Bus.Is128) { Bus.SetBank(snapshot.BankRegister ?? SpectrumBus.BasicBank); }
        if (Bus.Audio.Chip is { } chip && !snapshot.ChipRegisters.IsEmpty)
        {
            for (byte register = 0; register < snapshot.ChipRegisters.Length; register++)
            {
                chip.LatchAddress(register);
                chip.Write(snapshot.ChipRegisters.Span[register]);
            }

            chip.LatchAddress(snapshot.ChipAddress);
        }

        // $00FE is no other device's port.
        Bus.Out(0x00FE, snapshot.Border);
        if (snapshot.FrameCycle is { } cycle) { Bus.Ula.MoveTo(cycle); }
        Processor.Registers = snapshot.Registers;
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
    /// <returns>What happened, with the T-states that passed.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 256)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Clock;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            if (Processor.IsWaiting && Processor.IsInstructionBoundary)
            {
                // The ULA's interrupt ends the wait, in the border above the picture, where the ULA holds nothing.
                UpdateSignals();
                if (Processor.StepInstruction(1).Stop == StepStop.Waiting)
                {
                    return new() { Stop = StepStop.Waiting, Cycles = Clock - start };
                }

                IsHeld = false;
                Bus.Tick();
                Clock++;
            }
            else
            {
                StepCycle();
            }

            if (Processor.IsInstructionBoundary && !IsHeld)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = Clock - start
                };
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Clock - start };
    }

    int IKeyboard.MaximumCode => SpectrumTyping.LastSpecialKey;

    bool IKeyboard.Type(int code) => Bus.Typing.Type(code);

    int? IKeyboard.Pending => Bus.Typing.Pending;

    /// <inheritdoc/>
    bool IKeyMatrix.Press(int key) => Hold(key, down: true);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key) => Hold(key, down: false);

    private bool Hold(int key, bool down)
    {
        SpectrumKey matrix = (SpectrumKey)(key - FirstMatrixKey);
        if (key < FirstMatrixKey || key > FirstMatrixKey + 0xFF || !Enum.IsDefined(matrix)) { return false; }
        Bus.Keyboard.SetKey(matrix, down);
        return true;
    }

    string IMachine.Id => "spectrum";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.Ula;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Read((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((SpectrumMemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Typing.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Clock;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(Bus.Ula.Timing.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => Bus.Ula.Timing.ClockHertz;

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
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.AreaAt((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is SpectrumMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Kind(Bus.AreaAt((ushort)address)) == MemoryKind.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"${address:X4} is not RAM.", nameof(address));
        }

        Bus.Write((ushort)address, value);
    }

    private static MemoryKind Kind(SpectrumMemoryArea area) => area switch
    {
        SpectrumMemoryArea.Ram or (>= SpectrumMemoryArea.Page1 and <= SpectrumMemoryArea.Page0) => MemoryKind.Ram,
        SpectrumMemoryArea.Empty => MemoryKind.None,
        _ => MemoryKind.Rom
    };
}
