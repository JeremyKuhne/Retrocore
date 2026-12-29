// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  A Jupiter Ace: a Z80A at 3.25 MHz with 8K of ROM, whose language is FORTH, 3K of RAM and a screen of characters.
/// </summary>
/// <remarks>
///  <para>
///   Each <see cref="StepCycle"/> is one T-state. The picture's counters hold WAIT when the Z80 uses the RAM that they
///   read, by the addresses that give way to them, and INT for eight lines of each picture
///   (<see cref="JupiterAceVideo"/>). The ROM's interrupt routine starts with a delay and reads the whole keyboard,
///   which as a rule takes longer than that; if it is done sooner, the Z80 takes the interrupt again.
///  </para>
///  <para>
///   This is the machine for 50 Hz. The American Ace 4000 made a picture of 525 lines at 60 Hz (its manual, chapter 1),
///   for which no circuit diagram was found.
///  </para>
/// </remarks>
public sealed class JupiterAceMachine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IAudioSource, IMemoryInspection
{
    /// <summary>
    ///  The first <see cref="IKeyMatrix"/> code: a key's code is this plus its <see cref="JupiterAceKey"/>.
    /// </summary>
    public const int FirstMatrixKey = 0x100;

    /// <summary>
    ///  The Z80's clock, half of the 6.5 MHz that the dots go out at.
    /// </summary>
    public const int ClockHertz = 3_250_000;

    private const int Kilobyte = 0x400;

    private static readonly string[] s_memoryAreas = Enum.GetNames<JupiterAceMemoryArea>();

    /// <summary>
    ///  Creates the machine with its RAM cleared.
    /// </summary>
    /// <param name="roms">Its ROM.</param>
    /// <param name="packKilobytes">The RAM pack: 0 for none, 16, 32 or 48 KB.</param>
    /// <exception cref="ArgumentNullException"><paramref name="roms"/> is null.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="packKilobytes"/> isn't a pack's size.</exception>
    public JupiterAceMachine(JupiterAceRoms roms, int packKilobytes = 0)
    {
        ArgumentNullException.ThrowIfNull(roms);
        if (packKilobytes is not (0 or 16 or 32 or 48))
        {
            throw new ArgumentOutOfRangeException(nameof(packKilobytes), "A RAM pack has 16, 32 or 48 KB.");
        }

        Bus = new(roms, packKilobytes * Kilobyte);
        Processor = new(Bus);
        Devices = [Bus.CassetteDrive];
    }

    /// <summary>
    ///  Gets the memory and I/O.
    /// </summary>
    public JupiterAceBus Bus { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<JupiterAceBus> Processor { get; }

    /// <summary>
    ///  Gets the T-states that have passed.
    /// </summary>
    public ulong Clock => Processor.CycleCount;

    /// <summary>
    ///  Gets the machine's devices: the cassette recorder.
    /// </summary>
    public IReadOnlyList<IDevice> Devices { get; }

    /// <summary>
    ///  Runs one T-state.
    /// </summary>
    public void StepCycle()
    {
        JupiterAceVideo video = Bus.Video;
        Z80Signals signals = video.InterruptRequest ? Z80Signals.InterruptRequest : Z80Signals.None;
        Z80MemoryAccess access = Processor.AccessSamplingWait;
        if (access != Z80MemoryAccess.None && JupiterAceBus.IsShared(Processor.NextAddress))
        {
            bool waits = JupiterAceBus.Waits(Processor.NextAddress);
            if (!Processor.IsHeld) { video.Take(waits, access == Z80MemoryAccess.OpcodeFetch); }
            if (waits && video.IsReading) { signals |= Z80Signals.Wait; }
        }

        if (signals != Processor.Signals) { Processor.Signals = signals; }
        Processor.StepCycle();
        video.Tick();
        Bus.Audio.Tick();
        if (Bus.HasReadPort)
        {
            Bus.HasReadPort = false;
            Bus.Cassette.Read(Processor.Registers.Iff1);
        }

        if (Bus.Cassette.Mode != TapeMode.Stopped) { Bus.Cassette.Tick(Bus.TapeLevel); }
        if (Bus.Typing.IsActive) { Bus.Typing.Tick(Bus.Cassette.IsMoving); }
    }

    /// <summary>
    ///  Gets the last T-state.
    /// </summary>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Resets the Z80, as power-on does. The RAM keeps what it holds until the ROM clears it, and the
    ///  picture's counters go on. The machine has no reset button, but its expansion port has the line.
    /// </summary>
    public void Reset()
    {
        Processor.Reset();
        Bus.Video.Release();
        Bus.Typing.Reset();
    }

    /// <summary>
    ///  Goes on from a snapshot. The machine must be between instructions.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    /// <exception cref="ArgumentException">The machine's RAM pack is smaller than the snapshot's.</exception>
    public void Load(JupiterAceSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (Bus.RamPack.Length < snapshot.PackKilobytes * Kilobyte)
        {
            throw new ArgumentException(
                $"The snapshot is of a machine with a RAM pack of {snapshot.PackKilobytes} KB.",
                nameof(snapshot));
        }

        Bus.Typing.Resume();
        snapshot.CopyTo(Bus);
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
            StepCycle();
            if (Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = Processor.IsWaiting
                        ? StepStop.Waiting
                        : ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = Clock - start
                };
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Clock - start };
    }

    int IKeyboard.MaximumCode => JupiterAceTyping.Graphics;

    bool IKeyboard.Type(int code) => Bus.Typing.Type(code);

    int? IKeyboard.Pending => Bus.Typing.Pending;

    /// <inheritdoc/>
    bool IKeyMatrix.Press(int key) => Hold(key, down: true);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key) => Hold(key, down: false);

    private bool Hold(int key, bool down)
    {
        JupiterAceKey matrix = (JupiterAceKey)(key - FirstMatrixKey);
        if (key < FirstMatrixKey || !Enum.IsDefined(matrix)) { return false; }
        Bus.Keyboard.SetKey(matrix, down);
        return true;
    }

    string IMachine.Id => "jupiterace";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.Video;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.AreaAt((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((JupiterAceMemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Typing.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Clock;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => ClockHertz;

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
    MemoryKind IMemoryInspection.KindOf(Enum area) =>
        area is JupiterAceMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) =>
        area is JupiterAceMemoryArea.Screen or JupiterAceMemoryArea.Characters;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Kind(Bus.AreaAt((ushort)address)) == MemoryKind.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"${address:X4} is not RAM.", nameof(address));
        }

        Bus.Poke((ushort)address, value);
    }

    private static MemoryKind Kind(JupiterAceMemoryArea area) => area switch
    {
        JupiterAceMemoryArea.Rom => MemoryKind.Rom,
        JupiterAceMemoryArea.Empty => MemoryKind.None,
        _ => MemoryKind.Ram
    };
}
