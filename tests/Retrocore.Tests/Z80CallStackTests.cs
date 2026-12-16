// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Debug;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The Z80 call tracker and the Z80's <c>Keeps:</c> checks, from scripted instructions.
/// </summary>
[TestClass]
public class Z80CallStackTests
{
    private static readonly DebugRegisters s_registers = new(Z80Isa.Description);

    /// <summary>
    ///  CALL and RST push frames that a RET pops; PUSH is not a call.
    /// </summary>
    [TestMethod]
    public void CallsAndRestartsPushFramesThatReturnsPop()
    {
        DebugTestMemory memory = new();
        Z80CallStack stack = new(memory);

        // $7000: CALL $7100.
        memory.Set(0x7000, 0xCD, 0x00, 0x71);
        Step(stack, memory, Frame(0x7000, 0x8000), Frame(0x7100, 0x7FFE), push: 0x7003);
        stack.Depth().Should().Be(1);
        stack.ReturnTarget().Should().Be(((uint)0x7003, 0x8000));

        // $7100: PUSH HL, then RST $08.
        memory.Set(0x7100, 0xE5, 0xCF);
        Step(stack, memory, Frame(0x7100, 0x7FFE), Frame(0x7101, 0x7FFC), push: 0x1234);
        stack.Depth().Should().Be(1);
        Step(stack, memory, Frame(0x7101, 0x7FFC), Frame(0x0008, 0x7FFA), push: 0x7102);
        stack.Frames(Frame(0x0008, 0x7FFA)).Select(frame => frame.ProgramCounter)
            .Should().Equal((ushort)0x0008, (ushort)0x7101, (ushort)0x7000);

        // RST $08's routine returns past an inline byte, which ends its frame all the same.
        memory.Set(0x0008, 0xC9);
        Step(stack, memory, Frame(0x0008, 0x7FFA), Frame(0x7103, 0x7FFC), push: null);
        stack.Depth().Should().Be(1);
    }

    /// <summary>
    ///  An interrupt pushes the address of the instruction it interrupted. Loading SP ends no frame: one whose return
    ///  address's last byte to be pulled is then off the stack is suspended until SP comes back, and a return then pops
    ///  it.
    /// </summary>
    [TestMethod]
    public void InterruptsPushFramesThatLoadingStackPointerSuspends()
    {
        DebugTestMemory memory = new();
        Z80CallStack stack = new(memory);
        memory.Set(0x7000, 0x00);
        memory.Set(0x7FFE, 0x00, 0x70);
        stack.Complete(Frame(0x7000, 0x8000), Frame(0x0038, 0x7FFE), Z80Instruction.Response);
        stack.Depth().Should().Be(1);

        // LD SP,$6000 lowers SP, as an allocation would: the frame stays active.
        memory.Set(0x0038, 0x31, 0x00, 0x60);
        Step(stack, memory, Frame(0x0038, 0x7FFE), Frame(0x003B, 0x6000), push: null);
        stack.Depth().Should().Be(1);
        stack.IsSuspended(1).Should().BeFalse();

        // LD SP,$9000 moves above it, as a switch to another stack would: suspended, not gone.
        memory.Set(0x003B, 0x31, 0x00, 0x90);
        Step(stack, memory, Frame(0x003B, 0x6000), Frame(0x003E, 0x9000), push: null);
        stack.Depth().Should().Be(1);
        stack.IsSuspended(1).Should().BeTrue();

        // LD SP,HL back to the frame, and RETI pops it.
        memory.Set(0x003E, 0xF9, 0xED, 0x4D);
        Step(stack, memory, Frame(0x003E, 0x9000), Frame(0x003F, 0x7FFE), push: null);
        stack.IsSuspended(1).Should().BeFalse();
        Step(stack, memory, Frame(0x003F, 0x7FFE), Frame(0x7000, 0x8000), push: null);
        stack.Depth().Should().Be(0);
    }

