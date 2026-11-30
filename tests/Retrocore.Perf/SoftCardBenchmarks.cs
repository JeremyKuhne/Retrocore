// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Apple2;

namespace Retrocore.Perf;

/// <summary>
///  Measures an Apple II whose SoftCard's Z80 has the bus, running a loop of loads and stores through the card's
///  address translation, reported per Apple cycle (two Z80 T-states).
/// </summary>
/// <remarks>
///  <para>
///   The Apple has blank ROMs, so it needs no files: the 6502 is pointed at a store that switches to the Z80, and the
///   Z80 never gives the bus back.
///  </para>
/// </remarks>
[MemoryDiagnoser]
public class SoftCardBenchmarks
{
    private const int CyclesPerInvoke = 200_000;

    // At Z80 $0000: copy $0100-$1FFF to $2000 onward a byte at a time, and again.
    private static readonly byte[] s_copier =
    [
        0x21, 0x00, 0x01,       // ld hl,$0100
        0x11, 0x00, 0x20,       // ld de,$2000
        0x7E,                   // ld a,[hl]
        0x12,                   // ld [de],a
        0x23,                   // inc hl
        0x13,                   // inc de
        0x7C,                   // ld a,h
        0xFE, 0x20,             // cp $20
        0xC2, 0x06, 0x00,       // jp nz,$0006
        0xC3, 0x00, 0x00        // jp $0000
    ];

    private Apple2Machine? _machine;
    private SoftCard? _card;

    /// <summary>
    ///  Builds the Apple, puts the program in its RAM and gives the Z80 the bus.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        Apple2Machine machine = new(Apple2Model.IIPlus, new Apple2Roms(new byte[16384], new byte[4096]));
        SoftCard card = machine.Bus.InstallSoftCard(slot: 4);
        for (int index = 0; index < s_copier.Length; index++)
        {
            machine.Bus.SetRam(auxiliary: false, (ushort)(0x1000 + index), s_copier[index]);
        }

        // What the Z80 copies, Z80 $0100-$1FFF, is Apple $1100-$2FFF.
        for (int address = 0x1100; address < 0x3000; address++)
        {
            machine.Bus.SetRam(auxiliary: false, (ushort)address, (byte)((address * 7) + 1));
        }

        // sta $C400 / jmp $0303.
        byte[] switcher = [0x8D, 0x00, 0xC4, 0x4C, 0x03, 0x03];
        for (int index = 0; index < switcher.Length; index++)
        {
            machine.Bus.SetRam(auxiliary: false, (ushort)(0x0300 + index), switcher[index]);
        }

        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = 0x0300 };
        machine.Run(1000);
        if (!card.OwnsBus) { throw new InvalidOperationException("The Z80 did not take the bus."); }
        _machine = machine;
        _card = card;
    }

    /// <summary>
    ///  Runs the Apple with the Z80 copying, reported per Apple cycle.
    /// </summary>
    /// <returns>The Z80's T-states.</returns>
    [Benchmark(OperationsPerInvoke = CyclesPerInvoke)]
    public ulong RunCycles()
    {
        Apple2Machine machine = _machine ?? throw new InvalidOperationException("Benchmark setup was not run.");
        SoftCard card = _card ?? throw new InvalidOperationException("Benchmark setup was not run.");
        machine.Run(CyclesPerInvoke);
        return card.Processor.CycleCount;
    }

    /// <summary>
    ///  Checks the Z80 still has the bus and copied all it read: Z80 $0100-$1FFF to $2000-$3EFF, Apple $3000-$4EFF.
    /// </summary>
    [GlobalCleanup]
    public void Validate()
    {
        Apple2Machine machine = _machine ?? throw new InvalidOperationException("Benchmark setup was not run.");
        if (_card is not { OwnsBus: true }) { throw new InvalidOperationException("The Z80 gave the bus back."); }
        for (ushort offset = 0; offset < 0x1F00; offset++)
        {
            if (machine.Bus.Peek((ushort)(0x3000 + offset)) != machine.Bus.Peek((ushort)(0x1100 + offset)))
            {
                throw new InvalidOperationException($"The Z80's copy differs at ${0x3000 + offset:X4}.");
            }
        }
    }
}
