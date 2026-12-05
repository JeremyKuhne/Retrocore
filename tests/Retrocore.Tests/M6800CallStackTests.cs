// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;

namespace Retrocore.Tests;

/// <summary>
///  The debugger's 6800 call stack: calls, interrupts and their returns on the stack, big-endian, with S below the last
///  byte pushed.
/// </summary>
[TestClass]
public class M6800CallStackTests
{
    // Where the tests' stack starts, and where a call's return address and an interrupt's PC then sit.
    private const int Top = 0x7F00;
    private const int CallSlot = Top - 1;
    private const int CallStack = Top - 2;
    private const int InterruptStack = Top - 7;

    /// <summary>
    ///  <c>BSR</c>, <c>JSR</c> indexed and <c>JSR</c> extended each push a frame returning after them, and <c>RTS</c>
    ///  pops it.
    /// </summary>
    /// <param name="bytes">The call.</param>
    [TestMethod]
    [DataRow(new byte[] { 0x8D, 0x10 })]
    [DataRow(new byte[] { 0xAD, 0x05 })]
    [DataRow(new byte[] { 0xBD, 0x20, 0x00 })]
    public void CallsPushAFrameThatRtsPops(byte[] bytes)
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, bytes);
        memory.Set(0x2000, 0x39);
        ushort back = (ushort)(0x1000 + bytes.Length);
        memory.Set(CallSlot, (byte)(back >> 8), (byte)back);
        M6800CallStack calls = new(memory);

        calls.Complete(Frame(0x1000, Top), Frame(0x2000, CallStack));
        calls.ReturnTarget().Should().Be((back, Top));

        calls.Complete(Frame(0x2000, CallStack), Frame(back, Top));
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>SWI</c> stacks seven bytes with PC the address after it.
    /// </summary>
    [TestMethod]
    public void SwiStacksTheAddressAfterIt()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0x3F);
        memory.Set(InterruptStack + 6, 0x10, 0x01);
        M6800CallStack calls = new(memory);

        calls.Complete(Frame(0x1000, Top), Frame(0x3000, InterruptStack));
        calls.ReturnTarget().Should().Be(((ushort)0x1001, Top));
    }

    /// <summary>
    ///  An IRQ or NMI stacks the instruction it comes before, whatever it is, even an <c>LDS</c>, and <c>RTI</c> pops it.
    /// </summary>
    /// <param name="opcode">The instruction the interrupt comes before.</param>
    [TestMethod]
    [DataRow(0x01)]
    [DataRow(0x8E)]
    public void InterruptStacksTheInstructionItComesBefore(int opcode)
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, (byte)opcode);
        memory.Set(0x3000, 0x3B);
        memory.Set(InterruptStack + 6, 0x10, 0x00);
        M6800CallStack calls = new(memory);

        calls.Complete(Frame(0x1000, Top), Frame(0x3000, InterruptStack));
        calls.ReturnTarget().Should().Be(((ushort)0x1000, Top));

        calls.Complete(Frame(0x3000, InterruptStack), Frame(0x1000, Top));
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  The interrupt that ends a <c>WAI</c> pushes nothing, and is taken from the frame <c>WAI</c> stacked; its caller
    ///  returns with S as it was before the <c>WAI</c>.
    /// </summary>
    [TestMethod]
    public void InterruptOutOfWaiReturnsWithTheStackBeforeIt()
    {
        DebugTestMemory memory = new();
        memory.Set(InterruptStack + 6, 0x10, 0x01);
        M6800CallStack calls = new(memory);

        calls.Complete(Frame(0x1001, InterruptStack), Frame(0x3000, InterruptStack), fromWait: true);
        calls.ReturnTarget().Should().Be(((ushort)0x1001, Top));
    }

    /// <summary>
    ///  <c>LDS</c> in each mode starts another stack, forgetting the calls on the old one.
    /// </summary>
    /// <param name="opcode">The <c>LDS</c>.</param>
    [TestMethod]
    [DataRow(0x8E)]
    [DataRow(0x9E)]
    [DataRow(0xAE)]
    [DataRow(0xBE)]
    public void LdsStartsANewStack(int opcode)
    {
        M6800CallStack calls = Called(out DebugTestMemory memory);
        memory.Set(0x2000, (byte)opcode);
        calls.Complete(Frame(0x2000, CallStack), Frame(0x2003, 0x6000));
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>TXS</c> that moves S starts another stack; one that leaves it where it was keeps the calls.
    /// </summary>
    [TestMethod]
    public void TxsThatMovesTheStackStartsANewOne()
    {
        M6800CallStack calls = Called(out DebugTestMemory memory);
        memory.Set(0x2000, 0x35, 0x35);
        calls.Complete(Frame(0x2000, CallStack), Frame(0x2001, CallStack));
        calls.Depth().Should().Be(1);

        calls.Complete(Frame(0x2001, CallStack), Frame(0x2002, 0x6000));
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A call is dropped when its return address is overwritten, or when S rises past it.
    /// </summary>
    [TestMethod]
    public void CallsArePrunedWhenTheirSlotGoes()
    {
        M6800CallStack overwritten = Called(out DebugTestMemory memory);
        memory.Set(CallSlot + 1, 0x00);
        overwritten.Depth().Should().Be(0);

        M6800CallStack popped = Called(out DebugTestMemory other);
        other.Set(0x2000, 0x31);
        popped.Complete(Frame(0x2000, CallStack), Frame(0x2001, CallStack + 2));
        popped.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>PSHA</c> and <c>PULA</c> move S without making or ending a call.
    /// </summary>
    [TestMethod]
    public void PushAndPullAreNotCalls()
    {
        M6800CallStack calls = Called(out DebugTestMemory memory);
        memory.Set(0x2000, 0x36, 0x32);
        calls.Complete(Frame(0x2000, CallStack), Frame(0x2001, CallStack - 1));
        calls.Depth().Should().Be(1);
        calls.Complete(Frame(0x2001, CallStack - 1), Frame(0x2002, CallStack));
        calls.Depth().Should().Be(1);
    }

    /// <summary>
    ///  The stack keeps the innermost 256 calls of a deeper recursion.
    /// </summary>
    [TestMethod]
    public void CallsAreCappedAt256()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0xBD, 0x10, 0x00);
        M6800CallStack calls = new(memory);
        for (int stack = Top; stack > Top - 600; stack -= 2)
        {
            memory.Set((ushort)(stack - 1), 0x10, 0x03);
            calls.Complete(Frame(0x1000, stack), Frame(0x1000, stack - 2));
        }

        calls.Depth().Should().Be(256);
    }

    /// <summary>
    ///  Calls report their target and length, so step over runs to the instruction after them.
    /// </summary>
    /// <param name="bytes">The instruction.</param>
    /// <param name="target">Its target, 0 when X decides it.</param>
    /// <param name="length">Its length.</param>
    [TestMethod]
    [DataRow(new byte[] { 0xBD, 0x20, 0x00 }, 0x2000, 3)]
    [DataRow(new byte[] { 0xAD, 0x05 }, 0, 2)]
    [DataRow(new byte[] { 0x8D, 0xFE }, 0x1000, 2)]
    [DataRow(new byte[] { 0x3F }, 0xFFFA, 1)]
    public void CallsKnowTheirLength(byte[] bytes, int target, int length)
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, bytes);
        M6800CallStack.CallAt(memory, 0x1000).Should().Be(((ushort)target, length));
    }

    // A stack with one JSR $2000 from $1000 on it.
    private static M6800CallStack Called(out DebugTestMemory memory)
    {
        memory = new();
        memory.Set(0x1000, 0xBD, 0x20, 0x00);
        memory.Set(CallSlot, 0x10, 0x03);
        M6800CallStack calls = new(memory);
        calls.Complete(Frame(0x1000, Top), Frame(0x2000, CallStack));
        calls.Depth().Should().Be(1);
        return calls;
    }

    private static DebugFrame Frame(ushort pc, int stack) => new() { ProgramCounter = pc, StackPointer = stack };
}
