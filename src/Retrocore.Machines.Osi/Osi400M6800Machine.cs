// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6800;

namespace Retrocore.Machines.Osi;

/// <summary>
///  A caller-clocked Ohio Scientific Model 400 Superboard with a 6800: OSI's 413A, sold with the 68A serial monitor
///  as the 415A kit.
/// </summary>
/// <remarks>
///  <para>
///   The 6800 takes its reset vector from <c>$FFFE</c>, high byte first. OSI's 68A 8K monitor at <c>$FE00</c>
///   supplies it when its PROM answers <c>$FF00</c> too, and the 68A2, the same monitor moved to <c>$FF00</c>,
///   supplies it there, alone or as a second PROM.
///  </para>
/// </remarks>
public sealed class Osi400M6800Machine : Osi400Machine
{
    /// <summary>
    ///  Builds a machine and starts its reset.
    /// </summary>
    /// <param name="configuration">The baud rate and whether the PIA is fitted.</param>
    /// <param name="roms">The PROMs.</param>
    /// <exception cref="ArgumentException">The configuration is invalid.</exception>
    public Osi400M6800Machine(Osi400Configuration configuration, Osi400Roms roms)
        : base(configuration, roms)
    {
        Processor = new(Bus);
        Start();
    }

    /// <summary>
    ///  Gets the 6800.
    /// </summary>
    public M6800Processor<Osi400Bus> Processor { get; }

    /// <inheritdoc/>
    public override ProcessorCycle LastCycle => Processor.LastCycle;

    /// <inheritdoc/>
    private protected override ulong CycleCount => Processor.CycleCount;

    /// <inheritdoc/>
    private protected override ICpuDebugView Cpu => Processor;

    /// <inheritdoc/>
    private protected override int ResetEntry => (Bus.Peek(0xFFFE) << 8) | Bus.Peek(0xFFFF);

    /// <inheritdoc/>
    private protected override string Id => "osi400-6800";

    /// <summary>
    ///  Finishes the current instruction, interrupt or reset sequence, or runs one, within a cycle limit.
    /// </summary>
    /// <param name="maximumCycles">The most cycles to run.</param>
    /// <returns>Why it stopped and the cycles it ran.</returns>
    public override ProcessorExecutionResult StepInstruction(int maximumCycles = 64)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool started = !Processor.IsInstructionBoundary;
        bool interrupt = Processor.IsTakingInterrupt;
        bool reset = Processor.IsResetting;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            started |= Processor.FetchedOpcode || !Processor.IsInstructionBoundary;
            interrupt |= Processor.IsTakingInterrupt;
            reset |= Processor.IsResetting;
            if (Processor.IsWaiting)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(Processor.Status, StepStop.InstructionRetired),
                    Cycles = Processor.CycleCount - start
                };
            }

            if (started && Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(interrupt, reset),
                    Cycles = Processor.CycleCount - start
                };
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
            Advance(IsStretched);
        }
    }

    // The 74123 doubles phase 2 while A15 is high.
    private bool IsStretched => Processor.BusAddress > 0x7FFF;

    /// <inheritdoc/>
    private protected override bool StepProcessor()
    {
        Processor.StepCycle();
        return IsStretched;
    }

    /// <inheritdoc/>
    private protected override void ResetProcessor() => Processor.Reset();
}
