// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  The status and stop semantics every core shares: what a step names at the boundary it reaches, and what the
///  waiting and held states mean.
/// </summary>
[TestClass]
public class StepStopTests
{
    /// <summary>
    ///  A waiting or stopped status names the stop; a running one takes the caller's.
    /// </summary>
    [TestMethod]
    public void StopForFollowsTheStatus()
    {
        StepStop running = ProcessorExecutionResult.StopFor(ProcessorExecutionStatus.Running, StepStop.BudgetExhausted);
        StepStop waiting = ProcessorExecutionResult.StopFor(ProcessorExecutionStatus.Waiting, StepStop.InstructionRetired);
        StepStop stopped = ProcessorExecutionResult.StopFor(ProcessorExecutionStatus.Stopped, StepStop.InstructionRetired);
        running.Should().Be(StepStop.BudgetExhausted);
        waiting.Should().Be(StepStop.Waiting);
        stopped.Should().Be(StepStop.Stopped);
    }

    /// <summary>
    ///  A sequence that was ever a reset or an interrupt's response ends as one; otherwise an instruction retired.
    /// </summary>
    [TestMethod]
    public void SequenceStopNamesTheSequence()
    {
        ProcessorExecutionResult.SequenceStop(tookInterrupt: false, reset: false).Should().Be(StepStop.InstructionRetired);
        ProcessorExecutionResult.SequenceStop(tookInterrupt: true, reset: false).Should().Be(StepStop.InterruptEntered);
        ProcessorExecutionResult.SequenceStop(tookInterrupt: false, reset: true).Should().Be(StepStop.ResetCompleted);
    }

    /// <summary>
    ///  The 6809's reset sequence is a step of its own, ending at the vector's first instruction; an IRQ's response
    ///  is another.
    /// </summary>
    [TestMethod]
    public void M6809ResetAndInterruptAreStepsOfTheirOwn()
    {
        byte[] memory = new byte[0x10000];
        memory[0xFFFE] = 0x02;
        memory[0xFFFF] = 0x00;
        memory[0xFFF8] = 0x30;
        memory[0xFFF9] = 0x00;
        memory[0x0200] = 0x12; // NOP
        M6809Processor<RamBus> cpu = new(new RamBus(memory));

        cpu.Reset();
        cpu.IsResetting.Should().BeTrue();
        cpu.StepInstruction().Should().Be(new ProcessorExecutionResult
        {
            Stop = StepStop.ResetCompleted,
            Cycles = 7
        });

        cpu.IsResetting.Should().BeFalse();
        cpu.Registers.PC.Should().Be(0x0200);

        cpu.Registers = new() { PC = 0x0200, S = 0x1000 };
        cpu.Signals = M6809Signals.InterruptRequest;
        cpu.StepInstruction().Stop.Should().Be(StepStop.InterruptEntered);
        cpu.Registers.PC.Should().Be(0x3000);
    }

    /// <summary>
    ///  The 6809's HALT line holds it between instructions without making it wait: it stays running, and
    ///  <c>IsWaiting</c> is for <c>SYNC</c> and <c>CWAI</c>.
    /// </summary>
    [TestMethod]
    public void M6809HaltLineHoldsWithoutWaiting()
    {
        byte[] memory = new byte[0x10000];
        M6809Processor<RamBus> cpu = new(new RamBus(memory));
        cpu.Reset();
        cpu.StepInstruction().Stop.Should().Be(StepStop.ResetCompleted);
        cpu.Signals = M6809Signals.Halt;
        cpu.StepCycle();
        while (!cpu.IsInstructionBoundary) { cpu.StepCycle(); }
        cpu.StepCycle();

        cpu.IsHeld.Should().BeTrue();
        cpu.IsWaiting.Should().BeFalse();
        cpu.Status.Should().Be(ProcessorExecutionStatus.Running);
    }

    /// <summary>
    ///  The 6502's step runs on through its reset sequence to the vector's first instruction, and names that.
    /// </summary>
    [TestMethod]
    public void Mos6502StepRunsThroughResetToAnInstruction()
    {
        RecordingBus<ushort, byte> bus = new();
        bus.Memory[0xFFFC] = 0x00;
        bus.Memory[0xFFFD] = 0x30;
        bus.Memory[0x3000] = 0xEA; // NOP
        Processor<RecordingBus<ushort, byte>> cpu = new(bus);

        cpu.Reset();
        cpu.IsResetting.Should().BeTrue();
        cpu.StepInstruction().Should().Be(new ProcessorExecutionResult
        {
            Stop = StepStop.InstructionRetired,
            Cycles = 9
        });

        cpu.IsResetting.Should().BeFalse();
        cpu.Registers.ProgramCounter.Should().Be(0x3001);
        cpu.IsWaiting.Should().BeFalse();
        cpu.IsJammed.Should().BeFalse();
    }
}
