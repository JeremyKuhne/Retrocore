// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Kaypro;

/// <summary>
///  The Kaypro II (1982): a 2.5 MHz Z80 with 64K of RAM, a 2K monitor ROM, an 80 by 24 text screen, a serial
///  keyboard and two single-sided double-density 5¼-inch drives, running CP/M 2.2. Also the first Kaypro 4 (1983), the
///  same machine with a 4K monitor ROM and double-sided drives.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one T-state. The FD1793 raises the NMI while the Z80 is halted and the controller
///   wants a byte or has finished, which is how the ROM moves each byte with <c>HALT</c> then <c>INI</c>.
///  </para>
/// </remarks>
public sealed class KayproMachine : IMachine, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IMemoryInspection
{
    /// <summary>
    ///  The drives.
    /// </summary>
    public const int DriveCount = 2;

    private static readonly string[] s_memoryAreas = Enum.GetNames<KayproMemoryArea>();

    /// <summary>
    ///  Creates the machine with its ROMs.
    /// </summary>
    /// <param name="roms">The monitor ROM and character generator.</param>
    public KayproMachine(KayproRoms roms)
    {
        ArgumentNullException.ThrowIfNull(roms);
        Model = roms.Model;
        Bus = new(roms);
        Processor = new(Bus);
        List<FloppyDrive> drives = [];
        for (int drive = 0; drive < DriveCount; drive++)
        {
            drives.Add(new(Bus.Disks, drive, DriveInfo(drive, Model == KayproModel.Kaypro4)));
        }

        Drives = drives;
    }

    private static DeviceInfo DriveInfo(int drive, bool doubleSided) => new()
    {
        Name = $"Drive {(char)('A' + drive)}",
        ShortName = $"{(char)('A' + drive)}:",
        Description = $"5¼-inch {(doubleSided ? "double" : "single")}-sided double-density floppy drive, built in",
        FloppySize = FloppySize.Inch525,
        Controller = "FD1793, selected by the system port's bits 0 and 1",
        Formats = ["img", "dsk", "imd", "dmk", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["img", "imd", "dmk", "hfe"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = 40,
        Sides = doubleSided ? 2 : 1
    };

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public KayproModel Model { get; }

    /// <summary>
    ///  Gets the drives, A and B.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the devices that take media.
    /// </summary>
    public IReadOnlyList<IDevice> Devices => [.. Drives, Bus.Printer, Bus.Serial];

    /// <summary>
    ///  Gets the memory and I/O.
    /// </summary>
    public KayproBus Bus { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<KayproBus> Processor { get; }

    /// <summary>
    ///  Gets whether a device on the daisy chain asks for an interrupt.
    /// </summary>
    public bool InterruptRequested => Bus.DaisyChain.PendingVector is not null;

    /// <summary>
    ///  Gets whether the NMI is asserted: the Z80 halted while the disk controller asks.
    /// </summary>
    public bool NmiRequested => Processor.IsWaiting && Bus.DiskRequest;

    /// <summary>
    ///  Runs one T-state.
    /// </summary>
    public void StepCycle()
    {
        UpdateSignals();
        Processor.StepCycle();
        CompleteCycle();
    }

    private void UpdateSignals()
    {
        Z80Signals current = Processor.Signals;
        Z80Signals signals = current & ~(Z80Signals.InterruptRequest | Z80Signals.NonMaskableInterrupt);
        if (Bus.DaisyChain.Request() is { } vector)
        {
            signals |= Z80Signals.InterruptRequest;
            Processor.InterruptData = vector;
        }

        if (NmiRequested) { signals |= Z80Signals.NonMaskableInterrupt; }
        if (signals != current) { Processor.Signals = signals; }
    }

    private void CompleteCycle()
    {
        if (Processor.FetchedOpcode)
        {
            Bus.DaisyChain.ObserveFetch(Processor.AcknowledgedInterrupt, Processor.LastBusValue);
        }

        Bus.Tick();
    }

    /// <summary>
    ///  Gets the last T-state.
    /// </summary>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Resets the Z80 and banks the ROM in, as the reset button does.
    /// </summary>
    public void Reset()
    {
        Processor.Reset();
        Bus.Reset();
        Bus.DaisyChain.Reset();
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
    ///  Runs to the end of the instruction, or until the halted Z80 waits for an interrupt. A latched disk NMI
    ///  still wakes it after the controller's request clears; maskable interrupts require IFF1.
    /// </summary>
    /// <param name="maximumCycles">The most T-states to run.</param>
    /// <returns>What happened.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 64)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            if (Processor.IsWaiting && Processor.IsInstructionBoundary)
            {
                // A disk NMI can remain latched after the disk request clears.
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

            if (Processor.IsInstructionBoundary)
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

    string IMachine.Id => "kaypro2";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.Video;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((KayproMemoryArea)area);

    void IMachine.QueueKey(byte code) => Bus.Keyboard.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.CycleCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(KayproTiming.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => KayproTiming.ClockHertz;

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
    int IAudioSource.SampleRate => Bus.Keyboard.Speaker.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Keyboard.Speaker.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Keyboard.Speaker.Flush();

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The cursor keys send <c>$F1</c>-<c>$F4</c> and the keypad's keys from <c>$B1</c> to <c>$E4</c>.
    ///  </para>
    /// </remarks>
    int IKeyboard.MaximumCode => 0xFF;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0xFF && Typed(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => null;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The ROM's window is wider than the monitor ROM, and reads nothing past it.
    ///  </para>
    /// </remarks>
    MemoryKind IMemoryInspection.KindAt(uint address) => Bus.Area((ushort)address) switch
    {
        KayproMemoryArea.Rom when (ushort)address >= KayproRoms.MonitorSizeOf(Model) => MemoryKind.None,
        KayproMemoryArea area => Kind(area)
    };

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is KayproMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => area is KayproMemoryArea.Video;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) =>
        Bus.Area((ushort)address) is KayproMemoryArea.Ram or KayproMemoryArea.Video;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address)) { throw new ArgumentException($"${address:X4} is the ROM."); }
        Bus.Write((ushort)address, value);
    }

    // Types a key.
    private bool Typed(int code)
    {
        Bus.Keyboard.Type((byte)code);
        return true;
    }

    private static MemoryKind Kind(KayproMemoryArea area) => area switch
    {
        KayproMemoryArea.Rom => MemoryKind.Rom,
        _ => MemoryKind.Ram
    };
}
