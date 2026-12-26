// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.I8086;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  An IBM PCjr (4860, 1983): a 4.77 MHz 8088 with 64K or 128K of RAM that its video shares, 16 colors, the sound of an
///  SN76496, a cordless keyboard, two cartridge slots, Cassette BASIC in ROM and a diskette drive.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one of the processor's clocks, a third of the board's 14.31818 MHz.
///  </para>
/// </remarks>
public sealed class PcjrMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IAudioSource, IMemoryInspection
{
    /// <summary>
    ///  The first <see cref="IKeyMatrix"/> code: a key's code is this plus its <see cref="PcKey"/>, or
    ///  <see cref="PcjrKeyboard.FunctionKey"/>.
    /// </summary>
    public const int FirstMatrixKey = PcMachine.FirstMatrixKey;

    private const int ResetEntry = 0xFFFF0;

    private static readonly string[] s_memoryAreas = Enum.GetNames<PcjrMemoryArea>();

    /// <summary>
    ///  Creates the machine, with its RAM cleared, its drive empty and no cartridges.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="options">What the machine has, or null for 128K and a diskette drive.</param>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The machine can't have what the options say.</exception>
    public PcjrMachine(PcjrRoms roms, PcjrOptions? options = null)
    {
        ArgumentNullException.ThrowIfNull(roms);
        Bus = new(roms, options ?? new());
        CassetteDrive = new(Bus.Cassette);
        Processor = new(I8086Model.I8088, Bus);
        CartridgeSlots =
        [
            new PcjrCartridgeSlot(CartridgeSlotIds.Cartridge, "Left cartridge", cartridge => Change(0, cartridge)),
            new PcjrCartridgeSlot(CartridgeSlotIds.SecondCartridge, "Right cartridge", cartridge => Change(1, cartridge))
        ];

        void Change(int slot, PcjrCartridge? cartridge)
        {
            Bus.SetCartridge(slot, cartridge);
            Reset();
        }
    }

    /// <summary>
    ///  Gets the system board.
    /// </summary>
    public PcjrBus Bus { get; }

    /// <summary>
    ///  Gets the 8088.
    /// </summary>
    public I8086Processor<PcjrBus> Processor { get; }

    /// <summary>
    ///  Gets the cassette recorder as a device.
    /// </summary>
    public PcCassetteDrive CassetteDrive { get; }

    /// <summary>
    ///  Gets the left and the right cartridge slots as devices. A cartridge that goes in or comes out resets the machine.
    /// </summary>
    public IReadOnlyList<ICartridgeSlot<PcjrCartridge>> CartridgeSlots { get; }

    /// <summary>
    ///  Gets the diskette drive, the cartridge slots, the cassette recorder, and the printer and serial ports.
    /// </summary>
    public IReadOnlyList<IDevice> Devices =>
    [
        .. Bus.Diskette is { } diskette ? (IDevice[])[diskette.Slot] : [],
        .. CartridgeSlots,
        CassetteDrive,
        .. Bus.Printer is { } printer ? (IDevice[])[printer.Port.Device] : [],
        Bus.Serial.Device
    ];

