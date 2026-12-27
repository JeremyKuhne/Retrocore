// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;

namespace Retrocore.Tests;

/// <summary>
///  The TMS 9900's RESET, LOAD, interrupts and idle state against the <i>TMS 9900 Microprocessor Data Manual</i>
///  (May 1976): §2.2, §2.6, §2.7, Table 1, Table 2 and the flow chart, Figure 8.
/// </summary>
[TestClass]
public class Tms9900InterruptTests
{
    private const ushort Handler = 0x2000;
    private const ushort HandlerWorkspace = 0x8380;

    /// <summary>
    ///  RESET takes WP and PC from >0000 and >0002, stores the previous WP, PC and ST in the new R13-R15 and clears
    ///  the status register.
    /// </summary>
    [TestMethod]
    public void ResetTakesTheLevelZeroVector()
    {
        Tms9900TestCore core = new();
        core.Bus.Load(0x0000, HandlerWorkspace, Handler);
        core.Status = 0xC00F;
        core.Processor.Reset();

        core.Processor.Step().Should().Be(StepStop.ResetCompleted);

        Tms9900Registers expected = new() { ProgramCounter = Handler, WorkspacePointer = HandlerWorkspace };
        core.Processor.Registers.Should().Be(expected);
        core.Bus.Word(HandlerWorkspace + 26).Should().Be(Tms9900TestCore.Workspace);
        core.Bus.Word(HandlerWorkspace + 28).Should().Be(Tms9900TestCore.Program);
        core.Bus.Word(HandlerWorkspace + 30).Should().Be(0xC00F);
    }

    /// <summary>
    ///  A new processor runs the RESET sequence first, as at power-up.
    /// </summary>
    [TestMethod]
    public void NewProcessorResetsFirst()
    {
        Tms9900TestBus bus = new();
        bus.Load(0x0000, HandlerWorkspace, Handler);
        Tms9900Processor<Tms9900TestBus> processor = new(bus);

        processor.Step().Should().Be(StepStop.ResetCompleted);
        processor.Registers.ProgramCounter.Should().Be(Handler);
    }

    /// <summary>
    ///  LOAD pending when RESET ends is taken right after the RESET sequence, with the vector at >FFFC.
    /// </summary>
    [TestMethod]
    public void LoadFollowsReset()
    {
        Tms9900TestCore core = new();
        core.Bus.Load(0x0000, HandlerWorkspace, Handler);
        core.Bus.Load(0xFFFC, 0x8340, 0x3000);
        core.Processor.Reset();
        core.Processor.Load();

        core.Processor.Step().Should().Be(StepStop.ResetCompleted);
        core.Processor.Step().Should().Be(StepStop.InterruptEntered);

        Tms9900Registers expected = new() { ProgramCounter = 0x3000, WorkspacePointer = 0x8340 };
        core.Processor.Registers.Should().Be(expected);
        core.Bus.Word(0x8340 + 28).Should().Be(Handler);
        core.Processor.IsLoadPending.Should().BeFalse();
    }

    /// <summary>
    ///  An interrupt at or above the mask's priority is taken before the next instruction: the level's vector, the
    ///  previous context in R13-R15, and the mask lowered to one less than the level.
    /// </summary>
    [TestMethod]
    public void InterruptTakesItsVectorAndLowersTheMask()
    {
        Tms9900TestCore core = new(0x1000);
        core.Bus.Load(0x000C, HandlerWorkspace, Handler);
        core.Status = 0x8005;
        core.Processor.InterruptLevel = 3;

        core.Processor.Step().Should().Be(StepStop.InterruptEntered);

        Tms9900Registers expected = new() { ProgramCounter = Handler, WorkspacePointer = HandlerWorkspace };
        expected.Status = 0x8002;
        core.Processor.Registers.Should().Be(expected);
        core.Bus.Word(HandlerWorkspace + 30).Should().Be(0x8005);
    }

    /// <summary>
    ///  An interrupt of lower priority than the mask (a higher level) waits; level 0 lowers the mask to 0.
    /// </summary>
    [TestMethod]
    public void InterruptBelowTheMaskWaits()
    {
        Tms9900TestCore core = new(0x1000);
        core.Bus.Load(0x0000, HandlerWorkspace, Handler);
        core.Status = 0x0002;
        core.Processor.InterruptLevel = 3;

        core.Processor.Step().Should().Be(StepStop.InstructionRetired);

        core.Processor.InterruptLevel = 0;
        core.Processor.Step().Should().Be(StepStop.InterruptEntered);
        core.Processor.Registers.Status.Should().Be(0);
    }

    /// <summary>
    ///  After an interrupt's context switch the handler's first instruction runs before the next interrupt is
    ///  tested, and after BLWP and XOP interrupts are not tested.
    /// </summary>
    [TestMethod]
    public void InterruptsWaitAfterContextSwitches()
    {
        Tms9900TestCore core = new(0x0420, 0x3000);
        core.Bus.Load(0x3000, HandlerWorkspace, Handler);
        core.Bus.Load(0x0004, 0x83C0, 0x4000);
        core.Bus.Load(Handler, 0x1000, 0x1000);
        core.Status = 0x000F;

        core.Processor.Step().Should().Be(StepStop.InstructionRetired);
        core.Processor.InterruptLevel = 1;
        core.Processor.Step().Should().Be(StepStop.InstructionRetired, "BLWP is not followed by an interrupt");
        core.Processor.Registers.ProgramCounter.Should().Be(Handler + 2);

        core.Processor.Step().Should().Be(StepStop.InterruptEntered);
        core.Processor.Registers.Status.Should().Be(0);
        core.Processor.Registers = core.Processor.Registers with { Status = 0x000F };
        core.Processor.Step().Should().Be(StepStop.InstructionRetired, "the handler's first instruction runs first");
        core.Processor.Step().Should().Be(StepStop.InterruptEntered);
    }

