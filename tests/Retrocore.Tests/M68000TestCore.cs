// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  A 68000 over the test bus, for the debugger's stepper: each step clears the bus's cycles first, so the last is the
///  step's own.
/// </summary>
/// <param name="processor">The 68000.</param>
/// <param name="bus">Its bus.</param>
internal readonly struct M68000TestCore(M68000Processor<M68000TestBus> processor, M68000TestBus bus) : IM68000Core
{
    /// <inheritdoc/>
    public M68000Registers Registers => processor.Registers;

    /// <inheritdoc/>
    public bool IsInstructionBoundary => processor.IsInstructionBoundary;

    /// <inheritdoc/>
    public M68000Sequence Sequence => processor.Sequence;

    /// <inheritdoc/>
    public bool IsIdle => processor.IsStopped || processor.IsHalted;

    /// <inheritdoc/>
    public bool IsWaiting => processor.IsStopped;

    /// <inheritdoc/>
    public bool FetchedOpcode => bus.Cycles.Count != 0
        && bus.Cycles[^1].Operation == BusOperation.Read
        && bus.Cycles[^1].Access.IsProgram;

    /// <inheritdoc/>
    public ulong CycleCount => processor.Clocks;

    /// <inheritdoc/>
    public byte Peek(uint address, bool supervisor) => bus.Memory[address];

    /// <inheritdoc/>
    public void StepCycle()
    {
        bus.Cycles.Clear();
        processor.Step();
    }
}