    /// <summary>
    ///  Only SP going up pops: a push half the address space from a frame, on a stack loaded far above it, ends
    ///  nothing.
    /// </summary>
    [TestMethod]
    public void PushingFarFromAFrameDoesNotPopIt()
    {
        DebugTestMemory memory = new();
        Z80CallStack stack = new(memory);

        // $0100: CALL $0110, from SP = $0200.
        memory.Set(0x0100, 0xCD, 0x10, 0x01);
        Step(stack, memory, Frame(0x0100, 0x0200), Frame(0x0110, 0x01FE), push: 0x0103);

        // LD SP,$8200 is more than half the range above the frame, which looks lowered past it; PUSH HL then takes SP
        // exactly half the range from it.
        memory.Set(0x0110, 0x31, 0x00, 0x82, 0xE5);
        Step(stack, memory, Frame(0x0110, 0x01FE), Frame(0x0113, 0x8200), push: null);
        Step(stack, memory, Frame(0x0113, 0x8200), Frame(0x0114, 0x81FE), push: 0x1234);
        stack.Depth().Should().Be(1);
        stack.ReturnTarget().Should().Be(((uint)0x0103, 0x0200));
    }

    /// <summary>
    ///  A Z80 Keeps: section names registers by their letters and flags by their words, so C is the register and
    ///  carry the flag.
    /// </summary>
    [TestMethod]
    public void ContractsCheckZ80RegistersAndFlags()
    {
        DebugContract contract = new("ROUTINE", ["HL", "C", "carry"], [], Changes: null);
        DebugContracts contracts = new(address => address == 0x7100 ? contract : null, checkChanges: false, s_registers, ["A", "B"]);
        DebugTestMemory memory = new();

        DebugFrame entry = Frame(0x7000, 0x8000);
        entry[s_registers.IndexOf("HL")] = 0x4000;
        entry[s_registers.IndexOf("C")] = 0x05;
        entry[s_registers.IndexOf("F")] = 0x01;
        contracts.Observe(entry, (0x7100, 3), memory.Peek).Should().BeEmpty();

        // HL and the carry change; register C keeps its value.
        DebugFrame exit = Frame(0x7003, 0x8000);
        exit[s_registers.IndexOf("HL")] = 0x4001;
        exit[s_registers.IndexOf("C")] = 0x05;
        exit[s_registers.IndexOf("F")] = 0x00;
        IReadOnlyList<string> broken = contracts.Observe(exit, call: null, memory.Peek);
        broken.Should().HaveCount(2);
        broken.Should().Contain(message => message.Contains("HL changed", StringComparison.Ordinal));
        broken.Should().Contain(message => message.Contains("carry changed", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Contracts built from documentation read a Z80 Out: entry's flag word as the flag, never register C.
    /// </summary>
    [TestMethod]
    public void RegistersNameFlagsByWord()
    {
        s_registers.Knows("carry").Should().BeTrue();
        s_registers.Knows("parity").Should().BeTrue();
        s_registers.Knows("overflow").Should().BeTrue();
        s_registers.Knows("C").Should().BeTrue("C is the register");
        s_registers.Knows("NZ").Should().BeFalse();

        DebugFrame frame = Frame(0, 0);
        frame[s_registers.IndexOf("C")] = 0x00;
        frame[s_registers.IndexOf("F")] = 0x05;
        s_registers.Kept(frame, "C").Should().Be(0, "C reads the register, not the carry");
        s_registers.Kept(frame, "carry").Should().Be(1);
        s_registers.Kept(frame, "parity").Should().Be(4);
    }

    /// <summary>
    ///  An interrupt taken before a PUSH is the interrupt's frame, not the PUSH, which has not run.
    /// </summary>
    [TestMethod]
    public void InterruptBeforePushHasItsOwnFrame()
    {
        DebugTestMemory memory = new();
        memory.Set(0x7000, 0xE5); // PUSH HL
        memory.Set(0x7FFE, 0x00, 0x70);
        Z80CallStack stack = new(memory);

        stack.Complete(Frame(0x7000, 0x8000), Frame(0x0038, 0x7FFE), Z80Instruction.Response);
        stack.Depth().Should().Be(1);
        stack.ReturnTarget().Should().Be(((uint)0x7000, 0x8000));
    }

    /// <summary>
    ///  <see cref="IDebugCallStack.InInterrupt"/> counts an interrupt's response, not a CALL or a program's RST: it
    ///  stays true through a call the handler makes, is false while a load has moved SP above the frame, and ends with
    ///  the RETI that pops it.
    /// </summary>
    [TestMethod]
    public void InInterruptCountsResponsesNotCallsOrRestarts()
    {
        DebugTestMemory memory = new();
        Z80CallStack stack = new(memory);

        // $7000: CALL $7100, then RST $08 there: calls, not interrupts.
        memory.Set(0x7000, 0xCD, 0x00, 0x71);
        Step(stack, memory, Frame(0x7000, 0x8000), Frame(0x7100, 0x7FFE), push: 0x7003);
        memory.Set(0x7100, 0xCF);
        Step(stack, memory, Frame(0x7100, 0x7FFE), Frame(0x0008, 0x7FFC), push: 0x7101);
        stack.Depth().Should().Be(2);
        stack.InInterrupt().Should().BeFalse("RST from the program is a call");

        // An interrupt before the routine's RET: the handler at $0038.
        memory.Set(0x0008, 0xC9);
        memory.Set(0x7FFA, 0x08, 0x00);
        stack.Complete(Frame(0x0008, 0x7FFC), Frame(0x0038, 0x7FFA), Z80Instruction.Response);
        stack.InInterrupt().Should().BeTrue();

        // The handler calls a routine: still in the interrupt.
        memory.Set(0x0038, 0xCD, 0x00, 0x02);
        Step(stack, memory, Frame(0x0038, 0x7FFA), Frame(0x0200, 0x7FF8), push: 0x003B);
        stack.Depth().Should().Be(4, "the handler's call is a frame of its own");
        stack.InInterrupt().Should().BeTrue("a call within the handler");
        memory.Set(0x0200, 0xC9);
        Step(stack, memory, Frame(0x0200, 0x7FF8), Frame(0x003B, 0x7FFA), push: null);

        // LD SP,$9000 moves above the frame, suspending it; LD SP,HL back makes it active again.
        memory.Set(0x003B, 0x31, 0x00, 0x90, 0xF9, 0xED, 0x4D);
        Step(stack, memory, Frame(0x003B, 0x7FFA), Frame(0x003E, 0x9000), push: null);
        stack.InInterrupt().Should().BeFalse("its frame is suspended");
        Step(stack, memory, Frame(0x003E, 0x9000), Frame(0x003F, 0x7FFA), push: null);
        stack.InInterrupt().Should().BeTrue();

        // RETI pops it, back to the RST's routine.
        Step(stack, memory, Frame(0x003F, 0x7FFA), Frame(0x0008, 0x7FFC), push: null);
        stack.InInterrupt().Should().BeFalse();
        stack.Depth().Should().Be(2);
    }

    /// <summary>
    ///  One <c>INC SP</c> leaves the return address's last byte on the stack, which keeps the call; a second pops it.
    /// </summary>
    [TestMethod]
    public void IncrementingSpEndsTheCallAtItsAddressLastByte()
    {
        DebugTestMemory memory = new();
        Z80CallStack stack = new(memory);
        memory.Set(0x7000, 0xCD, 0x00, 0x71);
        Step(stack, memory, Frame(0x7000, 0x8000), Frame(0x7100, 0x7FFE), push: 0x7003);
        memory.Set(0x7100, 0x33, 0x33);
        Step(stack, memory, Frame(0x7100, 0x7FFE), Frame(0x7101, 0x7FFF), push: null);
        stack.Depth().Should().Be(1);
        Step(stack, memory, Frame(0x7101, 0x7FFF), Frame(0x7102, 0x8000), push: null);
        stack.Depth().Should().Be(0);
    }

    private static DebugFrame Frame(ushort pc, int sp) => new() { ProgramCounter = pc, StackPointer = sp };

    // One instruction: what it pushes lands at the new stack pointer.
    private static void Step(Z80CallStack stack, DebugTestMemory memory, DebugFrame before, DebugFrame after, ushort? push)
    {
        if (push is { } value) { memory.Set((ushort)after.StackPointer, (byte)value, (byte)(value >> 8)); }
        stack.Complete(before, after);
    }
}
