// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The debugger's 68000 stepper on a 68000 over plain memory: it follows the calls the CPU makes and returns from,
///  across the user and supervisor stacks, above 64K.
/// </summary>
[TestClass]
public class M68000StepperTests
{
    private const uint Start = 0xFE_0000;
    private const uint Subroutine = 0xFE_0100;
    private const uint Handler = 0xFE_0200;

    /// <summary>
    ///  A user-mode <c>JSR</c> pushes a call, the <c>TRAP</c> within it a call on the supervisor stack, and
    ///  <c>RTE</c> and <c>RTS</c> pop them in turn.
    /// </summary>
    [TestMethod]
    public void FollowsCallsAndTrapsAcrossTheStacks()
    {
        M68000TestBus bus = new();
        bus.Load(0x84, 0x00FE, 0x0200);
        bus.Load(Start, 0x027C, 0xDFFF, 0x4EB9, 0x00FE, 0x0100, 0x60FE);
        bus.Load(Subroutine, 0x4E41, 0x4E75);
        bus.Load(Handler, 0x4E73);
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new()
            {
                ProgramCounter = Start,
                SupervisorStackPointer = 0x06_0000,
                UserStackPointer = 0x07_F000,
                StatusRegister = 0x2700
            }
        };

        M68000Stepper<M68000TestCore> stepper = new(new M68000TestCore(processor, bus), (address, _) => bus.Memory[address]);
        RunTo(ref stepper, processor, Subroutine);
        stepper.CallStack.ReturnTarget().Should().Be((Start + 10, 0x07_F000));

        RunTo(ref stepper, processor, Handler);
        stepper.CallStack.Depth().Should().Be(2);
        stepper.CallStack.ReturnTarget().Should().Be((Subroutine + 2, 0x07_EFFC));
        stepper.CallStack.InInterrupt().Should().BeFalse("TRAP calls the system");

        RunTo(ref stepper, processor, Subroutine + 2);
        stepper.CallStack.Depth().Should().Be(1);

        RunTo(ref stepper, processor, Start + 10);
        stepper.CallStack.Depth().Should().Be(0);
        stepper.CycleCount.Should().Be(processor.Clocks);
    }

    /// <summary>
    ///  A run follows no calls and forgets those in progress.
    /// </summary>
    [TestMethod]
    public void RunForgetsTheCalls()
    {
        M68000TestBus bus = new();
        bus.Load(Start, 0x4EB9, 0x00FE, 0x0100, 0x60FE);
        bus.Load(Subroutine, 0x60FE);
        M68000Processor<M68000TestBus> processor = new(bus)
        {
            Registers = new() { ProgramCounter = Start, SupervisorStackPointer = 0x06_0000, StatusRegister = 0x2700 }
        };

        M68000Stepper<M68000TestCore> stepper = new(new M68000TestCore(processor, bus), (address, _) => bus.Memory[address]);
        RunTo(ref stepper, processor, Subroutine);
        stepper.CallStack.Depth().Should().Be(1);
        stepper.Run(8);
        stepper.CallStack.Depth().Should().Be(0);
    }

    // Steps until the 68000 is between instructions at an address, each step that starts an instruction reading it.
    private static void RunTo(ref M68000Stepper<M68000TestCore> stepper, M68000Processor<M68000TestBus> processor, uint address)
    {
        for (int step = 0; step < 1000; step++)
        {
            stepper.Step();
            if (stepper.IsInstructionBoundary && processor.Registers.ProgramCounter == address) { return; }
        }

        throw new AssertFailedException($"The 68000 didn't reach ${address:X6}.");
    }
}
