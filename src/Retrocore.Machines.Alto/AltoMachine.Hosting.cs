// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Alto;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Alto;

/// <remarks>
///  <para>
///   As an <see cref="IMachine"/>, the Alto's memory is seen the way the emulator's instructions see it: the normal
///   bank of the emulator task's bank register, as bytes, each word high byte first (the Alto is big-endian), so
///   word w is at byte addresses 2w and 2w + 1. A step is one 170 ns cycle (the <i>Alto Hardware Manual</i>,
///   section 1), which runs a microinstruction unless it waits on the memory or the clock is stopped, and
///   <see cref="IMachine.Cpu"/> is the microcoded processor.
///  </para>
/// </remarks>
public sealed partial class AltoMachine : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IMemoryInspection,
    IAudioSource
{
    private static readonly ClockRate s_rate = new(1_000_000_000, AltoDiskController.NanosecondsPerCycle);

    private static readonly string[] s_areas = Enum.GetNames<AltoMemoryArea>();

    /// <summary>
    ///  The processor's cycles in a second, rounded: one each 170 ns.
    /// </summary>
    public const int CyclesPerSecond =
        (1_000_000_000 + (AltoDiskController.NanosecondsPerCycle / 2)) / AltoDiskController.NanosecondsPerCycle;

    string IMachine.Id => _altoI ? "alto-i" : "alto-ii";

    ICpuDebugView IMachine.Cpu => Engine;

    IVideoSource? IMachine.Video => Display;

    IReadOnlyList<string> IMachine.MemoryAreas => s_areas;

    IReadOnlyList<IDevice> IMachine.Devices => Trident is null && Dover is null
        ? Disk.Drives
        : [.. Disk.Drives, .. Trident?.Drives ?? [], .. Dover is { } dover ? [dover.Device] : Array.Empty<IDevice>()];

    ProcessorCycle IMachine.LastCycle => default;

    void IMachine.StepCycle() => Step();

    void IMachine.Run(ulong cycles)
    {
        for (ulong cycle = 0; cycle < cycles; cycle++)
        {
            Step();
        }
    }

    ProcessorExecutionResult IMachine.StepInstruction(int maximumCycles)
    {
        // The instruction is a microinstruction. A cycle runs it whole, unless it waits on the memory or the clock is
        // stopped (the engine is suspended), when the next is tried.
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong cycles = 0;
        while (cycles < (ulong)maximumCycles)
        {
            Step();
            cycles++;
            if (!Engine.Suspended)
            {
                return new() { Stop = StepStop.InstructionRetired, Cycles = cycles };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = cycles };
    }

    /// <inheritdoc cref="IMachine.Peek(uint)"/>
    /// <remarks>
    ///  <para>
    ///   An I/O page address reads its register as the emulator would, which has no side effects for the registers
    ///   fitted: the keyboard, mouse, organ keyboard and memory registers.
    ///  </para>
    /// </remarks>
    public byte Peek(uint address)
    {
        ushort word = ReadWord(address);
        return (address & 1) == 0 ? (byte)(word >> 8) : (byte)word;
    }

    int IMachine.MemoryArea(uint address) => (int)AreaOf(address);

    MemoryKind IMachine.AreaKind(int area) => KindOf((AltoMemoryArea)area);

    void IMachine.QueueKey(byte code) => Keyboard.Type(code);

    ulong IMachineClock.Ticks => Engine.Cycles;

    ClockRate IMachineClock.TicksPerSecond => s_rate;

    int IMachineClock.ReferenceHertz => CyclesPerSecond;

    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => IMachineClock.OneCycleATick(ticks, maximum);

    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        Keyboard.Clear();
        Boot();
    }

    bool IMachineLifecycle.AtResetEntry =>
        Engine.InstructionTask == AltoTasks.Emulator && IMachineLifecycle.AtEntry(Engine, 0);

    int IAudioSource.Channels => 1;

    int IAudioSource.SampleRate => Audio?.SampleRate ?? 48000;

    /// <remarks>
    ///  <para>
    ///   Without the music hardware the Alto has no sound, and the sink is never sent any.
    ///  </para>
    /// </remarks>
    void IAudioSource.Attach(IAudioSink? sink) => Audio?.Attach(Engine.Cycles, sink);

    void IAudioSource.Flush() => Audio?.Flush(Engine.Cycles);

    int IKeyboard.MaximumCode => 0x7F;

    bool IKeyboard.Type(int code) => Keyboard.Type(code);

    int? IKeyboard.Pending => Keyboard.Pending;

    Enum IMemoryInspection.ReadArea(uint address) => AreaOf(address);

    Enum IMemoryInspection.WriteArea(uint address) => AreaOf(address);

    MemoryKind IMemoryInspection.KindAt(uint address) => KindOf(AreaOf(address));

    MemoryKind IMemoryInspection.KindOf(Enum area) => KindOf((AltoMemoryArea)area);

    bool IMemoryInspection.IsVideo(Enum area) => false;

    bool IMemoryInspection.CanPoke(uint address) => AreaOf(address) == AltoMemoryArea.Ram;

    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (AreaOf(address) != AltoMemoryArea.Ram)
        {
            throw new ArgumentException($"Byte {address} is in the I/O page, not main memory.", nameof(address));
        }

        Span<ushort> bank = Memory.Bank(EmulatorBank);
        int word = WordOf(address);
        bank[word] = (address & 1) == 0
            ? (ushort)((bank[word] & 0x00FF) | (value << 8))
            : (ushort)((bank[word] & 0xFF00) | value);
    }

    /// <summary>
    ///  Gets the emulator task's normal bank.
    /// </summary>
    private int EmulatorBank => Memory.Extended ? Memory.GetBankRegister(AltoTasks.Emulator) >> 2 : 0;

    private static int WordOf(uint address) => (int)((address >> 1) & 0xFFFF);

    private static AltoMemoryArea AreaOf(uint address) =>
        WordOf(address) >= AltoMemory.IoPage ? AltoMemoryArea.Io : AltoMemoryArea.Ram;

    private static MemoryKind KindOf(AltoMemoryArea area) =>
        area == AltoMemoryArea.Io ? MemoryKind.Io : MemoryKind.Ram;

    private ushort ReadWord(uint address)
    {
        int word = WordOf(address);
        return word >= AltoMemory.IoPage
            ? Memory.Read(AltoTasks.Emulator, (ushort)word, extended: false)
            : Memory.Bank(EmulatorBank)[word];
    }
}