    /// <summary>
    ///  LOAD is taken ahead of an interrupt, with the mask cleared.
    /// </summary>
    [TestMethod]
    public void LoadIsTakenAheadOfInterrupts()
    {
        Tms9900TestCore core = new(0x1000);
        core.Bus.Load(0x0004, HandlerWorkspace, Handler);
        core.Bus.Load(0xFFFC, 0x8340, 0x5000);
        core.Status = 0x000F;
        core.Processor.InterruptLevel = 1;
        core.Processor.Load();

        core.Processor.Step().Should().Be(StepStop.InterruptEntered);

        Tms9900Registers expected = new() { ProgramCounter = 0x5000, WorkspacePointer = 0x8340 };
        core.Processor.Registers.Should().Be(expected);
    }

    /// <summary>
    ///  LOAD is tested after BLWP, which interrupts are not.
    /// </summary>
    [TestMethod]
    public void LoadIsTakenAfterBranchAndLoadWorkspace()
    {
        Tms9900TestCore core = new(0x0420, 0x3000);
        core.Bus.Load(0x3000, HandlerWorkspace, Handler);
        core.Bus.Load(0xFFFC, 0x8340, 0x5000);

        core.Processor.Step().Should().Be(StepStop.InstructionRetired);
        core.Processor.Load();

        core.Processor.Step().Should().Be(StepStop.InterruptEntered);
        core.Processor.Registers.ProgramCounter.Should().Be(0x5000);
        core.Bus.Word(0x8340 + 28).Should().Be(Handler);
    }

    /// <summary>
    ///  IDLE waits, pulsing its code each pass, until an enabled interrupt or LOAD; the interrupt returns to the
    ///  instruction after IDLE.
    /// </summary>
    [TestMethod]
    public void IdleWaitsForAnInterrupt()
    {
        Tms9900TestCore core = new(0x0340);
        core.Bus.Load(0x0008, HandlerWorkspace, Handler);
        core.Status = 0x0001;
        core.Processor.InterruptLevel = 2;

        core.Processor.Step().Should().Be(StepStop.Waiting);
        core.Processor.IsIdle.Should().BeTrue();
        core.Processor.Status.Should().Be(ProcessorExecutionStatus.Waiting);

        ulong start = core.Processor.Clocks;
        ulong pulse = 0;
        core.Bus.Observe = _ => pulse = core.Processor.Clocks - start;
        core.Step().Should().Be((Tms9900Processor<Tms9900TestBus>.IdleClocks, 0));
        core.Bus.Externals.Should().Equal(Tms9900ExternalInstruction.Idle);
        pulse.Should().Be(1, "CRUCLK is in a cycle's second clock");

        core.Processor.Registers = core.Processor.Registers;
        core.Processor.IsIdle.Should().BeFalse("setting the registers ends the idle state");
    }

    /// <summary>
    ///  An interrupt the mask enables ends the idle state.
    /// </summary>
    [TestMethod]
    public void InterruptEndsIdle()
    {
        Tms9900TestCore core = new(0x0340);
        core.Bus.Load(0x0008, HandlerWorkspace, Handler);
        core.Status = 0x0002;

        core.Processor.Step();
        core.Processor.Step().Should().Be(StepStop.Waiting);

        core.Processor.InterruptLevel = 2;
        core.Processor.Step().Should().Be(StepStop.InterruptEntered);
        core.Processor.IsIdle.Should().BeFalse();
        core.Bus.Word(HandlerWorkspace + 28).Should().Be(Tms9900TestCore.Program + 2);
    }

    /// <summary>
    ///  LOAD ends the idle state.
    /// </summary>
    [TestMethod]
    public void LoadEndsIdle()
    {
        Tms9900TestCore core = new(0x0340);
        core.Bus.Load(0xFFFC, 0x8340, 0x5000);

        core.Processor.Step();
        core.Processor.Load();

        core.Processor.Step().Should().Be(StepStop.InterruptEntered);
        core.Processor.IsIdle.Should().BeFalse();
        core.Processor.Registers.ProgramCounter.Should().Be(0x5000);
    }

    /// <summary>
    ///  Run steps until the budget is spent, including the idle state's passes, and then reports the wait.
    /// </summary>
    [TestMethod]
    public void RunSpendsTheBudget()
    {
        Tms9900TestCore core = new(0x0340);

        ProcessorExecutionResult result = core.Processor.Run(100);

        result.Stop.Should().Be(StepStop.Waiting);
        result.Cycles.Should().BeGreaterThanOrEqualTo(100);
        core.Processor.Clocks.Should().Be(result.Cycles);
    }

    /// <summary>
    ///  Run ends a running processor's budget as exhausted.
    /// </summary>
    [TestMethod]
    public void RunEndsRunningWithTheBudgetExhausted()
    {
        Tms9900TestCore core = new(0x10FF);

        ProcessorExecutionResult result = core.Processor.Run(100);

        result.Stop.Should().Be(StepStop.BudgetExhausted);
        result.Cycles.Should().Be(100);
    }

    /// <summary>
    ///  Interrupt levels are 0 to 15.
    /// </summary>
    [TestMethod]
    public void InterruptLevelIsChecked()
    {
        Tms9900TestCore core = new();

        Action set = () => core.Processor.InterruptLevel = 16;

        set.Should().Throw<ArgumentOutOfRangeException>();
    }
}
