// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Altair;

namespace Retrocore.Tests;

/// <summary>
///  The 8080's and 8085's call tracking, and their registers and flags in <c>Keeps:</c> contracts.
/// </summary>
[TestClass]
public class I8080CallStackTests
{
    private static readonly DebugRegisters s_registers = new(I8080Isa.Description);

    /// <summary>
    ///  CALL, a conditional call and RST push frames; PUSH does not; RET pops them.
    /// </summary>
    [TestMethod]
    public void CallsAndRestartsPushFramesThatReturnsPop()
    {
        DebugTestMemory memory = new();
        I8080CallStack stack = new(memory, is8085: false);

        // $1000: CALL $1100.
        memory.Set(0x1000, 0xCD, 0x00, 0x11);
        Step(stack, memory, Frame(0x1000, 0x8000), Frame(0x1100, 0x7FFE), push: 0x1003);
        stack.Depth().Should().Be(1);
        stack.ReturnTarget().Should().Be(((uint)0x1003, 0x8000));

        // $1100: PUSH B, then CNZ $1200 taken, then RST 1.
        memory.Set(0x1100, 0xC5, 0xC4, 0x00, 0x12);
        Step(stack, memory, Frame(0x1100, 0x7FFE), Frame(0x1101, 0x7FFC), push: 0x1234);
        stack.Depth().Should().Be(1, "PUSH is not a call");
        Step(stack, memory, Frame(0x1101, 0x7FFC), Frame(0x1200, 0x7FFA), push: 0x1104);
        memory.Set(0x1200, 0xCF);
        Step(stack, memory, Frame(0x1200, 0x7FFA), Frame(0x0008, 0x7FF8), push: 0x1201);
        stack.Frames(Frame(0x0008, 0x7FF8)).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x0008, (ushort)0x1200, (ushort)0x1101, (ushort)0x1000);

