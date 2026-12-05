// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;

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
        calls.Complete(Frame(0x1000, 0x7F00), Frame(0x2000, 0x7EFE), opcode: 0xBD, next: 0x20);
        calls.Depth().Should().Be(1);
        calls.ReturnTarget().Should().Be(((ushort)0x1003, 0x7F00));

        calls.Complete(Frame(0x2000, 0x7EFE), Frame(0x1003, 0x7F00), opcode: 0x39, next: 0);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  An IRQ stacks all twelve bytes, PC on top of the rest, and returns to the interrupted instruction.
    /// </summary>
    [TestMethod]
    public void InterruptsStackTheWholeFrame()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1234, 0x12);
        M6809CallStack calls = new(memory);

        memory.Set(0x7EF4 + 10, 0x12, 0x34);
        calls.Complete(Frame(0x1234, 0x7F00), Frame(0x3000, 0x7EF4), opcode: 0, next: 0, interrupt: true);
        calls.Depth().Should().Be(1);
        calls.ReturnTarget().Should().Be(((ushort)0x1234, 0x7F00));

        // RTI pulls the frame.
        memory.Set(0x3000, 0x3B);
        calls.Complete(Frame(0x3000, 0x7EF4), Frame(0x1234, 0x7F00), opcode: 0x3B, next: 0);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>LDS</c> starts another stack, forgetting the calls on the old one.
    /// </summary>
    [TestMethod]
    public void LdsStartsANewStack()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0xBD, 0x20, 0x00);
        memory.Set(0x2000, 0x10, 0xCE, 0x60, 0x00);
        memory.Set(0x7EFE, 0x10, 0x03);
        M6809CallStack calls = new(memory);
        calls.Complete(Frame(0x1000, 0x7F00), Frame(0x2000, 0x7EFE), opcode: 0xBD, next: 0x20);
        calls.Complete(Frame(0x2000, 0x7EFE), Frame(0x2004, 0x6000), opcode: 0x10, next: 0xCE);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  An interrupt before <c>LDS</c> keeps the caller until the instruction actually runs.
    /// </summary>
    [TestMethod]
    public void InterruptBeforeLdsKeepsTheCaller()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0xBD, 0x20, 0x00);
        memory.Set(0x2000, 0x10, 0xCE, 0x60, 0x00);
        memory.Set(0x7EFE, 0x10, 0x03);
        M6809CallStack calls = new(memory);
        calls.Complete(Frame(0x1000, 0x7F00), Frame(0x2000, 0x7EFE), opcode: 0xBD, next: 0x20);

        memory.Set(0x7EFC, 0x20, 0x00);
        calls.Complete(Frame(0x2000, 0x7EFE), Frame(0x3000, 0x7EF2), opcode: 0, next: 0, interrupt: true);
        calls.Depth().Should().Be(2);
        calls.ReturnTarget().Should().Be(((ushort)0x2000, 0x7EFE));

        calls.Complete(Frame(0x3000, 0x7EF2), Frame(0x2000, 0x7EFE), opcode: 0x3B, next: 0);
        calls.Depth().Should().Be(1);
        calls.Complete(Frame(0x2000, 0x7EFE), Frame(0x2004, 0x6000), opcode: 0x10, next: 0xCE);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  An inner allocation can use an outer frame's base across the end of the address space.
    /// </summary>
    [TestMethod]
    public void InnerAllocationUsesOuterBaseAcrossStackWrap()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0xBD, 0x20, 0x00);
        memory.Set(0x2000, 0xBD, 0x30, 0x00);
        memory.Set(0x0000, 0x10, 0x03);
        memory.Set(0xFFFE, 0x20, 0x03);
        M6809CallStack calls = new(memory);
        calls.Complete(Frame(0x1000, 0x0002), Frame(0x2000, 0x0000), opcode: 0xBD, next: 0x20);
        calls.Complete(Frame(0x2000, 0x0000), Frame(0x3000, 0xFFFE), opcode: 0xBD, next: 0x30);

        calls.Complete(Frame(0x3000, 0xFFFE), Frame(0x3002, 0xFFFC), opcode: 0x32, next: 0x1C);
        calls.Complete(Frame(0x3002, 0xFFFC), Frame(0x3004, 0xFFFE), opcode: 0x32, next: 0x1E);
        calls.Depth().Should().Be(2);
        calls.ReturnTarget().Should().Be(((ushort)0x2003, 0x0000));

        calls.Complete(Frame(0x3004, 0xFFFE), Frame(0x2003, 0x0000), opcode: 0x39, next: 0);
        calls.Depth().Should().Be(1);
    }

    /// <summary>
    ///  An interrupt frame can save a stack-derived register, change it and restore it before the caller resumes.
    /// </summary>
    /// <param name="kind">The interrupt entry.</param>
    [TestMethod]
    [DataRow("irq")]
    [DataRow("swi")]
    [DataRow("swi2")]
    [DataRow("swi3")]
    [DataRow("cwai")]
    public void InterruptRestoresAStackDerivedRegister(string kind)
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0xBD, 0x20, 0x00);
        memory.Set(0x7EFE, 0x10, 0x03);
        memory.Set(0x7EF6, 0x7E, 0xFA);
        ushort resume = kind switch { "irq" => 0x2002, "swi" => 0x2003, _ => 0x2004 };
        memory.Set(0x7EFC, (byte)(resume >> 8), (byte)resume);
        M6809CallStack calls = new(memory);
        calls.Complete(Frame(0x1000, 0x7F00), Frame(0x2000, 0x7EFE), opcode: 0xBD, next: 0x20);

        DebugFrame saved = Frame(0x2002, 0x7EFE);
        saved[3] = 0x7EFA;
        calls.Complete(Frame(0x2000, 0x7EFE), saved, opcode: 0x30, next: 0x7C);
        DebugFrame entry = Frame(0x3000, 0x7EF2);
        entry[3] = 0x7EFA;
        if (kind == "cwai")
        {
            DebugFrame waiting = Frame(resume, 0x7EF2);
            waiting[3] = 0x7EFA;
            calls.Complete(saved, waiting, opcode: 0x3C, next: 0xFF);
            calls.Complete(waiting, entry, opcode: 0, next: 0, interrupt: true, waiting: true);
        }
        else if (kind == "irq")
        {
            calls.Complete(saved, entry, opcode: 0, next: 0, interrupt: true);
        }
        else
        {
            byte opcode = kind == "swi" ? (byte)0x3F : kind == "swi2" ? (byte)0x10 : (byte)0x11;
            byte next = kind == "swi" ? (byte)0 : (byte)0x3F;
            memory.Set(0x2002, opcode, next);
            calls.Complete(saved, entry, opcode, next);
        }

        DebugFrame handler = Frame(0x3003, 0x7EF2);
        handler[3] = 0x1234;
        calls.Complete(entry, handler, opcode: 0x8E, next: 0);
        DebugFrame resumed = Frame(resume, 0x7EFE);
        resumed[3] = 0x7EFA;
        calls.Complete(handler, resumed, opcode: 0x3B, next: 0);

        DebugFrame allocated = Frame((ushort)(resume + 2), 0x7EFA);
        allocated[3] = 0x7EFA;
        calls.Complete(resumed, allocated, opcode: 0x32, next: 0x84);
        calls.Depth().Should().Be(1);
        calls.ReturnTarget().Should().Be(((ushort)0x1003, 0x7F00));
    }

    /// <summary>
    ///  A short FIRQ frame does not restore registers that its handler changed.
    /// </summary>
    [TestMethod]
    public void FirqDoesNotRestoreAStackDerivedRegister()
    {
        DebugTestMemory memory = new();
        memory.Set(0x1000, 0xBD, 0x20, 0x00);
        memory.Set(0x7EFE, 0x10, 0x03);
        memory.Set(0x7EFC, 0x20, 0x02);
        M6809CallStack calls = new(memory);
        calls.Complete(Frame(0x1000, 0x7F00), Frame(0x2000, 0x7EFE), opcode: 0xBD, next: 0x20);

        DebugFrame saved = Frame(0x2002, 0x7EFE);
        saved[3] = 0x7EFA;
        calls.Complete(Frame(0x2000, 0x7EFE), saved, opcode: 0x30, next: 0x7C);
        DebugFrame entry = Frame(0x3000, 0x7EFB);
        entry[3] = 0x7EFA;
        calls.Complete(saved, entry, opcode: 0, next: 0, interrupt: true);

        DebugFrame handler = Frame(0x3003, 0x7EFB);
        handler[3] = 0x1234;
        calls.Complete(entry, handler, opcode: 0x8E, next: 0);
        DebugFrame resumed = Frame(0x2002, 0x7EFE);
        resumed[3] = 0x1234;
        calls.Complete(handler, resumed, opcode: 0x3B, next: 0);
        DebugFrame switched = Frame(0x2004, 0x1234);
        switched[3] = 0x1234;
        calls.Complete(resumed, switched, opcode: 0x32, next: 0x84);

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

    private static DebugFrame Frame(ushort pc, int stack) => new() { ProgramCounter = pc, StackPointer = stack };
}
