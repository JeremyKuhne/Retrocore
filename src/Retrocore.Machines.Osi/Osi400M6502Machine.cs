// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6502;

namespace Retrocore.Machines.Osi;

/// <summary>
///  A caller-clocked Ohio Scientific Model 400 Superboard with a 6502: OSI's 412A, sold with the 65A serial monitor
///  as the 414A kit.
/// </summary>
/// <remarks>
///  <para>
///   The 6502 takes its reset vector from <c>$FFFC</c>, low byte first, which the PROM at <c>$FE00</c> supplies,
///   with the other vectors in its last six bytes, when it answers <c>$FF00</c> too.
///  </para>
/// </remarks>
public sealed class Osi400M6502Machine : Osi400Machine
{
    /// <summary>
    ///  Builds a machine and starts its reset.
    /// </summary>
    /// <param name="configuration">The baud rate and whether the PIA is fitted.</param>
    /// <param name="roms">The PROMs.</param>
    /// <exception cref="ArgumentException">The configuration is invalid.</exception>
    public Osi400M6502Machine(Osi400Configuration configuration, Osi400Roms roms)
        : base(configuration, roms)
    {
        Processor = new(Bus, ProcessorVariant.Mos6502);
        Start();
    }

    /// <summary>
    ///  Gets the 6502.
    /// </summary>
    public Processor<Osi400Bus> Processor { get; }

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => Processor.LastCycle;

    /// <inheritdoc/>
    private protected override ulong CycleCount => Processor.CycleCount;

    /// <inheritdoc/>
    private protected override ICpuDebugView Cpu => Processor;

    /// <inheritdoc/>
    private protected override int ResetEntry => Bus.Peek(0xFFFC) | (Bus.Peek(0xFFFD) << 8);

    /// <inheritdoc/>
    private protected override string Id => "osi400-6502";

    /// <summary>
    ///  Finishes the current instruction, or runs one, within a cycle limit, running on through an interrupt's or
    ///  reset's sequence to the instruction after it.
    /// </summary>
    /// <param name="maximumCycles">The most cycles to run.</param>
    /// <returns>Why it stopped and the cycles it ran.</returns>
    public override ProcessorExecutionResult StepInstruction(int maximumCycles = 32)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool instruction = Processor.CurrentOpCode is not null;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            instruction |= Processor.FetchedOpcode;
            if (Processor.Status != ProcessorExecutionStatus.Running)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(Processor.Status, StepStop.InstructionRetired),
                    Cycles = Processor.CycleCount - start
                };
            }

            if (instruction && Processor.IsInstructionBoundary)
            {
                return new() { Stop = StepStop.InstructionRetired, Cycles = Processor.CycleCount - start };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.CycleCount - start };
    }

    /// <inheritdoc/>
    public override void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++)
        {
            Processor.StepCycle();
            Advance(isStretched: false);
        }
    }

    /// <inheritdoc/>
    private protected override bool StepProcessor()
    {
        Processor.StepCycle();
        return false;
    }

    /// <inheritdoc/>
    private protected override void ResetProcessor() => Processor.Reset();
}
