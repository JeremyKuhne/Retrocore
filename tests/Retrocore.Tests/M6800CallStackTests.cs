// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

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
        calls.ReturnTarget().Should().Be(((uint)back, Top));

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
        calls.ReturnTarget().Should().Be(((uint)0x1001, Top));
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

        calls.Complete(Frame(0x1000, Top), Frame(0x3000, InterruptStack), interrupt: true);
        calls.ReturnTarget().Should().Be(((uint)0x1000, Top));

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
        calls.ReturnTarget().Should().Be(((uint)0x1001, Top));

        // The caller's frame shows S as the debugger shows its registers: its S entry, fourth in A B X S CC PC.
        DebugFrame caller = calls.Frames(Frame(0x3000, InterruptStack))[1];
        caller[3].Should().Be((ushort)Top);
    }

    /// <summary>
    ///  <c>LDS</c> in each mode loads S, which ends no call: a frame whose return address's last byte to be pulled is
    ///  then off the stack is suspended.
    /// </summary>
    /// <param name="opcode">The <c>LDS</c>.</param>
    [TestMethod]
    [DataRow(0x8E)]
    [DataRow(0x9E)]
    [DataRow(0xAE)]
    [DataRow(0xBE)]
    public void LdsSuspendsTheCalls(int opcode)
    {
        M6800CallStack calls = Called(out DebugTestMemory memory);
        memory.Set(0x2000, (byte)opcode);
        calls.Complete(Frame(0x2000, CallStack), Frame(0x2003, 0x9000));
        calls.Depth().Should().Be(1);
        calls.IsSuspended(1).Should().BeTrue();
    }

    /// <summary>
    ///  An <c>LDS</c> that lowers S by seven, the size of an interrupt's frame, onto its own address is a load, not an
    ///  interrupt.
    /// </summary>
    [TestMethod]
    public void LdsLoweringTheStackBySevenIsNotAnInterrupt()
    {
        M6800CallStack calls = Called(out DebugTestMemory memory);
        memory.Set(0x2000, 0x8E);
        memory.Set(CallStack - 7 + 6, 0x20, 0x00);
        calls.Complete(Frame(0x2000, CallStack), Frame(0x2003, CallStack - 7));
        calls.Depth().Should().Be(1, "the load pushed no frame");
    }

    /// <summary>
    ///  <c>TXS</c> loads S: one that leaves S where it was keeps the call active, one that moves it above suspends it,
    ///  and one back to it makes it active again.
    /// </summary>
    [TestMethod]
    public void TxsSuspendsAndRestoresTheCalls()
    {
        M6800CallStack calls = Called(out DebugTestMemory memory);
        memory.Set(0x2000, 0x35, 0x35, 0x35);
        calls.Complete(Frame(0x2000, CallStack), Frame(0x2001, CallStack));
        calls.IsSuspended(1).Should().BeFalse();

        calls.Complete(Frame(0x2001, CallStack), Frame(0x2002, 0x9000));
        calls.Depth().Should().Be(1);
        calls.IsSuspended(1).Should().BeTrue();

        calls.Complete(Frame(0x2002, 0x9000), Frame(0x2003, CallStack));
        calls.IsSuspended(1).Should().BeFalse();
    }

    /// <summary>
    ///  A call ends when S rises past its return address. Its return address rewritten while it is on the stack keeps
    ///  it; rewritten once a load has moved S away, the stack was reused, and it is lost.
    /// </summary>
    [TestMethod]
    public void CallsEndWhenPoppedOrTheirSuspendedSlotGoes()
    {
        M6800CallStack rewritten = Called(out DebugTestMemory memory);
        memory.Set(CallSlot + 1, 0x00);
        rewritten.Depth().Should().Be(1, "the call is still on the stack");
        memory.Set(0x2000, 0x35);
        rewritten.Complete(Frame(0x2000, CallStack), Frame(0x2001, 0x9000));
        rewritten.Depth().Should().Be(0, "suspended, its slot no longer holds its return address");

        M6800CallStack popped = Called(out DebugTestMemory other);
        other.Set(0x2000, 0x31, 0x31);
        popped.Complete(Frame(0x2000, CallStack), Frame(0x2001, CallStack + 1));
        popped.Depth().Should().Be(1, "INS passed the return address's first byte, not its last");
        popped.Complete(Frame(0x2001, CallStack + 1), Frame(0x2002, CallStack + 2));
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
    ///  The stack keeps the innermost <see cref="CallFrames.MaximumFrames"/> calls of a deeper nest of them, and loses
    ///  the oldest.
    /// </summary>
    [TestMethod]
    public void CallsAreCapped()
    {
        // Each call a JSR from its own address to the next one's.
        DebugTestMemory memory = new();
        M6800CallStack calls = new(memory);
        const int Count = CallFrames.MaximumFrames + 44;
        for (int index = 0; index < Count; index++)
        {
            ushort pc = (ushort)(0x1000 + (3 * index));
            ushort back = (ushort)(pc + 3);
            int stack = Top - (2 * index);
            memory.Set(pc, 0xBD, (byte)(back >> 8), (byte)back);
            memory.Set((ushort)(stack - 1), (byte)(back >> 8), (byte)back);
            calls.Complete(Frame(pc, stack), Frame(back, stack - 2));
        }

        calls.Depth().Should().Be(CallFrames.MaximumFrames);
        int innermost = Count - 1;
        calls.ReturnTarget().Should().Be(((uint)(0x1000 + (3 * innermost) + 3), Top - (2 * innermost)));

        // The outermost kept is the 45th call; the 44 before it went.
        DebugFrame[] frames = calls.Frames(Frame(0x2000, Top - (2 * Count)));
        frames[^1].ProgramCounter.Should().Be((ushort)(0x1000 + (3 * (Count - CallFrames.MaximumFrames))));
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

    /// <summary>
    ///  <c>JSR</c> direct, <c>$9D</c>, is a call on the 6801, which adds it, and not on the 6800, which has no
    ///  instruction there.
    /// </summary>
    [TestMethod]
    public void JsrDirectIsACallOnlyOnThe6801()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, [0x9D, 0x80]);
        M6800CallStack.CallAt(memory, 0x1000, m6801: true).Should().Be(((ushort)0x0080, 2));
        M6800CallStack.CallAt(memory, 0x1000).Should().BeNull();
    }

    /// <summary>
    ///  <see cref="IDebugCallStack.InInterrupt"/> counts an interrupt's response, including one that ends a
    ///  <c>WAI</c>, not a <c>JSR</c> or <c>SWI</c>: it stays true through a call the handler makes, is false while
    ///  <c>TXS</c> has moved S above the frame, and ends with the <c>RTI</c> that pops it.
    /// </summary>
    [TestMethod]
    public void InInterruptCountsResponsesNotCallsOrSwi()
    {
        M6800CallStack calls = Called(out DebugTestMemory memory);
        calls.InInterrupt().Should().BeFalse("JSR is a call");

        // SWI at $2000 stacks seven bytes with the address after it.
        memory.Set(0x2000, 0x3F);
        memory.Set(CallStack - 7 + 6, 0x20, 0x01);
        calls.Complete(Frame(0x2000, CallStack), Frame(0x3000, CallStack - 7));
        calls.Depth().Should().Be(2);
        calls.InInterrupt().Should().BeFalse("SWI is a software interrupt, which counts as a call");
        memory.Set(0x3000, 0x3B);
        calls.Complete(Frame(0x3000, CallStack - 7), Frame(0x2001, CallStack));
        calls.Depth().Should().Be(1);

        // An IRQ before the instruction at $2001: the handler at $4000.
        const int Handler = CallStack - 7;
        memory.Set(Handler + 6, 0x20, 0x01);
        calls.Complete(Frame(0x2001, CallStack), Frame(0x4000, Handler), interrupt: true);
        calls.Depth().Should().Be(2);
        calls.InInterrupt().Should().BeTrue();

        // The handler calls a routine: still in the interrupt.
        memory.Set(0x4000, 0xBD, 0x50, 0x00);
        memory.Set(Handler - 1, 0x40, 0x03);
        calls.Complete(Frame(0x4000, Handler), Frame(0x5000, Handler - 2));
        calls.Depth().Should().Be(3, "the handler's JSR is a frame of its own");
        calls.InInterrupt().Should().BeTrue("a call within the handler");
        memory.Set(0x5000, 0x39);
        calls.Complete(Frame(0x5000, Handler - 2), Frame(0x4003, Handler));
        calls.Depth().Should().Be(2, "the RTS popped only the handler's call");

        // TXS above the frame suspends it; TXS back makes it active again.
        memory.Set(0x4003, 0x35, 0x35, 0x3B);
        calls.Complete(Frame(0x4003, Handler), Frame(0x4004, 0x9000));
        calls.InInterrupt().Should().BeFalse("its frame is suspended");
        calls.Complete(Frame(0x4004, 0x9000), Frame(0x4005, Handler));
        calls.InInterrupt().Should().BeTrue();

        // RTI pops it.
        calls.Complete(Frame(0x4005, Handler), Frame(0x2001, CallStack));
        calls.InInterrupt().Should().BeFalse();
        calls.Depth().Should().Be(1);

        // The interrupt that ends a WAI is one too: a WAI at $2001 has stacked the registers, with PC the $2002 after it,
        // and the response pushes nothing more.
        memory.Set(Handler + 6, 0x20, 0x02);
        calls.Complete(Frame(0x2002, Handler), Frame(0x4000, Handler), fromWait: true);
        calls.InInterrupt().Should().BeTrue("the response out of WAI");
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
