// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The ColecoVision (1982): a 3.58 MHz Z80 with 1K of RAM and the 8K OS7 ROM, a TMS9928A video display processor
///  with 16K of its own memory, an SN76489A sound chip, two hand controllers and a cartridge slot.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one T-state. The video display processor's interrupt is the Z80's NMI, and the
///   spinners' pulses are its INT. The board adds one wait state to every opcode fetch (M1) but the interrupt
///   responses', as MAME's ColecoVision does, and the sound chip's READY holds each output to it until it has taken
///   <see cref="ColecoTiming.SoundOutputCycles"/> T-states, as MAME times it.
///  </para>
///  <para>
///   The machine follows MAME 0.289's <c>coleco.cpp</c> (BSD-3-Clause, copyright holders Mike Balfour, Ben Bruscella,
///   Sean Young and Frank Palazzolo), <c>coleco_m.cpp</c> (the first three) and its cartridge slot's <c>std.cpp</c>
///   and <c>exp.cpp</c> (Curt Coder), whose license THIRD-PARTY-NOTICES carries; the bank-switching cartridges and
///   the Super Game Module name their own.
///  </para>
/// </remarks>
public sealed class ColecoVisionMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IAudioSource, IMemoryInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<ColecoMemoryArea>();

    private bool _fetchWaited;
    private bool _outputHeld;
    private int _outputWaits;

    /// <summary>
    ///  Creates the machine with its ROM, empty slot and RAM cleared.
    /// </summary>
    /// <param name="roms">OS7.</param>
    /// <param name="video">The video display processor: the 9928A (NTSC), or the 9929A for a PAL machine.</param>
    /// <param name="superGameModule">Whether a Super Game Module is in the expansion port.</param>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentException">
    ///  <paramref name="video"/> is the 9918A, which no ColecoVision had.
    /// </exception>
    public ColecoVisionMachine(
        ColecoRoms roms,
        Tms9918Model video = Tms9918Model.Tms9928A,
        bool superGameModule = false)
    {
        ArgumentNullException.ThrowIfNull(roms);
        if (video is not (Tms9918Model.Tms9928A or Tms9918Model.Tms9929A))
        {
            throw new ArgumentException("A ColecoVision has a TMS9928A or TMS9929A.", nameof(video));
        }

        Bus = new(roms, video, superGameModule);
        Devices = [Bus.CartridgeSlot];
        Processor = new(Bus);

        // The video display processor starts where MAME's does, a Z80 clock on: MAME's Z80 takes an NMI raised within
        // an instruction's first T-state before that instruction, where this one samples NMI as the T-state starts.
        Bus.Video.Run(ColecoTiming.VideoClocksPerCycle);
    }

    /// <summary>
    ///  Gets the memory and I/O.
    /// </summary>
    public ColecoBus Bus { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<ColecoBus> Processor { get; }

    /// <summary>
    ///  Gets the ROM-only cartridge slot; split-file mounts stay launch-only.
    /// </summary>
    public IReadOnlyList<IDevice> Devices { get; }

    /// <summary>
    ///  Runs one T-state.
    /// </summary>
    public void StepCycle()
    {
        UpdateSignals();
        bool wait = BoardWaits();
        if (wait) { Processor.Signals |= Z80Signals.Wait; }
        Processor.StepCycle();
        if (wait) { Processor.Signals &= ~Z80Signals.Wait; }
        Bus.Tick();
    }

    private void UpdateSignals()
    {
        Z80Signals current = Processor.Signals;
        Z80Signals signals = current & ~(Z80Signals.NonMaskableInterrupt | Z80Signals.InterruptRequest);
        if (Bus.Video.InterruptRequest) { signals |= Z80Signals.NonMaskableInterrupt; }
        if (Bus.InterruptRequest) { signals |= Z80Signals.InterruptRequest; }
        if (signals != current) { Processor.Signals = signals; }
    }

    // Whether WAIT holds the next T-state: one wait state for each opcode fetch but the NMI's and INT's responses
    // (whose M1 MAME doesn't stretch, though the board's wait logic, seeing M1, likely does), and the sound chip's for
    // an output to it (ports $E0-$FF).
    private bool BoardWaits()
    {
        if (Processor.OutputSamplingWait is { } port && (port & 0xE0) == 0xE0)
        {
            if (!_outputHeld)
            {
                _outputHeld = true;
                _outputWaits = ColecoTiming.SoundOutputCycles - 4;
            }

            if (_outputWaits == 0) { return false; }
            _outputWaits--;
            return true;
        }

        _outputHeld = false;
        if (Processor.AccessSamplingWait != Z80MemoryAccess.OpcodeFetch || Processor.IsTakingInterrupt)
        {
            _fetchWaited = false;
            return false;
        }

        if (_fetchWaited) { return false; }
        _fetchWaited = true;
        return true;
    }

    /// <summary>
    ///  Gets the last T-state.
    /// </summary>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Resets the Z80, the video display processor, the board's wait logic, the cartridge's bank and the Super Game
    ///  Module, as the reset button does; the RAM and the video display processor's memory keep what they hold, and
    ///  the spinners' pulses run on, as in MAME.
    /// </summary>
    public void Reset()
    {
        Processor.Reset();
        Bus.Reset();
        _fetchWaited = false;
        _outputHeld = false;
        _outputWaits = 0;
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
    /// <returns>What happened.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 128)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            if (Processor.IsWaiting && Processor.IsInstructionBoundary)
            {
                UpdateSignals();
                if (Processor.StepInstruction(1).Stop == StepStop.Waiting)
                {
                    return new() { Stop = StepStop.Waiting, Cycles = Processor.CycleCount - start };
                }

                Bus.Tick();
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

    // Typed keys go to the first controller's keypad: 0-9, * and #.
    int IKeyboard.MaximumCode => 0x7F;

    bool IKeyboard.Type(int code) => Bus.Typing.Type(code);

    int? IKeyboard.Pending => Bus.Typing.Pending;

    string IMachine.Id => "colecovision";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.Video;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((ColecoMemoryArea)area);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The ColecoVision has no keyboard, so a key goes nowhere.
    ///  </para>
    /// </remarks>
    void IMachine.QueueKey(byte code)
    {
    }

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.CycleCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(ColecoTiming.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => ColecoTiming.ClockHertz;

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
    /// <remarks>
    ///  <para>
    ///   The slot reads nothing without a cartridge, or past the end of a cartridge without bank switching.
    ///  </para>
    /// </remarks>
    MemoryKind IMemoryInspection.KindAt(uint address)
    {
        ColecoMemoryArea area = Bus.AreaAt((ushort)address);
        bool empty = area == ColecoMemoryArea.Cartridge
            && (Bus.Cartridge is not { } cartridge
                || (!cartridge.IsBanked && (ushort)address - 0x8000 >= cartridge.Size));

        return empty ? MemoryKind.None : Kind(area);
    }

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is ColecoMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) =>
        Bus.AreaAt((ushort)address) is ColecoMemoryArea.Ram or ColecoMemoryArea.ModuleRam;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"${address:X4} is not RAM.", nameof(address));
        }

        Bus.Write((ushort)address, value);
    }

    private static MemoryKind Kind(ColecoMemoryArea area) => area switch
    {
        ColecoMemoryArea.Ram or ColecoMemoryArea.ModuleRam => MemoryKind.Ram,
        ColecoMemoryArea.Expansion => MemoryKind.None,
        _ => MemoryKind.Rom
    };
}
