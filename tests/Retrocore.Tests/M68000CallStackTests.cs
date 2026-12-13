// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The debugger's 68000 call stack: calls, traps, exceptions and their returns on the user and supervisor stacks,
///  big-endian, with A7 at the last byte pushed and four-byte return addresses past 64K.
/// </summary>
[TestClass]
public class M68000CallStackTests
{
    // The stacks' tops, above 64K as the Lisa's are, and the status registers of each mode.
    private const uint UserTop = 0x07_F000;
    private const uint SystemTop = 0x06_0000;
    private const ushort User = 0x0000;
    private const ushort Supervisor = 0x2700;
    private const uint Code = 0x02_1000;
    private const uint Routine = 0x02_4000;
    private const uint Handler = 0xFE_0400;

    /// <summary>
    ///  <c>BSR.B</c>, <c>BSR.W</c>, <c>JSR (A0)</c>, <c>JSR d16(A0)</c>, <c>JSR abs.W</c> and <c>JSR abs.L</c> each
    ///  push a frame returning after them, and <c>RTS</c> pops it.
    /// </summary>
    /// <param name="bytes">The call.</param>
    [TestMethod]
    [DataRow(new byte[] { 0x61, 0x10 })]
    [DataRow(new byte[] { 0x61, 0x00, 0x30, 0x00 })]
    [DataRow(new byte[] { 0x4E, 0x90 })]
    [DataRow(new byte[] { 0x4E, 0xA8, 0x00, 0x10 })]
    [DataRow(new byte[] { 0x4E, 0xB8, 0x40, 0x00 })]
    [DataRow(new byte[] { 0x4E, 0xB9, 0x00, 0x02, 0x40, 0x00 })]
    public void CallsPushAFrameThatRtsPops(byte[] bytes)
    {
        WideTestMemory memory = new();
        Set(memory, Code, bytes);
        uint back = Code + (uint)bytes.Length;
        SetLong(memory, UserTop - 4, back);
        M68000CallStack calls = Calls(memory);

        calls.Complete(Registers(Code, User, UserTop), Registers(Routine, User, UserTop - 4), M68000Sequence.Instruction);
        calls.ReturnTarget().Should().Be((back, (int)UserTop));

        Set(memory, Routine, 0x4E, 0x75);
        calls.Complete(Registers(Routine, User, UserTop - 4), Registers(back, User, UserTop), M68000Sequence.Instruction);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A call whose stacked address is not the one after it, as a write the debugger can't see may leave, pushes
    ///  nothing.
    /// </summary>
    [TestMethod]
    public void CallWithAnotherStackedAddressPushesNothing()
    {
        WideTestMemory memory = new();
        Set(memory, Code, 0x61, 0x10);
        SetLong(memory, UserTop - 4, Code + 4);
        M68000CallStack calls = Calls(memory);

        calls.Complete(Registers(Code, User, UserTop), Registers(Routine, User, UserTop - 4), M68000Sequence.Instruction);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>TRAP</c> from user mode is a call on the supervisor stack, returning after it; the user stack's calls are
    ///  suspended while its handler runs, and active again after <c>RTE</c> pops it.
    /// </summary>
    [TestMethod]
    public void TrapCallsOnTheSupervisorStack()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        Set(memory, Routine, 0x4E, 0x41);
        SetWord(memory, SystemTop - 6, User);
        SetLong(memory, SystemTop - 4, Routine + 2);

        calls.Complete(
            Registers(Routine, User, UserTop - 4),
            Registers(Handler, Supervisor, UserTop - 4, SystemTop - 6),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(2);
        calls.ReturnTarget().Should().Be((Routine + 2, (int)(UserTop - 4)));
        calls.InInterrupt().Should().BeFalse("a trap is a call to the system");
        calls.IsSuspended(2).Should().BeTrue("the user stack is not in use");

        Set(memory, Handler, 0x4E, 0x73);

        calls.Complete(
            Registers(Handler, Supervisor, UserTop - 4, SystemTop - 6),
            Registers(Routine + 2, User, UserTop - 4, SystemTop),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(1);
        calls.ReturnTarget().Should().Be((Code + 2, (int)UserTop));
        calls.IsSuspended(1).Should().BeFalse();
    }

    /// <summary>
    ///  An interrupt's or a trace's sequence pushes an interrupt's frame, returning to the instruction it comes before.
    /// </summary>
    /// <param name="sequence">The sequence.</param>
    [TestMethod]
    [DataRow(M68000Sequence.Interrupt)]
    [DataRow(M68000Sequence.Trace)]
    public void InterruptsPushAnInterruptFrame(M68000Sequence sequence)
    {
        WideTestMemory memory = new();
        SetWord(memory, SystemTop - 6, User);
        SetLong(memory, SystemTop - 4, Code);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, User, UserTop),
            Registers(Handler, Supervisor, UserTop, SystemTop - 6),
            sequence);

        calls.ReturnTarget().Should().Be((Code, (int)UserTop));
        calls.InInterrupt().Should().BeTrue();
    }

    /// <summary>
    ///  An address or bus error pushes fourteen bytes, with the stacked PC ten above SSP.
    /// </summary>
    [TestMethod]
    public void FaultsStackTheirProgramCounterTenUp()
    {
        WideTestMemory memory = new();
        SetLong(memory, SystemTop - 4, Code + 6);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, Supervisor, UserTop, SystemTop),
            Registers(Handler, Supervisor, UserTop, SystemTop - 14),
            M68000Sequence.Fault);

