// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  A WDC 65C02 on flat RAM, as a <see cref="Mos6502Stepper{TCore}"/> steps it: the one 6502 with WAI and STP, which no
///  machine Retrocore emulates has.
/// </summary>
/// <param name="cpu">The 65C02.</param>
internal readonly struct Wdc65C02TestCore(Processor<RecordingBus<ushort, byte>> cpu) : IMos6502Core
{
    /// <inheritdoc/>
    public ProcessorRegisters Registers => cpu.Registers;

    /// <inheritdoc/>
    public bool IsInstructionBoundary => cpu.IsInstructionBoundary;

    /// <inheritdoc/>
    public bool InInstruction => cpu.CurrentOpCode is not null;

    /// <inheritdoc/>
    public ProcessorExecutionStatus Status => cpu.Status;

    /// <inheritdoc/>
    public bool IsJammed => cpu.IsJammed;

    /// <inheritdoc/>
    public ulong CycleCount => cpu.CycleCount;

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => cpu.LastCycle;

    /// <inheritdoc/>
    public void StepCycle() => cpu.StepCycle();

    /// <inheritdoc/>
    public void Stepped(in ProcessorRegisters before, ProcessorCycle cycle)
    {
    }

    /// <inheritdoc/>
    public void RanCycle()
    {
    }

    /// <inheritdoc/>
    public void Forget()
    {
    }
}