    /// <summary>
    ///  Puts a cartridge into a slot or takes it out, which resets the machine.
    /// </summary>
    /// <param name="slot">0 for the left slot, 1 for the right one.</param>
    /// <param name="cartridge">The cartridge, or null for none.</param>
    public void SetCartridge(int slot, PcjrCartridge? cartridge)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(slot);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(slot, 1);
        if (cartridge is null) { CartridgeSlots[slot].Eject(); }
        else { CartridgeSlots[slot].Insert(cartridge, "Cartridge", "ROM"); }
    }

    /// <summary>
    ///  Runs one clock.
    /// </summary>
    public void StepCycle()
    {
        // The sound chip never ends a read of its port.
        bool isHeld = Processor.BusCycle == I8086BusCycle.IoRead
            && PcjrBus.IsSound((int)Processor.BusAddress & 0x3FF)
            && Processor.BusState is I8086BusState.T2 or I8086BusState.T3 or I8086BusState.Wait;

        Processor.Signals = Bus.Signals | (isHeld ? I8086Signals.NotReady : 0);
        Processor.StepCycle();
        Bus.Clock(Processor.BusState);
    }

    /// <summary>
    ///  Gets the last clock: a transfer in a bus cycle's T3, however many wait states follow, and nothing in the others.
    /// </summary>
    public ProcessorCycle LastCycle => new()
    {
        Number = Processor.ClockCount,
        Address = Processor.BusAddress,
        Value = (byte)Processor.BusData,
        IsOpcodeFetch = Processor.BusCycle == I8086BusCycle.Fetch && Processor.BusState == I8086BusState.T3,
        Operation = Processor.BusState != I8086BusState.T3 ? BusOperation.None : Processor.BusCycle switch
        {
            I8086BusCycle.Fetch or I8086BusCycle.MemoryRead => BusOperation.Read,
            I8086BusCycle.MemoryWrite => BusOperation.Write,
            I8086BusCycle.IoRead => BusOperation.IoRead,
            I8086BusCycle.IoWrite => BusOperation.IoWrite,
            I8086BusCycle.InterruptAcknowledge => BusOperation.InterruptAcknowledge,
            _ => BusOperation.None
        }
    };

    /// <summary>
    ///  Resets the processor and what the board's reset line reaches; memory keeps what it holds. The PCjr has no reset
    ///  button: a cartridge that goes in or comes out does this.
    /// </summary>
    public void Reset()
    {
        Processor.Reset();
        Bus.Reset();
    }

    /// <summary>
    ///  Runs clocks.
    /// </summary>
    /// <param name="cycles">The clocks.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <summary>
    ///  Runs to the end of the instruction or interrupt response, or one clock of a halted processor that no interrupt
    ///  wakes.
    /// </summary>
    /// <param name="maximumCycles">The most clocks to run.</param>
    /// <returns>What happened.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 1024)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.ClockCount;
        bool isStarting = Processor.IsStarting;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            if (Processor.IsWaiting)
            {
                return new() { Stop = StepStop.Waiting, Cycles = Processor.ClockCount - start };
            }

            if (Processor.IsInstructionBoundary)
            {
                if (!isStarting)
                {
                    return new()
                    {
                        Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                        Cycles = Processor.ClockCount - start
                    };
                }

                isStarting = false;
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.ClockCount - start };
    }

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => PcTyping.LastCode;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => Bus.Typing.Type(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => Bus.Typing.Pending;

    /// <inheritdoc/>
    bool IKeyMatrix.Press(int key) => Hold(key, down: true);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key) => Hold(key, down: false);

    private bool Hold(int key, bool down)
    {
        int code = key - FirstMatrixKey;
        return code is >= (int)PcKey.Escape and <= (int)PcjrKeyboard.FunctionKey
            && Bus.Keyboard.SetKey((PcKey)code, down);
    }

    /// <inheritdoc/>
    string IMachine.Id => "pcjr";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Bus.Video;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    byte IMachine.Peek(uint address) => Bus.Peek(address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.AreaAt(address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((PcjrMemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Typing.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.ClockCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => PcTiming.Clock;

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => PcTiming.ClockHertz;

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
    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Processor, ResetEntry);

    /// <inheritdoc/>
    int IAudioSource.Channels => 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.Sound.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Sound.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Sound.Flush();

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.AreaAt(address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.AreaAt(address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.AreaAt(address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is PcjrMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => area is PcjrMemoryArea.VideoWindow;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Kind(Bus.AreaAt(address)) == MemoryKind.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"{address:X5}h is not RAM.", nameof(address));
        }

        Bus.Poke(address, value);
    }

    private static MemoryKind Kind(PcjrMemoryArea area) => area switch
    {
        PcjrMemoryArea.Ram or PcjrMemoryArea.VideoWindow => MemoryKind.Ram,
        PcjrMemoryArea.Rom or PcjrMemoryArea.Cartridge => MemoryKind.Rom,
        _ => MemoryKind.None
    };
}