        calls.ReturnTarget().Should().Be((Code + 6, (int)SystemTop));
    }

    /// <summary>
    ///  An instruction that takes an exception, such as an illegal opcode, interrupts itself on the supervisor stack.
    /// </summary>
    [TestMethod]
    public void ExceptionsInstructionsTakeInterruptThem()
    {
        WideTestMemory memory = new();
        Set(memory, Code, 0x4A, 0xFC);
        SetWord(memory, SystemTop - 6, User);
        SetLong(memory, SystemTop - 4, Code);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, User, UserTop, SystemTop),
            Registers(Handler, Supervisor, UserTop, SystemTop - 6),
            M68000Sequence.Instruction);

        calls.ReturnTarget().Should().Be((Code, (int)UserTop));
        calls.InInterrupt().Should().BeTrue();
    }

    /// <summary>
    ///  <c>CHK</c> sets flags and a division by zero clears C before they trap, so the stacked SR's flags differ from
    ///  the instruction's; they interrupt it all the same, returning after it.
    /// </summary>
    /// <param name="bytes">The instruction.</param>
    /// <param name="flags">The flags before the instruction.</param>
    /// <param name="stacked">The flags the instruction stacks.</param>
    [TestMethod]
    [DataRow(new byte[] { 0x41, 0x81 }, 0x0000, 0x0008)]
    [DataRow(new byte[] { 0x80, 0xFC, 0x00, 0x00 }, 0x0001, 0x0000)]
    public void TrapsThatSetFlagsInterruptTheInstruction(byte[] bytes, int flags, int stacked)
    {
        WideTestMemory memory = new();
        Set(memory, Code, bytes);
        uint after = Code + (uint)bytes.Length;
        SetWord(memory, SystemTop - 6, (ushort)(User | stacked));
        SetLong(memory, SystemTop - 4, after);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, (ushort)(User | flags), UserTop, SystemTop),
            Registers(Handler, Supervisor, UserTop, SystemTop - 6),
            M68000Sequence.Instruction);

        calls.ReturnTarget().Should().Be((after, (int)UserTop));
        calls.InInterrupt().Should().BeTrue();
    }

    /// <summary>
    ///  <c>MOVEM</c> from memory with A7 in its list loads A7, which ends no call, unless it reads from
    ///  <c>(A7)+</c>, which leaves A7 past what it read; a rise that is no load pops the call.
    /// </summary>
    /// <param name="opcode">The instruction's first word.</param>
    /// <param name="list">The register list word: bit 15 is A7.</param>
    /// <param name="depth">The calls left.</param>
    [TestMethod]
    [DataRow(0x4CD0, 0x8000, 1)]
    [DataRow(0x4CDF, 0x8000, 0)]
    [DataRow(0x4CDF, 0x00FF, 0)]
    public void MovemIntoA7LoadsIt(int opcode, int list, int depth)
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        SetWord(memory, Routine, (ushort)opcode);
        SetWord(memory, Routine + 2, (ushort)list);
        calls.Complete(
            Registers(Routine, User, UserTop - 4),
            Registers(Routine + 4, User, UserTop + 0x40),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(depth);
    }

    /// <summary>
    ///  A push of six bytes in supervisor mode that are not SR and a PC, as <c>MOVEM.W</c> of three registers makes,
    ///  is no exception, even when the first word has SR's system byte.
    /// </summary>
    /// <param name="first">The first word pushed.</param>
    [TestMethod]
    [DataRow(0x1234)]
    [DataRow(0x2712)]
    public void SixBytesThatAreNotStatusAreNoException(int first)
    {
        WideTestMemory memory = new();
        Set(memory, Code, 0x48, 0xA7, 0xE0, 0x00);
        SetWord(memory, SystemTop - 6, (ushort)first);
        M68000CallStack calls = Calls(memory);

        calls.Complete(
            Registers(Code, Supervisor, UserTop, SystemTop),
            Registers(Code + 4, Supervisor, UserTop, SystemTop - 6),
            M68000Sequence.Instruction);

        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>MOVEA.L</c>, <c>MOVEA.W</c>, <c>LEA</c>, <c>MOVE USP</c>, <c>EXG</c> and <c>UNLK</c> to A7 load it, which
    ///  ends no call: a frame then off the stack is suspended.
    /// </summary>
    /// <param name="opcode">The instruction's first word.</param>
    [TestMethod]
    [DataRow(0x2E48)]
    [DataRow(0x3E48)]
    [DataRow(0x4FF9)]
    [DataRow(0x4FD0)]
    [DataRow(0x4E6F)]
    [DataRow(0xCF48)]
    [DataRow(0xC18F)]
    [DataRow(0x4E5F)]
    public void LoadsOfTheStackPointerSuspendTheCalls(int opcode)
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        SetWord(memory, Routine, (ushort)opcode);
        calls.Complete(Registers(Routine, User, UserTop - 4), Registers(Routine + 2, User, UserTop + 0x100), M68000Sequence.Instruction);
        calls.Depth().Should().Be(1);
        calls.IsSuspended(1).Should().BeTrue();
    }

    /// <summary>
    ///  <c>ADDQ</c> that drops a return address off the stack ends its call, as a pull does.
    /// </summary>
    [TestMethod]
    public void AddqPastTheReturnAddressEndsTheCall()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        Set(memory, Routine, 0x58, 0x8F);
        calls.Complete(Registers(Routine, User, UserTop - 4), Registers(Routine + 2, User, UserTop), M68000Sequence.Instruction);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  A reset forgets every call.
    /// </summary>
    [TestMethod]
    public void ResetForgetsTheCalls()
    {
        WideTestMemory memory = new();
        M68000CallStack calls = Called(memory);
        calls.Complete(Registers(Routine, User, UserTop - 4), Registers(0xFE_00F6, Supervisor, 0, 0x480), M68000Sequence.Reset);
        calls.Depth().Should().Be(0);
    }

    /// <summary>
    ///  <c>CallAt</c> gives each call's target and length: a register's target as 0, and <c>TRAP</c>'s vector address.
    /// </summary>
    /// <param name="bytes">The instruction.</param>
    /// <param name="target">Its target.</param>
    /// <param name="length">Its length.</param>
    [TestMethod]
    [DataRow(new byte[] { 0x61, 0x10 }, 0x02_1012u, 2)]
    [DataRow(new byte[] { 0x61, 0xFE }, 0x02_1000u, 2)]
    [DataRow(new byte[] { 0x61, 0x00, 0x30, 0x00 }, 0x02_4002u, 4)]
    [DataRow(new byte[] { 0x4E, 0x90 }, 0u, 2)]
    [DataRow(new byte[] { 0x4E, 0xB0, 0x10, 0x00 }, 0u, 4)]
    [DataRow(new byte[] { 0x4E, 0xB8, 0x80, 0x00 }, 0xFF_8000u, 4)]
    [DataRow(new byte[] { 0x4E, 0xB9, 0x00, 0xFE, 0x01, 0x00 }, 0xFE_0100u, 6)]
    [DataRow(new byte[] { 0x4E, 0xBA, 0xFF, 0xFE }, 0x02_1000u, 4)]
    [DataRow(new byte[] { 0x4E, 0x4F }, 0xBCu, 2)]
    public void CallAtGivesTargetsAndLengths(byte[] bytes, uint target, int length)
    {
        WideTestMemory memory = new();
        Set(memory, Code, bytes);
        M68000CallStack.CallAt(memory, Code).Should().Be((target, length));
    }

    /// <summary>
    ///  <c>CallAt</c> finds no call in other instructions, such as <c>BRA</c> and <c>JMP</c>.
    /// </summary>
    /// <param name="opcode">The instruction's first word.</param>
    [TestMethod]
    [DataRow(0x6010)]
    [DataRow(0x4ED0)]
    [DataRow(0x4E75)]
    public void CallAtFindsNoCallInOthers(int opcode)
    {
        WideTestMemory memory = new();
        SetWord(memory, Code, (ushort)opcode);
        M68000CallStack.CallAt(memory, Code).Should().BeNull();
    }

    // A stack whose user code at Code has called Routine with BSR.B, returning to Code + 2.
    private static M68000CallStack Called(WideTestMemory memory)
    {
        Set(memory, Code, 0x61, 0x10);
        SetLong(memory, UserTop - 4, Code + 2);
        M68000CallStack calls = Calls(memory);
        calls.Complete(Registers(Code, User, UserTop), Registers(Routine, User, UserTop - 4), M68000Sequence.Instruction);
        calls.Depth().Should().Be(1);
        return calls;
    }

    private static M68000CallStack Calls(WideTestMemory memory) => new((address, _) => memory.Bytes[address]);

    private static M68000Registers Registers(uint pc, ushort status, uint user, uint system = SystemTop) => new()
    {
        ProgramCounter = pc,
        StatusRegister = status,
        UserStackPointer = user,
        SupervisorStackPointer = system
    };

    private static void Set(WideTestMemory memory, uint address, params byte[] bytes) =>
        bytes.CopyTo(memory.Bytes, (int)address);

    private static void SetWord(WideTestMemory memory, uint address, ushort value) =>
        Set(memory, address, (byte)(value >> 8), (byte)value);

    private static void SetLong(WideTestMemory memory, uint address, uint value)
    {
        SetWord(memory, address, (ushort)(value >> 16));
        SetWord(memory, address + 2, (ushort)value);
    }
}
