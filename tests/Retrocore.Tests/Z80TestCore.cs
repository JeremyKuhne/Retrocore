// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  A Z80 on flat RAM, as a debugger stepper sees it.
/// </summary>
/// <param name="cpu">The Z80.</param>
internal readonly struct Z80TestCore(Z80Processor<Z80TestBus> cpu) : IZ80Core
{
    /// <inheritdoc/>
    public Z80Registers Registers => cpu.Registers;

    /// <inheritdoc/>
    public bool IsInstructionBoundary => cpu.IsInstructionBoundary;

    /// <inheritdoc/>
    public bool IsWaiting => cpu.IsWaiting;

    /// <inheritdoc/>
    public bool IsTakingInterrupt => cpu.IsTakingInterrupt;

    /// <inheritdoc/>
    public bool ChangedProcessor => false;

    /// <inheritdoc/>
    public bool FetchedOpcode => cpu.FetchedOpcode;

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => cpu.LastCycle;

    /// <inheritdoc/>
    public ProcessorExecutionStatus Status => cpu.Status;

    /// <inheritdoc/>
    public ulong CycleCount => cpu.CycleCount;

    /// <inheritdoc/>
    public void StepCycle() => cpu.StepCycle();
}