        // RET from the restart.
        memory.Set(0x0008, 0xC9);
        Step(stack, memory, Frame(0x0008, 0x7FF8), Frame(0x1201, 0x7FFA), push: null);
        stack.Depth().Should().Be(2);
    }

    /// <summary>
    ///  The 8080's undocumented $DD is a CALL; on the 8085 it is JNK and $CB is RSTV, a one-byte call.
    /// </summary>
    [TestMethod]
    public void UndocumentedCallsDependOnTheCpu()
    {
        I8080CallStack.CallLength(0xDD, is8085: false).Should().Be(3);
        I8080CallStack.CallLength(0xDD, is8085: true).Should().Be(0);
        I8080CallStack.CallLength(0xCB, is8085: false).Should().Be(0, "on the 8080 $CB is a JMP");
        I8080CallStack.CallLength(0xCB, is8085: true).Should().Be(1);

        DebugTestMemory memory = new();
        I8080CallStack stack = new(memory, is8085: true);
        memory.Set(0x1000, 0xCB);
        Step(stack, memory, Frame(0x1000, 0x8000), Frame(0x0040, 0x7FFE), push: 0x1001);
        stack.Depth().Should().Be(1, "RSTV calls $40");
    }

    /// <summary>
    ///  An interrupt pushes the address of the instruction it comes before, whose opcode did not run and is not judged;
    ///  LXI SP that runs ends no call, as a load cannot tell a new stack from a moved one.
    /// </summary>
    [TestMethod]
    public void InterruptsPushFramesThatLoadingStackPointerKeeps()
    {
        DebugTestMemory memory = new();
        I8080CallStack stack = new(memory, is8085: false);

        // The interrupt comes before an LXI SP and a PUSH, neither of which ran.
        memory.Set(0x1000, 0x31, 0x00, 0x60);
        Step(stack, memory, Frame(0x1000, 0x8000), Frame(0x0038, 0x7FFE), push: 0x1000, interrupt: true);
        stack.Depth().Should().Be(1, "the interrupt, not a stack switch");
        memory.Set(0x0038, 0xC5);
        Step(stack, memory, Frame(0x0038, 0x7FFE), Frame(0x0038, 0x7FFC), push: 0x0038, interrupt: true);
        stack.Depth().Should().Be(2, "a nested interrupt before a PUSH");

        // Without the interrupt flag, the same stack change at a PUSH is the PUSH.
        Step(stack, memory, Frame(0x0038, 0x7FFC), Frame(0x0039, 0x7FFA), push: 0x0038);
        stack.Depth().Should().Be(2);
        stack.Reset();
        memory.Set(0x1000, 0x00);
        Step(stack, memory, Frame(0x1000, 0x8000), Frame(0x0038, 0x7FFE), push: 0x1000, interrupt: true);
        stack.Depth().Should().Be(1);

        memory.Set(0x0038, 0x31, 0x00, 0x60);
        Step(stack, memory, Frame(0x0038, 0x7FFE), Frame(0x003B, 0x6000), push: null);
        stack.Depth().Should().Be(1);
        stack.IsSuspended(1).Should().BeFalse("SP below the frame still holds it");

        memory.Set(0x003B, 0x31, 0x00, 0x90);
        Step(stack, memory, Frame(0x003B, 0x6000), Frame(0x003E, 0x9000), push: null);
        stack.IsSuspended(1).Should().BeTrue("SP above the frame has moved away from it");
    }

    /// <summary>
    ///  Contracts name the 8080's registers and pairs, and its flags by the shared words.
    /// </summary>
    [TestMethod]
    public void ContractsCheckRegistersAndFlags()
    {
        s_registers.Knows("carry").Should().BeTrue();
        s_registers.Knows("parity").Should().BeTrue();
        s_registers.Knows("half-carry").Should().BeTrue();
        s_registers.Knows("PSW").Should().BeTrue();
        s_registers.Knows("C").Should().BeTrue("C is the register");

        DebugContract contract = new("ROUTINE", ["HL", "C", "carry"], [], Changes: null);
        DebugContracts contracts = new(address => address == 0x1100 ? contract : null, checkChanges: false, s_registers, ["A", "B"]);
        DebugTestMemory memory = new();
        DebugFrame entry = Frame(0x1000, 0x8000);
        entry[s_registers.IndexOf("HL")] = 0x4000;
        entry[s_registers.IndexOf("C")] = 0x05;
        entry[s_registers.IndexOf("F")] = 0x03;
        contracts.Observe(entry, (0x1100, 3), memory.Peek).Should().BeEmpty();

        DebugFrame exit = Frame(0x1003, 0x8000);
        exit[s_registers.IndexOf("HL")] = 0x4000;
        exit[s_registers.IndexOf("C")] = 0x05;
        exit[s_registers.IndexOf("F")] = 0x02;
        IReadOnlyList<string> broken = contracts.Observe(exit, call: null, memory.Peek);
        broken.Should().ContainSingle().Which.Should().Contain("carry changed");
    }

    /// <summary>
    ///  A device-supplied CALL fetches its address at PC and is the interrupt's frame; a supplied PUSH of that same PC
    ///  is not a frame.
    /// </summary>
    [TestMethod]
    public void DeviceSuppliedCallAndPushUseTheirExecutedReturnAddress()
    {
        AltairMachine machine = new(new AltairConfiguration());
        using AltairDebugTarget target = new(machine);
        target.Load(0x8000, [0x31, 0x00, 0x90, 0x01, 0x0C, 0x80, 0xFB, 0x00, 0x10, 0x80, 0xFB, 0x00, 0x00]);
        target.Load(0x8010, [0xC9]);
        target.ProgramCounter = 0x8000;

        for (int step = 0; step < 4; step++) { Advance(machine, target); }
        target.ProgramCounter.Should().Be(0x8008);
        machine.Processor.InterruptData = 0xCD;
        Advance(machine, target, interrupt: true);
        target.ProgramCounter.Should().Be(0x8010);
        target.CallStack.Depth().Should().Be(1);
        target.CallStack.ReturnTarget().Should().Be(((uint)0x800A, 0x9000));

        for (int step = 0; step < 3; step++) { Advance(machine, target); }
        target.ProgramCounter.Should().Be(0x800C);
        target.CallStack.Depth().Should().Be(0);
        machine.Processor.InterruptData = 0xC5;
        Advance(machine, target, interrupt: true);
        machine.Processor.Registers.SP.Should().Be(0x8FFE);
        target.CallStack.Depth().Should().Be(0);
    }

    // Runs to the next instruction boundary, with INTR asserted to take an interrupt.
    private static void Advance(AltairMachine machine, AltairDebugTarget target, bool interrupt = false)
    {
        for (int cycle = 0; cycle < 64; cycle++)
        {
            if (interrupt) { machine.Processor.Signals |= I8080Signals.InterruptRequest; }
            target.StepCycle();
            if (target.IsInstructionBoundary) { return; }
        }

        throw new AssertFailedException("No instruction boundary.");
    }

    /// <summary>
    ///  <see cref="IDebugCallStack.InInterrupt"/> counts an interrupt's response, not a CALL or a program's RST: it
    ///  stays true through a call the handler makes, is false while LXI SP has moved SP above the frame, and ends with
    ///  the RET that pops it.
    /// </summary>
    [TestMethod]
    public void InInterruptCountsResponsesNotCallsOrRestarts()
    {
        DebugTestMemory memory = new();
        I8080CallStack stack = new(memory, is8085: false);

        // $1000: CALL $1100, then RST 1 there: calls, not interrupts.
        memory.Set(0x1000, 0xCD, 0x00, 0x11);
        Step(stack, memory, Frame(0x1000, 0x8000), Frame(0x1100, 0x7FFE), push: 0x1003);
        memory.Set(0x1100, 0xCF);
        Step(stack, memory, Frame(0x1100, 0x7FFE), Frame(0x0008, 0x7FFC), push: 0x1101);
        stack.Depth().Should().Be(2);
        stack.InInterrupt().Should().BeFalse("RST from the program is a call");

        // An interrupt before the routine's RET: the handler at $0038.
        memory.Set(0x0008, 0xC9);
        Step(stack, memory, Frame(0x0008, 0x7FFC), Frame(0x0038, 0x7FFA), push: 0x0008, interrupt: true);
        stack.InInterrupt().Should().BeTrue();

        // The handler calls a routine: still in the interrupt.
        memory.Set(0x0038, 0xCD, 0x00, 0x02);
        Step(stack, memory, Frame(0x0038, 0x7FFA), Frame(0x0200, 0x7FF8), push: 0x003B);
        stack.Depth().Should().Be(4, "the handler's call is a frame of its own");
        stack.InInterrupt().Should().BeTrue("a call within the handler");
        memory.Set(0x0200, 0xC9);
        Step(stack, memory, Frame(0x0200, 0x7FF8), Frame(0x003B, 0x7FFA), push: null);

        // LXI SP,$9000 moves above the frame, suspending it; SPHL back makes it active again.
        memory.Set(0x003B, 0x31, 0x00, 0x90, 0xF9, 0xC9);
        Step(stack, memory, Frame(0x003B, 0x7FFA), Frame(0x003E, 0x9000), push: null);
        stack.InInterrupt().Should().BeFalse("its frame is suspended");
        Step(stack, memory, Frame(0x003E, 0x9000), Frame(0x003F, 0x7FFA), push: null);
        stack.InInterrupt().Should().BeTrue();

        // RET pops it, back to the RST's routine.
        Step(stack, memory, Frame(0x003F, 0x7FFA), Frame(0x0008, 0x7FFC), push: null);
        stack.InInterrupt().Should().BeFalse();
        stack.Depth().Should().Be(2);
    }

    private static DebugFrame Frame(ushort pc, int sp) => new() { ProgramCounter = pc, StackPointer = sp };

    // One instruction: what it pushes lands at the new stack pointer.
    private static void Step(I8080CallStack stack, DebugTestMemory memory, DebugFrame before, DebugFrame after, ushort? push, bool interrupt = false)
    {
        if (push is { } value) { memory.Set((ushort)after.StackPointer, (byte)value, (byte)(value >> 8)); }
        stack.Complete(before, after, interrupt);
    }
}
