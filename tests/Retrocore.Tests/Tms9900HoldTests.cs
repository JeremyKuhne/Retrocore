// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;

namespace Retrocore.Tests;

/// <summary>
///  HOLD (TMS 9900 Microprocessor Data Manual §2.9.2): the processor releases the bus between steps and does nothing
///  else until HOLD goes away, then carries on where it stopped.
/// </summary>
[TestClass]
public class Tms9900HoldTests
{
    /// <summary>
    ///  While HOLD is active each step is one clock with no bus cycle, HOLDA is set and the status is waiting; once
    ///  HOLD is released, the next step runs the next instruction and clears HOLDA.
    /// </summary>
    [TestMethod]
    public void HoldStopsTheProcessorUntilReleased()
    {
        // INC R1; INC R1.
        Tms9900TestCore core = new(0x0581, 0x0581);
        Tms9900Processor<Tms9900TestBus> processor = core.Processor;
        processor.Hold = true;
        processor.IsHoldAcknowledged.Should().BeFalse("HOLDA follows at the next step");

        for (int i = 0; i < 3; i++)
        {
            processor.Step().Should().Be(StepStop.Waiting);
        }

        processor.IsHoldAcknowledged.Should().BeTrue();
        processor.Status.Should().Be(ProcessorExecutionStatus.Waiting);
        processor.Clocks.Should().Be(3UL);
        core.Bus.Cycles.Should().BeEmpty();
        processor.Registers.ProgramCounter.Should().Be(Tms9900TestCore.Program);

        processor.Hold = false;
        processor.Step().Should().Be(StepStop.InstructionRetired);
        processor.IsHoldAcknowledged.Should().BeFalse();
        processor.Status.Should().Be(ProcessorExecutionStatus.Running);
        core[1].Should().Be((ushort)1);
        processor.Clocks.Should().Be(3UL + 10UL);
    }

    /// <summary>
    ///  A RESET or LOAD that arrives during the hold state waits for it to end, as both start with memory cycles.
    /// </summary>
    [TestMethod]
    public void ResetAndLoadWaitForTheHold()
    {
        Tms9900TestCore core = new(0x0581);
        Tms9900Processor<Tms9900TestBus> processor = core.Processor;
        processor.Hold = true;
        processor.Reset();
        processor.Step().Should().Be(StepStop.Waiting);
        core.Bus.Cycles.Should().BeEmpty();

        processor.Hold = false;
        processor.Step().Should().Be(StepStop.ResetCompleted);

        processor.Hold = true;
        processor.Load();
        processor.Step().Should().Be(StepStop.Waiting);
        processor.IsLoadPending.Should().BeTrue();

        processor.Hold = false;
        processor.Step().Should().Be(StepStop.InterruptEntered);
    }

    /// <summary>
    ///  A hold during the idle state leaves the processor idle when it ends.
    /// </summary>
    [TestMethod]
    public void IdleResumesAfterTheHold()
    {
        // IDLE.
        Tms9900TestCore core = new(0x0340);
        Tms9900Processor<Tms9900TestBus> processor = core.Processor;
        processor.Step().Should().Be(StepStop.Waiting);
        processor.IsIdle.Should().BeTrue();

        processor.Hold = true;
        processor.Step().Should().Be(StepStop.Waiting);
        processor.IsHoldAcknowledged.Should().BeTrue();

        processor.Hold = false;
        processor.Step().Should().Be(StepStop.Waiting);
        processor.IsHoldAcknowledged.Should().BeFalse();
        processor.IsIdle.Should().BeTrue();
    }
}
