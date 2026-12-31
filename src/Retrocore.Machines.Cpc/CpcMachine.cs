// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  An Amstrad CPC: a 4 MHz Z80A, 32K of ROM with the firmware and Locomotive BASIC, 64K of RAM, or a 6128's 128K, a
///  gate array and an HD6845S that make the picture, an AY-3-8912, and on the 664 and 6128 a 3-inch disk drive and a
///  second, external one.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one T-state. The Z80 and the picture take turns at the RAM: the gate array holds
///   the Z80's WAIT line in three T-states of every four, so each access to the memory or a port comes a multiple of
///   four after another, and the Z80 runs as if at about 3.3 MHz (SOFT 968, 1.1 and Appendix XII.A).
///  </para>
/// </remarks>
public sealed class CpcMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IAudioSource, IMemoryInspection
{
    /// <summary>
    ///  The first <see cref="IKeyMatrix"/> code: a key's code is this plus its <see cref="CpcKey"/>.
    /// </summary>
    public const int FirstMatrixKey = 0x100;

    private static readonly string[] s_memoryAreas = Enum.GetNames<CpcMemoryArea>();

    // Whether the gate array asked for an interrupt in each of the last T-states, a bit for each, the latest in bit 0. The
    // Z80 looks at INT as an instruction's last T-state starts (Z80 CPU User Manual, UM0080, interrupt request/acknowledge
    // cycle), and the processor here as the next one's first does. The horizontal sync that brings the interrupt ends two
    // T-states after the 6845's character starts, as the third of a NOP does (CRTC Compendium, 27.7.2), so that an
    // instruction whose last T-state starts before then misses it.
    private int _requests;

    // The one of them that the Z80 has seen: a T-state and two ago.
    private const int SeenRequest = 0b100;

    /// <summary>
    ///  Creates the machine with its RAM cleared.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">Its ROMs, with the disk interface's for all but a 464.</param>
    /// <exception cref="ArgumentException"><paramref name="roms"/> has no disk ROM and the model needs it.</exception>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="model"/> isn't a model.</exception>
    public CpcMachine(CpcModel model, CpcRoms roms)
    {
        ArgumentNullException.ThrowIfNull(roms);
        Model = Enum.IsDefined(model) ? model : throw new ArgumentOutOfRangeException(nameof(model));
        if (model != CpcModel.Cpc464 && roms.Disk.Length == 0)
        {
            throw new ArgumentException("A CPC 664 or 6128 needs its disk ROM.", nameof(roms));
        }

        Bus = new(model, roms);
        Bus.Reset();
        Processor = new(Bus);
    }

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public CpcModel Model { get; }

    /// <summary>
    ///  Gets the memory and I/O.
    /// </summary>
    public CpcBus Bus { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<CpcBus> Processor { get; }

    /// <summary>
    ///  Gets the T-states that have passed, those that the Z80 waited included.
    /// </summary>
    public ulong Clock { get; private set; }

    /// <summary>
    ///  Gets the drives, if there are any, the cassette recorder and the printer port.
    /// </summary>
    public IReadOnlyList<IDevice> Devices => [.. Bus.Drives, Bus.CassetteDrive, Bus.PrinterPort.Device];

    /// <summary>
    ///  Runs one T-state.
    /// </summary>
    public void StepCycle()
    {
        UpdateSignals();
        Processor.StepCycle();
        if (Processor.HasBegunOutput) { BeginOut(); }
        EndCycle();
    }

    private void BeginOut()
    {
        if (Processor.OutputSamplingWait is { } port) { Bus.BeginOut(port, Processor.OutputValue); }
    }

    private void UpdateSignals()
    {
        Z80Signals current = Processor.Signals;
        Z80Signals signals = current & ~(Z80Signals.InterruptRequest | Z80Signals.Wait);
        if ((_requests & SeenRequest) != 0 && Bus.Video.InterruptRequest) { signals |= Z80Signals.InterruptRequest; }
        if (Bus.HoldsWait) { signals |= Z80Signals.Wait; }
        if (signals != current) { Processor.Signals = signals; }
    }

    private void EndCycle()
    {
        if (Processor.AcknowledgedInterrupt) { Bus.Video.Acknowledge(); }
        _requests = (_requests << 1) | (Bus.Video.InterruptRequest ? 1 : 0);
        Bus.Tick();
        Clock++;
    }

    /// <summary>
    ///  Gets the last T-state.
    /// </summary>
    public ProcessorCycle LastCycle => Processor.LastCycle with { Number = Clock };

    /// <summary>
    ///  Resets the Z80 and what the reset line reaches; the RAM keeps what it holds. The CPC has no reset button, but
    ///  its expansion port has the line; its firmware starts afresh by itself with CTRL, SHIFT and ESC.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Processor.Reset();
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
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 128)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Clock;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            if (Processor.IsWaiting && Processor.IsInstructionBoundary)
            {
                UpdateSignals();
                if (Processor.StepInstruction(1).Stop == StepStop.Waiting)
                {
                    return new() { Stop = StepStop.Waiting, Cycles = Clock - start };
                }

                EndCycle();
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
                    Cycles = Clock - start
                };
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Clock - start };
    }

    int IKeyboard.MaximumCode => CpcTyping.PoundSign;

    bool IKeyboard.Type(int code) => Bus.Typing.Type(code);

    int? IKeyboard.Pending => Bus.Typing.Pending;

    /// <inheritdoc/>
    bool IKeyMatrix.Press(int key) => Hold(key, down: true);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key) => Hold(key, down: false);

    private bool Hold(int key, bool down)
    {
        CpcKey matrix = (CpcKey)(key - FirstMatrixKey);
        if (key < FirstMatrixKey || key > FirstMatrixKey + 0xFF || !Enum.IsDefined(matrix)) { return false; }
        Bus.Keyboard.SetKey(matrix, down);
        return true;
    }

    string IMachine.Id => "cpc";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.Video;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Read((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((CpcMemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Typing.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Clock;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(CpcBus.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => CpcBus.ClockHertz;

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
    int IAudioSource.Channels => 2;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Audio.Flush();

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.RamAreaAt((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.AreaAt((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is CpcMemoryArea typed ? Kind(typed) : MemoryKind.None;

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

    private static MemoryKind Kind(CpcMemoryArea area) => area switch
    {
        CpcMemoryArea.Firmware or CpcMemoryArea.Basic or CpcMemoryArea.DiskRom => MemoryKind.Rom,
        _ => MemoryKind.Ram
    };
}
