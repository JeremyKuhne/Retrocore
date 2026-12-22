// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The debugger's 6809 call stack: calls, interrupts and their returns on the S stack, big-endian.
/// </summary>
[TestClass]
public class M6809CallStackTests
{
    /// <summary>
    ///  <c>JSR</c> pushes a frame returning after it, and <c>RTS</c> pops it.
    /// </summary>
    [TestMethod]
    public void JsrAndRtsPushAndPopAFrame()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0xBD, 0x20, 0x00);
        memory.Set(0x2000, 0x39);
        M6809CallStack calls = new(memory);

        memory.Set(0x7EFE, 0x10, 0x03);
        calls.Complete(Frame(0x1000, 0x7F00), Frame(0x2000, 0x7EFE));
        calls.Depth().Should().Be(1);
        calls.ReturnTarget().Should().Be(((uint)0x1003, 0x7F00));

        calls.Complete(Frame(0x2000, 0x7EFE), Frame(0x1003, 0x7F00));
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  An IRQ stacks all twelve bytes, PC on top of the rest, and returns to the interrupted instruction.
    /// </summary>
    [TestMethod]
    public void InterruptsStackTheWholeFrame()
    {
        DebugTestMemory memory = new();
        M6809CallStack calls = new(memory);

        // CC, with E set, at the bottom; PC at the top.
        memory.Set(0x7EF4, 0x80);
        memory.Set(0x7EF4 + 10, 0x12, 0x34);
        calls.Complete(Frame(0x1234, 0x7F00), Frame(0x3000, 0x7EF4), interrupt: true);
        calls.Depth().Should().Be(1);
        calls.ReturnTarget().Should().Be(((uint)0x1234, 0x7F00));

        // RTI pulls the frame.
        memory.Set(0x3000, 0x3B);
        calls.Complete(Frame(0x3000, 0x7EF4), Frame(0x1234, 0x7F00));
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A handler that pulls the stacked CC and pushes it back keeps the interrupt: S rose past CC, not past PC.
    /// </summary>
    [TestMethod]
    public void PullingTheStackedCcKeepsTheInterrupt()
    {
        DebugTestMemory memory = new();
        M6809CallStack calls = new(memory);

        // The whole set, CC with E set at the bottom, so that RTI pulls it all.
        memory.Set(0x7EF4, 0x80);
        memory.Set(0x7EF4 + 10, 0x12, 0x34);
        calls.Complete(Frame(0x1234, 0x7F00), Frame(0x3000, 0x7EF4), interrupt: true);

        // PULS CC, then PSHS CC.
        memory.Set(0x3000, 0x35, 0x01, 0x34, 0x01, 0x3B);
        calls.Complete(Frame(0x3000, 0x7EF4), Frame(0x3002, 0x7EF5));
        calls.Depth().Should().Be(1);
        calls.InInterrupt().Should().BeTrue();
        calls.Complete(Frame(0x3002, 0x7EF5), Frame(0x3004, 0x7EF4));
        calls.InInterrupt().Should().BeTrue();

        calls.Complete(Frame(0x3004, 0x7EF4), Frame(0x1234, 0x7F00));
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>LDS</c>, and <c>TFR</c> into S, load S, which ends no call: while the return address's last byte to be
    ///  pulled is on the stack the frame stays active, once it is off the frame is suspended, and a return once S is
    ///  back pops it.
    /// </summary>
    [TestMethod]
    public void LoadingSKeepsTheCaller()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0xBD, 0x20, 0x00);
        memory.Set(0x2000, 0x10, 0xCE, 0x60, 0x00, 0x10, 0xCE, 0x90, 0x00, 0x1F, 0x14, 0x39);
        memory.Set(0x7EFE, 0x10, 0x03);
        M6809CallStack calls = new(memory);
        calls.Complete(Frame(0x1000, 0x7F00), Frame(0x2000, 0x7EFE));
        calls.Complete(Frame(0x2000, 0x7EFE), Frame(0x2004, 0x6000));
        calls.Depth().Should().Be(1);
        calls.IsSuspended(1).Should().BeFalse();

        calls.Complete(Frame(0x2004, 0x6000), Frame(0x2008, 0x9000));
        calls.IsSuspended(1).Should().BeTrue();

        // TFR X,S back to the frame, then RTS.
        calls.Complete(Frame(0x2008, 0x9000), Frame(0x200A, 0x7EFE));
        calls.IsSuspended(1).Should().BeFalse();
        calls.Complete(Frame(0x200A, 0x7EFE), Frame(0x1003, 0x7F00));
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  Calls report their target and length, so step over runs to the instruction after them.
    /// </summary>
    /// <param name="bytes">The instruction.</param>
    /// <param name="target">Its target, 0 when the registers decide it.</param>
    /// <param name="length">Its length.</param>
    [TestMethod]
    [DataRow(new byte[] { 0xBD, 0x20, 0x00 }, 0x2000, 3)]          // JSR extended
    [DataRow(new byte[] { 0x9D, 0x40 }, 0x2040, 2)]                // JSR direct, DP $20
    [DataRow(new byte[] { 0xAD, 0x84 }, 0, 2)]                     // JSR ,X
    [DataRow(new byte[] { 0xAD, 0x89, 0x01, 0x00 }, 0, 4)]         // JSR $100,X
    [DataRow(new byte[] { 0xAD, 0x9F, 0xA0, 0x02 }, 0, 4)]         // JSR [$A002]
    [DataRow(new byte[] { 0x8D, 0xFE }, 0x1000, 2)]                // BSR to itself
    [DataRow(new byte[] { 0x17, 0x00, 0x10 }, 0x1013, 3)]          // LBSR
    [DataRow(new byte[] { 0x3F }, 0xFFFA, 1)]                      // SWI
    [DataRow(new byte[] { 0x10, 0x3F }, 0xFFF4, 2)]                // SWI2
    public void CallsKnowTheirLength(byte[] bytes, int target, int length)
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, bytes);
        M6809CallStack.CallAt(memory, 0x1000, directPage: 0x20).Should().Be(((ushort)target, length));
    }

    /// <summary>
    ///  Other instructions are not calls.
    /// </summary>
    [TestMethod]
    public void OtherInstructionsAreNotCalls()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0x7E, 0x20, 0x00);
        M6809CallStack.CallAt(memory, 0x1000, directPage: 0).Should().BeNull();
    }

    /// <summary>
    ///  An interrupt before <c>LDS</c> is the interrupt, not the <c>LDS</c>, which runs after it.
    /// </summary>
    [TestMethod]
    public void InterruptBeforeLdsKeepsTheCaller()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0xBD, 0x20, 0x00);
        memory.Set(0x2000, 0x10, 0xCE, 0x60, 0x00);
        memory.Set(0x7EFE, 0x10, 0x03);
        M6809CallStack calls = new(memory);
        calls.Complete(Frame(0x1000, 0x7F00), Frame(0x2000, 0x7EFE), opcode: 0xBD);

        memory.Set(0x7EF2 + 10, 0x20, 0x00);
        calls.Complete(Frame(0x2000, 0x7EFE), Frame(0x3000, 0x7EF2), interrupt: true);
        calls.Depth().Should().Be(2);
        calls.ReturnTarget().Should().Be(((uint)0x2000, 0x7EFE));

        calls.Complete(Frame(0x3000, 0x7EF2), Frame(0x2000, 0x7EFE), opcode: 0x3B);
        calls.Depth().Should().Be(1);
        calls.Complete(Frame(0x2000, 0x7EFE), Frame(0x2004, 0x9000), opcode: 0x10, page: 0xCE);
        calls.Depth().Should().Be(1);
        calls.IsSuspended(1).Should().BeTrue("the LDS, which ran, moved S away from the caller");
    }

    /// <summary>
    ///  CWAI stacks the whole set and waits; the IRQ that wakes it stacks nothing more, but is followed as an interrupt
    ///  from the wait, with the caller's S above CWAI's frame.
    /// </summary>
    [TestMethod]
    public void InterruptWakingCwaiUsesItsFrame()
    {
        DebugTestMemory memory = new();
        memory.Set(0x2000, 0x3C, 0xEF);
        M6809CallStack calls = new(memory);

        // CWAI stacks CC with E set at S, and PC, the instruction after it, at S + 10.
        memory.Set(0x7EF4, 0x80);
        memory.Set(0x7EF4 + 10, 0x20, 0x02);
        calls.Complete(Frame(0x2000, 0x7F00), Frame(0x2002, 0x7EF4), opcode: 0x3C);
        calls.Depth().Should().Be(0, "nothing has interrupted the wait yet");

        calls.Complete(Frame(0x2002, 0x7EF4), Frame(0xA000, 0x7EF4), interrupt: true);
        calls.Depth().Should().Be(1);
        calls.ReturnTarget().Should().Be(((uint)0x2002, 0x7F00));
    }

    /// <summary>
    ///  The 6309's native mode stacks fourteen bytes: an IRQ's frame, one that wakes <c>CWAI</c>, and <c>SWI</c>'s; so
    ///  does its trap, whose handler returns past what the CPU read of the instruction.
    /// </summary>
    [TestMethod]
    public void HD6309NativeModeStacksTwoMoreBytes()
    {
        DebugTestMemory memory = new();
        M6809CallStack calls = new(memory, hd6309: true);
        memory.Set(0x7EF2, 0x80);
        memory.Set(0x7EF2 + 12, 0x12, 0x34);
        calls.Complete(Native(0x1234, 0x7F00), Native(0x3000, 0x7EF2), interrupt: true);
        calls.ReturnTarget().Should().Be(((uint)0x1234, 0x7F00));
        calls.Complete(Native(0x3000, 0x7EF2), Native(0x1234, 0x7F00), opcode: 0x3B);
        calls.Depth().Should().Be(0);

        // CWAI, then the IRQ that wakes it.
        calls.Complete(Native(0x1232, 0x7F00), Native(0x1234, 0x7EF2), opcode: 0x3C);
        calls.Depth().Should().Be(0);
        calls.Complete(Native(0x1234, 0x7EF2), Native(0x3000, 0x7EF2), interrupt: true);
        calls.ReturnTarget().Should().Be(((uint)0x1234, 0x7F00));
        calls.Complete(Native(0x3000, 0x7EF2), Native(0x1234, 0x7F00), opcode: 0x3B);

        // SWI, at the address before the one it returns to.
        calls.Complete(Native(0x1233, 0x7F00), Native(0x4000, 0x7EF2), opcode: 0x3F);
        calls.ReturnTarget().Should().Be(((uint)0x1234, 0x7F00));
        calls.Complete(Native(0x4000, 0x7EF2), Native(0x1234, 0x7F00), opcode: 0x3B);

        // The trap through $FFF0, for an undefined opcode; then an instruction that only moves S as far.
        memory.Set(0xFFF0, 0x50, 0x00);
        calls.Complete(Native(0x1232, 0x7F00), Native(0x5000, 0x7EF2), opcode: 0x10, page: 0x00);
        calls.ReturnTarget().Should().Be(((uint)0x1234, 0x7F00));
        calls.Complete(Native(0x5000, 0x7EF2), Native(0x1234, 0x7F00), opcode: 0x3B);
        calls.Depth().Should().Be(0);
        calls.Complete(Native(0x1232, 0x7F00), Native(0x1234, 0x7EF2), opcode: 0x32);
        calls.Depth().Should().Be(0);

        // DIVQ ,S++ by zero: S has passed the divisor before the trap stacks its frame, and stays past it after.
        calls.Complete(Native(0x1231, 0x7EFE), Native(0x5000, 0x7EF2), opcode: 0x11, page: 0xAE);
        calls.ReturnTarget().Should().Be(((uint)0x1234, 0x7F00));
        calls.Complete(Native(0x5000, 0x7EF2), Native(0x1234, 0x7F00), opcode: 0x3B);
        calls.Depth().Should().Be(0);

        static DebugFrame Native(ushort pc, int stack)
        {
            DebugFrame frame = Frame(pc, stack);
            frame[14] = 1;
            return frame;
        }
    }

    /// <summary>
    ///  The 6309's <c>JSR</c> through W knows its length, and <c>LEAS W,S</c> is an allocation, not a load of S.
    /// </summary>
    [TestMethod]
    public void HD6309IndexesByW()
    {
        DebugTestMemory memory = new();
        (byte Postbyte, int Length)[] modes =
        [
            (0x8F, 2), (0x90, 2), (0xAF, 4), (0xB0, 4), (0xCF, 2), (0xD0, 2), (0xEF, 2), (0xF0, 2), (0x9F, 4), (0xEE, 2)
        ];

        foreach ((byte postbyte, int length) in modes)
        {
            memory.Set(0x1000, 0xAD, postbyte);
            M6809CallStack.CallAt(memory, 0x1000, directPage: 0, hd6309: true).Should().Be(((ushort)0, length), $"${postbyte:X2}");
        }

        memory.Set(0x1000, 0xBD, 0x20, 0x00);
        memory.Set(0x7EFE, 0x10, 0x03);
        memory.Set(0x2000, 0x32, 0xEE);
        M6809CallStack calls = new(memory, hd6309: true);
        calls.Complete(Frame(0x1000, 0x7F00), Frame(0x2000, 0x7EFE), opcode: 0xBD);
        calls.Complete(Frame(0x2000, 0x7EFE), Frame(0x2002, 0x7F40), opcode: 0x32, page: 0xEE);
        calls.Depth().Should().Be(0, "S moved up past the return address");
    }

    private static DebugFrame Frame(ushort pc, int stack) => new() { ProgramCounter = pc, StackPointer = stack };
}
