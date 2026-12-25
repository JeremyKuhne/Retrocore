// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The debugger's 8088 stepping and call stack, on an 8088 that runs the programs.
/// </summary>
[TestClass]
public class I8086StepperTests
{
    private const ushort Code = 0x1000;
    private const ushort Other = 0x3000;
    private const ushort Stack = 0x2000;
    private const int Top = 0x0100;

    private readonly I8086TestBus _bus = new() { InterruptType = 8 };

    /// <summary>
    ///  Every kind of call pushes a frame that returns after it, and its return pops it.
    /// </summary>
    /// <param name="call">The call.</param>
    /// <param name="back">The return, at the offset where the call goes.</param>
    /// <param name="segment">The segment it goes to.</param>
    [TestMethod]
    [DataRow(new byte[] { 0xE8, 0xFD, 0x01 }, (byte)0xC3, Code)]
    [DataRow(new byte[] { 0xFF, 0xD3 }, (byte)0xC3, Code)]
    [DataRow(new byte[] { 0xFF, 0x16, 0x00, 0x04 }, (byte)0xC3, Code)]
    [DataRow(new byte[] { 0x9A, 0x00, 0x02, 0x00, 0x30 }, (byte)0xCB, Other)]
    [DataRow(new byte[] { 0x2E, 0xFF, 0x1E, 0x00, 0x04 }, (byte)0xCB, Other)]
    [DataRow(new byte[] { 0xCD, 0x21 }, (byte)0xCF, Other)]
    public void CallsPushAFrameThatAReturnPops(byte[] call, byte back, ushort segment)
    {
        // The routine is at offset $200, and a pointer to it at $400 and in the vector of INT $21.
        Put(Code, 0, call);
        Put(segment, 0x200, 0x50, 0x58, back);
        Put(Code, 0x400, 0x00, 0x02, 0x00, 0x30);
        Put(0, 0x84, 0x00, 0x02, 0x00, 0x30);
        I8086StepperRig rig = Start();
        uint next = Address(Code, (ushort)call.Length);
        bool isIndirect = call.Contains((byte)0xFF);
        uint target = Address(segment, 0x200);
        I8086CallStack.CallAt(rig, Code, Address(Code, 0))
            .Should().Be((isIndirect ? 0u : target, call.Length));

        rig.Instruction();
        rig.Address.Should().Be(target);
        rig.Calls.Depth().Should().Be(1);
        rig.Calls.ReturnTarget().Should().Be((next, Top));
        rig.Calls.InInterrupt().Should().BeFalse();

        rig.Instruction();
        rig.Instruction();
        rig.Calls.Depth().Should().Be(1);
        rig.Instruction();
        rig.Address.Should().Be(next);
        rig.Calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  An interrupt from outside returns to the instruction that it came before, and a division by zero to the next
    ///  one; both count as interrupts.
    /// </summary>
    [TestMethod]
    public void InterruptsAreTold()
    {
        // STI, NOP, NOP, NOP, then DIV AH with AX zero.
        Put(Code, 0, 0xFB, 0x90, 0x90, 0x90, 0xF6, 0xF4, 0x90);
        Put(0, 0, 0x00, 0x02, 0x00, 0x30);
        Put(0, 0x20, 0x00, 0x03, 0x00, 0x30);
        Put(Other, 0x200, 0xCF);
        Put(Other, 0x300, 0xCF);
        I8086StepperRig rig = Start();
        rig.Instruction();
        rig.Processor.Signals = I8086Signals.InterruptRequest;
        while (rig.Calls.Depth() == 0) { rig.Instruction(); }
        rig.Processor.Signals = I8086Signals.None;
        rig.Address.Should().Be(Address(Other, 0x300));
        rig.Calls.InInterrupt().Should().BeTrue();
        uint interrupted = rig.Calls.ReturnTarget()?.Address ?? 0;
        interrupted.Should().BeInRange(Address(Code, 1), Address(Code, 3));
        rig.Instruction();
        rig.Address.Should().Be(interrupted);
        rig.Calls.Depth().Should().Be(0);

        while (rig.Calls.Depth() == 0) { rig.Instruction(); }
        rig.Address.Should().Be(Address(Other, 0x200));
        rig.Calls.InInterrupt().Should().BeTrue();
        rig.Calls.ReturnTarget().Should().Be((Address(Code, 6), Top));
        rig.Instruction();
        rig.Calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A routine that goes to a stack of its own suspends the frames on the first, which are back when it is.
    /// </summary>
    [TestMethod]
    public void AnotherStackSuspendsTheFirst()
    {
        // CALL $0010; there MOV CX,SS, MOV DX,SP, MOV SS,BX, MOV SP,$80, CALL $0040, MOV SS,CX, MOV SP,DX, RET.
        Put(Code, 0, 0xE8, 0x0D, 0x00);
        Put(Code, 0x10, 0x8C, 0xD1, 0x8B, 0xD4, 0x8E, 0xD3, 0xBC, 0x80, 0x00, 0xE8, 0x24, 0x00, 0x8E, 0xD1, 0x8B, 0xE2, 0xC3);
        Put(Code, 0x40, 0xC3);
        I8086StepperRig rig = Start();
        for (int count = 0; count < 6; count++) { rig.Instruction(); }
        rig.Address.Should().Be(Address(Code, 0x40));
        rig.Calls.Depth().Should().Be(2);
        rig.Calls.IsSuspended(1).Should().BeFalse();
        rig.Calls.IsSuspended(2).Should().BeTrue();

        for (int count = 0; count < 3; count++) { rig.Instruction(); }
        rig.Address.Should().Be(Address(Code, 0x20));
        rig.Calls.Depth().Should().Be(1);
        rig.Calls.IsSuspended(1).Should().BeFalse();
        rig.Instruction();
        rig.Calls.Depth().Should().Be(0);
        rig.Address.Should().Be(Address(Code, 3));
    }

    /// <summary>
    ///  The instruction at a new address has one boundary before it, and its first step starts it. HLT ends its
    ///  instruction, and the CPU idles until an interrupt.
    /// </summary>
    [TestMethod]
    public void AMoveHasOneBoundary()
    {
        // INC AX, then STI and HLT.
        Put(Code, 0, 0x40, 0xFB, 0xF4);
        Put(0, 0x20, 0x00, 0x03, 0x00, 0x30);
        Put(Other, 0x300, 0xCF);
        I8086StepperRig rig = Start();
        rig.Stepper.IsInstructionBoundary.Should().BeTrue();
        rig.Stepper.Step().Should().BeTrue();
        rig.Stepper.InInstruction.Should().BeTrue();
        rig.Finish();
        rig.Processor.Registers.AX.Should().Be(1);

        rig.Instruction();
        rig.Instruction();
        rig.Stepper.IsWaiting.Should().BeTrue();
        rig.Stepper.InInstruction.Should().BeFalse();
        for (int count = 0; count < 100; count++) { rig.Stepper.Step().Should().BeFalse(); }

        rig.Processor.Signals = I8086Signals.InterruptRequest;
        while (rig.Calls.Depth() == 0) { rig.Instruction(); }
        rig.Processor.Signals = I8086Signals.None;
        rig.Calls.ReturnTarget().Should().Be((Address(Code, 3), Top));
    }

    /// <summary>
    ///  The program moves within its code segment when that reaches the address, and to another when not.
    /// </summary>
    [TestMethod]
    public void ThePcKeepsItsSegment()
    {
        I8086Registers registers = new() { CS = 0x1234, IP = 5 };
        I8086Registers moved = I8086Frames.MovedTo(registers, 0x12350);
        (moved.CS, moved.IP).Should().Be(((ushort)0x1234, (ushort)0x0010));
        moved = I8086Frames.MovedTo(registers, 0xF1234);
        (moved.CS, moved.IP).Should().Be(((ushort)0xF000, (ushort)0x1234));
        registers.CS = 0xFFFF;
        moved = I8086Frames.MovedTo(registers, 0x00010);
        (moved.CS, moved.IP).Should().Be(((ushort)0xFFFF, (ushort)0x0020));
    }

    private static uint Address(ushort segment, ushort offset) => I8086Frames.Address(segment, offset);

    private void Put(ushort segment, ushort offset, params ReadOnlySpan<byte> bytes) =>
        bytes.CopyTo(_bus.Memory.AsSpan((int)Address(segment, offset)));

    private I8086StepperRig Start() => new(_bus, new() { CS = Code, DS = Code, SS = Stack, SP = Top, BX = 0x0200 });
}
